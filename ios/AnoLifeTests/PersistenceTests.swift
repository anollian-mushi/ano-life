import AnoCore
import CoreData
import XCTest
@testable import AnoLife

final class PersistenceTests: XCTestCase {
    private var directory: URL!
    private var opened: [PersistenceController] = []

    private func open(location: PersistenceController.Location) throws -> PersistenceController {
        let controller = try PersistenceController(location: location)
        opened.append(controller)
        return controller
    }

    private func close(_ controller: PersistenceController) throws {
        let coordinator = controller.container.persistentStoreCoordinator
        for store in coordinator.persistentStores { try coordinator.remove(store) }
    }

    override func setUpWithError() throws {
        directory = URL.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        // Deleting the files of an open database is an error.
        for controller in opened { try close(controller) }
        opened = []
        try FileManager.default.removeItem(at: directory)
    }

    private var storeURL: URL { directory.appending(path: "test.sqlite") }

    private func fetch(_ context: NSManagedObjectContext) throws -> [TaskRecord] {
        try context.fetch(TaskRecord.fetchRequest())
    }

    func testDataSurvivesReopeningTheStore() throws {
        let due = Date(timeIntervalSince1970: 1_800_000_000)
        do {
            let first = try open(location: .file(storeURL))
            let store = TaskStore(context: first.container.viewContext)
            try store.create(TaskDraft(title: "Keep me", notes: "n", priority: .high, dueDate: due))
            try close(first)
        }
        let second = try open(location: .file(storeURL))
        let tasks = try fetch(second.container.viewContext)
        XCTAssertEqual(tasks.map(\.title), ["Keep me"])
        XCTAssertEqual(tasks.first?.priority, .high)
        XCTAssertEqual(tasks.first?.dueDate, due)
    }

    func testCreateUpdateCompleteDelete() throws {
        let controller = try open(location: .inMemory)
        let context = controller.container.viewContext
        let store = TaskStore(context: context)

        let task = try store.create(TaskDraft(title: " Draft "))
        XCTAssertEqual(task.title, "Draft")
        XCTAssertNotNil(task.id)

        try store.update(task, with: TaskDraft(title: "Final", priority: .low))
        XCTAssertEqual(task.title, "Final")
        XCTAssertEqual(task.priority, .low)

        try store.toggleCompletion(task)
        XCTAssertNotNil(task.completedAt)
        try store.toggleCompletion(task)
        XCTAssertNil(task.completedAt)

        try store.delete(task)
        XCTAssertTrue(try fetch(context).isEmpty)
    }

    func testInvalidDraftIsNotSaved() throws {
        let controller = try open(location: .inMemory)
        let store = TaskStore(context: controller.container.viewContext)
        XCTAssertThrowsError(try store.create(TaskDraft(title: "  ")))
        XCTAssertTrue(try fetch(controller.container.viewContext).isEmpty)
    }

    func testUnreadableStoreThrowsAndIsLeftUntouched() throws {
        let garbage = Data(repeating: 0x42, count: 8192)
        try garbage.write(to: storeURL)
        XCTAssertThrowsError(try PersistenceController(location: .file(storeURL)))
        XCTAssertEqual(try Data(contentsOf: storeURL), garbage)
    }
}
