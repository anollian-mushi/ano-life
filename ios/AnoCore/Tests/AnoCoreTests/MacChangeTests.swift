import XCTest
@testable import AnoCore

final class MacChangeTests: XCTestCase {
    private func change(_ edit: (inout [String: Any]) -> Void = { _ in }) throws -> Data {
        var json: [String: Any] = ["format": MacChange.formatIdentifier, "version": 1, "id": UUID().uuidString, "at": 10.0, "seen": 5.0,
                                   "tick": ["task": UUID().uuidString, "isDone": true]]
        edit(&json)
        return try JSONSerialization.data(withJSONObject: json)
    }

    private func assertRefused(_ data: Data, _ expected: BackupDocument.ReadError, line: UInt = #line) {
        XCTAssertThrowsError(try MacChange.decode(data), line: line) { XCTAssertEqual($0 as? BackupDocument.ReadError, expected, line: line) }
    }

    /// `changes.json` is what the real page wrote in its own test.
    func testReadsWhatThePageWrites() throws {
        let file = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../../../../mac/tests/changes.json")
        let written = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? [String: Any])
        let changes = try XCTUnwrap(written["plain"] as? [Any]).map { try MacChange.decode(JSONSerialization.data(withJSONObject: $0)) }
        XCTAssertEqual(changes.count, 8)
        XCTAssertEqual(changes.compactMap(\.task).first.flatMap { RecurrenceRule(storedValue: $0.recurrence) }, RecurrenceRule(frequency: .monthly, anchorDay: 31))
        XCTAssertEqual(changes.compactMap(\.transaction).compactMap { Decimal(storedText: $0.amount) }.sorted(), [Decimal(string: "12500.5")!, 80_000])
        XCTAssertEqual(changes.compactMap(\.note).count, 2)
        XCTAssertEqual(changes.compactMap(\.entry).first?.mood, 4)
    }

    func testRefusesWhatItDoesNotKnow() throws {
        XCTAssertNoThrow(try MacChange.decode(change()))
        assertRefused(Data("{}".utf8), .notABackup)
        assertRefused(try change { $0["format"] = "something" }, .notABackup)
        assertRefused(try change { $0["version"] = 2 }, .newerVersion(2))
        assertRefused(try change { $0["tick"] = nil }, .damaged)
        assertRefused(try change { $0["seen"] = nil }, .damaged)
        assertRefused(Data(count: MacChange.maximumFileSize + 1), .tooLarge)
    }
}
