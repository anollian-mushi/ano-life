import AnoCore
import CoreData
import CryptoKit
import Foundation

/// Puts what was written on the Mac into the database, through the same stores and checks as typing on the iPhone.
struct MacInbox {
    enum Refusal: Error { case notUsable }

    let context: NSManagedObjectContext
    var defaults: UserDefaults = .standard

    private static let limit = 1000

    /// Changes that were taken over. Their files can appear again, because iCloud works with delays.
    private var taken: [String] { defaults.stringArray(forKey: SettingsKey.macChangesTaken) ?? [] }

    /// - Returns: whether anything is new. Throws when the change cannot be used; then nothing was changed.
    @discardableResult
    func take(_ change: MacChange) throws -> Bool {
        guard !taken.contains(change.id.uuidString) else { return false }
        let isNew = try apply(change)
        defaults.set(Array((taken + [change.id.uuidString]).suffix(Self.limit)), forKey: SettingsKey.macChangesTaken)
        return isNew
    }

    private func apply(_ change: MacChange) throws -> Bool {
        if let task = change.task {
            guard try find(TaskRecord.fetchRequest(), task.id) == nil else { return false }
            let record = try TaskStore(context: context).create(TaskDraft(
                title: task.title, notes: task.notes, priority: TaskPriority(rawValue: task.priority) ?? .normal, dueDate: task.dueDate,
                reminderAt: task.reminderAt, category: task.category ?? "", recurrence: RecurrenceRule(storedValue: task.recurrence)))
            return try keep(record) { $0.id = task.id }
        }
        if let tick = change.tick {
            guard let task = try find(TaskRecord.fetchRequest(), tick.task), task.isCompleted != tick.isDone, (task.updatedAt ?? .distantPast) <= change.seen else { return false }
            try TaskStore(context: context).toggleCompletion(task)
            return true
        }
        if let activity = change.activity {
            guard try find(ActivityRecord.fetchRequest(), activity.id) == nil else { return false }
            let record = try ActivityStore(context: context).create(ActivityDraft(
                title: activity.title, notes: activity.notes, start: activity.start, end: activity.end, priority: TaskPriority(rawValue: activity.priority) ?? .normal,
                category: activity.category, reminderMinutes: activity.reminderMinutes))
            return try keep(record) { $0.id = activity.id }
        }
        if let item = change.transaction {
            guard try find(TransactionRecord.fetchRequest(), item.id) == nil else { return false }
            guard let kind = TransactionKind(rawValue: item.kind), kind != .opening, let amount = Decimal(storedText: item.amount) else { throw Refusal.notUsable }
            let record = try MoneyStore(context: context).save(nil, kind: kind, amount: amount, currency: item.currency, category: item.category, notes: item.notes, date: item.date)
            return try keep(record) { $0.id = item.id }
        }
        if let note = change.note {
            let store = MindStore(context: context), known = try find(NoteRecord.fetchRequest(), note.id)
            if let known, (known.updatedAt ?? .distantPast) <= change.seen {
                try store.save(known, title: note.title, body: note.body, category: note.category, tags: note.tags, subject: known.subject, related: known.related ?? [])
                return true
            }
            // Changed on both sides: both stay, and the user decides.
            let id = known == nil ? note.id : change.id
            guard try find(NoteRecord.fetchRequest(), id) == nil else { return false }
            let record = try store.save(nil, title: known == nil ? note.title : "\(note.title) (from your Mac)", body: note.body, category: note.category, tags: note.tags, subject: known?.subject, related: [])
            return try keep(record) { $0.id = id }
        }
        if let entry = change.entry {
            guard try find(DiaryEntryRecord.fetchRequest(), entry.id) == nil else { return false }
            let record = try DiaryStore(context: context).save(nil, .init(date: entry.date, text: entry.text, prompt: entry.prompt, mood: entry.mood.flatMap(DiaryMood.init)))
            return try keep(record) { $0.id = entry.id }
        }
        throw Refusal.notUsable
    }

    private func find<Record: NSManagedObject>(_ request: NSFetchRequest<Record>, _ id: UUID) throws -> Record? {
        request.predicate = NSPredicate(format: "id == %@", id as CVarArg)
        request.fetchLimit = 1
        return try context.fetch(request).first
    }

    /// The stores give a new identity; this gives back the one from the Mac.
    private func keep<Record>(_ record: Record, _ edit: (Record) -> Void) throws -> Bool {
        edit(record)
        try context.saveOrRollback()
        return true
    }
}

