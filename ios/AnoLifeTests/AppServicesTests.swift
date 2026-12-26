import AnoCore
import CoreData
import SwiftUI
import UserNotifications
import XCTest
@testable import AnoLife

private final class FakeNotifications: NotificationScheduling {
    var requests: [String: UNNotificationRequest] = [:]
    func scheduledIdentifiers() async -> [String] { Array(requests.keys) }
    func schedule(_ request: UNNotificationRequest) async throws { requests[request.identifier] = request }
    func cancel(_ identifiers: [String]) { identifiers.forEach { requests[$0] = nil } }
}

@MainActor
final class AppServicesTests: XCTestCase {
    private var directory: URL!
    private var exchange: WidgetExchange!
    private var controller: PersistenceController!
    private var store: TaskStore!
    private var notifications: FakeNotifications!
    private var defaults: UserDefaults!
    private var suite: String!
    private var services: AppServices!

    override func setUp() async throws {
        directory = URL.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        exchange = WidgetExchange(storage: FolderStorage(directory: directory))
        controller = try PersistenceController(location: .inMemory)
        store = TaskStore(context: controller.container.viewContext)
        notifications = FakeNotifications()
        suite = "test-\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suite)
        services = AppServices(context: controller.container.viewContext, exchange: exchange,
                               scheduler: ReminderScheduler(notifications: notifications), defaults: defaults,
                               delay: .zero)
    }

    override func tearDown() async throws {
        await services.waitUntilIdle()
        services = nil
        defaults.removePersistentDomain(forName: suite)
        try FileManager.default.removeItem(at: directory)
    }

    private func settle() async {
        services.refresh()
        await services.waitUntilIdle()
    }

    func testTheAppGroupIsAvailable() {
        XCTAssertNotNil(SharedContainer.exchange)
        XCTAssertEqual(SharedContainer.current.method, .appGroup)
    }

    /// The fallback used when a signing tool drops the App Group.
    func testExchangeThroughTheKeychain() throws {
        let group = try XCTUnwrap(KeychainStorage.defaultGroup())
        let storage = KeychainStorage(group: group)
        XCTAssertEqual(storage.probe(), errSecSuccess)
        let keychain = WidgetExchange(storage: storage)
        let items = (0..<500).map { WidgetSnapshot.Item(id: UUID(), title: "Task number \($0)") }
        for snapshot in [WidgetSnapshot(openTasks: items, completions: [Date()]), WidgetSnapshot(openTasks: [], completions: [])] {
            try keychain.write(snapshot)
            XCTAssertEqual(keychain.snapshot(), snapshot)
        }
        let completion = PendingCompletion(taskID: UUID(), completedAt: Date())
        try keychain.add(completion)
        XCTAssertEqual(keychain.pendingCompletions(), [completion])
        keychain.remove([completion])
        XCTAssertEqual(keychain.pendingCompletions(), [])
    }

    func testKeychainGroupThatWasNotGrantedIsRefused() {
        XCTAssertNotEqual(KeychainStorage(group: "OTHERTEAM.example").probe(), errSecSuccess)
    }

    func testWidgetsGetTheRealTasks() async throws {
        let task = try store.create(TaskDraft(title: "Open"))
        try store.toggleCompletion(store.create(TaskDraft(title: "Done")))
        await settle()
        let snapshot = try XCTUnwrap(exchange.snapshot())
        XCTAssertEqual(snapshot.openTasks.map(\.id), [task.id])
        XCTAssertEqual(snapshot.summary(at: Date()).completedToday, 1)
    }

    func testCompletionFromAWidgetReachesTheDatabase() async throws {
        let task = try store.create(TaskDraft(title: "Tick me", reminderAt: Date(timeIntervalSinceNow: 600)))
        await settle()
        let moment = Date()
        try exchange.add(PendingCompletion(taskID: XCTUnwrap(task.id), completedAt: moment))

        services.becameActive()
        await services.waitUntilIdle()
        XCTAssertTrue(task.isCompleted)
        XCTAssertEqual(task.completedAt, moment)
        XCTAssertEqual(exchange.pendingCompletions(), [])
        XCTAssertEqual(exchange.snapshot()?.openTasks, [])
        XCTAssertEqual(notifications.requests.count, 0)
    }

