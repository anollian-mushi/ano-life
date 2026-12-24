import Foundation

public enum FaithEntryKind: String, CaseIterable, Identifiable, Sendable {
    case intention, journal, reflection, reading

    public var id: String { rawValue }
    /// Intentions are answered and readings are finished. The others are only written.
    public var canBeCompleted: Bool { self == .intention || self == .reading }
}

/// Something the user wants to do regularly, such as a prayer or a daily goal.
public struct Practice: Equatable, Sendable {
    public static let everyDay: Int16 = 0b111_1111

    public var id: UUID
    public var title: String
    /// One bit per weekday; the lowest is Sunday, as in `Calendar`.
    public var weekdays: Int16
    /// Minutes after midnight, or nil without a reminder.
    public var reminderMinute: Int?
    public var doneDays: [Date]

    public init(id: UUID, title: String, weekdays: Int16 = everyDay, reminderMinute: Int? = nil, doneDays: [Date] = []) {
        (self.id, self.title, self.weekdays, self.reminderMinute, self.doneDays) = (id, title, weekdays, reminderMinute, doneDays)
    }

    public static func includes(_ weekday: Int, in weekdays: Int16) -> Bool { weekdays & (1 << (weekday - 1)) != 0 }

    public func isPlanned(on date: Date, calendar: Calendar = .current) -> Bool {
        Self.includes(calendar.component(.weekday, from: date), in: weekdays)
    }

    public func isDone(on date: Date, calendar: Calendar = .current) -> Bool {
        doneDays.contains { calendar.isDate($0, inSameDayAs: date) }
    }

    /// Whether each of the last seven days, today last, was done.
    public func week(until now: Date, calendar: Calendar = .current) -> [(day: Date, isPlanned: Bool, isDone: Bool)] {
        (-6...0).compactMap { calendar.date(byAdding: .day, value: $0, to: calendar.startOfDay(for: now)) }
            .map { ($0, isPlanned(on: $0, calendar: calendar), isDone(on: $0, calendar: calendar)) }
    }
}

extension ReminderPlan {
    /// Reminders for the coming week, without days that are already done.
    public static func practices(_ practices: [Practice], now: Date, calendar: Calendar = .current) -> [PlannedReminder] {
        practices.flatMap { practice in
            (0..<7).compactMap { offset -> PlannedReminder? in
                guard let minute = practice.reminderMinute,
                      let day = calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: now)),
                      practice.isPlanned(on: day, calendar: calendar), !practice.isDone(on: day, calendar: calendar),
                      let date = calendar.date(bySettingHour: minute / 60, minute: minute % 60, second: 0, of: day), date > now else { return nil }
                return PlannedReminder(kind: .practice, itemID: practice.id, title: practice.title, date: date,
                                       variant: "\(calendar.component(.weekday, from: day))")
            }
        }
    }
}
