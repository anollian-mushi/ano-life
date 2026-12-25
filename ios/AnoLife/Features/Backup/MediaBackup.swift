import AnoCore
import CommonCrypto
import CryptoKit
import Foundation
import SwiftUI

/// Photos, videos and voice notes, copied one by one into a folder beside the normal backups.
/// Only what is not there yet is copied, so after the first time it is quick.
struct MediaBackup: Sendable {
    enum MediaError: Error {
        case wrongPassword, damaged
    }

    struct Progress: Sendable {
        var done = 0
        var total = 0
    }

    struct Result: Equatable, Sendable {
        var copied = 0
        var alreadyThere = 0
        /// Not found, neither on the iPhone nor in the backup.
        var missing = 0
    }

    static let folderName = "AnoLife Media"
    static let lockedExtension = "anolocked"
    var files = DiaryFiles()
    var rounds = LockedBackup.rounds

    /// - Parameter names: the files the diary mentions.
    func save(_ names: [String], to backupFolder: URL, password: String?, progress: @Sendable (Progress) -> Void = { _ in }) throws -> Result {
        let folder = backupFolder.appending(path: Self.folderName, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let locker = try password.map { try MediaLocker(password: $0, rounds: rounds) }
        var result = Result()
        for (index, name) in names.enumerated() {
            try Task.checkCancellation()
            let plain = folder.appending(path: name), locked = folder.appending(path: "\(name).\(Self.lockedExtension)")
            if exists(password == nil ? plain : locked) || (password == nil && exists(locked)) {
                result.alreadyThere += 1
            } else if files.has(name) {
                let target = locker == nil ? plain : locked
                let part = folder.appending(path: ".\(UUID().uuidString).part")
                defer { try? FileManager.default.removeItem(at: part) }
                if let locker {
                    try locker.lock(files.url(name), to: part, name: name)
                } else {
                    try FileManager.default.copyItem(at: files.url(name), to: part)
                }
                // Under its real name only once it is complete.
                try FileManager.default.moveItem(at: part, to: target)
                // A copy from before the password was set would be readable by anyone.
                if locker != nil { try? FileManager.default.removeItem(at: plain) }
                result.copied += 1
            } else {
                result.missing += 1
            }
            progress(.init(done: index + 1, total: names.count))
        }
        return result
    }

    /// Brings back files the diary mentions and this iPhone does not have.
    func restore(_ names: [String], from backupFolder: URL, password: String?, progress: @Sendable (Progress) -> Void = { _ in }) throws -> Result {
        // The user may pick the media folder itself or the one around it.
        let inner = backupFolder.appending(path: Self.folderName, directoryHint: .isDirectory)
        let folder = FileManager.default.fileExists(atPath: inner.path) ? inner : backupFolder
        let unlocker = MediaUnlocker(password: password)
        var result = Result()
        for (index, name) in names.enumerated() {
            try Task.checkCancellation()
            let plain = folder.appending(path: name), locked = folder.appending(path: "\(name).\(Self.lockedExtension)")
            if files.has(name) {
                result.alreadyThere += 1
            } else if exists(plain) || exists(locked) {
                let isLocked = !exists(plain), part = URL.temporaryDirectory.appending(path: "\(UUID().uuidString).part")
                defer { try? FileManager.default.removeItem(at: part) }
                try coordinate(isLocked ? locked : plain) { source in
                    if isLocked { try unlocker.unlock(source, to: part, name: name) } else { try FileManager.default.copyItem(at: source, to: part) }
                }
                try files.move(part, as: name)
                result.copied += 1
            } else {
                result.missing += 1
            }
            progress(.init(done: index + 1, total: names.count))
        }
        return result
    }

    /// True also for a file that iCloud keeps in the cloud for the moment.
    private func exists(_ url: URL) -> Bool {
        FileManager.default.fileExists(atPath: url.path)
            || FileManager.default.fileExists(atPath: url.deletingLastPathComponent().appending(path: ".\(url.lastPathComponent).icloud").path)
    }

    /// Waits until iCloud Drive has downloaded the file.
    private func coordinate(_ url: URL, _ work: (URL) throws -> Void) throws {
        var coordinationError: NSError?
        var failure: Error?
        NSFileCoordinator().coordinate(readingItemAt: url, options: [], error: &coordinationError) { source in
            do { try work(source) } catch { failure = error }
        }
        if let error = failure ?? coordinationError { throw error }
    }
}

/// A locked media file: a header with the salt and rounds, then pieces sealed with AES-256-GCM.
/// Every piece is tied to its file, its position and whether it is the last, so pieces cannot be
/// swapped, moved or cut off unnoticed.
private enum MediaFormat {
    static let magic = Data("ANOMEDIA1".utf8)
    static let piece = 4 * 1024 * 1024
    static let acceptedRounds = 1...5_000_000

    static func label(_ name: String, _ index: Int, isLast: Bool) -> Data { Data("\(name)/\(index)/\(isLast)".utf8) }

