import AnoCore
import CoreData
import XCTest
@testable import AnoLife

final class BackupServiceTests: XCTestCase {
    private var directory: URL!
    private var defaults: UserDefaults!
    private var suite: String!
    private var controller: PersistenceController!
    private var service: BackupService!

    override func setUpWithError() throws {
        directory = URL.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        suite = "test-\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suite)
        controller = try PersistenceController(location: .inMemory)
        service = BackupService(context: controller.container.viewContext, defaults: defaults,
                                safetyDirectory: directory.appending(path: "safety", directoryHint: .isDirectory))
    }

    override func tearDownWithError() throws {
        defaults.removePersistentDomain(forName: suite)
        try FileManager.default.removeItem(at: directory)
    }

    private var store: TaskStore { TaskStore(context: controller.container.viewContext) }

    private func titles() throws -> Set<String> {
        Set(try controller.container.viewContext.fetch(TaskRecord.fetchRequest()).map(\.title))
    }

    func testBackupAndRestoreBringEverythingBack() throws {
        defaults.set("Sam", forKey: SettingsKey.displayName)
        let done = try store.create(TaskDraft(title: "Done", notes: "n", priority: .high, dueDate: Date(), reminderAt: Date(timeIntervalSinceNow: 900)))
        try store.toggleCompletion(done)
        try store.create(TaskDraft(title: "Open", dueDate: Date(), category: "Home", recurrence: RecurrenceRule(frequency: .weekly)))
        let context = controller.container.viewContext
        try ActivityStore(context: context).create(ActivityDraft(title: "Run", start: Date(), end: Date(timeIntervalSinceNow: 60), reminderMinutes: 5))
        let goals = GoalStore(context: context)
        let goal = try goals.create(GoalDraft(title: "Learn", targetDate: Date()))
        try goals.addMilestone("First", to: goal)
        try goals.addMilestone("Second", to: goal)
        try goals.toggle(goal.orderedMilestones[0])
        let money = MoneyStore(context: context)
        try money.save(nil, kind: .expense, amount: Decimal(string: "0.10")!, currency: "USD", category: "Food", notes: "", date: Date())
        let saving = try money.save(nil, title: "Laptop", target: 1000, currency: "TZS", targetDate: nil)
        try money.contribute(250, to: saving)
        try money.saveBudget(category: "Food", amount: 100, currency: "USD")
        try money.save(nil, kind: .expense, amount: 5, currency: "TZS", category: "Rent", notes: "", frequency: .monthly, interval: 1, nextDate: Date(), reminds: true)
        try money.save(nil, name: "Fund", category: "", cost: 10, value: 12, returns: 0, currency: "TZS", purchasedAt: Date(), paidFromBalance: true, notes: "")
        let original = try service.makeDocument()
        let file = try BackupFile.write(original, to: directory)

        try store.delete(done)
        try store.create(TaskDraft(title: "Later"))
        try goals.delete(goal)
        try money.delete(saving)
        defaults.set("Other", forKey: SettingsKey.displayName)

        try service.restore(BackupFile.read(file))

        let restored = try service.makeDocument(now: original.createdAt)
        XCTAssertEqual(Set(restored.tasks.map(\.id)), Set(original.tasks.map(\.id)))
        for task in original.tasks { XCTAssertTrue(restored.tasks.contains(task)) }
        XCTAssertEqual(restored.settings, original.settings)
        XCTAssertEqual(restored.activities, original.activities)
        XCTAssertEqual(restored.goals, original.goals)
        XCTAssertEqual(restored.money.transactions, original.money.transactions)
        XCTAssertEqual(restored.money.savings, original.money.savings)
        XCTAssertEqual(restored.money.budgets, original.money.budgets)
        XCTAssertEqual(restored.money.repeating, original.money.repeating)
        XCTAssertEqual(restored.money.investments, original.money.investments)
        XCTAssertEqual(original.money.transactions.first?.amount, "0.1")
        XCTAssertEqual(restored.goals.first?.milestones.count, 2)
    }

    func testLockedBackup() throws {
        try store.create(TaskDraft(title: "Secret plan"))
        let document = try service.makeDocument()
        let file = try BackupFile.write(document, to: directory, password: "correct horse")
        XCTAssertFalse(String(decoding: try Data(contentsOf: file), as: UTF8.self).contains("Secret plan"))
        XCTAssertEqual(try BackupFile.read(file, password: "correct horse"), document)
        for wrong in [nil, "", "Correct horse"] {
            XCTAssertThrowsError(try BackupFile.read(file, password: wrong)) {
                guard case BackupLock.LockError.wrongPassword = $0 else { return XCTFail("\($0)") }
            }
        }
        // Two locked copies of the same data must not look alike.
        let other = try BackupFile.write(document, to: directory, password: "correct horse")
        XCTAssertNotEqual(try Data(contentsOf: file), try Data(contentsOf: other))
    }

    func testRestoreCanBeUndoneFromTheSafetyCopy() throws {
        let empty = try service.makeDocument()
        try store.create(TaskDraft(title: "Precious"))
        try service.restore(empty)
        XCTAssertEqual(try titles(), [])

        let copy = try XCTUnwrap(service.latestSafetyCopy())
        try service.restore(BackupFile.read(copy))
        XCTAssertEqual(try titles(), ["Precious"])
    }

    func testNothingChangesWhenTheSafetyCopyCannotBeWritten() throws {
        try store.create(TaskDraft(title: "Precious"))
        let empty = BackupDocument(createdAt: Date(), appVersion: "", settings: .init(displayName: "", appearance: "system"), tasks: [])
        // A file sits where the folder should be.
        try Data().write(to: service.safetyDirectory)
        XCTAssertThrowsError(try service.restore(empty))
        XCTAssertEqual(try titles(), ["Precious"])
    }

    func testBackupsNeverOverwriteEachOther() throws {
        let document = try service.makeDocument()
        let first = try BackupFile.write(document, to: directory)
        let second = try BackupFile.write(document, to: directory)
        XCTAssertNotEqual(first, second)
        XCTAssertEqual(try BackupFile.read(first), document)
        XCTAssertEqual(try BackupFile.read(second), document)
    }

    func testFolderIsRememberedAndMissingFolderIsReported() throws {
        let target = directory.appending(path: "AnoLife", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: target, withIntermediateDirectories: true)
        let document = try service.makeDocument()
        XCTAssertThrowsError(try BackupFolder(defaults: defaults).save(document))

        try BackupFolder(defaults: defaults).choose(target)
        let folder = BackupFolder(defaults: defaults)
        let last = try folder.save(document)
        XCTAssertEqual(folder.name, "AnoLife")
        XCTAssertEqual(folder.lastBackup, last)
        XCTAssertEqual(try BackupFile.read(target.appending(path: last.fileName)), document)

        try FileManager.default.removeItem(at: target)
        XCTAssertThrowsError(try folder.save(document))
        XCTAssertEqual(folder.lastBackup, last)
    }
}
