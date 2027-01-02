import AnoCore
import CoreData
import UIKit
import UserNotifications
import WidgetKit

/// Keeps widgets and reminders in step with the database.
@MainActor
final class AppServices: NSObject, ObservableObject {
    /// Set when a notification or widget asks for AnoDay.
    @Published var wantsMyDay = false
    @Published var wantsDiary = false
    /// Set when a quote notification is tapped, so the app can open straight to it.
    @Published var wantsQuote: Quote?
    /// Shown for a moment after something came from the Mac.
    @Published var macNews: String?
    @Published private(set) var macLinkMessage: String?
    @Published private(set) var macLinkDate: Date?
    @Published private(set) var isTalkingToMac = false

    private let context: NSManagedObjectContext
    private let exchange: WidgetExchange?
    private let scheduler: ReminderScheduler
    private let defaults: UserDefaults
    private var syncTask: Task<Void, Never>?
    private var isWaitingToSync = false
    private let delay: Duration
    private var lastReminders: [String]?
    private var observer: NSObjectProtocol?

    init(context: NSManagedObjectContext, exchange: WidgetExchange? = SharedContainer.exchange,
         scheduler: ReminderScheduler = ReminderScheduler(), defaults: UserDefaults = .standard,
         delay: Duration = .milliseconds(400)) {
        self.delay = delay
        self.context = context
        self.exchange = exchange
        self.scheduler = scheduler
        self.defaults = defaults
        super.init()
        observer = NotificationCenter.default.addObserver(
            forName: .NSManagedObjectContextDidSave, object: context, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.refresh() }
        }
    }

    deinit {
        if let observer { NotificationCenter.default.removeObserver(observer) }
    }

    func becameActive() {
        recordWidgetCompletions()
        // iOS settings may have changed meanwhile, so reminders are scheduled again.
        refresh(reschedulingReminders: true)
        Task { await syncWithMac(onlyIfNews: true) }
    }

    func wentToBackground() {
        guard defaults.bool(forKey: SettingsKey.macLink) else { return }
        // iOS gives a few seconds more to finish.
        var time = UIBackgroundTaskIdentifier.invalid
        let finish = {
            UIApplication.shared.endBackgroundTask(time)
            time = .invalid
        }
        time = UIApplication.shared.beginBackgroundTask(expirationHandler: finish)
        Task {
            while isTalkingToMac { try? await Task.sleep(for: .milliseconds(100)) }
            await syncWithMac()
            finish()
        }
    }

    // MARK: The Mac

    /// Takes over what was written on the Mac, and gives it the newest state. Does nothing unless switched on.
    /// - Parameter onlyIfNews: collecting everything takes a moment, so opening the app leaves that to going to the background.
    func syncWithMac(folder: BackupFolder = BackupFolder(), password: String? = BackupPassword.current, onlyIfNews: Bool = false) async {
        guard defaults.bool(forKey: SettingsKey.macLink), !isTalkingToMac else { return }
        isTalkingToMac = true
        defer { isTalkingToMac = false }
        let link = MacLink(password: password)
        do {
            let found = try await Task.detached { try folder.use { try link.look(in: $0) } }.value
            if onlyIfNews, found.changes.isEmpty, found.unusable.isEmpty, defaults.string(forKey: SettingsKey.macSnapshotMark) != nil {
                macLinkDate = Date()
                macLinkMessage = Self.describe(count: 0, refused: 0, found: found)
                return
            }
            let inbox = MacInbox(context: context, defaults: defaults)
            var done: [String] = [], refused = found.unusable, count = 0
            for (name, change) in found.changes {
                do {
                    if try inbox.take(change) { count += 1 }
                    done.append(name)
                } catch {
                    refused.append(name)
                }
            }
            let document = try BackupService(context: context, defaults: defaults).makeDocument(), last = defaults.string(forKey: SettingsKey.macSnapshotMark)
            // The new state goes out before the changes are removed, so on the Mac nothing disappears in between.
            let mark = try await Task.detached { [done, refused] in
                try folder.use { url in
                    let mark = try link.share(document, in: url, last: last)
                    link.remove(done, in: url)
                    link.setAside(refused, in: url)
                    return mark
                }
            }.value
            if let mark { defaults.set(mark, forKey: SettingsKey.macSnapshotMark) }
            macLinkDate = Date()
            macLinkMessage = Self.describe(count: count, refused: refused.count, found: found)
            if count > 0 { macNews = count == 1 ? "1 thing from your Mac" : "\(count) things from your Mac" }
        } catch {
            macLinkMessage = "The backup folder can't be opened. Choose it again on the page before this one."
        }
    }

    private static func describe(count: Int, refused: Int, found: MacLink.Found) -> String? {
        var lines = count > 0 ? [count == 1 ? "1 thing was taken over." : "\(count) things were taken over."] : []
        if found.waiting > 0 { lines.append("Something is still on its way through iCloud. Look again in a minute.") }
        if found.locked > 0 { lines.append("Something was written on the Mac with another password. Open the page there again and type your backup password.") }
        if refused > 0 { lines.append("Something could not be used. It stays in the folder “\(MacLink.folderName)”, and its name begins with “\(MacLink.refusedPrefix)”.") }
        return lines.isEmpty ? nil : lines.joined(separator: " ")
    }

    /// Nothing of the user's stays in the folder when the link is switched off, apart from the normal backups.
    func stopSharingWithMac(folder: BackupFolder = BackupFolder()) async {
        defaults.removeObject(forKey: SettingsKey.macSnapshotMark)
        (macLinkMessage, macLinkDate) = (nil, nil)
        await Task.detached { try? folder.use { MacLink().removeSnapshot(in: $0) } }.value
    }

    /// Moves completions tapped in widgets into the database.
    func recordWidgetCompletions() {
        guard let exchange else { return }
        let pending = exchange.pendingCompletions()
        guard !pending.isEmpty else { return }
        do {
            try TaskStore(context: context).record(pending)
            // The new snapshot goes out first, so the widget never shows the task as open again.
            try exchange.write(makeSnapshot())
            exchange.remove(pending)
        } catch {
            // The files stay in place and are tried again next time.
        }
    }

    /// Updates widgets and reminders shortly afterwards, so the screen always comes first.
    /// Several calls in a row become one update that reads the latest data.
    func refresh(reschedulingReminders: Bool = false) {
        if reschedulingReminders { lastReminders = nil }
        guard !isWaitingToSync else { return }
        isWaitingToSync = true
        let previous = syncTask, delay = delay
        syncTask = Task { [weak self] in
            try? await Task.sleep(for: delay)
            await previous?.value
            self?.isWaitingToSync = false
            await self?.sync()
        }
    }

    func waitUntilIdle() async {
        while isWaitingToSync { await syncTask?.value }
        await syncTask?.value
    }

    private func sync() async {
        if let exchange, let snapshot = try? makeSnapshot() {
            // Shared storage can be the keychain, which is too slow for the main thread.
            await Task.detached(priority: .utility) {
                guard snapshot != exchange.snapshot() else { return }
                try? exchange.write(snapshot)
                WidgetCenter.shared.reloadAllTimelines()
            }.value
        }
        guard let reminders = try? plannedReminders() else { return }
        let enabled = defaults.object(forKey: SettingsKey.remindersEnabled) as? Bool ?? true
        let showsTitles = defaults.object(forKey: SettingsKey.remindersShowTitles) as? Bool ?? true
        var quotes: [PlannedReminder] = []
        if enabled, defaults.bool(forKey: SettingsKey.hourlyQuotes) {
            let faithIsOn = defaults.object(forKey: SettingsKey.faithEnabled) as? Bool ?? true
            let categories = Quote.Category.chosen(defaults.string(forKey: SettingsKey.hourlyQuoteCategories), faithEnabled: faithIsOn)
            quotes = ReminderPlan.quotes(from: Quote.of(categories),
                                         first: defaults.object(forKey: SettingsKey.hourlyQuotesFrom) as? Int ?? SettingsKey.defaultHourlyQuotesFrom,
                                         to: defaults.object(forKey: SettingsKey.hourlyQuotesTo) as? Int ?? SettingsKey.defaultHourlyQuotesTo,
                                         hiding: HiddenQuotes(defaults.string(forKey: SettingsKey.hiddenQuotes)).set, now: Date())
        }
        let wanted = enabled ? ReminderPlan.filling(reminders, with: quotes, now: Date()) : []
        // Most changes, such as ticking a task without a reminder, leave this as it was.
        let description = wanted.map { "\($0.identifier) \($0.date) \($0.title)" } + ["\(showsTitles)"]
        guard description != lastReminders else { return }
        await scheduler.sync(wanted, showsTitles: showsTitles)
        lastReminders = description
    }

    private func plannedReminders() throws -> [PlannedReminder] {
        func reminder(_ kind: PlannedReminder.Kind, _ id: UUID?, _ title: String, _ date: Date?) -> PlannedReminder? {
            guard let id, let date else { return nil }
            return PlannedReminder(kind: kind, itemID: id, title: title, date: date)
        }
        let tasks = try context.fetch(TaskRecord.fetchRequest()).filter { !$0.isCompleted }
        let activities = try context.fetch(ActivityRecord.fetchRequest()).filter { !$0.isCompleted }
        let goals = try context.fetch(GoalRecord.fetchRequest()).filter { !$0.isCompleted }
        var reviews: [PlannedReminder] = []
        if defaults.bool(forKey: SettingsKey.reviewReminder) {
            let time = defaults.object(forKey: SettingsKey.reviewReminderTime) as? Int ?? SettingsKey.defaultReviewReminderTime
            let due = try context.fetch(CardRecord.fetchRequest()).compactMap(\.dueAt)
            reviews = ReminderPlan.reviews(dueDates: due, hour: time / 60, minute: time % 60, now: Date())
        }
        let faithIsOn = defaults.object(forKey: SettingsKey.faithEnabled) as? Bool ?? true
        let practices = faithIsOn ? ReminderPlan.practices(try context.fetch(PracticeRecord.fetchRequest()).compactMap(\.practice), now: Date()) : []
        var diary: [PlannedReminder] = []
        if defaults.bool(forKey: SettingsKey.diaryReminder) {
            let time = defaults.object(forKey: SettingsKey.diaryReminderTime) as? Int ?? SettingsKey.defaultDiaryReminderTime
            diary = ReminderPlan.diary(writtenDays: try diaryDays(), minute: time, now: Date())
        }
        let loans = try context.fetch(LoanRecord.fetchRequest())
        let payments = try context.fetch(RepeatingRecord.fetchRequest())
        return tasks.compactMap { reminder(.task, $0.id, $0.title, $0.reminderAt) }
            + activities.compactMap { reminder(.activity, $0.id, $0.title, $0.reminderAt) }
            + goals.compactMap { reminder(.goal, $0.id, $0.title, $0.reminderAt) }
            + payments.compactMap { reminder(.payment, $0.id, $0.name, $0.reminderAt) }
            + loans.flatMap(\.reminders)
            + (try context.fetch(NightRecord.fetchRequest())).compactMap { reminder(.night, $0.id, $0.title, $0.reminderAt) }
            + reviews + practices + diary
    }

    private func diaryDays() throws -> [Date] {
        let request = DiaryEntryRecord.fetchRequest()
        request.predicate = NSPredicate(format: "date > %@", Date(timeIntervalSinceNow: -10 * 86_400) as NSDate)
        return try context.fetch(request).compactMap(\.date).sorted()
    }

    private func makeLearning(_ now: Date) throws -> WidgetSnapshot.Learning {
        let calendar = Calendar.current, today = calendar.startOfDay(for: now)
        let cards = try context.fetch(CardRecord.fetchRequest())
        let days = LearningOverview.learningDates(
            sessions: try context.fetch(SessionRecord.fetchRequest()), reviews: try context.fetch(ReviewRecord.fetchRequest()),
            attempts: try context.fetch(AttemptRecord.fetchRequest())).map { calendar.startOfDay(for: $0) }
        let candidates = LearningOverview.candidates(
            cards: cards, notes: try context.fetch(NoteRecord.fetchRequest()), quizzes: try context.fetch(QuizRecord.fetchRequest()))
        return .init(
            dueDates: cards.compactMap(\.dueAt).sorted(), days: Array(Set(days).sorted().suffix(400)),
            challenges: (0..<4).compactMap { offset in
                guard let day = calendar.date(byAdding: .day, value: offset, to: today) else { return nil }
                return DailyChallenge.pick(from: candidates, on: day).map { .init(day: day, prompt: $0.prompt) }
            })
    }

    /// For the Lock Screen, where anyone can read them: amounts are never included, and the
    /// settings that keep reminders off or without names count here too.
    private func widgetReminders(_ now: Date) throws -> [WidgetSnapshot.Reminder] {
        let showsTitles = defaults.object(forKey: SettingsKey.remindersShowTitles) as? Bool ?? true
        // Planned activities appear with their times, whether or not they have a reminder.
        let activities = try context.fetch(ActivityRecord.fetchRequest()).filter { !$0.isCompleted }.compactMap { item in
            item.interval.flatMap { time in
                time.end > now ? WidgetSnapshot.Reminder(kind: PlannedReminder.Kind.activity.rawValue, title: showsTitles ? item.title : "Planned activity",
                                                         date: time.start, end: time.end) : nil
            }
        }
        guard defaults.object(forKey: SettingsKey.remindersEnabled) as? Bool ?? true else {
            return Array(activities.sorted { $0.date < $1.date }.prefix(12))
        }
        let late = try context.fetch(LoanRecord.fetchRequest()).filter(\.isOverdue).sorted { ($0.dueAt ?? now) < ($1.dueAt ?? now) }.prefix(2).map { loan in
            WidgetSnapshot.Reminder(kind: PlannedReminder.Kind.loan.rawValue, title: showsTitles ? "\(loan.reminderTitle): overdue" : "Loan overdue",
                                    date: loan.dueAt ?? now, isOverdue: true)
        }
        let coming = ReminderPlan.upcoming(try plannedReminders().filter { $0.kind != .activity && $0.kind != .diary }, now: now, limit: 12).map {
            WidgetSnapshot.Reminder(kind: $0.kind.rawValue, title: showsTitles ? $0.title : "AnoLife reminder", date: $0.date)
        }
        return late + (coming + activities).sorted { $0.date < $1.date }.prefix(12)
    }

    /// Nothing about money leaves the app unless the user turned it on.
    private func makeFinance(_ now: Date) throws -> WidgetSnapshot.Finance? {
        guard defaults.bool(forKey: SettingsKey.showsMoneyInWidgets) else { return nil }
        return try MoneyWidgetFigures(context: context).make(
            currency: defaults.string(forKey: SettingsKey.currency) ?? SettingsKey.defaultCurrency, now: now)
    }

    private func makeSnapshot() throws -> WidgetSnapshot {
        let tasks = try context.fetch(TaskRecord.fetchRequest())
        let now = Date(), horizon = now.addingTimeInterval(4 * 86_400)
        let events = try context.fetch(ActivityRecord.fetchRequest())
            .filter { !$0.isCompleted }
            .compactMap { activity in
                activity.interval.map { WidgetSnapshot.Event(title: activity.title, start: $0.start, end: $0.end) }
            }
            .filter { $0.end > now && $0.start < horizon }
            .sorted { $0.start < $1.start }
        let recently = Date().addingTimeInterval(-2 * 86_400)
        return WidgetSnapshot(
            openTasks: TaskOrdering.sorted(tasks.filter { !$0.isCompleted }).compactMap { task in
                task.id.map {
                    WidgetSnapshot.Item(id: $0, title: task.title, dueDate: task.dueDate,
                                        priorityRaw: task.priorityRaw, createdAt: task.createdAt)
                }
            },
            completions: tasks.filter(\.isCompleted).compactMap(\.completedAt).filter { $0 > recently }.sorted(),
            events: events,
            finance: try makeFinance(now),
            learning: try makeLearning(now),
            cinema: try CinemaStore(context: context).widgetFigures(now: now),
            reminders: try widgetReminders(now),
            weather: WeatherStore.saved?.trimmed(from: now),
            diaryDays: try diaryDays(), palette: defaults.string(forKey: SettingsKey.palette),
            hiddenQuotes: HiddenQuotes(defaults.string(forKey: SettingsKey.hiddenQuotes)).texts)
    }
}

extension AppServices: UNUserNotificationCenterDelegate {
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .list, .sound])
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        // Prayer reminders belong to Home, not to AnoDay.
        let isPractice = response.notification.request.identifier.hasPrefix("\(PlannedReminder.Kind.practice.rawValue)-")
        let isQuote = response.notification.request.identifier.hasPrefix("\(PlannedReminder.Kind.quote.rawValue)-")
        let isDiary = response.notification.request.identifier.hasPrefix("\(PlannedReminder.Kind.diary.rawValue)-")
        // A quote notification's title and body are the quote's own source and text (see ReminderScheduler),
        // so they are enough to open straight to it, even if its topic was since turned off.
        let content = response.notification.request.content
        Task { @MainActor in
            if isQuote {
                self.wantsQuote = Quote(text: content.body, source: content.title)
            } else if isDiary {
                self.wantsDiary = true
            } else if !isPractice {
                self.wantsMyDay = true
            }
        }
        completionHandler()
    }
}
