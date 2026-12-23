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
        guard let tasks = try? context.fetch(TaskRecord.fetchRequest()) else { return }
        let enabled = defaults.object(forKey: SettingsKey.remindersEnabled) as? Bool ?? true
        let showsTitles = defaults.object(forKey: SettingsKey.remindersShowTitles) as? Bool ?? true
        let reminders: [PlannedReminder] = !enabled ? [] : tasks.compactMap { task in
            guard !task.isCompleted, let id = task.id, let date = task.reminderAt else { return nil }
            return PlannedReminder(taskID: id, title: task.title, date: date)
        }
        await scheduler.sync(reminders, showsTitles: showsTitles)
    }

    private func makeSnapshot() throws -> WidgetSnapshot {
        let tasks = try context.fetch(TaskRecord.fetchRequest())
        let recently = Date().addingTimeInterval(-2 * 86_400)
        return WidgetSnapshot(
            openTasks: TaskOrdering.sorted(tasks.filter { !$0.isCompleted }).compactMap { task in
                task.id.map {
                    WidgetSnapshot.Item(id: $0, title: task.title, dueDate: task.dueDate,
                                        priorityRaw: task.priorityRaw, createdAt: task.createdAt)
                }
            },
            completions: tasks.filter(\.isCompleted).compactMap(\.completedAt).filter { $0 > recently }.sorted())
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
