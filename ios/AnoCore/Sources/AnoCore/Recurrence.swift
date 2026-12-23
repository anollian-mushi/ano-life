import Foundation

/// How a task repeats. Stored as text, for example `weekly/2` or `monthly/1/31`.
public struct RecurrenceRule: Equatable, Hashable, Sendable {
    public enum Frequency: String, CaseIterable, Identifiable, Sendable {
        case daily, weekly, monthly, yearly

        public var id: String { rawValue }

        public func title(interval: Int) -> String {
            let unit = switch self {
            case .daily: "day"
            case .weekly: "week"
            case .monthly: "month"
            case .yearly: "year"
            }
            return interval == 1 ? "Every \(unit)" : "Every \(interval) \(unit)s"
        }
    }

    public static let intervals = 1...30

    public var frequency: Frequency
    public var interval: Int
    /// The intended day of the month. Without it, "the 31st" would become the 28th for good
    /// after the first February.
    public var anchorDay: Int?

    public init(frequency: Frequency, interval: Int = 1, anchorDay: Int? = nil) {
        self.frequency = frequency
        self.interval = min(max(interval, Self.intervals.lowerBound), Self.intervals.upperBound)
        self.anchorDay = anchorDay
    }

    public init?(storedValue: String?) {
        let parts = (storedValue ?? "").split(separator: "/").map(String.init)
        guard let frequency = parts.first.flatMap(Frequency.init(rawValue:)),
              parts.count >= 2, let interval = Int(parts[1]), Self.intervals.contains(interval) else { return nil }
        self.init(frequency: frequency, interval: interval, anchorDay: parts.count > 2 ? Int(parts[2]) : nil)
    }

    public var storedValue: String {
        (["\(frequency.rawValue)", "\(interval)"] + (anchorDay.map { ["\($0)"] } ?? [])).joined(separator: "/")
    }

    public var title: String { frequency.title(interval: interval) }

    /// The next due date after both `due` and today. Missed repetitions are skipped, so
    /// finishing an overdue task never creates another overdue one.
    public func nextDate(after due: Date, now: Date, calendar: Calendar = .current) -> Date {
        let today = calendar.startOfDay(for: now)
        let component: Calendar.Component = switch frequency {
        case .daily: .day
        case .weekly: .weekOfYear
        case .monthly: .month
        case .yearly: .year
        }
        var step = 1
        // Jump close to today first, so a very old daily task needs no long loop.
        if due < today, let passed = calendar.dateComponents([component], from: due, to: today).value(for: component) {
            step = max(1, passed / interval)
        }
        while true {
            guard let raw = calendar.date(byAdding: component, value: step * interval, to: due) else { return due }
            let candidate = anchored(raw, calendar: calendar)
            if candidate > due, calendar.startOfDay(for: candidate) > today { return candidate }
            step += 1
        }
    }

    private func anchored(_ date: Date, calendar: Calendar) -> Date {
        guard frequency == .monthly || frequency == .yearly, let anchorDay,
              let days = calendar.range(of: .day, in: .month, for: date) else { return date }
        let wanted = min(anchorDay, days.count)
        return calendar.date(byAdding: .day, value: wanted - calendar.component(.day, from: date), to: date) ?? date
    }
}
