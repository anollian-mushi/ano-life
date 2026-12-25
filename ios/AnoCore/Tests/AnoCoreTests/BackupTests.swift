import Foundation
import XCTest
@testable import AnoCore

final class BackupTests: XCTestCase {
    private func sample(tasks: [BackupDocument.Task]? = nil) -> BackupDocument {
        let task = BackupDocument.Task(
            id: UUID(), title: "Soma \"kitabu\" 📖", notes: "line 1\nline 2", priority: 2, isCompleted: true,
            dueDate: Date(timeIntervalSinceReferenceDate: 800_000_000.123456789),
            reminderAt: Date(timeIntervalSinceReferenceDate: 800_000_001),
            completedAt: Date(timeIntervalSinceReferenceDate: 1.0 / 3.0), createdAt: Date(), updatedAt: nil,
            category: "Home", recurrence: "monthly/1/31", nextOccurrenceID: UUID())
        let activity = BackupDocument.Activity(
            id: UUID(), title: "a", notes: "", category: "", priority: 1, start: Date(timeIntervalSinceReferenceDate: 5),
            end: Date(timeIntervalSinceReferenceDate: 9), reminderMinutes: 10, isCompleted: false, completedAt: nil, createdAt: nil, updatedAt: nil)
        let goal = BackupDocument.Goal(
            id: UUID(), title: "g", notes: "", category: "", targetDate: nil, remindsOnTargetDate: false, completedAt: nil,
            createdAt: nil, updatedAt: nil, milestones: [.init(id: UUID(), title: "m", position: 0, completedAt: Date())])
        var money = BackupDocument.Money()
        money.transactions = [.init(id: UUID(), kind: "expense", amount: "0.10", currency: "TZS", category: "Food", notes: "", date: Date(), createdAt: nil)]
        money.repeating = [.init(id: UUID(), kind: "expense", amount: "5", currency: "USD", category: "", notes: "", rule: "monthly/1/31", nextDate: Date(), reminds: true)]
        money.savings = [.init(id: UUID(), title: "s", target: "9", currency: "EUR", targetDate: nil, createdAt: nil,
                               contributions: [.init(id: UUID(), amount: "-1.5", date: Date())])]
        money.loans = [.init(id: UUID(), direction: "lent", person: "A", amount: "100", currency: "TZS", startedAt: Date(), dueAt: nil, settledAt: nil,
                             interestKind: "flat", interestPercent: "5", remindDaysBefore: 2, affectsBalance: true, notes: "",
                             repayments: [.init(id: UUID(), amount: "10", date: Date())])]
        var mind = BackupDocument.Mind()
        let subject = UUID(), note = UUID()
        mind.subjects = [.init(id: subject, title: "s", notes: "", createdAt: nil, objectives: [.init(id: UUID(), title: "o", position: 0, completedAt: Date())],
                               sessions: [.init(id: UUID(), startedAt: Date(), minutes: 5, notes: "")])]
        mind.notes = [.init(id: note, title: "n", body: "b", category: "", tags: "a, b", isFavourite: true, createdAt: nil, updatedAt: nil,
                            subject: subject, related: [note], attachments: [.init(id: UUID(), name: "f.bin", data: Data([0, 255]))])]
        var cinema = BackupDocument.Cinema()
        let movie = UUID(), candidate = UUID()
        cinema.movies = [.init(id: movie, tmdbID: 5, title: "Five", year: 1999, addedAt: Date(), isWatchlisted: true, isFavourite: false, stars: 4,
                               review: "r", viewings: [.init(id: UUID(), date: Date())])]
        cinema.collections = [.init(id: UUID(), title: "c", createdAt: nil, movies: [movie])]
        cinema.nights = [.init(id: UUID(), title: "n", date: Date(), reminds: true, createdAt: nil, winner: candidate,
                               candidates: [.init(id: candidate, movie: movie, votes: 2)])]
        var faith = BackupDocument.Faith()
        faith.entries = [.init(id: UUID(), kind: "intention", title: "t", text: "x", source: "", date: Date(), completedAt: Date())]
        faith.practices = [.init(id: UUID(), title: "p", weekdays: 3, reminderMinute: 1439, createdAt: nil, doneDays: [Date()])]
        var diary = BackupDocument.Diary()
        diary.entries = [.init(id: UUID(), date: Date(), text: "t", prompt: "p", mood: 5, isFavourite: true, place: .init(name: "Dodoma", latitude: -6.2, longitude: 35.7),
                               media: [.init(id: UUID(), kind: "photo", fileExtension: "jpg", position: 0, duration: nil)])]
        return BackupDocument(createdAt: Date(), appVersion: "0.1.0",
                              settings: .init(displayName: "Sam", appearance: "dark", dashboard: "tasks,-goals"), tasks: tasks ?? [task],
                              activities: [activity], goals: [goal], money: money, mind: mind, cinema: cinema, faith: faith, diary: diary)
    }

