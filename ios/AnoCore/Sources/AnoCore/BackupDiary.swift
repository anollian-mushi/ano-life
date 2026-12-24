import Foundation

extension BackupDocument {
    /// The diary's words. Photos, videos and voice notes are only listed here; the files go into the
    /// separate media backup, so this file stays small.
    public struct Diary: Codable, Equatable, Sendable {
        public struct Media: Codable, Equatable, Sendable {
            public var id: UUID
            /// A `DiaryMediaKind`.
            public var kind: String
            public var fileExtension: String
            public var position: Int
            public var duration: Double?
            public init(id: UUID, kind: String, fileExtension: String, position: Int, duration: Double?) {
                (self.id, self.kind, self.fileExtension, self.position, self.duration) = (id, kind, fileExtension, position, duration)
            }
        }

        public struct Place: Codable, Equatable, Sendable {
            public var name: String
            public var latitude: Double
            public var longitude: Double
            public init(name: String, latitude: Double, longitude: Double) {
                (self.name, self.latitude, self.longitude) = (name, latitude, longitude)
            }
        }

        public struct Entry: Codable, Equatable, Sendable {
            public var id: UUID
            public var date: Date
            public var text: String
            /// The question it answers, if any.
            public var prompt: String
            public var mood: Int16?
            public var isFavourite: Bool
            public var place: Place?
            public var media: [Media]
            public init(id: UUID, date: Date, text: String, prompt: String, mood: Int16?, isFavourite: Bool, place: Place?, media: [Media]) {
                (self.id, self.date, self.text, self.prompt, self.mood) = (id, date, text, prompt, mood)
                (self.isFavourite, self.place, self.media) = (isFavourite, place, media)
            }
        }

        public var entries: [Entry] = []

        public init() {}

        var isConsistent: Bool {
            func unique(_ ids: [UUID]) -> Bool { Set(ids).count == ids.count }
            let media = entries.flatMap(\.media)
            return unique(entries.map(\.id)) && unique(media.map(\.id))
                && entries.compactMap(\.mood).allSatisfy { DiaryMood(rawValue: $0) != nil }
                && entries.compactMap(\.place).allSatisfy { abs($0.latitude) <= 90 && abs($0.longitude) <= 180 }
                // The extension becomes part of a file name.
                && media.allSatisfy { DiaryMediaKind(rawValue: $0.kind) != nil && DiaryFile.isSafe($0.fileExtension) }
        }
    }
}

public enum DiaryFile {
    /// Letters and digits only, so a crafted backup cannot point at another file.
    public static func isSafe(_ fileExtension: String) -> Bool {
        (1...8).contains(fileExtension.count) && fileExtension.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber) }
    }

    public static func name(_ id: UUID, _ fileExtension: String) -> String { "\(id.uuidString).\(fileExtension.lowercased())" }
}
