import Foundation

extension BackupDocument {
    public struct Faith: Codable, Equatable, Sendable {
        public struct Entry: Codable, Equatable, Sendable {
            public var id: UUID
            /// A `FaithEntryKind`.
            public var kind: String
            public var title: String
            public var text: String
            /// The author or passage of a reading.
            public var source: String
            public var date: Date
            public var completedAt: Date?
            public init(id: UUID, kind: String, title: String, text: String, source: String, date: Date, completedAt: Date?) {
                (self.id, self.kind, self.title, self.text, self.source) = (id, kind, title, text, source)
                (self.date, self.completedAt) = (date, completedAt)
            }
        }

        public struct Practice: Codable, Equatable, Sendable {
            public var id: UUID
            public var title: String
            public var weekdays: Int16
            public var reminderMinute: Int?
            public var createdAt: Date?
            public var doneDays: [Date]
            public init(id: UUID, title: String, weekdays: Int16, reminderMinute: Int?, createdAt: Date?, doneDays: [Date]) {
                (self.id, self.title, self.weekdays, self.reminderMinute) = (id, title, weekdays, reminderMinute)
                (self.createdAt, self.doneDays) = (createdAt, doneDays)
            }
        }

        public var entries: [Entry] = []
        public var practices: [Practice] = []

        public init() {}

        var isConsistent: Bool {
            func unique(_ ids: [UUID]) -> Bool { Set(ids).count == ids.count }
            return unique(entries.map(\.id)) && unique(practices.map(\.id))
                && entries.allSatisfy { FaithEntryKind(rawValue: $0.kind) != nil }
                && practices.allSatisfy { (1...AnoCore.Practice.everyDay).contains($0.weekdays) }
                && practices.compactMap(\.reminderMinute).allSatisfy { (0..<1440).contains($0) }
        }
    }
}
