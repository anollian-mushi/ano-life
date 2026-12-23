import Foundation

public enum TaskPriority: Int16, CaseIterable, Identifiable, Sendable {
    case low = 0, normal = 1, high = 2

    public var id: Int16 { rawValue }

    public var title: String {
        switch self {
        case .low: "Low"
        case .normal: "Normal"
        case .high: "High"
        }
    }
}

/// User input for creating or editing a task.
public struct TaskDraft: Equatable, Sendable {
    public static let maximumTitleLength = 200

    public var title: String
    public var notes: String
    public var priority: TaskPriority
    public var category: String
    /// Needs a due date to count from.
    public var recurrence: RecurrenceRule?
    /// A calendar day. The time of day carries no meaning.
    public var dueDate: Date?
    /// An exact moment, independent of time zone changes.
    public var reminderAt: Date?

    public init(title: String = "", notes: String = "", priority: TaskPriority = .normal, dueDate: Date? = nil,
                reminderAt: Date? = nil, category: String = "", recurrence: RecurrenceRule? = nil) {
        self.title = title
        self.notes = notes
        self.priority = priority
        self.dueDate = dueDate
        self.reminderAt = reminderAt
        self.category = category
        self.recurrence = recurrence
    }

    /// Returns a copy with surrounding whitespace removed, or throws if it cannot be saved.
    public func validated(calendar: Calendar = .current) throws -> TaskDraft {
        var copy = self
        copy.title = try validatedTitle(title)
        copy.notes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        copy.category = category.trimmingCharacters(in: .whitespacesAndNewlines)
        copy.dueDate = dueDate.map { Planner.dueDay($0, calendar: calendar) }
        if let day = copy.dueDate {
            copy.recurrence?.anchorDay = calendar.component(.day, from: day)
        } else {
            copy.recurrence = nil
        }
        return copy
    }
}

/// The task fields that ordering and summaries depend on.
public protocol TaskSummarizable {
    var isCompleted: Bool { get }
    var completedAt: Date? { get }
    var dueDate: Date? { get }
    var priority: TaskPriority { get }
    var createdAt: Date? { get }
}

public struct DailySummary: Equatable, Sendable {
    public let completedToday: Int
    public let open: Int
    public let dueToday: Int
    public let overdue: Int

    public init(tasks: [some TaskSummarizable], now: Date, calendar: Calendar = .current) {
        let today = calendar.startOfDay(for: now)
        let openTasks = tasks.filter { !$0.isCompleted }
        completedToday = tasks.filter { task in
            guard task.isCompleted, let done = task.completedAt else { return false }
            return calendar.isDate(done, inSameDayAs: now)
        }.count
        open = openTasks.count
        dueToday = openTasks.filter { task in
            task.dueDate.map { calendar.isDate($0, inSameDayAs: now) } ?? false
        }.count
        overdue = openTasks.filter { task in
            task.dueDate.map { $0 < today } ?? false
        }.count
    }
}

public enum TaskOrdering {
    /// Earliest due day first (undated last), then higher priority, then oldest.
    public static func sorted<T: TaskSummarizable>(_ tasks: [T], calendar: Calendar = .current) -> [T] {
        tasks.sorted { a, b in
            let dayA = a.dueDate.map { calendar.startOfDay(for: $0) } ?? .distantFuture
            let dayB = b.dueDate.map { calendar.startOfDay(for: $0) } ?? .distantFuture
            if dayA != dayB { return dayA < dayB }
            if a.priority != b.priority { return a.priority.rawValue > b.priority.rawValue }
            return (a.createdAt ?? .distantPast) < (b.createdAt ?? .distantPast)
        }
    }
}
