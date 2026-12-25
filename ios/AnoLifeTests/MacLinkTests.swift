import AnoCore
import CoreData
import XCTest
@testable import AnoLife

@MainActor
final class MacLinkTests: XCTestCase {
    private var backups: URL!
    private var defaults: UserDefaults!
    private var suite: String!
    private var controller: PersistenceController!
    private var context: NSManagedObjectContext { controller.container.viewContext }
    private var inbox: MacInbox { MacInbox(context: context, defaults: defaults) }
    private var folder: URL { backups.appending(path: MacLink.folderName) }

    override func setUp() async throws {
        backups = URL.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: backups.appending(path: MacLink.folderName), withIntermediateDirectories: true)
        suite = "test-\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suite)
        controller = try PersistenceController(location: .inMemory)
    }

    override func tearDown() async throws {
        defaults.removePersistentDomain(forName: suite)
        try FileManager.default.removeItem(at: backups)
    }

    /// What the real page wrote in its own test, see `mac/tests/test.mjs`.
    private func fromThePage() throws -> (plain: [Data], locked: Data, password: String) {
        let file = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appending(path: "../../mac/tests/changes.json").standardizedFileURL
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? [String: Any])
        return (try XCTUnwrap(json["plain"] as? [Any]).map { try JSONSerialization.data(withJSONObject: $0) },
                try JSONSerialization.data(withJSONObject: XCTUnwrap(json["locked"])), try XCTUnwrap(json["password"] as? String))
    }

    private func put(_ data: Data, _ name: String) throws { try data.write(to: folder.appending(path: name)) }
    private func files() throws -> [String] { try FileManager.default.contentsOfDirectory(atPath: folder.path).sorted() }
    private func all<Record: NSManagedObject>(_ request: NSFetchRequest<Record>) throws -> [Record] { try context.fetch(request) }

    private func note(_ id: UUID, _ body: String) -> BackupDocument.Mind.Note {
        .init(id: id, title: "Garden", body: body, category: "", tags: "", isFavourite: false, createdAt: nil, updatedAt: nil, subject: nil, related: [], attachments: [])
    }

    func testTakesOverEveryKindOnce() throws {
        let changes = try fromThePage().plain.map(MacChange.decode)
        // The tick and one of the notes are about things this empty phone does not have.
        XCTAssertEqual(try changes.filter { try inbox.take($0) }.count, 7)
        XCTAssertEqual(try changes.filter { try inbox.take($0) }.count, 0)
        // Also when the list of what was taken over is lost.
        defaults.removeObject(forKey: SettingsKey.macChangesTaken)
        for change in changes where change.note == nil { XCTAssertFalse(try inbox.take(change)) }

        let task = try XCTUnwrap(all(TaskRecord.fetchRequest()).first)
        XCTAssertEqual([task.title, task.category], ["Call the plumber", "Home"])
        XCTAssertEqual(task.id, changes.compactMap(\.task).first?.id)
        XCTAssertNotNil(task.reminderAt)
        XCTAssertEqual(task.recurrenceRule?.frequency, .monthly)
        let plan = try XCTUnwrap(all(ActivityRecord.fetchRequest()).first)
        XCTAssertEqual(plan.endAt?.timeIntervalSince(try XCTUnwrap(plan.startAt)), 8.5 * 3600)
        XCTAssertEqual(try all(TransactionRecord.fetchRequest()).map(\.amountText).sorted(), ["12500.5", "80000"])
        XCTAssertEqual(try all(DiaryEntryRecord.fetchRequest()).map(\.text), ["Rain at last"])
        XCTAssertEqual(try all(NoteRecord.fetchRequest()).count, 2)
    }

    func testTheIPhoneWinsWhenBothChangedATask() throws {
        let task = try TaskStore(context: context).create(TaskDraft(title: "Water the garden")), id = try XCTUnwrap(task.id)
        let old = Date(timeIntervalSinceNow: -3600)
        XCTAssertFalse(try inbox.take(MacChange(id: UUID(), at: Date(), seen: old, tick: .init(task: id, isDone: true))))
        XCTAssertFalse(task.isCompleted)
        XCTAssertTrue(try inbox.take(MacChange(id: UUID(), at: Date(), seen: Date(), tick: .init(task: id, isDone: true))))
        XCTAssertTrue(task.isCompleted)
    }

    func testANoteChangedOnBothSidesIsKeptTwice() throws {
        let store = MindStore(context: context), linked = try store.save(nil, title: "Seeds", body: "", category: "", tags: "", subject: nil, related: [])
        let record = try store.save(nil, title: "Garden", body: "phone", category: "", tags: "", subject: nil, related: [linked]), id = try XCTUnwrap(record.id)
        XCTAssertTrue(try inbox.take(MacChange(id: UUID(), at: Date(), seen: Date(), note: note(id, "mac"))))
        XCTAssertEqual(record.body, "mac")
        XCTAssertEqual(record.related, [linked], "Links to other notes stay")
        XCTAssertTrue(try inbox.take(MacChange(id: UUID(), at: Date(), seen: Date(timeIntervalSinceNow: -3600), note: note(id, "older mac"))))
        XCTAssertEqual(record.body, "mac")
        XCTAssertEqual(Set(try all(NoteRecord.fetchRequest()).map(\.title)), ["Seeds", "Garden", "Garden (from your Mac)"])
    }

    func testLockedChangesNeedThePassword() throws {
        let page = try fromThePage()
        try put(page.locked, "Change-1.json")
        try put(page.plain[0], "Change-2.json")
        XCTAssertEqual(try MacLink(password: page.password).look(in: backups).changes.map(\.change.task?.title), ["Secret plan"], "An open file is not accepted when there is a password")
        XCTAssertEqual(try MacLink(password: "another password").look(in: backups).locked, 2)
        let open = try MacLink().look(in: backups)
        XCTAssertEqual([open.changes.count, open.locked], [1, 1])
    }

    func testThePageGetsOneFileThatIsWrittenOnlyWhenSomethingChanged() throws {
        let service = BackupService(context: context, defaults: defaults), link = MacLink(password: "a long password")
        try TaskStore(context: context).create(TaskDraft(title: "One"))
        let first = try XCTUnwrap(link.share(service.makeDocument(), in: backups, last: nil))
        XCTAssertNil(try link.share(service.makeDocument(now: Date(timeIntervalSinceNow: 60)), in: backups, last: first))
        XCTAssertNotNil(try MacLink().share(service.makeDocument(), in: backups, last: first), "Without the password the file must be written again")
        try TaskStore(context: context).create(TaskDraft(title: "Two"))
        XCTAssertNotNil(try link.share(service.makeDocument(), in: backups, last: first))
        XCTAssertEqual(try BackupFile.read(folder.appending(path: MacLink.snapshotName), password: "a long password").tasks.count, 2)
        XCTAssertEqual(try files(), [MacLink.snapshotName])
    }

    func testTheWholeWay() async throws {
        let services = AppServices(context: context, exchange: nil, defaults: defaults, delay: .zero), chosen = BackupFolder(defaults: defaults)
        try chosen.choose(backups)
        for (index, data) in try fromThePage().plain.enumerated() { try put(data, "Change-\(index).json") }
        try put(Data("nonsense".utf8), "Change-9.json")

        await services.syncWithMac(folder: chosen, password: nil)
        XCTAssertEqual(try files().count, 9, "Nothing happens before it is switched on")

        defaults.set(true, forKey: SettingsKey.macLink)
        await services.syncWithMac(folder: chosen, password: nil)
        XCTAssertEqual(services.macNews, "7 things from your Mac")
        XCTAssertEqual(try files(), [MacLink.snapshotName, "\(MacLink.refusedPrefix)Change-9.json"].sorted())
        XCTAssertEqual(try BackupFile.read(folder.appending(path: MacLink.snapshotName)).money.transactions.count, 2)

        try TaskStore(context: context).create(TaskDraft(title: "Written on the iPhone"))
        func shared() throws -> Int { try BackupFile.read(folder.appending(path: MacLink.snapshotName)).tasks.count }
        await services.syncWithMac(folder: chosen, password: nil, onlyIfNews: true)
        XCTAssertEqual(try shared(), 1, "Opening the app stays quick when nothing came")
        await services.syncWithMac(folder: chosen, password: nil)
        XCTAssertEqual(try shared(), 2)

        await services.stopSharingWithMac(folder: chosen)
        XCTAssertFalse(try files().contains(MacLink.snapshotName))
        await services.waitUntilIdle()
    }
}
