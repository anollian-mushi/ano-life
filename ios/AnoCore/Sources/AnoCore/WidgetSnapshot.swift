import Foundation

/// The copy of the tasks that widgets read. The database itself is never shared.
public struct WidgetSnapshot: Codable, Equatable, Sendable {
    public struct Item: Codable, Equatable, Identifiable, Sendable, TaskSummarizable {
        public var id: UUID
        public var title: String
        public var dueDate: Date?
        public var priorityRaw: Int16
        public var createdAt: Date?

        public init(id: UUID, title: String, dueDate: Date? = nil, priorityRaw: Int16 = 1, createdAt: Date? = nil) {
            self.id = id
            self.title = title
            self.dueDate = dueDate
            self.priorityRaw = priorityRaw
            self.createdAt = createdAt
        }

        public var isCompleted: Bool { false }
        public var completedAt: Date? { nil }
        public var priority: TaskPriority { TaskPriority(rawValue: priorityRaw) ?? .normal }
    }

    public struct Event: Codable, Equatable, Sendable {
        public var title: String
        public var start: Date
        public var end: Date

        public init(title: String, start: Date, end: Date) {
            self.title = title
            self.start = start
            self.end = end
        }
    }

    /// Money figures, already formatted. Present only if the user allowed it.
    public struct Finance: Codable, Equatable, Sendable {
        public enum Topic: String, Codable, CaseIterable, Sendable {
            case month, balance, budgets, savings, loans
        }

        public struct Line: Codable, Equatable, Sendable {
            public var label: String
            public var value: String
            /// Shown as a bar, from 0 to 1.
            public var progress: Double?
            public var isWarning: Bool

            public init(_ label: String, _ value: String, progress: Double? = nil, isWarning: Bool = false) {
                self.label = label
                self.value = value
                self.progress = progress
                self.isWarning = isWarning
            }
        }

        /// The month that monthly figures belong to.
        public var month: Date
        public var topics: [String: [Line]]

        public init(month: Date, topics: [Topic: [Line]]) {
            self.month = month
            self.topics = Dictionary(uniqueKeysWithValues: topics.map { ($0.key.rawValue, $0.value) })
        }

        public func lines(_ topic: Topic) -> [Line] { topics[topic.rawValue] ?? [] }
    }

    public struct Learning: Codable, Equatable, Sendable {
        public struct Challenge: Codable, Equatable, Sendable {
            public var day: Date
            public var prompt: String

            public init(day: Date, prompt: String) {
                self.day = day
                self.prompt = prompt
            }
        }

        /// When each flashcard returns.
        public var dueDates: [Date]
        /// Recent days with learning.
        public var days: [Date]
        /// Today's and the next days' challenges.
        public var challenges: [Challenge]

        public init(dueDates: [Date], days: [Date], challenges: [Challenge]) {
            self.dueDates = dueDates
            self.days = days
            self.challenges = challenges
        }
    }

    public struct Cinema: Codable, Equatable, Sendable {
        public struct Night: Codable, Equatable, Sendable {
            public var title: String
            public var date: Date
            /// The chosen movie.
            public var movie: String?

            public init(title: String, date: Date, movie: String?) {
                (self.title, self.date, self.movie) = (title, date, movie)
            }
        }

        public var watchlistCount: Int
        /// A movie to watch, and why.
        public var featured: String?
        public var reason: String?
        /// Coming movie nights, soonest first.
        public var nights: [Night]

        public init(watchlistCount: Int, featured: String?, reason: String?, nights: [Night]) {
            (self.watchlistCount, self.featured, self.reason, self.nights) = (watchlistCount, featured, reason, nights)
        }
    }

    /// Something coming up: a reminder, a planned activity, or a loan past its due date.
    public struct Reminder: Codable, Equatable, Sendable {
        /// A `PlannedReminder.Kind`.
        public var kind: String
        public var title: String
        public var date: Date
        /// Stays visible although its date has passed.
        public var isOverdue: Bool
        /// For activities, which stay visible until they end.
        public var end: Date?

        public init(kind: String, title: String, date: Date, isOverdue: Bool = false, end: Date? = nil) {
            (self.kind, self.title, self.date, self.isOverdue, self.end) = (kind, title, date, isOverdue, end)
        }
    }

