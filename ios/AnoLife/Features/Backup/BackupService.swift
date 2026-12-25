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
                createdAt: task.createdAt, updatedAt: task.updatedAt, category: task.category,
                recurrence: task.recurrenceRule?.storedValue, nextOccurrenceID: task.nextOccurrenceID)
        }
        let activities = try context.fetch(ActivityRecord.fetchRequest()).map { activity in
            // An activity always has times; the fallback only protects against a damaged record.
            let start = activity.startAt ?? activity.createdAt ?? now
            return BackupDocument.Activity(
                id: activity.id ?? UUID(), title: activity.title, notes: activity.notes, category: activity.category,
                priority: activity.priority.rawValue, start: start, end: max(start, activity.endAt ?? start),
                reminderMinutes: activity.reminderMinutes < 0 ? nil : Int(activity.reminderMinutes),
                isCompleted: activity.isCompleted, completedAt: activity.completedAt,
                createdAt: activity.createdAt, updatedAt: activity.updatedAt)
        }
        let goals = try context.fetch(GoalRecord.fetchRequest()).map { goal in
            BackupDocument.Goal(
                id: goal.id ?? UUID(), title: goal.title, notes: goal.notes, category: goal.category,
                targetDate: goal.targetDate, remindsOnTargetDate: goal.remindsOnTargetDate, completedAt: goal.completedAt,
                createdAt: goal.createdAt, updatedAt: goal.updatedAt,
                milestones: goal.orderedMilestones.map {
                    .init(id: $0.id ?? UUID(), title: $0.title, position: Int($0.position), completedAt: $0.completedAt)
                })
        }
        return BackupDocument(
            createdAt: now,
            appVersion: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "",
            settings: .init(displayName: defaults.string(forKey: SettingsKey.displayName) ?? "",
                            appearance: defaults.string(forKey: SettingsKey.appearance) ?? AppearancePreference.system.rawValue,
                            dashboard: defaults.string(forKey: SettingsKey.dashboard),
                            currency: defaults.string(forKey: SettingsKey.currency),
                            faith: defaults.object(forKey: SettingsKey.faithEnabled) as? Bool,
                            palette: defaults.string(forKey: SettingsKey.palette),
                            hiddenQuotes: HiddenQuotes(defaults.string(forKey: SettingsKey.hiddenQuotes)).texts),
            tasks: tasks, activities: activities, goals: goals, money: try makeMoney(now: now), mind: try makeMind(now: now),
            cinema: try makeCinema(now: now), faith: try makeFaith(now: now),
            diary: try makeDiary(now: now), library: try makeLibrary())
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
            for activity in try context.fetch(ActivityRecord.fetchRequest()) { context.delete(activity) }
            for goal in try context.fetch(GoalRecord.fetchRequest()) { context.delete(goal) }
            try replaceMoney(with: document.money)
            try replaceMind(with: document.mind)
            try replaceCinema(with: document.cinema)
            try replaceFaith(with: document.faith)
            try replaceDiary(with: document.diary)
            try replaceLibrary(with: document.library)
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
                task.category = saved.category ?? ""
                task.recurrence = saved.recurrence ?? ""
                task.nextOccurrenceID = saved.nextOccurrenceID
            }
            for saved in document.activities {
                let activity = ActivityRecord(context: context)
                activity.id = saved.id
                activity.title = saved.title
                activity.notes = saved.notes
                activity.category = saved.category
                activity.priorityRaw = saved.priority
                activity.startAt = saved.start
                activity.endAt = saved.end
                activity.reminderMinutes = Int16(clamping: saved.reminderMinutes ?? -1)
                activity.isCompleted = saved.isCompleted
                activity.completedAt = saved.completedAt
                activity.createdAt = saved.createdAt
                activity.updatedAt = saved.updatedAt
            }
            for saved in document.goals {
                let goal = GoalRecord(context: context)
                goal.id = saved.id
                goal.title = saved.title
                goal.notes = saved.notes
                goal.category = saved.category
                goal.targetDate = saved.targetDate
                goal.remindsOnTargetDate = saved.remindsOnTargetDate
                goal.completedAt = saved.completedAt
                goal.createdAt = saved.createdAt
                goal.updatedAt = saved.updatedAt
                for item in saved.milestones {
                    let milestone = MilestoneRecord(context: context)
                    milestone.id = item.id
                    milestone.title = item.title
                    milestone.position = Int16(clamping: item.position)
                    milestone.completedAt = item.completedAt
                    milestone.goal = goal
                }
            }
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
        defaults.set(document.settings.displayName, forKey: SettingsKey.displayName)
        defaults.set(AppearancePreference(storedValue: document.settings.appearance).rawValue, forKey: SettingsKey.appearance)
        if let palette = document.settings.palette { defaults.set(palette, forKey: SettingsKey.palette) }
        if let dashboard = document.settings.dashboard { defaults.set(dashboard, forKey: SettingsKey.dashboard) }
        if let currency = document.settings.currency { defaults.set(currency, forKey: SettingsKey.currency) }
        // An older backup does not know about them, so they stay hidden.
        if let hidden = document.settings.hiddenQuotes { defaults.set(HiddenQuotes(hidden).storedValue, forKey: SettingsKey.hiddenQuotes) }
        if let faith = document.settings.faith { defaults.set(faith, forKey: SettingsKey.faithEnabled) }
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
    static func write(_ document: BackupDocument, to directory: URL, prefix: String = "AnoLife-Backup",
                      password: String? = nil) throws -> URL {
        let data = try password.map { try BackupLock.lock(document, password: $0) } ?? document.encoded()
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
                guard try open(Data(contentsOf: url), password: password) == document else {
                    throw CocoaError(.fileWriteUnknown)
                }
                return url
            }
        }
        if let coordinationError { throw coordinationError }
        return try result.get()
    }

    private static func open(_ data: Data, password: String?) throws -> BackupDocument {
        guard let locked = try LockedBackup.decode(data) else { return try BackupDocument.decode(data) }
        guard let password else { throw BackupLock.LockError.wrongPassword }
        return try BackupLock.unlock(locked, password: password)
    }

    /// Reads a file the user picked. May wait while iCloud Drive downloads it, so call it off the main thread.
    /// Throws `wrongPassword` for a locked file when the password is missing or wrong.
    static func read(_ url: URL, password: String? = nil) throws -> BackupDocument {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }

        var coordinationError: NSError?
        var result: Result<BackupDocument, Error> = .failure(CocoaError(.fileReadUnknown))
        NSFileCoordinator().coordinate(readingItemAt: url, options: [], error: &coordinationError) { url in
            result = Result {
                let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
                guard size <= 2 * BackupDocument.maximumFileSize else { throw BackupDocument.ReadError.tooLarge }
                return try open(Data(contentsOf: url), password: password)
            }
        }
        if let coordinationError { throw coordinationError }
        return try result.get()
    }
}
