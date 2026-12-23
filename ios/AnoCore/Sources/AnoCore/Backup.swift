import Foundation

/// The contents of an AnoLife backup file (JSON).
///
/// Dates are stored as seconds since 1 January 2001 UTC, exactly as `Date` holds
/// them, so nothing is rounded when a backup is restored.
public struct BackupDocument: Codable, Equatable, Sendable {
    public static let formatIdentifier = "com.anodomino.anolife.backup"
    /// Raise this when the format changes, and keep reading every older version.
    /// 1: tasks and settings. 2: adds `reminderAt` to tasks.
    public static let currentVersion = 2
    public static let maximumFileSize = 100 * 1024 * 1024

    public struct Settings: Codable, Equatable, Sendable {
        public var displayName: String
        public var appearance: String

        public init(displayName: String, appearance: String) {
            self.displayName = displayName
            self.appearance = appearance
        }
    }

    public struct Task: Codable, Equatable, Sendable {
        public var id: UUID
        public var title: String
        public var notes: String
        public var priority: Int16
        public var isCompleted: Bool
        public var dueDate: Date?
        public var reminderAt: Date?
        public var completedAt: Date?
        public var createdAt: Date?
        public var updatedAt: Date?

        public init(id: UUID, title: String, notes: String, priority: Int16, isCompleted: Bool,
                    dueDate: Date?, reminderAt: Date?, completedAt: Date?, createdAt: Date?, updatedAt: Date?) {
            self.id = id
            self.title = title
            self.notes = notes
            self.priority = priority
            self.isCompleted = isCompleted
            self.dueDate = dueDate
            self.reminderAt = reminderAt
            self.completedAt = completedAt
            self.createdAt = createdAt
            self.updatedAt = updatedAt
        }
    }

    public let format: String
    public let version: Int
    public var createdAt: Date
    public var appVersion: String
    public var settings: Settings
    public var tasks: [Task]

    public init(createdAt: Date, appVersion: String, settings: Settings, tasks: [Task]) {
        format = Self.formatIdentifier
        version = Self.currentVersion
        self.createdAt = createdAt
        self.appVersion = appVersion
        self.settings = settings
        self.tasks = tasks
    }

    public enum ReadError: Error, Equatable {
        case tooLarge
        case notABackup
        case newerVersion(Int)
        case damaged
    }

    public func encoded() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(self)
    }

    /// Reads and checks a backup completely. Nothing should be replaced unless this succeeds.
    public static func decode(_ data: Data) throws -> BackupDocument {
        struct Header: Decodable {
            let format: String
            let version: Int
        }
        guard data.count <= maximumFileSize else { throw ReadError.tooLarge }
        let decoder = JSONDecoder()
        guard let header = try? decoder.decode(Header.self, from: data) else {
            throw ReadError.notABackup
        }
        guard header.format == formatIdentifier else { throw ReadError.notABackup }
        guard header.version <= currentVersion else { throw ReadError.newerVersion(header.version) }
        guard header.version >= 1, let document = try? decoder.decode(BackupDocument.self, from: data) else {
            throw ReadError.damaged
        }
        guard Set(document.tasks.map(\.id)).count == document.tasks.count,
              document.tasks.allSatisfy({ TaskPriority(rawValue: $0.priority) != nil }) else {
            throw ReadError.damaged
        }
        return document
    }

    /// For example `AnoLife-Backup-2026-03-10-153000.json`. Sorts by date.
    public static func fileName(prefix: String = "AnoLife-Backup", date: Date, timeZone: TimeZone = .current) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let c = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
        func pad(_ value: Int?, _ width: Int = 2) -> String {
            let text = String(value ?? 0)
            return String(repeating: "0", count: max(0, width - text.count)) + text
        }
        return "\(prefix)-\(pad(c.year, 4))-\(pad(c.month))-\(pad(c.day))-\(pad(c.hour))\(pad(c.minute))\(pad(c.second)).json"
    }
}
