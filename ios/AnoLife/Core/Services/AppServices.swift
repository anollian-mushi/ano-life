import AnoCore
import CoreData
import UserNotifications
import WidgetKit

/// Keeps widgets and reminders in step with the database.
@MainActor
final class AppServices: NSObject, ObservableObject {
    /// Set when a notification or widget asks for My Day.
    @Published var wantsMyDay = false

    private let context: NSManagedObjectContext
    private let exchange: WidgetExchange?
    private let scheduler: ReminderScheduler
    private let defaults: UserDefaults
    private var syncTask: Task<Void, Never>?
    private var observer: NSObjectProtocol?

    init(context: NSManagedObjectContext, exchange: WidgetExchange? = SharedContainer.exchange,
         scheduler: ReminderScheduler = ReminderScheduler(), defaults: UserDefaults = .standard) {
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
        refresh()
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

    /// Updates widgets and reminders. Calls run one after another, each reading the latest data.
    func refresh() {
        let previous = syncTask
        syncTask = Task { [weak self] in
            await previous?.value
            await self?.sync()
        }
    }

    func waitUntilIdle() async {
        await syncTask?.value
    }

    private func sync() async {
        if let exchange, let snapshot = try? makeSnapshot(), snapshot != exchange.snapshot() {
            try? exchange.write(snapshot)
            WidgetCenter.shared.reloadAllTimelines()
        }
        guard let reminders = try? plannedReminders() else { return }
        let enabled = defaults.object(forKey: SettingsKey.remindersEnabled) as? Bool ?? true
        let showsTitles = defaults.object(forKey: SettingsKey.remindersShowTitles) as? Bool ?? true
        await scheduler.sync(enabled ? reminders : [], showsTitles: showsTitles)
    }

    private func plannedReminders() throws -> [PlannedReminder] {
        func reminder(_ kind: PlannedReminder.Kind, _ id: UUID?, _ title: String, _ date: Date?) -> PlannedReminder? {
            guard let id, let date else { return nil }
            return PlannedReminder(kind: kind, itemID: id, title: title, date: date)
        }
        let tasks = try context.fetch(TaskRecord.fetchRequest()).filter { !$0.isCompleted }
        let activities = try context.fetch(ActivityRecord.fetchRequest()).filter { !$0.isCompleted }
        let goals = try context.fetch(GoalRecord.fetchRequest()).filter { !$0.isCompleted }
        return tasks.compactMap { reminder(.task, $0.id, $0.title, $0.reminderAt) }
            + activities.compactMap { reminder(.activity, $0.id, $0.title, $0.reminderAt) }
            + goals.compactMap { reminder(.goal, $0.id, $0.title, $0.reminderAt) }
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
            events: events)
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
        Task { @MainActor in self.wantsMyDay = true }
        completionHandler()
    }
}
