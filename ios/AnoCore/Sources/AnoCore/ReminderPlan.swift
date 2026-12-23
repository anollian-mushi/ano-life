import Foundation

public struct PlannedReminder: Equatable, Sendable {
    public var taskID: UUID
    public var title: String
    public var date: Date

    public init(taskID: UUID, title: String, date: Date) {
        self.taskID = taskID
        self.title = title
        self.date = date
    }
}

public enum ReminderPlan {
    /// iOS keeps at most 64 scheduled notifications per app and drops the rest.
    public static let limit = 60

    /// The reminders to hand to iOS now: future ones, soonest first.
    public static func upcoming(_ reminders: [PlannedReminder], now: Date, limit: Int = limit) -> [PlannedReminder] {
        Array(reminders.filter { $0.date > now }.sorted { $0.date < $1.date }.prefix(limit))
    }
}
