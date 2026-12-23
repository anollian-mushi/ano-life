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

    public var openTasks: [Item]
    /// When recent tasks were completed. Used only to count today's.
    public var completions: [Date]

    public init(openTasks: [Item], completions: [Date]) {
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

/// Files exchanged between the app and its widgets.
///
/// Only the app writes the snapshot, and each pending completion is its own file, so the
/// two processes never write to the same file.
public struct WidgetExchange: Sendable {
    private let snapshotURL: URL
    private let pendingDirectory: URL

    public init(directory: URL) {
        snapshotURL = directory.appendingPathComponent("widget-snapshot.json")
        pendingDirectory = directory.appendingPathComponent("pending-completions", isDirectory: true)
    }

    public func write(_ snapshot: WidgetSnapshot) throws {
        try JSONEncoder().encode(snapshot).write(to: snapshotURL, options: .atomic)
    }

    public func snapshot() -> WidgetSnapshot? {
        (try? Data(contentsOf: snapshotURL)).flatMap { try? JSONDecoder().decode(WidgetSnapshot.self, from: $0) }
    }

    public func add(_ completion: PendingCompletion) throws {
        try FileManager.default.createDirectory(at: pendingDirectory, withIntermediateDirectories: true)
        try JSONEncoder().encode(completion).write(to: file(for: completion), options: .atomic)
    }

    public func pendingCompletions() -> [PendingCompletion] {
        let files = (try? FileManager.default.contentsOfDirectory(at: pendingDirectory, includingPropertiesForKeys: nil)) ?? []
        return files.filter { $0.pathExtension == "json" }.compactMap { url in
            (try? Data(contentsOf: url)).flatMap { try? JSONDecoder().decode(PendingCompletion.self, from: $0) }
        }
    }

    public func remove(_ completions: [PendingCompletion]) {
        for completion in completions { try? FileManager.default.removeItem(at: file(for: completion)) }
    }

    private func file(for completion: PendingCompletion) -> URL {
        pendingDirectory.appendingPathComponent("\(completion.taskID.uuidString).json")
    }
}
