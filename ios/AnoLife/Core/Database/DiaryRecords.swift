import AnoCore
import CoreData

@objc(DiaryEntryRecord)
final class DiaryEntryRecord: NSManagedObject, Identifiable {
    @NSManaged var id: UUID?
    @NSManaged var date: Date?
    @NSManaged var text: String
    /// The question it answers, if any.
    @NSManaged var prompt: String
    /// A `DiaryMood`; zero without one.
    @NSManaged var mood: Int16
    @NSManaged var isFavourite: Bool
    @NSManaged var hasPlace: Bool
    @NSManaged var placeName: String
    @NSManaged var latitude: Double
    @NSManaged var longitude: Double
    @NSManaged var media: Set<DiaryMediaRecord>?

    @nonobjc class func fetchRequest() -> NSFetchRequest<DiaryEntryRecord> { NSFetchRequest(entityName: "DiaryEntryRecord") }

    var ordered: [DiaryMediaRecord] { (media ?? []).sorted { ($0.position, $0.id?.uuidString ?? "") < ($1.position, $1.id?.uuidString ?? "") } }
}

/// A photo, video or voice note. The file itself is in `DiaryFiles`, not in the database.
@objc(DiaryMediaRecord)
final class DiaryMediaRecord: NSManagedObject, Identifiable {
    @NSManaged var id: UUID?
    @NSManaged var kind: String
    @NSManaged var fileExtension: String
    @NSManaged var position: Int16
    /// Seconds; zero for photos.
    @NSManaged var duration: Double
    @NSManaged var entry: DiaryEntryRecord?

    @nonobjc class func fetchRequest() -> NSFetchRequest<DiaryMediaRecord> { NSFetchRequest(entityName: "DiaryMediaRecord") }

    var fileName: String? { id.map { DiaryFile.name($0, fileExtension) } }
}