    static func bytes(_ value: UInt32) -> Data { withUnsafeBytes(of: value.bigEndian) { Data($0) } }
    static func number(_ data: Data) -> Int { data.reduce(0) { $0 << 8 | Int($1) } }
}

private struct MediaLocker {
    let salt: Data
    let rounds: Int
    let key: SymmetricKey

    init(password: String, rounds: Int) throws {
        // One salt for everything saved together, so the slow step happens once.
        salt = Data((0..<16).map { _ in UInt8.random(in: .min ... .max) })
        self.rounds = rounds
        key = try BackupLock.key(password: password, salt: salt, rounds: rounds)
    }

    func lock(_ source: URL, to target: URL, name: String) throws {
        let input = try FileHandle(forReadingFrom: source)
        defer { try? input.close() }
        FileManager.default.createFile(atPath: target.path, contents: MediaFormat.magic + salt + MediaFormat.bytes(UInt32(rounds)))
        let output = try FileHandle(forWritingTo: target)
        defer { try? output.close() }
        try output.seekToEnd()
        var index = 0, piece = try input.read(upToCount: MediaFormat.piece) ?? Data()
        while true {
            let next = try input.read(upToCount: MediaFormat.piece) ?? Data()
            guard let sealed = try AES.GCM.seal(piece, using: key, authenticating: MediaFormat.label(name, index, isLast: next.isEmpty)).combined else {
                throw MediaBackup.MediaError.damaged
            }
            try output.write(contentsOf: MediaFormat.bytes(UInt32(sealed.count)) + sealed)
            if next.isEmpty { break }
            (piece, index) = (next, index + 1)
        }
    }
}

private final class MediaUnlocker {
    private let password: String?
    private var keys: [Data: SymmetricKey] = [:]

    init(password: String?) { self.password = password }

    func unlock(_ source: URL, to target: URL, name: String) throws {
        guard let password else { throw MediaBackup.MediaError.wrongPassword }
        let input = try FileHandle(forReadingFrom: source)
        defer { try? input.close() }
        func read(_ count: Int) throws -> Data {
            let data = try input.read(upToCount: count) ?? Data()
            guard data.count == count else { throw MediaBackup.MediaError.damaged }
            return data
        }
        guard try read(MediaFormat.magic.count) == MediaFormat.magic else { throw MediaBackup.MediaError.damaged }
        let salt = try read(16), rounds = MediaFormat.number(try read(4))
        guard MediaFormat.acceptedRounds.contains(rounds) else { throw MediaBackup.MediaError.damaged }
        let key = try keys[salt] ?? BackupLock.key(password: password, salt: salt, rounds: rounds)
        FileManager.default.createFile(atPath: target.path, contents: nil)
        let output = try FileHandle(forWritingTo: target)
        defer { try? output.close() }
        var index = 0, size: Data? = try read(4)
        while let current = size {
            let length = MediaFormat.number(current)
            guard length <= MediaFormat.piece + 64 else { throw MediaBackup.MediaError.damaged }
            let box = try AES.GCM.SealedBox(combined: read(length))
            let next = try input.read(upToCount: 4) ?? Data()
            guard next.isEmpty || next.count == 4 else { throw MediaBackup.MediaError.damaged }
            guard let piece = try? AES.GCM.open(box, using: key, authenticating: MediaFormat.label(name, index, isLast: next.isEmpty)) else {
                throw index == 0 ? MediaBackup.MediaError.wrongPassword : MediaBackup.MediaError.damaged
            }
            try output.write(contentsOf: piece)
            index += 1
            size = next.isEmpty ? nil : next
        }
        keys[salt] = key
    }
}

/// The files of one part of the app that belong into the media backup.
struct MediaSet: Sendable {
    let files: DiaryFiles
    let names: [String]

    var missing: Int { names.filter { !files.has($0) }.count }

    /// Does the same for every set and counts everything together.
    static func each(_ sets: [MediaSet], _ report: @escaping @Sendable (MediaBackup.Progress) -> Void,
                     _ work: (MediaBackup, [String], @escaping @Sendable (MediaBackup.Progress) -> Void) throws -> MediaBackup.Result) throws -> MediaBackup.Result {
        let total = sets.reduce(0) { $0 + $1.names.count }
        var all = MediaBackup.Result(), before = 0
        for set in sets {
            let start = before
            let result = try work(MediaBackup(files: set.files), set.names) { report(.init(done: start + $0.done, total: total)) }
            (all.copied, all.alreadyThere, all.missing) = (all.copied + result.copied, all.alreadyThere + result.alreadyThere, all.missing + result.missing)
            before += set.names.count
        }
        return all
    }
}

struct MediaBackupView: View {
    @Environment(\.managedObjectContext) private var context
    @State private var sets: [MediaSet] = []
    @State private var size: Int64 = 0
    @State private var progress: MediaBackup.Progress?
    @State private var message: String?
    @State private var isChoosingFolder = false
    @State private var isChoosingSource = false
    @State private var source: URL?
    @State private var password = ""
    @State private var isAskingPassword = false
    @State private var folderName = BackupFolder().name
    @AppStorage(SettingsKey.lastMediaBackup) private var last = 0.0