    func testAnOldWidgetTickDoesNotUndoANewerChange() async throws {
        let task = try store.create(TaskDraft(title: "Tick me"))
        let tick = PendingCompletion(taskID: try XCTUnwrap(task.id), completedAt: Date())
        try store.record([tick])
        XCTAssertTrue(task.isCompleted)
        try store.toggleCompletion(task)
        try store.record([tick])
        XCTAssertFalse(task.isCompleted)
    }

    /// The main thread draws the tick, so the work done there for each tap must stay short.
    func testTickingStaysFastWithManyTasks() async throws {
        for index in 0..<1000 {
            let task = TaskRecord(context: controller.container.viewContext)
            task.id = UUID()
            task.title = "Task number \(index)"
            task.createdAt = Date()
            task.updatedAt = Date()
        }
        try controller.container.viewContext.save()
        await settle()
        let task = try XCTUnwrap(controller.container.viewContext.fetch(TaskRecord.fetchRequest()).first)
        let clock = ContinuousClock()
        var times: [Duration] = []
        for _ in 0..<20 { times.append(try clock.measure { try store.toggleCompletion(task) }) }
        let median = times.sorted()[times.count / 2]
        print("MEASURED median tick with 1000 tasks: \(median)")
        XCTAssertLessThan(median, .milliseconds(50))
        await settle()
    }

    func testManyQuickTapsEndInTheRightState() async throws {
        let task = try store.create(TaskDraft(title: "Tap", reminderAt: Date(timeIntervalSinceNow: 600)))
        for _ in 0..<7 { try store.toggleCompletion(task) }
        await settle()
        XCTAssertTrue(task.isCompleted)
        XCTAssertEqual(exchange.snapshot()?.openTasks, [])
        XCTAssertEqual(notifications.requests.count, 0)
        try store.toggleCompletion(task)
        await settle()
        XCTAssertEqual(exchange.snapshot()?.openTasks.count, 1)
        XCTAssertEqual(notifications.requests.count, 1)
    }

    func testMoneyReachesWidgetsOnlyWhenAllowed() async throws {
        try MoneyStore(context: controller.container.viewContext)
            .save(nil, kind: .income, amount: 1500, currency: "TZS", category: "", notes: "", date: Date())
        await settle()
        XCTAssertNil(exchange.snapshot()?.finance)
        defaults.set(true, forKey: SettingsKey.showsMoneyInWidgets)
        await settle()
        XCTAssertEqual(exchange.snapshot()?.finance?.lines(.month).first?.value, Decimal(1500).money("TZS"))
        defaults.set(false, forKey: SettingsKey.showsMoneyInWidgets)
        await settle()
        XCTAssertNil(exchange.snapshot()?.finance)
    }

    func testRemindersFollowTheTaskWithoutDuplicates() async throws {
        let date = Date(timeIntervalSinceNow: 3600)
        let task = try store.create(TaskDraft(title: "Call", reminderAt: date))
        await settle()
        await settle()
        XCTAssertEqual(notifications.requests.count, 1)
        let request = try XCTUnwrap(notifications.requests.values.first)
        XCTAssertEqual(request.content.title, "Call")
        let fires = try XCTUnwrap((request.trigger as? UNCalendarNotificationTrigger)?.nextTriggerDate())
        XCTAssertEqual(fires.timeIntervalSince(date), 0, accuracy: 1)

        defaults.set(false, forKey: SettingsKey.remindersShowTitles)
        await settle()
        XCTAssertEqual(notifications.requests.values.first?.content.title, "AnoLife reminder")

        try store.toggleCompletion(task)
        await settle()
        XCTAssertEqual(notifications.requests.count, 0)
    }

    func testMovieNightReminder() async throws {
        let cinema = CinemaStore(context: controller.container.viewContext)
        let night = try cinema.save(nil, title: "Friday", date: Date(timeIntervalSinceNow: 7200), reminds: true)
        await settle()
        XCTAssertEqual(notifications.requests.values.map(\.content.title), ["Friday"])
        XCTAssertEqual(exchange.snapshot()?.cinema?.nights.count, 1)
        try cinema.delete(night)
        await settle()
        XCTAssertEqual(notifications.requests.count, 0)
    }

