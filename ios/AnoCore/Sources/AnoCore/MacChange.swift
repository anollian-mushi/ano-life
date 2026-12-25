import Foundation

/// Something that was written on the Mac (`mac/`) and waits in the backup folder for the iPhone.
///
/// Each one is a small file of its own, so the two devices never write to the same file. New things use the types
/// of a backup, with the identity they will keep.
public struct MacChange: Codable, Equatable, Sendable {
    public struct Tick: Codable, Equatable, Sendable {
        public var task: UUID
        public var isDone: Bool
        public init(task: UUID, isDone: Bool) { (self.task, self.isDone) = (task, isDone) }
    }

    public static let formatIdentifier = "com.anodomino.anolife.mac-change"
    public static let currentVersion = 1
    public static let maximumFileSize = 5 * 1024 * 1024

    public var format = formatIdentifier
    public var version = currentVersion
    public var id: UUID
    public var at: Date
    /// How old the data was that the Mac showed. Whatever was changed on the iPhone since then wins.
    public var seen: Date

    // Exactly one of these.
    public var task: BackupDocument.Task?
    public var tick: Tick?
    public var activity: BackupDocument.Activity?
    public var transaction: BackupDocument.Money.Transaction?
    /// New, or changed when the iPhone knows its identity.
    public var note: BackupDocument.Mind.Note?
    public var entry: BackupDocument.Diary.Entry?

    public init(id: UUID, at: Date, seen: Date, task: BackupDocument.Task? = nil, tick: Tick? = nil, activity: BackupDocument.Activity? = nil,
                transaction: BackupDocument.Money.Transaction? = nil, note: BackupDocument.Mind.Note? = nil, entry: BackupDocument.Diary.Entry? = nil) {
        (self.id, self.at, self.seen, self.task, self.tick) = (id, at, seen, task, tick)
        (self.activity, self.transaction, self.note, self.entry) = (activity, transaction, note, entry)
    }

    public static func decode(_ data: Data) throws -> MacChange {
        struct Header: Decodable {
            let format: String
            let version: Int
        }
        guard data.count <= maximumFileSize else { throw BackupDocument.ReadError.tooLarge }
        guard let header = try? JSONDecoder().decode(Header.self, from: data), header.format == formatIdentifier else { throw BackupDocument.ReadError.notABackup }
        guard header.version <= currentVersion else { throw BackupDocument.ReadError.newerVersion(header.version) }
        guard let change = try? JSONDecoder().decode(MacChange.self, from: data) else { throw BackupDocument.ReadError.damaged }
        let parts = [change.task != nil, change.tick != nil, change.activity != nil, change.transaction != nil, change.note != nil, change.entry != nil]
        guard parts.filter({ $0 }).count == 1 else { throw BackupDocument.ReadError.damaged }
        return change
    }
}
