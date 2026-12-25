import Foundation

/// The contents of an AnoLife backup file (JSON).
///
/// Dates are stored as seconds since 1 January 2001 UTC, exactly as `Date` holds
/// them, so nothing is rounded when a backup is restored.
public struct BackupDocument: Codable, Equatable, Sendable {
    public static let formatIdentifier = "com.anodomino.anolife.backup"
    /// Raise this when the format changes, and keep reading every older version.
    /// 1: tasks and settings. 2: adds `reminderAt` to tasks.
    /// 3: adds categories, repetition, activities, goals and the Home layout.
    /// 4: adds AnoFunds. 5: adds AnoMind. 6: adds loans. 7: adds AnoCinema. 8: adds AnoFaith.
    /// 9: adds AnoDiary, without its photos and recordings. 10: adds TV series and their episodes to AnoCinema.
    /// 11: adds stars and notes to episodes, and the quotations the user does not want to see.
    /// 12: adds the user's PDFs, with their marks but without the files.
    public static let currentVersion = 12
    public static let maximumFileSize = 100 * 1024 * 1024

    public struct Settings: Codable, Equatable, Sendable {
        public var displayName: String
        public var appearance: String
        public var dashboard: String?
        public var palette: String?
        public var currency: String?
        /// Whether AnoFaith is switched on.
        public var faith: Bool?
        public var hiddenQuotes: [String]?

        public init(displayName: String, appearance: String, dashboard: String? = nil, currency: String? = nil, faith: Bool? = nil, palette: String? = nil,
                    hiddenQuotes: [String]? = nil) {
            self.hiddenQuotes = hiddenQuotes
            self.palette = palette
            self.faith = faith
            self.currency = currency
            self.dashboard = dashboard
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
        public var category: String?
        public var recurrence: String?
        public var nextOccurrenceID: UUID?

        public init(id: UUID, title: String, notes: String, priority: Int16, isCompleted: Bool,
                    dueDate: Date?, reminderAt: Date?, completedAt: Date?, createdAt: Date?, updatedAt: Date?,
                    category: String? = nil, recurrence: String? = nil, nextOccurrenceID: UUID? = nil) {
            self.category = category
            self.recurrence = recurrence
            self.nextOccurrenceID = nextOccurrenceID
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

    public struct Activity: Codable, Equatable, Sendable {
        public var id: UUID
        public var title: String
        public var notes: String
        public var category: String
        public var priority: Int16
        public var start: Date
        public var end: Date
        public var reminderMinutes: Int?
        public var isCompleted: Bool
        public var completedAt: Date?
        public var createdAt: Date?
        public var updatedAt: Date?

        public init(id: UUID, title: String, notes: String, category: String, priority: Int16, start: Date, end: Date,
                    reminderMinutes: Int?, isCompleted: Bool, completedAt: Date?, createdAt: Date?, updatedAt: Date?) {
            self.id = id
            self.title = title
            self.notes = notes
            self.category = category
            self.priority = priority
            self.start = start
            self.end = end
            self.reminderMinutes = reminderMinutes
            self.isCompleted = isCompleted
            self.completedAt = completedAt
            self.createdAt = createdAt
            self.updatedAt = updatedAt
        }
    }

    public struct Milestone: Codable, Equatable, Sendable {
        public var id: UUID
        public var title: String
        public var position: Int
        public var completedAt: Date?

        public init(id: UUID, title: String, position: Int, completedAt: Date?) {
            self.id = id
            self.title = title
            self.position = position
            self.completedAt = completedAt
        }
    }

    public struct Goal: Codable, Equatable, Sendable {
        public var id: UUID
        public var title: String
        public var notes: String
        public var category: String
        public var targetDate: Date?
        public var remindsOnTargetDate: Bool
        public var completedAt: Date?
        public var createdAt: Date?
        public var updatedAt: Date?
        public var milestones: [Milestone]

        public init(id: UUID, title: String, notes: String, category: String, targetDate: Date?, remindsOnTargetDate: Bool,
                    completedAt: Date?, createdAt: Date?, updatedAt: Date?, milestones: [Milestone]) {
            self.id = id
            self.title = title
            self.notes = notes
            self.category = category
            self.targetDate = targetDate
            self.remindsOnTargetDate = remindsOnTargetDate
            self.completedAt = completedAt
            self.createdAt = createdAt
            self.updatedAt = updatedAt
            self.milestones = milestones
        }
    }

    public let format: String
    public let version: Int
    public var createdAt: Date
    public var appVersion: String
    public var settings: Settings
    public var tasks: [Task]
    public var activities: [Activity]
    public var goals: [Goal]
    public var money: Money
    public var mind: Mind
    public var cinema: Cinema
    public var faith: Faith
    public var diary: Diary
    public var library: Library

    public init(createdAt: Date, appVersion: String, settings: Settings, tasks: [Task],
                activities: [Activity] = [], goals: [Goal] = [], money: Money = Money(), mind: Mind = Mind(),
                cinema: Cinema = Cinema(), faith: Faith = Faith(), diary: Diary = Diary(), library: Library = Library()) {
        format = Self.formatIdentifier
        version = Self.currentVersion
        self.createdAt = createdAt
        self.appVersion = appVersion
        self.settings = settings
        self.tasks = tasks
        self.activities = activities
        self.goals = goals
        self.money = money
        self.mind = mind
        self.cinema = cinema
        self.faith = faith
        self.diary = diary
        self.library = library
    }

    /// Lists added after version 1 are empty in older files.
    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        format = try values.decode(String.self, forKey: .format)
        version = try values.decode(Int.self, forKey: .version)
        createdAt = try values.decode(Date.self, forKey: .createdAt)
        appVersion = try values.decode(String.self, forKey: .appVersion)
        settings = try values.decode(Settings.self, forKey: .settings)
        tasks = try values.decode([Task].self, forKey: .tasks)
        if version >= 3 {
            activities = try values.decode([Activity].self, forKey: .activities)
            goals = try values.decode([Goal].self, forKey: .goals)
        } else {
            activities = []
            goals = []
        }
        money = version >= 4 ? try values.decode(Money.self, forKey: .money) : Money()
        mind = version >= 5 ? try values.decode(Mind.self, forKey: .mind) : Mind()
        cinema = version >= 7 ? try values.decode(Cinema.self, forKey: .cinema) : Cinema()
        faith = version >= 8 ? try values.decode(Faith.self, forKey: .faith) : Faith()
        diary = version >= 9 ? try values.decode(Diary.self, forKey: .diary) : Diary()
        library = version >= 12 ? try values.decode(Library.self, forKey: .library) : Library()
    }

    /// Whether every record is usable: unique identifiers and values in range.
    private var isConsistent: Bool {
        func unique(_ ids: [UUID]) -> Bool { Set(ids).count == ids.count }
        return money.isConsistent && mind.isConsistent && cinema.isConsistent && faith.isConsistent && diary.isConsistent && library.isConsistent && unique(tasks.map(\.id)) && unique(activities.map(\.id)) && unique(goals.map(\.id))
            && unique(goals.flatMap(\.milestones).map(\.id))
            && (tasks.map(\.priority) + activities.map(\.priority)).allSatisfy { TaskPriority(rawValue: $0) != nil }
            && activities.allSatisfy { $0.end >= $0.start }
            && tasks.compactMap(\.recurrence).allSatisfy { RecurrenceRule(storedValue: $0) != nil }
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
        guard document.isConsistent else { throw ReadError.damaged }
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
