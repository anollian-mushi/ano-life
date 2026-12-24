import AnoCore
import Foundation

/// Remembers the folder the user picked for backups and what was last saved there.
///
/// A security-scoped bookmark gives lasting access to that one folder, for example in
/// iCloud Drive, without the paid iCloud entitlement.
struct BackupFolder {
    struct LastBackup: Codable, Equatable {
        let date: Date
        let fileName: String
        let size: Int
        let version: Int
    }

    enum FolderError: Error {
        case notChosen
        case unavailable
    }

    var defaults: UserDefaults = .standard
    private let bookmarkKey = "backupFolderBookmark"
    private let nameKey = "backupFolderName"
    private let lastKey = "lastBackup"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    var name: String? { defaults.string(forKey: nameKey) }

    var lastBackup: LastBackup? {
        defaults.data(forKey: lastKey).flatMap { try? JSONDecoder().decode(LastBackup.self, from: $0) }
    }

    func choose(_ url: URL) throws {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        defaults.set(try url.bookmarkData(), forKey: bookmarkKey)
        defaults.set(url.lastPathComponent, forKey: nameKey)
    }

    /// Opens the folder for as long as `work` runs.
    func use<Value>(_ work: (URL) throws -> Value) throws -> Value {
        guard let bookmark = defaults.data(forKey: bookmarkKey) else { throw FolderError.notChosen }
        var isStale = false
        guard let url = try? URL(resolvingBookmarkData: bookmark, bookmarkDataIsStale: &isStale) else {
            throw FolderError.unavailable
        }
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        guard FileManager.default.fileExists(atPath: url.path) else { throw FolderError.unavailable }
        if isStale, let fresh = try? url.bookmarkData() { defaults.set(fresh, forKey: bookmarkKey) }

        return try work(url)
    }

    func save(_ document: BackupDocument, password: String? = nil) throws -> LastBackup {
        let last = try use { url in
            let file = try BackupFile.write(document, to: url, password: password)
            let fileSize = try file.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
            return LastBackup(date: document.createdAt, fileName: file.lastPathComponent, size: fileSize, version: document.version)
        }
        defaults.set(try JSONEncoder().encode(last), forKey: lastKey)
        return last
    }
}
