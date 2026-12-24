import Foundation

public struct PlannedReminder: Equatable, Sendable {
    public enum Kind: String, CaseIterable, Sendable {
        case task, activity, goal, payment, review, loan, night, practice, diary
    }

    public var kind: Kind
    public var itemID: UUID
    public var title: String
    public var date: Date
    /// Tells several reminders for one item apart.
    public var variant: String

    public init(kind: Kind, itemID: UUID, title: String, date: Date, variant: String = "") {
        self.variant = variant
        self.kind = kind
        self.itemID = itemID
        self.title = title
        self.date = date
    }

    /// One per item and variant, so scheduling again replaces the old notification.
    public var identifier: String { "\(kind.rawValue)-\(itemID.uuidString)" + (variant.isEmpty ? "" : "-\(variant)") }

    public static func isOwn(_ identifier: String) -> Bool {
        Kind.allCases.contains { identifier.hasPrefix("\($0.rawValue)-") }
    }
}

public enum ReminderPlan {
    /// One reminder a day for the coming week, on days when cards will be waiting.
    public static func reviews(dueDates: [Date], hour: Int, minute: Int, now: Date, calendar: Calendar = .current) -> [PlannedReminder] {
        (0..<7).compactMap { offset in
            guard let day = calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: now)),
                  let date = calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day) else { return nil }
            let count = dueDates.filter { $0 <= date }.count
            guard date > now, count > 0 else { return nil }
            // A fixed identifier for each slot, so planning again replaces the reminder.
            let id = UUID(uuid: (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, UInt8(calendar.component(.weekday, from: day))))
            return PlannedReminder(kind: .review, itemID: id, title: "\(count) \(count == 1 ? "flashcard" : "flashcards") to review", date: date)
        }
    }

    /// iOS keeps at most 64 scheduled notifications per app and drops the rest.
    public static let limit = 60

    /// The reminders to hand to iOS now: future ones, soonest first.
    public static func upcoming(_ reminders: [PlannedReminder], now: Date, limit: Int = limit) -> [PlannedReminder] {
        Array(reminders.filter { $0.date > now }.sorted { $0.date < $1.date }.prefix(limit))
    }
}
