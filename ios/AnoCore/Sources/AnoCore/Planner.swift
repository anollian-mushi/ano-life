import Foundation

public enum DraftError: Error, Equatable {
    case emptyTitle
    case titleTooLong
    case endsBeforeStart
}

func validatedTitle(_ title: String) throws -> String {
    let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
    if trimmed.isEmpty { throw DraftError.emptyTitle }
    if trimmed.count > TaskDraft.maximumTitleLength { throw DraftError.titleTooLong }
    return trimmed
}

/// User input for an activity in the daily plan.
public struct ActivityDraft: Equatable, Sendable {
    public var title: String
    public var notes: String
    public var start: Date
    public var end: Date
    public var priority: TaskPriority
    public var category: String
    /// Minutes before the start, or nil for no reminder.
    public var reminderMinutes: Int?

    public init(title: String = "", notes: String = "", start: Date, end: Date, priority: TaskPriority = .normal,
                category: String = "", reminderMinutes: Int? = nil) {
        self.title = title
        self.notes = notes
        self.start = start
        self.end = end
        self.priority = priority
        self.category = category
        self.reminderMinutes = reminderMinutes
    }

    public func validated() throws -> ActivityDraft {
        var copy = self
        copy.title = try validatedTitle(title)
        copy.notes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        copy.category = category.trimmingCharacters(in: .whitespacesAndNewlines)
        if end < start { throw DraftError.endsBeforeStart }
        return copy
    }
}

public struct GoalDraft: Equatable, Sendable {
    public var title: String
    public var notes: String
    public var category: String
    public var targetDate: Date?
    public var remindsOnTargetDate: Bool

    public init(title: String = "", notes: String = "", category: String = "", targetDate: Date? = nil,
                remindsOnTargetDate: Bool = false) {
        self.title = title
        self.notes = notes
        self.category = category
        self.targetDate = targetDate
        self.remindsOnTargetDate = remindsOnTargetDate
    }

    public func validated() throws -> GoalDraft {
        var copy = self
        copy.title = try validatedTitle(title)
        copy.notes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        copy.category = category.trimmingCharacters(in: .whitespacesAndNewlines)
        copy.remindsOnTargetDate = remindsOnTargetDate && targetDate != nil
        return copy
    }
}

public enum Planner {
    /// A full hour, far enough away to finish writing the task.
    public static func suggestedReminder(after now: Date, calendar: Calendar = .current) -> Date {
        let soonest = now.addingTimeInterval(10 * 60)
        return calendar.nextDate(after: soonest, matching: DateComponents(minute: 0, second: 0), matchingPolicy: .nextTime) ?? now.addingTimeInterval(3600)
    }

    /// Time covered by activities on one day. Overlaps count once, and only the part
    /// that falls on that day counts.
    public static func plannedTime(_ activities: [DateInterval], on day: Date, calendar: Calendar = .current) -> TimeInterval {
        guard let bounds = calendar.dateInterval(of: .day, for: day) else { return 0 }
        var total: TimeInterval = 0
        var covered = bounds.start
        for interval in activities.sorted(by: { $0.start < $1.start }) {
            let start = max(interval.start, covered), end = min(interval.end, bounds.end)
            if end > start {
                total += end.timeIntervalSince(start)
                covered = end
            }
        }
        return total
    }

    /// Whether an activity belongs to a day. One that ends exactly at midnight does not
    /// belong to the next day.
    public static func occurs(start: Date, end: Date, on day: Date, calendar: Calendar = .current) -> Bool {
        guard let bounds = calendar.dateInterval(of: .day, for: day) else { return false }
        if start >= bounds.start { return start < bounds.end }
        return end > bounds.start
    }

    /// The seven days of the week containing `date`, following the calendar's first weekday.
    public static func week(containing date: Date, calendar: Calendar = .current) -> [Date] {
        let start = calendar.dateInterval(of: .weekOfYear, for: date)?.start ?? calendar.startOfDay(for: date)
        return (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: start) }
    }

    /// Moves a date to another day, keeping the clock time.
    public static func move(_ date: Date, byDays days: Int, calendar: Calendar = .current) -> Date {
        calendar.date(byAdding: .day, value: days, to: date) ?? date
    }

    /// Due dates mean a day, not a moment. Noon keeps the day right after ordinary
    /// time-zone changes.
    public static func dueDay(_ date: Date, calendar: Calendar = .current) -> Date {
        calendar.date(bySettingHour: 12, minute: 0, second: 0, of: date) ?? date
    }

    /// From 0 to 1. A goal without milestones is either finished or not.
    public static func progress(completed: Int, total: Int, isFinished: Bool) -> Double {
        if isFinished { return 1 }
        return total == 0 ? 0 : Double(completed) / Double(total)
    }
}

public struct TaskFilter: Equatable, Sendable {
    public enum Status: String, CaseIterable, Identifiable, Sendable {
        case all = "All", open = "To do", done = "Completed"
        public var id: String { rawValue }
    }

    public var text = ""
    public var status = Status.all
    public var priority: TaskPriority?
    public var category: String?

    public init(text: String = "", status: Status = .all, priority: TaskPriority? = nil, category: String? = nil) {
        self.text = text
        self.status = status
        self.priority = priority
        self.category = category
    }

    /// Whether anything besides the search text is set.
    public var isNarrowed: Bool { status != .all || priority != nil || category != nil }

    /// Every word must appear in the title, notes or category. Case and accents are ignored.
    public func matches(title: String, notes: String, category: String, priority: TaskPriority, isCompleted: Bool) -> Bool {
        if status == .open && isCompleted || status == .done && !isCompleted { return false }
        if let wanted = self.priority, wanted != priority { return false }
        if let wanted = self.category, wanted != category { return false }
        return TextSearch.matches(text, in: [title, notes, category])
    }
}
