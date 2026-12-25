import AnoCore
import CoreData
import PDFKit

extension DiaryFiles {
    static let books = DiaryFiles(directory: .applicationSupportDirectory.appending(path: "Books", directoryHint: .isDirectory))
}

/// All changes to the user's PDFs and what is marked in them. The PDF files themselves are never changed.
struct BookStore {
    enum BookError: Error {
        case unreadable, locked
    }

    let context: NSManagedObjectContext
    var files = DiaryFiles.books

    /// Copies the file, so the original can be moved or deleted. Waits for iCloud, so call it off the main thread.
    static func copy(_ source: URL, to files: DiaryFiles) throws -> (id: UUID, pages: Int) {
        let scoped = source.startAccessingSecurityScopedResource()
        defer { if scoped { source.stopAccessingSecurityScopedResource() } }
        let part = URL.temporaryDirectory.appending(path: "\(UUID().uuidString).pdf")
        defer { try? FileManager.default.removeItem(at: part) }
        var coordinationError: NSError?, failure: Error?
        NSFileCoordinator().coordinate(readingItemAt: source, options: [], error: &coordinationError) { url in
            do { try FileManager.default.copyItem(at: url, to: part) } catch { failure = error }
        }
        if let error = failure ?? coordinationError { throw error }
        guard let document = PDFDocument(url: part) else { throw BookError.unreadable }
        guard !document.isLocked else { throw BookError.locked }
        guard document.pageCount > 0 else { throw BookError.unreadable }
        let id = UUID()
        try files.move(part, as: Books.fileName(id))
        return (id, document.pageCount)
    }

    @discardableResult
    func add(_ id: UUID, title: String, pages: Int) throws -> BookRecord {
        let book = BookRecord(context: context)
        (book.id, book.title, book.pageCount, book.addedAt) = (id, title, Int32(clamping: pages), Date())
        try context.saveOrRollback()
        return book
    }

    func rename(_ book: BookRecord, to title: String) throws {
        book.title = try GoalDraft(title: title).validated().title
        try context.saveOrRollback()
    }

    func delete(_ book: BookRecord) throws {
        let name = book.fileName
        context.delete(book)
        try context.saveOrRollback()
        // Only once the database no longer mentions it.
        if let name { files.remove([name]) }
    }

    func setPage(_ page: Int, of book: BookRecord) throws {
        (book.page, book.openedAt) = (Int32(clamping: page), Date())
        try context.saveOrRollback()
    }

    func add(_ marks: [BookMark], to book: BookRecord) throws {
        for mark in marks {
            let record = BookMarkRecord(context: context)
            record.fill(mark, createdAt: Date())
            record.book = book
        }
        try context.saveOrRollback()
    }

    private func records(_ ids: [UUID], in book: BookRecord) -> [BookMarkRecord] { (book.marks ?? []).filter { $0.id.map(ids.contains) ?? false } }

    func update(_ id: UUID, in book: BookRecord, color: Int, note: String) throws {
        for record in records([id], in: book) { (record.color, record.note) = (Int16(clamping: color), note.trimmingCharacters(in: .whitespacesAndNewlines)) }
        try context.saveOrRollback()
    }

    func remove(_ ids: [UUID], from book: BookRecord) throws {
        for record in records(ids, in: book) {
            record.book = nil
            context.delete(record)
        }
        try context.saveOrRollback()
    }

    func toggleBookmark(_ page: Int, in book: BookRecord) throws {
        let there = book.allMarks.filter { $0.kind == .bookmark && $0.page == page }.map(\.id)
        if there.isEmpty { try add([BookMark(kind: .bookmark, page: page)], to: book) } else { try remove(there, from: book) }
    }

    /// Everything that was marked or written, as a note in AnoMind.
    @discardableResult
    func makeNote(of book: BookRecord) throws -> NoteRecord {
        try MindStore(context: context).save(nil, title: String(book.title.prefix(180)), body: Books.summary(book.allMarks), category: "Books", tags: "", subject: nil, related: [])
    }
}

extension Error {
    var bookMessage: String {
        switch self as? BookStore.BookError {
        case .unreadable: "This file can't be opened as a PDF."
        case .locked: "This PDF is locked with a password. Save a copy without the password first, then add that one."
        case nil: userMessage
        }
    }
}

extension BackupService {
    func makeLibrary() throws -> BackupDocument.Library {
        var library = BackupDocument.Library()
        library.books = try context.fetch(BookRecord.fetchRequest()).compactMap { book in
            guard let id = book.id else { return nil }
            let marks: [BackupDocument.Library.Mark] = (book.marks ?? []).compactMap { record in
                guard let mark = record.mark, BookMark.isValid(mark.shape, for: mark.kind) else { return nil }
                return .init(id: mark.id, kind: mark.kind.rawValue, page: mark.page, color: mark.color, shape: mark.shape, text: mark.text, note: mark.note, createdAt: record.createdAt)
            }.sorted { $0.id.uuidString < $1.id.uuidString }
            return .init(id: id, title: book.title, addedAt: book.addedAt, openedAt: book.openedAt, page: Int(book.page), pageCount: Int(book.pageCount), marks: marks)
        }.sorted { $0.id.uuidString < $1.id.uuidString }
        return library
    }

    /// Deletes and inserts without saving; the caller saves everything at once. The files are left alone: undoing the
    /// restore needs those of the books it replaced.
    func replaceLibrary(with library: BackupDocument.Library) throws {
        for item in try context.fetch(BookRecord.fetchRequest()) { context.delete(item) }
        for saved in library.books {
            let book = BookRecord(context: context)
            (book.id, book.title, book.addedAt, book.openedAt) = (saved.id, saved.title, saved.addedAt, saved.openedAt)
            (book.page, book.pageCount) = (Int32(clamping: saved.page), Int32(clamping: saved.pageCount))
            for part in saved.marks {
                let record = BookMarkRecord(context: context)
                record.fill(BookMark(id: part.id, kind: BookMark.Kind(rawValue: part.kind) ?? .highlight, page: part.page, color: part.color, shape: part.shape, text: part.text, note: part.note),
                            createdAt: part.createdAt)
                record.book = book
            }
        }
    }
}