    func testPracticeReminders() async throws {
        let faith = FaithStore(context: controller.container.viewContext)
        let practice = try faith.save(nil, title: "Rosary", weekdays: Practice.everyDay, reminderMinute: 1439)
        await settle()
        XCTAssertGreaterThanOrEqual(notifications.requests.count, 6)
        XCTAssertEqual(notifications.requests.values.first?.content.title, "Rosary")
        let before = notifications.requests.count
        try faith.toggle(practice, on: Date(timeIntervalSinceNow: 86_400))
        await settle()
        XCTAssertEqual(notifications.requests.count, before - 1, "A day that is done needs no reminder")

        defaults.set(false, forKey: SettingsKey.faithEnabled)
        await settle()
        XCTAssertEqual(notifications.requests.count, 0, "Switched off")
        XCTAssertFalse(exchange.snapshot()?.reminders?.contains { $0.title == "Rosary" } ?? true)
    }

    func testDiaryQuestionInTheEvening() async throws {
        let store = DiaryStore(context: controller.container.viewContext)
        await settle()
        XCTAssertEqual(notifications.requests.count, 0, "Off until asked for")
        defaults.set(true, forKey: SettingsKey.diaryReminder)
        defaults.set(1439, forKey: SettingsKey.diaryReminderTime)
        await settle()
        let before = notifications.requests.count
        XCTAssertGreaterThanOrEqual(before, 6)
        try store.save(nil, .init(date: Date(timeIntervalSinceNow: 86_400), text: "Private words"))
        await settle()
        XCTAssertEqual(notifications.requests.count, before - 1, "Quiet on a day with an entry")
        let data = try JSONEncoder().encode(XCTUnwrap(exchange.snapshot()))
        XCTAssertFalse(String(decoding: data, as: UTF8.self).contains("Private words"), "Widgets never get the text")
        XCTAssertEqual(exchange.snapshot()?.diaryDays?.count, 1)
    }

    func testLockScreenRemindersNeverShowAmounts() async throws {
        let money = MoneyStore(context: controller.container.viewContext)
        try store.create(TaskDraft(title: "Call the bank", reminderAt: Date(timeIntervalSinceNow: 3600)))
        try ActivityStore(context: controller.container.viewContext)
            .create(ActivityDraft(title: "Read", start: Date(timeIntervalSinceNow: 1800), end: Date(timeIntervalSinceNow: 5400), reminderMinutes: 5))
        for days in [-5, 5] {
            try money.save(nil, direction: .lent, person: "Asha", amount: 61234, currency: "TZS", startedAt: Date(timeIntervalSinceNow: -30 * 86_400),
                           dueAt: Planner.move(Date(), byDays: days), interest: .none, remindDaysBefore: 2, affectsBalance: false, notes: "")
        }
        await settle()
        let items = try XCTUnwrap(exchange.snapshot()?.reminders)
        XCTAssertEqual(items.filter { $0.kind == "activity" }.map(\.title), ["Read"], "Listed once, with its times")
        XCTAssertEqual(items.first?.title, "Asha owes you: overdue")
        XCTAssertEqual(items.first?.isOverdue, true)
        XCTAssertTrue(items.contains { $0.title == "Call the bank" })
        XCTAssertTrue(items.contains { $0.title == "Asha owes you: due today" })
        XCTAssertFalse(items.contains { $0.title.contains("61") })

        defaults.set(false, forKey: SettingsKey.remindersShowTitles)
        await settle()
        let hidden = try XCTUnwrap(exchange.snapshot()?.reminders)
        XCTAssertFalse(hidden.contains { $0.title.contains("Asha") || $0.title.contains("bank") || $0.title == "Read" })
        defaults.set(false, forKey: SettingsKey.remindersEnabled)
        await settle()
        XCTAssertEqual(exchange.snapshot()?.reminders?.map(\.kind), ["activity"])
    }

    func testTurningRemindersOffCancelsThem() async throws {
        try store.create(TaskDraft(title: "Call", reminderAt: Date(timeIntervalSinceNow: 3600)))
        await settle()
        XCTAssertEqual(notifications.requests.count, 1)
        defaults.set(false, forKey: SettingsKey.remindersEnabled)
        await settle()
        XCTAssertEqual(notifications.requests.count, 0)
    }