    public var openTasks: [Item]
    /// When recent tasks were completed. Used only to count today's.
    public var completions: [Date]
    /// Unfinished activities in the coming days, by start time.
    public var events: [Event]?
    public var finance: Finance?
    public var learning: Learning?
    public var cinema: Cinema?
    public var reminders: [Reminder]?
    public var weather: WeatherReport?
    /// Recent days with a diary entry. What was written never leaves the app.
    public var diaryDays: [Date]?
    /// The chosen set of colours.
    public var palette: String?
    public var hiddenQuotes: [String]?

    public init(openTasks: [Item], completions: [Date], events: [Event]? = nil, finance: Finance? = nil, learning: Learning? = nil,
                cinema: Cinema? = nil, reminders: [Reminder]? = nil, weather: WeatherReport? = nil, diaryDays: [Date]? = nil, palette: String? = nil,
                hiddenQuotes: [String]? = nil) {
        self.hiddenQuotes = hiddenQuotes
        self.diaryDays = diaryDays
        self.palette = palette
        self.reminders = reminders
        self.weather = weather
        self.cinema = cinema
        self.learning = learning
        self.finance = finance
        self.events = events
        self.openTasks = openTasks
        self.completions = completions
    }

    /// What the user should see once completions tapped in a widget are taken into account.
    public func applying(_ pending: [PendingCompletion]) -> WidgetSnapshot {
        let done = Dictionary(pending.map { ($0.taskID, $0.completedAt) }, uniquingKeysWith: { first, _ in first })
        var copy = self
        copy.openTasks.removeAll { done[$0.id] != nil }
        copy.completions += openTasks.compactMap { done[$0.id] }
        return copy
    }

    /// Overdue loans first, then what is still to come.
    public func reminders(at date: Date) -> [Reminder] { (reminders ?? []).filter { $0.isOverdue || ($0.end ?? $0.date) > date } }

    /// The activity under way or next to start on the same day.
    public func nextEvent(at date: Date, calendar: Calendar = .current) -> Event? {
        (events ?? []).first { $0.end > date && Planner.occurs(start: $0.start, end: $0.end, on: date, calendar: calendar) }
    }

    public func summary(at date: Date, calendar: Calendar = .current) -> DailySummary {
        struct Row: TaskSummarizable {
            var isCompleted: Bool
            var completedAt: Date?
            var dueDate: Date?
            var priority: TaskPriority { .normal }
            var createdAt: Date? { nil }
        }
        let rows = openTasks.map { Row(isCompleted: false, dueDate: $0.dueDate) }
            + completions.map { Row(isCompleted: true, completedAt: $0) }
        return DailySummary(tasks: rows, now: date, calendar: calendar)
    }
}

/// A task ticked off in a widget, waiting for the app to record it.
public struct PendingCompletion: Codable, Equatable, Sendable {
    public var taskID: UUID
    public var completedAt: Date

    public init(taskID: UUID, completedAt: Date) {
        self.taskID = taskID
        self.completedAt = completedAt
    }
}

/// What the app and its widgets tell each other.
///
/// Only the app writes the snapshot, and each pending completion is its own entry, so the
/// two processes never write to the same entry.
public struct WidgetExchange: Sendable {
    private static let snapshotKey = "widget-snapshot"
    private static let seenKey = "widget-seen"
    private static let pendingPrefix = "pending-"

    private let storage: any SharedStorage

    public init(storage: any SharedStorage) {
        self.storage = storage
    }

    public func write(_ snapshot: WidgetSnapshot) throws {
        try storage.write(JSONEncoder().encode(snapshot), for: Self.snapshotKey)
    }

    public func snapshot() -> WidgetSnapshot? { decode(Self.snapshotKey) }

    public func add(_ completion: PendingCompletion) throws {
        try storage.write(JSONEncoder().encode(completion), for: key(for: completion))
    }

    public func pendingCompletions() -> [PendingCompletion] {
        storage.keys(withPrefix: Self.pendingPrefix).compactMap(decode)
    }

    public func remove(_ completions: [PendingCompletion]) {
        for completion in completions { storage.remove(key(for: completion)) }
    }

    /// The widget notes when it last read the snapshot, which proves that sharing works.
    public func markSeen(at date: Date) {
        if let data = try? JSONEncoder().encode([date]) { try? storage.write(data, for: Self.seenKey) }
    }

    public func lastSeen() -> Date? { (decode(Self.seenKey) as [Date]?)?.first }

    private func decode<Value: Decodable>(_ key: String) -> Value? {
        storage.read(key).flatMap { try? JSONDecoder().decode(Value.self, from: $0) }
    }

    private func key(for completion: PendingCompletion) -> String {
        Self.pendingPrefix + completion.taskID.uuidString
    }
}
