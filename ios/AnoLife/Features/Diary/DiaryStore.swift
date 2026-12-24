import AnoCore
import AVFoundation
import CoreData
import ImageIO
import UIKit
import UniformTypeIdentifiers

/// The diary's photos, videos and voice notes, as ordinary files only this app can open.
struct DiaryFiles: Sendable {
    enum FileError: Error {
        case unreadable
    }

    static let maximumPhotoSide = 2560
    var directory = URL.applicationSupportDirectory.appending(path: "Diary", directoryHint: .isDirectory)

    func url(_ name: String) -> URL { directory.appending(path: name) }
    func has(_ name: String) -> Bool { FileManager.default.fileExists(atPath: url(name).path) }

    private func prepare() throws { try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true) }

    /// Kept in a smaller size, because camera photos are far larger than any iPhone screen needs.
    func savePhoto(_ data: Data, as name: String) throws {
        let options: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true,
                                        kCGImageSourceThumbnailMaxPixelSize: Self.maximumPhotoSide]
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary),
              let jpeg = UIImage(cgImage: image).jpegData(compressionQuality: 0.85) else { throw FileError.unreadable }
        try write(jpeg, as: name)
    }

    func write(_ data: Data, as name: String) throws {
        try prepare()
        // Unreadable while the iPhone is locked.
        try data.write(to: url(name), options: [.atomic, .completeFileProtection])
    }

    func move(_ file: URL, as name: String) throws {
        try prepare()
        try? FileManager.default.removeItem(at: url(name))
        try FileManager.default.moveItem(at: file, to: url(name))
        try FileManager.default.setAttributes([.protectionKey: FileProtectionType.complete], ofItemAtPath: url(name).path)
    }

    func remove(_ names: [String]) {
        for name in names { try? FileManager.default.removeItem(at: url(name)) }
    }

    func size(_ names: [String]) -> Int64 {
        names.reduce(0) { $0 + Int64((try? url($1).resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0) }
    }

    /// A small picture for lists. Made off the main thread.
    func thumbnail(_ name: String, kind: DiaryMediaKind, side: Int) async -> UIImage? {
        let file = url(name)
        return await Task.detached(priority: .userInitiated) { () -> UIImage? in
            if kind == .video {
                let generator = AVAssetImageGenerator(asset: AVURLAsset(url: file))
                generator.appliesPreferredTrackTransform = true
                generator.maximumSize = CGSize(width: side, height: side)
                guard let frame = try? await generator.image(at: .zero) else { return nil }
                return UIImage(cgImage: frame.image)
            }
            let options: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true,
                                            kCGImageSourceThumbnailMaxPixelSize: side]
            guard let source = CGImageSourceCreateWithURL(file as CFURL, nil),
                  let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
            return UIImage(cgImage: image)
        }.value
    }
}

/// Something added in the editor whose file is already saved, but which is not in the database yet.
struct DiaryAttachment: Identifiable, Equatable {
    let id: UUID
    let kind: DiaryMediaKind
    let fileExtension: String
    var duration: Double = 0

    var fileName: String { DiaryFile.name(id, fileExtension) }
}

struct DiaryPlace: Equatable {
    var name: String
    var latitude: Double
    var longitude: Double
}

struct DiaryStore {
    let context: NSManagedObjectContext
    var files = DiaryFiles()

    struct Draft: Equatable {
        var date = Date()
        var text = ""
        var prompt = ""
        var mood: DiaryMood?
        var place: DiaryPlace?
        var media: [DiaryAttachment] = []

        var isEmpty: Bool { text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && media.isEmpty && mood == nil }
    }

    static func draft(of entry: DiaryEntryRecord) -> Draft {
        Draft(date: entry.date ?? Date(), text: entry.text, prompt: entry.prompt, mood: DiaryMood(rawValue: entry.mood),
              place: entry.hasPlace ? .init(name: entry.placeName, latitude: entry.latitude, longitude: entry.longitude) : nil,
              media: entry.ordered.compactMap { item in
                  item.id.map { .init(id: $0, kind: DiaryMediaKind(rawValue: item.kind) ?? .photo, fileExtension: item.fileExtension, duration: item.duration) }
              })
    }

    @discardableResult
    func save(_ entry: DiaryEntryRecord?, _ draft: Draft) throws -> DiaryEntryRecord {
        guard !draft.isEmpty else { throw DraftError.emptyTitle }
        let record = entry ?? DiaryEntryRecord(context: context)
        if entry == nil { record.id = UUID() }
        record.date = draft.date
        record.text = draft.text.trimmingCharacters(in: .whitespacesAndNewlines)
        // A question without an answer is not worth keeping.
        record.prompt = record.text.isEmpty ? "" : draft.prompt
        record.mood = draft.mood?.rawValue ?? 0
        record.hasPlace = draft.place != nil
        record.placeName = draft.place?.name ?? ""
        record.latitude = draft.place?.latitude ?? 0
        record.longitude = draft.place?.longitude ?? 0
        let kept = Set(draft.media.map(\.id))
        let removed = (record.media ?? []).filter { !($0.id.map(kept.contains) ?? false) }
        let names = removed.compactMap(\.fileName)
        removed.forEach(context.delete)
        for (index, item) in draft.media.enumerated() {
            let media = (record.media ?? []).first { $0.id == item.id } ?? DiaryMediaRecord(context: context)
            media.id = item.id
            media.kind = item.kind.rawValue
            media.fileExtension = item.fileExtension
            media.duration = item.duration
            media.position = Int16(clamping: index)
            media.entry = record
        }
        try context.saveOrRollback()
        // Only once the database no longer mentions them.
        files.remove(names)
        return record
    }

    func toggleFavourite(_ entry: DiaryEntryRecord) throws {
        entry.isFavourite.toggle()
        try context.saveOrRollback()
    }

    func delete(_ entry: DiaryEntryRecord) throws {
        let names = (entry.media ?? []).compactMap(\.fileName)
        context.delete(entry)
        try context.saveOrRollback()
        files.remove(names)
    }

    /// What happened today, for a question about the user's own day.
    func today(_ now: Date = Date()) throws -> DiaryPrompt.Day {
        func isToday(_ date: Date?) -> Bool { date.map { Calendar.current.isDate($0, inSameDayAs: now) } ?? false }
        let viewing = try context.fetch(MovieRecord.fetchRequest()).first { movie in (movie.viewings ?? []).contains { isToday($0.date) } }
        return .init(
            tasksDone: try context.fetch(TaskRecord.fetchRequest()).filter { $0.isCompleted && isToday($0.completedAt) }.count,
            movie: viewing?.title,
            goal: try context.fetch(GoalRecord.fetchRequest()).first { isToday($0.completedAt) }?.title,
            learned: try context.fetch(ReviewRecord.fetchRequest()).contains { isToday($0.date) },
            prayed: try UserDefaults.standard.object(forKey: SettingsKey.faithEnabled) as? Bool ?? true
                && context.fetch(PracticeRecord.fetchRequest()).contains { ($0.days ?? []).contains { isToday($0.day) } })
    }
}
