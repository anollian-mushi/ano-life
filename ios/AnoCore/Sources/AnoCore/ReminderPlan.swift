import Foundation

public struct PlannedReminder: Equatable, Sendable {
    public enum Kind: String, CaseIterable, Sendable {
        case task, activity, goal, payment, review, loan, night, practice, diary, quote
    }

    public var kind: Kind
    public var itemID: UUID
    public var title: String
    public var date: Date
    /// Tells several reminders for one item apart.
    public var variant: String
    /// The words of a quote. Other reminders say what their kind says.
    public var message: String

    public init(kind: Kind, itemID: UUID, title: String, date: Date, variant: String = "", message: String = "") {
        self.message = message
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

    /// One quote at the start of every hour from `first` to `last`, for the coming week.
    /// `pool` is every quotation of the topics the owner chose; see `Quote.Category`.
    public static func quotes(from pool: [Quote], first: Int, to last: Int, hiding hidden: Set<String> = [], now: Date,
                              calendar: Calendar = .current) -> [PlannedReminder] {
        let fitting = pool.filter { $0.text.count <= Quote.notificationLength }
        let list = fitting.filter { !hidden.contains($0.text) }
        guard first <= last, !list.isEmpty, let start = calendar.date(from: DateComponents(year: 2026, month: 1, day: 1)) else { return [] }
        let id = UUID(uuid: (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1))
        return (0..<7).flatMap { offset -> [PlannedReminder] in
            guard let day = calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: now)) else { return [] }
            let number = calendar.dateComponents([.day], from: start, to: day).day ?? 0
            return (first...last).compactMap { hour in
                guard let date = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: day), date > now else { return nil }
                // Half the list further on than the quote of the day, so Home and the notification differ.
                let index = number * (last - first + 1) + hour - first + list.count / 2
                let quote = list[((index % list.count) + list.count) % list.count]
                let parts = calendar.dateComponents([.year, .month, .day], from: day)
                let slot = String(format: "%04d%02d%02d%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0, hour)
                return PlannedReminder(kind: .quote, itemID: id, title: quote.source, date: date, variant: slot, message: quote.text)
            }
        }
    }

    /// The reminders, and quotes in the places they leave free. A quote never pushes a reminder out.
    public static func filling(_ reminders: [PlannedReminder], with quotes: [PlannedReminder], now: Date) -> [PlannedReminder] {
        let kept = upcoming(reminders, now: now)
        return kept + upcoming(quotes, now: now, limit: limit - kept.count)
    }

    /// iOS keeps at most 64 scheduled notifications per app and drops the rest.
    public static let limit = 60

    /// The reminders to hand to iOS now: future ones, soonest first.
    public static func upcoming(_ reminders: [PlannedReminder], now: Date, limit: Int = limit) -> [PlannedReminder] {
        Array(reminders.filter { $0.date > now }.sorted { $0.date < $1.date }.prefix(limit))
    }
}