    var body: some View {
        let missing = sets.reduce(0) { $0 + $1.missing }, isEmpty = sets.allSatisfy(\.names.isEmpty)
        BrandForm {
            Section {
                LabeledContent("In your diary", value: "\(sets.first?.names.count ?? 0)")
                LabeledContent("Books", value: "\(sets.last?.names.count ?? 0)")
                LabeledContent("Size") { Text(size, format: .byteCount(style: .file)) }
                if last > 0 { LabeledContent("Last backup") { Text(Date(timeIntervalSinceReferenceDate: last), format: .dateTime) } }
            }
            Section {
                Button("Back up these files", systemImage: "arrow.up.doc") {
                    if folderName == nil { isChoosingFolder = true } else { save() }
                }
                .disabled(isEmpty)
                .fileImporter(isPresented: $isChoosingFolder, allowedContentTypes: [.folder]) { result in
                    do {
                        try BackupFolder().choose(result.get())
                        folderName = BackupFolder().name
                        save()
                    } catch { message = "The folder can't be opened. Choose another one." }
                }
            } footer: {
                Text("Goes into “\(MediaBackup.folderName)” in your backup folder\(folderName.map { " “\($0)”" } ?? ""). Only new files are copied. \(BackupPassword.current == nil ? "They are not locked: anyone who can open the folder can see them. Set a backup password to lock them." : "They are locked with your backup password.")")
            }
            Section {
                Button("Get missing files from a backup", systemImage: "arrow.down.doc") { isChoosingSource = true }
                    .disabled(missing == 0)
                    .fileImporter(isPresented: $isChoosingSource, allowedContentTypes: [.folder]) { result in
                        source = try? result.get()
                        if source != nil { restore(with: BackupPassword.current) }
                    }
            } footer: {
                Text(missing == 0 ? "Nothing is missing on this iPhone." : "\(missing) \(missing == 1 ? "file is" : "files are") missing. Restore your normal backup first, then choose the folder with your backups.")
            }
            if let progress { Section { ProgressView(value: Double(progress.done), total: Double(max(1, progress.total))) { Text("\(progress.done) of \(progress.total)") } } }
            if let message { Section { Text(message) } }
        }
        .navigationTitle("Photos, voice notes and PDFs")
        .navigationBarTitleDisplayMode(.inline)
        .disabled(progress != nil)
        .task { await load() }
        .alert("These files are locked", isPresented: $isAskingPassword) {
            SecureField("Password", text: $password)
            Button("Open") { let typed = password; password = ""; restore(with: typed) }
            Button("Cancel", role: .cancel) { password = "" }
        } message: { Text("Enter the backup password they were saved with.") }
    }

    private func load() async {
        let found = ((try? context.fetch(DiaryMediaRecord.fetchRequest())) ?? []).compactMap(\.fileName)
        let books = ((try? context.fetch(BookRecord.fetchRequest())) ?? []).compactMap(\.fileName)
        let all = [MediaSet(files: DiaryFiles(), names: found), MediaSet(files: .books, names: books)]
        sets = all
        size = await Task.detached { all.reduce(0) { $0 + $1.files.size($1.names) } }.value
    }

    private func save() {
        run { sets, report in
            let result = try BackupFolder().use { folder in
                try MediaSet.each(sets, report) { try $0.save($1, to: folder, password: BackupPassword.current, progress: $2) }
            }
            return "\(result.copied) copied, \(result.alreadyThere) already there." + (result.missing > 0 ? " \(result.missing) are not on this iPhone and could not be copied." : "")
        } finished: {
            last = Date().timeIntervalSinceReferenceDate
        }
    }

    private func restore(with password: String?) {
        guard let source else { return }
        run { sets, report in
            let scoped = source.startAccessingSecurityScopedResource()
            defer { if scoped { source.stopAccessingSecurityScopedResource() } }
            let result = try MediaSet.each(sets, report) { try $0.restore($1, from: source, password: password, progress: $2) }
            return "\(result.copied) brought back." + (result.missing > 0 ? " \(result.missing) were not in this folder." : "")
        } finished: {}
    }

    private func run(_ work: @escaping @Sendable ([MediaSet], @escaping @Sendable (MediaBackup.Progress) -> Void) throws -> String, finished: @escaping () -> Void) {
        let sets = sets
        (progress, message) = (.init(done: 0, total: sets.reduce(0) { $0 + $1.names.count }), nil)
        Task {
            do {
                message = try await Task.detached {
                    try work(sets) { step in Task { @MainActor in if progress != nil { progress = step } } }
                }.value
                finished()
            } catch MediaBackup.MediaError.wrongPassword {
                isAskingPassword = true
            } catch BackupFolder.FolderError.notChosen, BackupFolder.FolderError.unavailable {
                message = "The backup folder can't be opened. Choose it again under Backup and restore."
            } catch MediaBackup.MediaError.damaged {
                message = "A file in the backup is damaged. Files before it were brought back."
            } catch {
                message = error.localizedDescription
            }
            progress = nil
            await load()
        }
    }
}
