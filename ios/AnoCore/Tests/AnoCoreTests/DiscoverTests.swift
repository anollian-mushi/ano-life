import Foundation
import XCTest
@testable import AnoCore

final class StableIDTests: XCTestCase {
    func testStableAndDistinct() {
        XCTAssertEqual(StableID.make("pack/a/card/1"), StableID.make("pack/a/card/1"))
        XCTAssertEqual(Set((0..<5000).map { StableID.make("pack/a/card/\($0)") }).count, 5000)
        XCTAssertEqual(StableID.make("x").uuidString.dropFirst(14).first, "8")
    }

    func testNewCardsAreSpread() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let now = Date(timeIntervalSince1970: 1_773_144_000)
        let days = [0, 9, 10, 25].map { calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: NewCards.dueDate(index: $0, perDay: 10, from: now, calendar: calendar)).day }
        XCTAssertEqual(days, [0, 0, 1, 2])
    }
}

final class OnlineLearningTests: XCTestCase {
    func testTrivia() throws {
        let data = Data(#"{"response_code":0,"results":[{"category":"General%20Knowledge","question":"Who%20said%20%22No%22%3F","correct_answer":"A%20%26%20B","incorrect_answers":["C","D","E"]}]}"#.utf8)
        XCTAssertEqual(try TriviaResponse.questions(from: data), [.init(category: "General Knowledge", question: "Who said \"No\"?", correct: "A & B", incorrect: ["C", "D", "E"])])
        for (code, error) in [(5, TriviaResponse.ServiceError.tooManyRequests), (1, .notEnoughQuestions), (3, .unexpectedAnswer)] {
            XCTAssertThrowsError(try TriviaResponse.questions(from: Data("{\"response_code\":\(code),\"results\":[]}".utf8))) { XCTAssertEqual($0 as? TriviaResponse.ServiceError, error) }
        }
        XCTAssertThrowsError(try TriviaResponse.questions(from: Data("<html>".utf8)))
        XCTAssertTrue(TriviaResponse.url(amount: 500, category: 23).absoluteString.contains("amount=50"))
    }

    func testWikipedia() throws {
        let json = #"{"tfa":{"titles":{"normalized":"Mount Kilimanjaro"},"description":"Volcano","extract":"Text","content_urls":{"mobile":{"page":"https://en.m.wikipedia.org/wiki/K"}}},"onthisday":[{"year":1961,"text":"Event","pages":[{"content_urls":{"desktop":{"page":"https://evil.example/wikipedia.org"}}}]},{"text":"no year"}]}"#
        let day = try XCTUnwrap(WikipediaDay(data: Data(json.utf8)))
        XCTAssertEqual(day.article?.title, "Mount Kilimanjaro")
        XCTAssertEqual(day.events.count, 1)
        XCTAssertNil(day.events[0].url, "only links to Wikipedia are kept")
        XCTAssertNil(WikipediaDay(data: Data("[]".utf8)))
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(identifier: "UTC")!
        XCTAssertTrue(WikipediaDay.url(for: Date(timeIntervalSince1970: 1_773_144_000), calendar: utc).absoluteString.hasSuffix("/2026/03/10"))
    }
}

final class DeckImportTests: XCTestCase {
    func testAnkiNote() {
        XCTAssertEqual(DeckImport.cards(fromAnkiFields: "<b>Capital</b> of&nbsp;Kenya?\u{1f}<div>Nairobi</div>[sound:a.mp3]<img src='x'>\u{1f}\u{1f}Since 1907"),
                       [.init(front: "Capital of Kenya?", back: "Nairobi\n\nSince 1907")])
        XCTAssertEqual(DeckImport.cards(fromAnkiFields: "<img src='map.png'>\u{1f}Kenya"), [], "a picture alone cannot be asked")
        XCTAssertEqual(DeckImport.cards(fromAnkiFields: "only one side"), [])
        XCTAssertEqual(DeckImport.plain("a &lt;b&gt; &amp;amp; c<style>x{}</style>"), "a <b> &amp; c")
    }

    func testCloze() {
        let cards = DeckImport.cards(fromAnkiFields: "{{c1::Dodoma::city}} is the capital of {{c2::Tanzania}}\u{1f}Extra")
        XCTAssertEqual(cards.map(\.front), ["[city] is the capital of Tanzania", "Dodoma is the capital of […]"])
        XCTAssertEqual(cards.first?.back, "Dodoma is the capital of Tanzania\n\nExtra")
    }

    func testText() {
        XCTAssertEqual(DeckImport.cards(fromText: "#separator:tab\r\nq1\ta1\r\nq2\ta2\textra\r\nbroken\r\n"), [.init(front: "q1", back: "a1"), .init(front: "q2", back: "a2")])
        XCTAssertEqual(DeckImport.cards(fromText: "\"a, b\",\"say \"\"hi\"\"\nthere\"\nc,d"), [.init(front: "a, b", back: "say \"hi\"\nthere"), .init(front: "c", back: "d")])
        XCTAssertEqual(DeckImport.cards(fromText: ""), [])
    }

    /// One stored file named "a" with the content "hi".
    private var archive: Data {
        let hex = Array("504b030414000000000000002100ac2a93d8020000000200000001000000616869504b0102140314000000000000002100ac2a93d8020000000200000001000000000000000000000080010000000061504b050600000000010001002f000000210000000000")
        return Data(stride(from: 0, to: hex.count, by: 2).compactMap { UInt8(String(hex[$0...($0 + 1)]), radix: 16) })
    }

    func testZip() throws {
        let zip = try ZipArchive(data: archive)
        XCTAssertEqual(zip.names, ["a"])
        XCTAssertEqual(try zip.file("a", maximumSize: 10) { _, _ in nil }, Data("hi".utf8))
        XCTAssertNil(try zip.file("b", maximumSize: 10) { _, _ in nil })
        XCTAssertThrowsError(try zip.file("a", maximumSize: 1) { _, _ in nil }) { XCTAssertEqual($0 as? ZipArchive.ZipError, .tooLarge) }
        XCTAssertThrowsError(try ZipArchive(data: Data("not a zip file at all, really".utf8)))
    }

    func testDamagedArchivesNeverCrash() {
        let good = [UInt8](archive)
        var generator = SystemRandomNumberGenerator()
        for _ in 0..<20_000 {
            var bytes = good
            for _ in 0..<Int.random(in: 1...6, using: &generator) { bytes[Int.random(in: 0..<bytes.count, using: &generator)] = UInt8.random(in: 0...255, using: &generator) }
            if Bool.random(using: &generator) { bytes.removeLast(Int.random(in: 0..<bytes.count, using: &generator)) }
            guard let zip = try? ZipArchive(data: Data(bytes)) else { continue }
            for name in zip.names { _ = try? zip.file(name, maximumSize: 1000) { data, size in size < 1000 ? Data(count: size) : nil } }
        }
    }
}
