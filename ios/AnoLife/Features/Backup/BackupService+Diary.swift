import AnoCore
import CoreData

extension BackupService {
    func makeDiary(now: Date) throws -> BackupDocument.Diary {
        var diary = BackupDocument.Diary()
        diary.entries = try context.fetch(DiaryEntryRecord.fetchRequest()).map { entry in
            .init(id: entry.id ?? UUID(), date: entry.date ?? now, text: entry.text, prompt: entry.prompt, mood: DiaryMood(rawValue: entry.mood)?.rawValue,
                  isFavourite: entry.isFavourite,
                  place: entry.hasPlace ? .init(name: entry.placeName, latitude: entry.latitude, longitude: entry.longitude) : nil,
                  media: entry.ordered.compactMap { item in
                      guard let id = item.id, DiaryFile.isSafe(item.fileExtension) else { return nil }
                      return .init(id: id, kind: (DiaryMediaKind(rawValue: item.kind) ?? .photo).rawValue, fileExtension: item.fileExtension,
                                   position: Int(item.position), duration: item.duration > 0 ? item.duration : nil)
                  })
        }
        return diary
    }

    /// Deletes and inserts without saving; the caller saves everything at once. The media files are
    /// left alone: undoing the restore needs those of the entries it replaced.
    func replaceDiary(with diary: BackupDocument.Diary) throws {
        for item in try context.fetch(DiaryEntryRecord.fetchRequest()) { context.delete(item) }
        for saved in diary.entries {
            let entry = DiaryEntryRecord(context: context)
            entry.id = saved.id
            entry.date = saved.date
            entry.text = saved.text
            entry.prompt = saved.prompt
            entry.mood = saved.mood ?? 0
            entry.isFavourite = saved.isFavourite
            entry.hasPlace = saved.place != nil
            entry.placeName = saved.place?.name ?? ""
            entry.latitude = saved.place?.latitude ?? 0
            entry.longitude = saved.place?.longitude ?? 0
            for part in saved.media {
                let media = DiaryMediaRecord(context: context)
                media.id = part.id
                media.kind = part.kind
                media.fileExtension = part.fileExtension
                media.position = Int16(clamping: part.position)
                media.duration = part.duration ?? 0
                media.entry = entry
            }
        }
    }
}
