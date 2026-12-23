import AnoCore
import CoreData

/// Turns the database into a backup document and back again.
struct BackupService {
    let context: NSManagedObjectContext
    var defaults: UserDefaults = .standard
    /// Copies of the data made automatically before every restore.
    var safetyDirectory = URL.applicationSupportDirectory.appending(path: "Before Restore", directoryHint: .isDirectory)

    func makeDocument(now: Date = Date()) throws -> BackupDocument {
        let tasks = try context.fetch(TaskRecord.fetchRequest()).map { task in
            BackupDocument.Task(
                id: task.id ?? UUID(), title: task.title, notes: task.notes, priority: task.priority.rawValue,
                isCompleted: task.isCompleted, dueDate: task.dueDate, reminderAt: task.reminderAt, completedAt: task.completedAt,
                createdAt: task.createdAt, updatedAt: task.updatedAt)
        }
        return BackupDocument(
            createdAt: now,
            appVersion: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "",
            settings: .init(displayName: defaults.string(forKey: SettingsKey.displayName) ?? "",
                            appearance: defaults.string(forKey: SettingsKey.appearance) ?? AppearancePreference.system.rawValue),
            tasks: tasks)
    }

    /// Replaces all current data with the document's.
    ///
    /// The current data is first written to `safetyDirectory`; if that fails, nothing changes.
    /// The replacement is a single save, so it either happens completely or not at all.
    /// - Returns: the safety copy.
    @discardableResult
    func restore(_ document: BackupDocument, now: Date = Date()) throws -> URL {
        try FileManager.default.createDirectory(at: safetyDirectory, withIntermediateDirectories: true)
        let safetyCopy = try BackupFile.write(makeDocument(now: now), to: safetyDirectory, prefix: "Before-Restore")

        do {
            for task in try context.fetch(TaskRecord.fetchRequest()) { context.delete(task) }
            for saved in document.tasks {
                let task = TaskRecord(context: context)
                task.id = saved.id
                task.title = saved.title
                task.notes = saved.notes
                task.priorityRaw = saved.priority
                task.isCompleted = saved.isCompleted
                task.dueDate = saved.dueDate
                task.reminderAt = saved.reminderAt
                task.completedAt = saved.completedAt
                task.createdAt = saved.createdAt
                task.updatedAt = saved.updatedAt
            }
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
        defaults.set(document.settings.displayName, forKey: SettingsKey.displayName)
        defaults.set(AppearancePreference(storedValue: document.settings.appearance).rawValue, forKey: SettingsKey.appearance)
        return safetyCopy
    }

    func latestSafetyCopy() -> URL? {
        let files = try? FileManager.default.contentsOfDirectory(at: safetyDirectory, includingPropertiesForKeys: nil)
        return files?.filter { $0.pathExtension == "json" }.max { $0.lastPathComponent < $1.lastPathComponent }
    }
}

/// Reads and writes backup files, including in iCloud Drive and other providers.
enum BackupFile {
    /// Writes a new file and reads it back to check it. Existing files are never replaced.
    static func write(_ document: BackupDocument, to directory: URL, prefix: String = "AnoLife-Backup") throws -> URL {
        let data = try document.encoded()
        let name = BackupDocument.fileName(prefix: prefix, date: document.createdAt)
        var target = directory.appending(path: name)
        var number = 2
        while FileManager.default.fileExists(atPath: target.path) {
            target = directory.appending(path: name.replacingOccurrences(of: ".json", with: "-\(number).json"))
            number += 1
        }

        var coordinationError: NSError?
        var result: Result<URL, Error> = .failure(CocoaError(.fileWriteUnknown))
        NSFileCoordinator().coordinate(writingItemAt: target, options: [], error: &coordinationError) { url in
            result = Result {
                try data.write(to: url, options: .withoutOverwriting)
                guard try BackupDocument.decode(Data(contentsOf: url)) == document else {
                    throw CocoaError(.fileWriteUnknown)
                }
                return url
            }
        }
        if let coordinationError { throw coordinationError }
        return try result.get()
    }

    /// Reads a file the user picked. May wait while iCloud Drive downloads it, so call it off the main thread.
    static func read(_ url: URL) throws -> BackupDocument {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }

        var coordinationError: NSError?
        var result: Result<BackupDocument, Error> = .failure(CocoaError(.fileReadUnknown))
        NSFileCoordinator().coordinate(readingItemAt: url, options: [], error: &coordinationError) { url in
            result = Result {
                let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
                guard size <= BackupDocument.maximumFileSize else { throw BackupDocument.ReadError.tooLarge }
                return try BackupDocument.decode(Data(contentsOf: url))
            }
        }
        if let coordinationError { throw coordinationError }
        return try result.get()
    }
}