    private func edited(_ change: (inout [String: Any]) -> Void) throws -> Data {
        var json = try XCTUnwrap(JSONSerialization.jsonObject(with: sample().encoded()) as? [String: Any])
        change(&json)
        return try JSONSerialization.data(withJSONObject: json)
    }

    private func assertDecode(_ data: Data, throws expected: BackupDocument.ReadError, line: UInt = #line) {
        XCTAssertThrowsError(try BackupDocument.decode(data), line: line) {
            XCTAssertEqual($0 as? BackupDocument.ReadError, expected, line: line)
        }
    }

    func testRoundTripIsExact() throws {
        let original = sample()
        XCTAssertEqual(try BackupDocument.decode(original.encoded()), original)
    }

    func testEmptyBackupIsValid() throws {
        XCTAssertEqual(try BackupDocument.decode(sample(tasks: []).encoded()).tasks, [])
    }

    func testRejectsOtherFiles() throws {
        assertDecode(Data(), throws: .notABackup)
        assertDecode(Data("hello".utf8), throws: .notABackup)
        assertDecode(try edited { $0["format"] = "other" }, throws: .notABackup)
    }

    func testRejectsTruncatedFile() throws {
        let data = try sample().encoded()
        assertDecode(data.prefix(data.count - 20), throws: .notABackup)
    }

    func testRejectsNewerVersionEvenIfItsContentsAreUnknown() throws {
        assertDecode(try edited { $0["version"] = 99; $0["tasks"] = "changed" }, throws: .newerVersion(99))
    }

    func testRejectsMissingOrInvalidContents() throws {
        assertDecode(try edited { $0["tasks"] = nil }, throws: .damaged)
        assertDecode(try edited { $0["version"] = 0 }, throws: .damaged)
        assertDecode(try edited { $0["goals"] = nil }, throws: .damaged)
        var document = sample()
        document.activities[0].end = document.activities[0].start.addingTimeInterval(-1)
        assertDecode(try document.encoded(), throws: .damaged)
        var task = sample().tasks[0]
        assertDecode(try sample(tasks: [task, task]).encoded(), throws: .damaged)
        document = sample()
        document.cinema.movies[0].stars = 6
        assertDecode(try document.encoded(), throws: .damaged)
        document = sample()
        document.cinema.nights[0].winner = UUID()
        assertDecode(try document.encoded(), throws: .damaged)
        document = sample()
        document.faith.practices[0].weekdays = 0
        assertDecode(try document.encoded(), throws: .damaged)
        document = sample()
        document.faith.entries[0].kind = "other"
        assertDecode(try document.encoded(), throws: .damaged)
        for wrong in ["../x", "", "jp/g", "a.b", "toolongname"] {
            document = sample()
            document.diary.entries[0].media[0].fileExtension = wrong
            assertDecode(try document.encoded(), throws: .damaged)
        }
        document = sample()
        document.diary.entries[0].mood = 6
        assertDecode(try document.encoded(), throws: .damaged)
        var show = BackupDocument.Cinema.Movie(id: UUID(), tmdbID: -5, title: "Show", year: nil, addedAt: nil, isWatchlisted: false, isFavourite: false, stars: nil,
                                               review: "", viewings: [], episodes: [.init(season: 1, number: 1, date: nil, stars: 5, note: "Good")])
        document = sample()
        document.cinema.movies.append(show)
        XCTAssertEqual(try BackupDocument.decode(document.encoded()).cinema.movies.last?.episodes, show.episodes)
        show.episodes?[0].stars = 6
        document.cinema.movies[document.cinema.movies.count - 1] = show
        assertDecode(try document.encoded(), throws: .damaged)
        XCTAssertEqual(try BackupDocument.decode(edited { $0["version"] = 8; $0["diary"] = nil }).diary, .init(), "A 0.8 backup")
        XCTAssertEqual(try BackupDocument.decode(edited { $0["version"] = 7; $0["faith"] = nil }).faith, .init(), "A 0.7 backup")
        task.priority = 7
        assertDecode(try sample(tasks: [task]).encoded(), throws: .damaged)
    }

