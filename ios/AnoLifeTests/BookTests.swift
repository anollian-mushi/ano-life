import AnoCore
import CoreData
import PDFKit
import XCTest
@testable import AnoLife

@MainActor
final class BookTests: XCTestCase {
    private var directory: URL!
    private var controller: PersistenceController!
    private var files: DiaryFiles { DiaryFiles(directory: directory.appending(path: "books")) }
    private var store: BookStore { BookStore(context: controller.container.viewContext, files: files) }

    override func setUp() async throws {
        directory = URL.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        controller = try PersistenceController(location: .inMemory)
    }

    override func tearDown() async throws { try FileManager.default.removeItem(at: directory) }

    private func makePDF(_ name: String, pages: Int = 3, password: String? = nil) throws -> URL {
        let url = directory.appending(path: name)
        let data = UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 300, height: 400)).pdfData { pdf in
            for number in 1...pages {
                pdf.beginPage()
                "Page \(number) about living cells".draw(at: CGPoint(x: 30, y: 50), withAttributes: [.font: UIFont.systemFont(ofSize: 18)])
            }
        }
        if let password {
            XCTAssertTrue(try XCTUnwrap(PDFDocument(data: data)).write(to: url, withOptions: [.userPasswordOption: password, .ownerPasswordOption: password]))
        } else {
            try data.write(to: url)
        }
        return url
    }

    private func add(_ name: String = "One.pdf") throws -> BookRecord {
        let copy = try BookStore.copy(makePDF(name), to: files)
        return try store.add(copy.id, title: Books.title(fromFile: name), pages: copy.pages)
    }

    func testAddingAndDeleting() throws {
        let book = try add(), name = try XCTUnwrap(book.fileName)
        XCTAssertEqual([book.title, "\(book.pageCount)"], ["One", "3"])
        XCTAssertTrue(files.has(name))
        XCTAssertTrue(FileManager.default.fileExists(atPath: directory.appending(path: "One.pdf").path), "The original stays")
        try store.delete(book)
        XCTAssertFalse(files.has(name))
        XCTAssertEqual(try controller.container.viewContext.count(for: BookMarkRecord.fetchRequest()), 0)
    }

    func testTheFirstPageIsTheCover() async throws {
        let book = try add(), file = files.url(try XCTUnwrap(book.fileName))
        let loaded = await BookCovers.image(file), cover = try XCTUnwrap(loaded)
        XCTAssertEqual(cover.size.width / cover.size.height, 0.75, accuracy: 0.02, "The shape of the page")
        XCTAssertNotNil(BookCovers.inMemory(file))
        let missing = await BookCovers.image(directory.appending(path: "nothing.pdf"))
        XCTAssertNil(missing)
    }

    func testRefusesWhatCannotBeRead() throws {
        let text = directory.appending(path: "no.pdf")
        try Data("not a pdf".utf8).write(to: text)
        XCTAssertThrowsError(try BookStore.copy(text, to: files)) { XCTAssertEqual($0 as? BookStore.BookError, .unreadable) }
        XCTAssertThrowsError(try BookStore.copy(makePDF("locked.pdf", password: "secret"), to: files)) { XCTAssertEqual($0 as? BookStore.BookError, .locked) }
        XCTAssertEqual((try? FileManager.default.contentsOfDirectory(atPath: files.directory.path)) ?? [], [], "Nothing is left behind")
    }

    func testMarks() throws {
        let book = try add(), mark = BookMark(kind: .highlight, page: 1, shape: [0.1, 0.8, 0.5, 0.05], text: "living cells")
        try store.add([mark, BookMark(kind: .pen, page: 0, shape: [0.1, 0.1, 0.4, 0.4])], to: book)
        XCTAssertEqual(book.allMarks.count, 2)
        try store.update(mark.id, in: book, color: 2, note: " Exam ")
        let changed = try XCTUnwrap(book.allMarks.first { $0.id == mark.id })
        XCTAssertEqual([changed.note, "\(changed.color)"], ["Exam", "2"])
        XCTAssertEqual(changed.shape, mark.shape)

        try store.toggleBookmark(2, in: book)
        XCTAssertEqual(book.allMarks.filter { $0.kind == .bookmark }.map(\.page), [2])
        try store.toggleBookmark(2, in: book)
        XCTAssertFalse(book.allMarks.contains { $0.kind == .bookmark })

        let note = try store.makeNote(of: book)
        XCTAssertEqual([note.title, note.body], ["One", "“living cells”\nExam\nPage 2"])
        try store.remove([mark.id], from: book)
        XCTAssertEqual(book.allMarks.map(\.kind), [.pen])
    }

    func testSelectedWordsBecomeAHighlight() throws {
        let book = try add(), reader = BookController(file: files.url(try XCTUnwrap(book.fileName)), page: 0), view = PDFView(frame: CGRect(x: 0, y: 0, width: 300, height: 400))
        view.document = reader.document
        reader.attach(view)
        let page = try XCTUnwrap(reader.document?.page(at: 1)), text = try XCTUnwrap(page.string) as NSString
        view.setCurrentSelection(page.selection(for: text.range(of: "living cells")), animate: false)
        let mark = try XCTUnwrap(reader.marksFromSelection(color: 1).first)
        XCTAssertEqual([mark.text, "\(mark.page)", "\(mark.color)"], ["living cells", "1", "1"])
        XCTAssertEqual(mark.shape.count, 4)
        XCTAssertEqual(mark.shape[1], 0.85, accuracy: 0.05, "Near the top, counted from the bottom")
    }

    func testTheMediaBackupHoldsPDFsToo() throws {
        let book = try add(), name = try XCTUnwrap(book.fileName), diary = DiaryFiles(directory: directory.appending(path: "diary")), folder = directory.appending(path: "backup")
        try diary.write(Data([1, 2, 3]), as: "photo.jpg")
        let sets = [MediaSet(files: diary, names: ["photo.jpg"]), MediaSet(files: files, names: [name])], original = try Data(contentsOf: files.url(name))
        func save() throws -> MediaBackup.Result { try MediaSet.each(sets, { _ in }) { try $0.save($1, to: folder, password: "a long password", progress: $2) } }
        XCTAssertEqual(try save(), .init(copied: 2, alreadyThere: 0, missing: 0))
        XCTAssertEqual(try save(), .init(copied: 0, alreadyThere: 2, missing: 0))
        files.remove([name])
        XCTAssertEqual(sets.map(\.missing), [0, 1])
        XCTAssertEqual(try MediaSet.each(sets, { _ in }) { try $0.restore($1, from: folder, password: "a long password", progress: $2) }, .init(copied: 1, alreadyThere: 1, missing: 0))
        XCTAssertEqual(try Data(contentsOf: files.url(name)), original)
    }
}
