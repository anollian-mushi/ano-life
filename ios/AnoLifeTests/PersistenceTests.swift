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
        let due = Planner.dueDay(Date(timeIntervalSince1970: 1_800_000_000))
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

    /// Opens databases made by 0.1.0 and 0.2, as on the owner's iPhone.
    func testUpgradingFromOlderVersionsKeepsTheData() throws {
        for (index, model) in ["AnoLife", "AnoLife 2", "AnoLife 3", "AnoLife 4", "AnoLife 5", "AnoLife 6", "AnoLife 7", "AnoLife 8", "AnoLife 9", "AnoLife 10"].enumerated() {
            try upgrade(from: model, at: directory.appending(path: "old-\(index).sqlite"))
        }
    }

    private func upgrade(from model: String, at storeURL: URL) throws {
        let modelURL = try XCTUnwrap(Bundle.main.url(forResource: "AnoLife", withExtension: "momd"))
        let oldModel = try XCTUnwrap(NSManagedObjectModel(contentsOf: modelURL.appending(path: "\(model).mom")))
        // Keeps this second model from competing for the TaskRecord class.
        for entity in oldModel.entities { entity.managedObjectClassName = "NSManagedObject" }
        XCTAssertNil(oldModel.entitiesByName["EpisodeRecord"]?.attributesByName["stars"])

        let coordinator = NSPersistentStoreCoordinator(managedObjectModel: oldModel)
        let oldStore = try coordinator.addPersistentStore(type: .sqlite, at: storeURL)
        let context = NSManagedObjectContext(concurrencyType: .mainQueueConcurrencyType)
        context.persistentStoreCoordinator = coordinator
        let id = UUID()
        let old = NSEntityDescription.insertNewObject(forEntityName: "TaskRecord", into: context)
        old.setValue(id, forKey: "id")
        old.setValue("From 0.1.0", forKey: "title")
        old.setValue(Int16(2), forKey: "priorityRaw")
        if oldModel.entitiesByName["MovieRecord"] != nil {
            let film = NSEntityDescription.insertNewObject(forEntityName: "MovieRecord", into: context)
            film.setValue(Int64(7), forKey: "tmdbID")
            film.setValue(Int16(4), forKey: "stars")
            if oldModel.entitiesByName["EpisodeRecord"] != nil {
                let episode = NSEntityDescription.insertNewObject(forEntityName: "EpisodeRecord", into: context)
                episode.setValue(Int32(2), forKey: "season")
                episode.setValue(Int32(3), forKey: "number")
                episode.setValue(film, forKey: "movie")
            }
        }
        try context.save()
        try coordinator.remove(oldStore)

        let upgraded = try open(location: .file(storeURL)).container.viewContext
        let tasks = try fetch(upgraded)
        XCTAssertEqual(tasks.map(\.id), [id])
        XCTAssertEqual(tasks.first?.title, "From 0.1.0")
        XCTAssertEqual(tasks.first?.priority, .high)
        XCTAssertNil(tasks.first?.reminderAt)
        XCTAssertEqual(tasks.first?.category, "")
        XCTAssertNil(tasks.first?.recurrenceRule)
        if oldModel.entitiesByName["MovieRecord"] != nil {
            let film = try XCTUnwrap(upgraded.fetch(MovieRecord.fetchRequest()).first)
            let hadEpisodes = oldModel.entitiesByName["EpisodeRecord"] != nil
            XCTAssertEqual([Int(film.tmdbID), Int(film.stars)], [7, 4])
            XCTAssertEqual(film.watchedEpisodes, hadEpisodes ? [EpisodeKey(2, 3)] : [])
            XCTAssertFalse((film.episodes ?? []).contains { $0.hasOpinion })
            XCTAssertFalse(film.isSeries || film.isFinished || film.isPaused)
        }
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
