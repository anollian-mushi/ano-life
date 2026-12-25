import XCTest
@testable import AnoCore

final class BooksTests: XCTestCase {
    func testTouchingMarks() {
        let line = BookMark(kind: .pen, page: 0, shape: [0.2, 0.5, 0.8, 0.5])
        XCTAssertTrue(line.isTouched(x: 0.5, y: 0.51, reach: 0.02, ratio: 1.4))
        XCTAssertFalse(line.isTouched(x: 0.5, y: 0.55, reach: 0.02, ratio: 1.4))
        XCTAssertFalse(line.isTouched(x: 0.9, y: 0.5, reach: 0.02, ratio: 1.4), "Past its end")
        XCTAssertTrue(BookMark(kind: .marker, page: 0, shape: [0.3, 0.3]).isTouched(x: 0.31, y: 0.3, reach: 0.01, ratio: 1.4), "A dot")
        let text = BookMark(kind: .highlight, page: 0, shape: [0.1, 0.8, 0.5, 0.02, 0.1, 0.77, 0.3, 0.02])
        XCTAssertTrue(text.isTouched(x: 0.2, y: 0.78, reach: 0, ratio: 1.4))
        XCTAssertFalse(text.isTouched(x: 0.5, y: 0.78, reach: 0, ratio: 1.4), "The second line is shorter")
        XCTAssertFalse(BookMark(kind: .bookmark, page: 0).isTouched(x: 0, y: 0, reach: 1, ratio: 1))
    }

    func testFindingWords() {
        let text = "Cells need energy.\nEvery cell makes it again. Café and cafe."
        XCTAssertEqual(Books.find("CELL", in: text).map(\.range.location), [0, 25])
        XCTAssertEqual(Books.find("café", in: text).count, 2)
        XCTAssertEqual(Books.find("  ", in: text), [])
        XCTAssertEqual(Books.find("e", in: text, limit: 3).count, 3)
        let long = String(repeating: "word ", count: 50) + "needle " + String(repeating: "word ", count: 50)
        let snippet = Books.find("needle", in: long)[0].snippet
        XCTAssertTrue(snippet.hasPrefix("…") && snippet.hasSuffix("…") && snippet.contains("needle") && snippet.count < 120)
    }

    func testTitlesProgressAndSummary() {
        XCTAssertEqual(Books.title(fromFile: "Biology_chapter  3.PDF"), "Biology chapter 3")
        XCTAssertEqual(Books.title(fromFile: ".pdf"), "PDF")
        XCTAssertEqual([Books.progress(page: 0, of: 5), Books.progress(page: 4, of: 5), Books.progress(page: 0, of: 1), Books.progress(page: 0, of: 0)], [0, 1, 1, 0])
        let marks = [BookMark(kind: .highlight, page: 4, shape: [0, 0.2, 1, 0.1], text: "Last"), BookMark(kind: .pen, page: 1, shape: [0, 0]),
                     BookMark(kind: .highlight, page: 4, shape: [0, 0.9, 1, 0.1], text: "Higher on the page", note: "Mine")]
        XCTAssertEqual(Books.summary(marks), "“Higher on the page”\nMine\nPage 5\n\n“Last”\nPage 5")
    }

    func testBackup() throws {
        func document(_ mark: BackupDocument.Library.Mark) throws -> BackupDocument {
            var result = BackupDocument(createdAt: Date(), appVersion: "1", settings: .init(displayName: "", appearance: "system"), tasks: [])
            result.library.books = [.init(id: UUID(), title: "Book", addedAt: nil, openedAt: nil, page: 3, pageCount: 9, marks: [mark])]
            return try BackupDocument.decode(result.encoded())
        }
        var mark = BackupDocument.Library.Mark(id: UUID(), kind: "highlight", page: 2, color: 1, shape: BookMark.rounded([0.123456, 0.2, 0.3, 0.1]), text: "t", note: "n", createdAt: nil)
        XCTAssertEqual(try document(mark).library.books[0].marks, [mark])
        XCTAssertEqual(mark.shape[0], 0.1235)
        mark.shape = [0.1, 0.2, 0.3]
        XCTAssertThrowsError(try document(mark))
        (mark.shape, mark.kind) = ([0.1, 0.2], "pen")
        XCTAssertNoThrow(try document(mark))
        mark.shape = [0.1, 900]
        XCTAssertThrowsError(try document(mark))
        (mark.shape, mark.kind) = ([], "painting")
        XCTAssertThrowsError(try document(mark))
    }
}