    /// Pictures of the widget layouts at iPhone 12 sizes, attached to the test results.
    func testWidgetPictures() throws {
        let now = Date()
        let titles = ["Water the plants", "Prepare the presentation for the Monday meeting", "Buy bread", "Read", "Call home"]
        let items = titles.enumerated().map { index, title in
            WidgetSnapshot.Item(id: UUID(), title: title,
                                dueDate: index < 3 ? now.addingTimeInterval(Double(index - 1) * 86_400) : nil, createdAt: now)
        }
        let snapshot = WidgetSnapshot(openTasks: items, completions: [now])
        let empty = WidgetSnapshot(openTasks: [], completions: [])
        try attach("widget-today", CGSize(width: 158, height: 158), TodayWidgetView(snapshot: snapshot, date: now).widgetSkin(.day, .named(nil)), on: WidgetGround(section: .day, palette: .named(nil)))
        try attach("widget-today-empty", CGSize(width: 158, height: 158), TodayWidgetView(snapshot: empty, date: now).widgetSkin(.day, .named(nil)), on: WidgetGround(section: .day, palette: .named(nil)))
        try attach("widget-tasks", CGSize(width: 338, height: 158), TasksWidgetView(snapshot: snapshot, date: now, limit: 3).widgetSkin(.day, .named(nil)), on: TasksWidgetGround(palette: .named(nil)))
        let finance = WidgetSnapshot(openTasks: [], completions: [], finance: .init(month: now, topics: [
            .month: [.init("Income", "TZS 1,250,000"), .init("Expenses", "TZS 830,500"), .init("Difference", "TZS 419,500")],
            .budgets: [.init("Food", "TZS 40,000 left", progress: 0.8), .init("Transport", "TZS 5,000 over", progress: 1, isWarning: true)],
            .loans: [.init("Asha owes you", "TZS 60,000"), .init("You owe the bank", "TZS 200,000", isWarning: true)],
        ]))
        let small = CGSize(width: 158, height: 158), medium = CGSize(width: 338, height: 158), large = CGSize(width: 338, height: 354)
        try attach("widget-money", small, MoneyWidgetView(snapshot: finance, date: now, topic: .month, limit: 3).widgetSkin(.funds, .named(nil)), on: WidgetGround(section: .funds, palette: .named(nil)))
        try attach("widget-money-budgets", medium, MoneyWidgetView(snapshot: finance, date: now, topic: .budgets, limit: 3, isWide: true).widgetSkin(.funds, .named(nil)), on: WidgetGround(section: .funds, palette: .named(nil)))
        try attach("widget-money-loans", large, MoneyWidgetView(snapshot: finance, date: now, topic: .loans, limit: 8, isWide: true).widgetSkin(.funds, .named(nil)), on: WidgetGround(section: .funds, palette: .named(nil)))
        try attach("widget-money-off", small, MoneyWidgetView(snapshot: empty, date: now, topic: .month, limit: 3).widgetSkin(.funds, .named(nil)), on: WidgetGround(section: .funds, palette: .named(nil)))
        let learning = WidgetSnapshot(openTasks: [], completions: [], learning: .init(
            dueDates: [now, now], days: [now, now.addingTimeInterval(-86_400)],
            challenges: [.init(day: now, prompt: "Explain “How photosynthesis works” in your own words, then compare with your note.")]))
        try attach("widget-learning", CGSize(width: 158, height: 158), LearningWidgetView(snapshot: learning, date: now).widgetSkin(.mind, .named(nil)), on: WidgetGround(section: .mind, palette: .named(nil)))
        for (name, nights) in [("widget-cinema", []), ("widget-cinema-night", [.init(title: "Friday film", date: now.addingTimeInterval(9000), movie: "The Long Road Home")])]
            as [(String, [WidgetSnapshot.Cinema.Night])] {
            let cinema = WidgetSnapshot(openTasks: [], completions: [], cinema: .init(
                watchlistCount: 12, featured: "The Lighthouse Keeper", reason: "Because you like Drama", nights: nights))
            try attach(name, small, CinemaWidgetView(snapshot: cinema, date: now).widgetSkin(.cinema, .named(nil)), on: WidgetGround(section: .cinema, palette: .named(nil)))
        }
        // The longest one of each kind.
        for (name, topic) in [("quote", Quote.Topic.everyday), ("quote-bible", .scripture)] {
            let quote = try XCTUnwrap(Quote.all(topic).filter { $0.text.count <= Quote.smallWidgetLength }.max { $0.text.count < $1.text.count })
            try attach("widget-\(name)", small, QuoteWidgetView(quote: quote), on: QuoteWidgetBackground(palette: .named(nil)))
            try attach("widget-\(name)-medium", medium, QuoteWidgetView(quote: quote), on: QuoteWidgetBackground(palette: .named(nil)))
            let short = try XCTUnwrap(Quote.all(topic).filter { $0.text.count <= Quote.lockScreenLength }.max { $0.text.count < $1.text.count })
            try attach("lock-\(name)", CGSize(width: 192, height: 96), QuoteWidgetView(quote: short, isOnLockScreen: true))
        }
        try attach("widget-diary", small, DiaryWidgetView(writtenDays: [now.addingTimeInterval(-86_400), now.addingTimeInterval(-3 * 86_400)], date: now), on: DiaryWidgetBackground(palette: .named(nil)))
        try attach("widget-diary-done", small, DiaryWidgetView(writtenDays: [now], date: now), on: DiaryWidgetBackground(palette: .named(nil)))
        try attach("lock-diary", CGSize(width: 192, height: 96), DiaryWidgetView(writtenDays: [], date: now, isOnLockScreen: true))
        let hour = Calendar.current.dateInterval(of: .hour, for: now)?.start ?? now
        let report = WeatherReport(place: "Dodoma", timeZone: TimeZone.current.identifier, fetchedAt: now,
                                   hours: [.init(date: hour, temperature: 27.4, code: 80, rainChance: 60)],
                                   days: [.init(date: Calendar.current.startOfDay(for: now), high: 31, low: 19, code: 80, rainChance: 70, rain: 3)])
        let lock = WidgetSnapshot(openTasks: items, completions: [now], reminders: [
            .init(kind: "loan", title: "Asha owes you: overdue", date: now.addingTimeInterval(-3 * 86_400), isOverdue: true),
            .init(kind: "task", title: "Call the bank", date: now.addingTimeInterval(3600)),
        ])
        let circle = CGSize(width: 90, height: 90), wide = CGSize(width: 192, height: 96)
        try attach("lock-tasks-circle", circle, LockTasksView(snapshot: lock, date: now, shape: .circle))
        try attach("lock-tasks", wide, LockTasksView(snapshot: lock, date: now, shape: .rectangle))
        try attach("lock-reminders", wide, LockRemindersView(snapshot: lock, date: now, shape: .rectangle))
        let plan = WidgetSnapshot(openTasks: [], completions: [], reminders: [
            .init(kind: "activity", title: "Read a chapter of the new book", date: now.addingTimeInterval(60), end: now.addingTimeInterval(3660))])
        try attach("lock-plan", wide, LockRemindersView(snapshot: plan, date: now, shape: .rectangle))
        try attach("lock-weather-circle", circle, LockWeatherView(report: report, date: now, shape: .circle))
        try attach("lock-weather", wide, LockWeatherView(report: report, date: now, shape: .rectangle))
        var saved = report
        saved.fetchedAt = now.addingTimeInterval(-3 * 86_400)
        try attach("lock-weather-saved", wide, LockWeatherView(report: saved, date: now, shape: .rectangle))
        try attach("widget-setup", CGSize(width: 158, height: 158), WidgetUnavailableView().widgetSkin(.day, .named(nil)), on: WidgetGround(section: .day, palette: .named(nil)))
    }

    private func attach(_ name: String, _ size: CGSize, _ view: some View, on background: some View = Color.white) throws {
        for scheme in name.hasPrefix("lock") ? [ColorScheme.light] : [.light, .dark] {
            let renderer = ImageRenderer(content: view.padding(16).frame(width: size.width, height: size.height).background { background }.environment(\.colorScheme, scheme))
            renderer.scale = 3
            let attachment = XCTAttachment(image: try XCTUnwrap(renderer.uiImage))
            attachment.name = scheme == .dark ? "\(name)-dark" : name
            attachment.lifetime = .keepAlways
            add(attachment)
        }
    }
}
