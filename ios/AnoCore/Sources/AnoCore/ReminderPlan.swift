import Foundation

public struct PlannedReminder: Equatable, Sendable {
    public enum Kind: String, CaseIterable, Sendable {
        case task, activity, goal, payment
    }

    public var kind: Kind
    public var itemID: UUID
    public var title: String
    public var date: Date

    public init(kind: Kind, itemID: UUID, title: String, date: Date) {
        self.kind = kind
        self.itemID = itemID
        self.title = title
        self.date = date
    }

    /// One per item, so scheduling again replaces the old notification.
    public var identifier: String { "\(kind.rawValue)-\(itemID.uuidString)" }

    public static func isOwn(_ identifier: String) -> Bool {
        Kind.allCases.contains { identifier.hasPrefix("\($0.rawValue)-") }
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
