import AnoCore
import CoreData

/// One of the user's PDFs. The file itself is in `DiaryFiles.books`, not in the database.
@objc(BookRecord)
final class BookRecord: NSManagedObject, Identifiable {
    @NSManaged var id: UUID?
    @NSManaged var title: String
    @NSManaged var addedAt: Date?
    @NSManaged var openedAt: Date?
    /// Where the user stopped, counted from zero.
    @NSManaged var page: Int32
    @NSManaged var pageCount: Int32
    @NSManaged var marks: Set<BookMarkRecord>?

    @nonobjc class func fetchRequest() -> NSFetchRequest<BookRecord> { NSFetchRequest(entityName: "BookRecord") }

    var fileName: String? { id.map(Books.fileName) }
    var progress: Double { Books.progress(page: Int(page), of: Int(pageCount)) }
    var allMarks: [BookMark] { (marks ?? []).sorted { ($0.createdAt ?? .distantPast, $0.id?.uuidString ?? "") < ($1.createdAt ?? .distantPast, $1.id?.uuidString ?? "") }.compactMap(\.mark) }
}

/// A `BookMark`.
@objc(BookMarkRecord)
final class BookMarkRecord: NSManagedObject {
    @NSManaged var id: UUID?
    @NSManaged var kind: String
    @NSManaged var page: Int32
    @NSManaged var color: Int16
    /// The positions as JSON.
    @NSManaged var shape: Data?
    @NSManaged var text: String
    @NSManaged var note: String
    @NSManaged var createdAt: Date?
    @NSManaged var book: BookRecord?

    @nonobjc class func fetchRequest() -> NSFetchRequest<BookMarkRecord> { NSFetchRequest(entityName: "BookMarkRecord") }

    var points: [Double] { shape.flatMap { try? JSONDecoder().decode([Double].self, from: $0) } ?? [] }

    var mark: BookMark? {
        guard let id, let kind = BookMark.Kind(rawValue: kind) else { return nil }
        return BookMark(id: id, kind: kind, page: Int(page), color: Int(color), shape: points, text: text, note: note)
    }

    func fill(_ mark: BookMark, createdAt: Date?) {
        (id, kind, page, color) = (mark.id, mark.kind.rawValue, Int32(clamping: mark.page), Int16(clamping: mark.color))
        (text, note, self.createdAt) = (mark.text, mark.note, createdAt)
        shape = try? JSONEncoder().encode(BookMark.rounded(mark.shape))
    }
}
