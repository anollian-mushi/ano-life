import AnoCore
import CoreData
import SQLite3
import XCTest
@testable import AnoLife

final class DiscoverStoreTests: XCTestCase {
    private var controller: PersistenceController!
    private var directory: URL!
    private var context: NSManagedObjectContext { controller.container.viewContext }

    override func setUpWithError() throws {
        controller = try PersistenceController(location: .inMemory)
        directory = URL.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws { try FileManager.default.removeItem(at: directory) }

    func testBundledPacksAreCompleteAndClean() {
        XCTAssertEqual(Set(DiscoverStore.packs.map(\.id)), ["finance", "history", "faith", "technology", "english"])
        for pack in DiscoverStore.packs {
            XCTAssertEqual(pack.problems, [], pack.title)
            XCTAssertGreaterThanOrEqual(pack.cards.count, 30, pack.title)
        }
    }

    func testAddingAPackTwiceKeepsWhatWasLearned() throws {
        let store = DiscoverStore(context: context)
        let pack = try XCTUnwrap(DiscoverStore.packs.first)
        try store.add(pack, perDay: 10)
        XCTAssertTrue(store.isAdded(pack))
        let cards = try context.fetch(CardRecord.fetchRequest())
        XCTAssertEqual(cards.count, pack.cards.count)
        XCTAssertEqual(cards.filter { $0.isDue(on: Date()) }.count, 10)

        let card = cards[0]
        card.front = "Edited"
        try MindStore(context: context).review(card, rating: .good, maximumInterval: 365)
        context.delete(cards[1])
        try context.save()
        try store.add(pack, perDay: 10)
        XCTAssertEqual(try context.count(for: CardRecord.fetchRequest()), pack.cards.count)
        XCTAssertEqual(card.front, "Edited")
        XCTAssertEqual(card.streak, 1)
        XCTAssertEqual(try context.count(for: QuizRecord.fetchRequest()), 1)
        XCTAssertEqual(try context.count(for: SubjectRecord.fetchRequest()), 1)
    }

    func testImportedCardsAreNotRepeated() throws {
        let store = DiscoverStore(context: context)
        let cards = [DeckImport.Card(front: "a", back: "1"), .init(front: "b", back: "2"), .init(front: "a", back: "3")]
        XCTAssertEqual(try store.add(cards, named: "Deck", perDay: 1), 2)
        XCTAssertEqual(try store.add(cards, named: "deck", perDay: 1), 0)
        XCTAssertEqual(try context.count(for: SubjectRecord.fetchRequest()), 1)
    }

    func testReadsTextDeck() throws {
        let file = directory.appending(path: "deck.txt")
        try Data("q\ta\n".utf8).write(to: file)
        XCTAssertEqual(try DiscoverStore.cards(in: file), [.init(front: "q", back: "a")])
    }

    /// Builds a real Anki package: a compressed SQLite file inside a ZIP archive.
    func testReadsAnkiPackage() throws {
        let database = directory.appending(path: "collection.anki2")
        var connection: OpaquePointer?
        XCTAssertEqual(sqlite3_open(database.path, &connection), SQLITE_OK)
        let sql = "CREATE TABLE notes (id INTEGER PRIMARY KEY, flds TEXT); INSERT INTO notes (flds) VALUES ('<b>Q</b>' || char(31) || 'A'), ('{{c1::Dodoma}} is a city' || char(31));"
        XCTAssertEqual(sqlite3_exec(connection, sql, nil, nil, nil), SQLITE_OK)
        sqlite3_close(connection)

        let package = directory.appending(path: "deck.apkg")
        try Self.zip([("collection.anki2", Data(contentsOf: database))]).write(to: package)
        XCTAssertEqual(try DiscoverStore.cards(in: package), [.init(front: "Q", back: "A"), .init(front: "[…] is a city", back: "Dodoma is a city")])

        try Self.zip([("collection.anki2", Data(contentsOf: database)), ("collection.anki21b", Data([1]))]).write(to: package)
        XCTAssertThrowsError(try DiscoverStore.cards(in: package)) {
            guard case DiscoverStore.DeckError.needsOlderFormat = $0 else { return XCTFail("\($0)") }
        }
        try Self.zip([("collection.anki2", Data("not a database".utf8))]).write(to: package)
        XCTAssertThrowsError(try DiscoverStore.cards(in: package))
        try Data("junk".utf8).write(to: package)
        XCTAssertThrowsError(try DiscoverStore.cards(in: package))
    }

    func testServiceErrors() async throws {
        let url = try XCTUnwrap(URL(string: "https://example.com"))
        func service(_ status: Int) -> WebService {
            WebService(load: { _ in (Data("{}".utf8), HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: nil)!) })
        }
        let data = try await service(200).get(url)
        XCTAssertEqual(data, Data("{}".utf8))
        do {
            _ = try await service(429).get(url)
            XCTFail("No error")
        } catch { XCTAssertTrue(error.discoverMessage.contains("Wait")) }
        do {
            _ = try await WebService(load: { _ in throw URLError(.notConnectedToInternet) }).get(url)
            XCTFail("No error")
        } catch { XCTAssertTrue(error.discoverMessage.contains("internet")) }
    }

    private static func zip(_ files: [(String, Data)]) throws -> Data {
        /// Little-endian numbers, each as (value, bytes).
        func numbers(_ values: [(Int, Int)]) -> Data {
            var data = Data()
            for (value, count) in values {
                for index in 0..<count { data.append(UInt8(truncatingIfNeeded: value >> (8 * index))) }
            }
            return data
        }
        var local = Data(), central = Data()
        for (name, content) in files {
            let packed = try (content as NSData).compressed(using: .zlib) as Data
            // Checksum, both sizes, length of the name, no extra field.
            let sizes = numbers([(0, 4), (packed.count, 4), (content.count, 4), (name.utf8.count, 2), (0, 2)])
            central.append(numbers([(0x0201_4b50, 4), (20, 2), (20, 2), (0, 2), (8, 2), (0, 4)]))
            central.append(sizes)
            central.append(numbers([(0, 8), (0, 2), (local.count, 4)]))
            central.append(Data(name.utf8))
            local.append(numbers([(0x0403_4b50, 4), (20, 2), (0, 2), (8, 2), (0, 4)]))
            local.append(sizes)
            local.append(Data(name.utf8))
            local.append(packed)
        }
        let end = numbers([(0x0605_4b50, 4), (0, 4), (files.count, 2), (files.count, 2), (central.count, 4), (local.count, 4), (0, 2)])
        local.append(central)
        local.append(end)
        return local
    }
}