/// The folder inside the backup folder where Mac and iPhone meet. Only used when the user switched it on.
struct MacLink: Sendable {
    struct Found: Sendable {
        var changes: [(name: String, change: MacChange)] = []
        /// Files that cannot be read with this password.
        var locked = 0
        /// Damaged, or from a newer page.
        var unusable: [String] = []
        /// Still in the cloud.
        var waiting = 0
    }

    static let folderName = "AnoLife Mac"
    static let snapshotName = "From iPhone.json"
    static let refusedPrefix = "Not taken over "
    /// Enough for any day. The rest is taken over the next time.
    static let limit = 300

    var password: String?

    private func folder(in backups: URL) -> URL { backups.appending(path: Self.folderName, directoryHint: .isDirectory) }

    /// Reads what waits, oldest first. Waits for iCloud, so call it off the main thread.
    func look(in backups: URL) throws -> Found {
        let folder = folder(in: backups), files = FileManager.default
        var found = Found(), keys: [Data: SymmetricKey] = [:]
        guard files.fileExists(atPath: folder.path) else { return found }
        let names = try files.contentsOfDirectory(atPath: folder.path)
        for name in names where name.hasPrefix(".Change-") && name.hasSuffix(".icloud") {
            found.waiting += 1
            try? files.startDownloadingUbiquitousItem(at: folder.appending(path: name))
        }
        for name in names.filter({ $0.hasPrefix("Change-") && $0.hasSuffix(".json") }).sorted().prefix(Self.limit) {
            do {
                let data = try read(folder.appending(path: name))
                guard let file = try LockedBackup.decode(data) else {
                    // With a password, only locked files can be from the user's own Mac.
                    if password == nil { found.changes.append((name, try MacChange.decode(data))) } else { found.locked += 1 }
                    continue
                }
                guard let password else { found.locked += 1; continue }
                let key = try keys[file.salt] ?? BackupLock.key(password: password, salt: file.salt, rounds: file.rounds)
                keys[file.salt] = key
                found.changes.append((name, try MacChange.decode(BackupLock.open(file, key: key))))
            } catch BackupLock.LockError.wrongPassword {
                found.locked += 1
            } catch is BackupDocument.ReadError {
                found.unusable.append(name)
            } catch {
                found.waiting += 1
            }
        }
        return found
    }

    func remove(_ names: [String], in backups: URL) {
        for name in names { try? FileManager.default.removeItem(at: folder(in: backups).appending(path: name)) }
    }

    /// Keeps what could not be used where the user can find it, instead of trying it for ever.
    func setAside(_ names: [String], in backups: URL) {
        let folder = folder(in: backups)
        for name in names { try? FileManager.default.moveItem(at: folder.appending(path: name), to: folder.appending(path: Self.refusedPrefix + name)) }
    }

    /// What the Mac shows: always one file, replaced each time.
    /// - Returns: a mark for this content, or nil when it is the same as `last` and nothing was written.
    func share(_ document: BackupDocument, in backups: URL, last: String?) throws -> String? {
        var still = document
        still.createdAt = .distantPast
        let mark = SHA256.hash(data: try still.encoded() + Data((password ?? "").utf8)).map { String(format: "%02x", $0) }.joined()
        let folder = folder(in: backups), target = folder.appending(path: Self.snapshotName)
        if mark == last, FileManager.default.fileExists(atPath: target.path) { return nil }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let data = try password.map { try BackupLock.lock(document, password: $0) } ?? document.encoded()
        var coordinationError: NSError?, failure: Error?
        NSFileCoordinator().coordinate(writingItemAt: target, options: .forReplacing, error: &coordinationError) { url in
            do { try data.write(to: url, options: .atomic) } catch { failure = error }
        }
        if let error = failure ?? coordinationError { throw error }
        return mark
    }

    func removeSnapshot(in backups: URL) { try? FileManager.default.removeItem(at: folder(in: backups).appending(path: Self.snapshotName)) }

    private func read(_ url: URL) throws -> Data {
        var coordinationError: NSError?, result: Result<Data, Error> = .failure(CocoaError(.fileReadUnknown))
        NSFileCoordinator().coordinate(readingItemAt: url, options: [], error: &coordinationError) { url in
            result = Result {
                // Locked text is a third longer.
                guard try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0 <= 2 * MacChange.maximumFileSize else { throw BackupDocument.ReadError.tooLarge }
                return try Data(contentsOf: url)
            }
        }
        if let coordinationError { throw coordinationError }
        return try result.get()
    }
}