    /// The exact shape written by AnoLife 0.1.0. It must stay readable forever.
    func testReadsVersion1() throws {
        let file = """
        {"appVersion":"0.1.0","createdAt":800000000.5,"format":"com.anodomino.anolife.backup",
         "settings":{"appearance":"dark","displayName":""},
         "tasks":[{"createdAt":800000000.25,"dueDate":800000100,"id":"00000000-0000-0000-0000-000000000001",
                   "isCompleted":false,"notes":"n","priority":2,"title":"Example","updatedAt":800000000.25}],
         "version":1}
        """
        let document = try BackupDocument.decode(Data(file.utf8))
        XCTAssertEqual(document.tasks.map(\.title), ["Example"])
        XCTAssertNil(document.tasks[0].reminderAt)
        XCTAssertEqual(document.activities, [])
        XCTAssertEqual(document.goals, [])
        XCTAssertEqual(document.money, .init())
        XCTAssertEqual(document.mind, .init())
        XCTAssertEqual(document.settings.appearance, "dark")
    }

    func testReadsVersion5WithoutLoans() throws {
        let data = try edited { json in
            json["version"] = 5
            var money = json["money"] as? [String: Any]
            money?["loans"] = nil
            json["money"] = money
        }
        XCTAssertNil(try BackupDocument.decode(data).money.loans)
    }

    func testRejectsDamagedMoney() throws {
        for change in [{ $0.transactions[0].amount = "12abc" }, { $0.transactions[0].kind = "gift" },
                       { $0.repeating[0].currency = "?" }, { $0.repeating[0].rule = "" },
                       { $0.loans?[0].interestKind = "weekly" }, { $0.loans?[0].amount = "x" }] as [(inout BackupDocument.Money) -> Void] {
            var document = sample()
            change(&document.money)
            assertDecode(try document.encoded(), throws: .damaged)
        }
    }

    func testRejectsLinksToMissingRecords() throws {
        var document = sample()
        document.mind.notes[0].related = [UUID()]
        assertDecode(try document.encoded(), throws: .damaged)
        document = sample()
        document.mind.subjects = []
        assertDecode(try document.encoded(), throws: .damaged)
    }

    func testLockedWrapper() throws {
        XCTAssertNil(try LockedBackup.decode(sample().encoded()))
        let file = LockedBackup(salt: Data(repeating: 1, count: 16), sealed: Data([1]))
        XCTAssertEqual(try LockedBackup.decode(JSONEncoder().encode(file)), file)
        for bad in [LockedBackup(salt: Data(), sealed: Data()), LockedBackup(salt: Data(count: 16), rounds: 1, sealed: Data()),
                    LockedBackup(salt: Data(count: 16), rounds: 2_000_000_000, sealed: Data())] {
            XCTAssertThrowsError(try LockedBackup.decode(JSONEncoder().encode(bad)))
        }
    }

    func testFileName() {
        let date = Date(timeIntervalSince1970: 1_773_156_600) // 2026-03-10 15:30:00 UTC
        XCTAssertEqual(BackupDocument.fileName(date: date, timeZone: TimeZone(identifier: "UTC")!),
                       "AnoLife-Backup-2026-03-10-153000.json")
        XCTAssertEqual(BackupDocument.fileName(prefix: "X", date: date, timeZone: TimeZone(identifier: "Africa/Dar_es_Salaam")!),
                       "X-2026-03-10-183000.json")
    }
}
