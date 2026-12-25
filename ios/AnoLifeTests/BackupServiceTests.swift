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
        let loan = try money.save(nil, direction: .lent, person: "Asha", amount: 500, currency: "TZS", startedAt: Date(), dueAt: Date(),
                                  interest: .flat(10), remindDaysBefore: 2, affectsBalance: true, notes: "")
        try money.repay(loan, amount: 50, date: Date())
        let mind = MindStore(context: context)
        let subject = try mind.save(nil, title: "Swahili", notes: "")
        try mind.addObjective("Verbs", to: subject)
        try mind.addSession(to: subject, startedAt: Date(), minutes: 25)
        let first = try mind.save(nil, title: "One", body: "text", category: "", tags: "a", subject: subject, related: [])
        try mind.save(nil, title: "Two", body: "", category: "", tags: "", subject: nil, related: [first])
        try mind.attach(Data([1, 2, 3]), name: "a.bin", to: first)
        try mind.review(mind.save(nil, front: "q", back: "a", subject: subject), rating: .good, maximumInterval: 365)
        let quiz = try mind.save(nil, title: "Quiz", subject: subject, questions: [.init(prompt: "2+2", answer: "4", wrongAnswers: ["5"])])
        try mind.addAttempt(to: quiz, correct: 1, total: 1)
        try mind.addAttempt(to: nil, correct: 7, total: 10)
        let cinema = CinemaStore(context: context)
        let film = Movie(id: 7, title: "Seven", releaseDate: "1995-01-01")
        try cinema.addViewing(film, on: Date())
        try cinema.setStars(film, 4)
        try cinema.setReview(film, "Tense")
        try cinema.set(film, in: cinema.save(nil, title: "Classics"), true)
        let show = Movie(id: -7, title: "Seven, the series", releaseDate: "2018-01-01")
        try cinema.setEpisodes(show, [EpisodeKey(1, 1), EpisodeKey(1, 2)], true)
        try cinema.setOpinion(show, EpisodeKey(1, 2), stars: 5, note: "The best", on: Date())
        try cinema.setPaused(show, true)
        let night = try cinema.save(nil, title: "Friday", date: Date(), reminds: true)
        try cinema.add(film, to: night)
        try cinema.vote(night.ordered[0], 1)
        try cinema.decide(night)
        let faith = FaithStore(context: context)
        try faith.toggle(faith.save(nil, kind: .intention, title: "For Asha", text: "", date: Date()))
        let practice = try faith.save(nil, title: "Rosary", weekdays: 3, reminderMinute: 1200)
        try faith.toggle(practice, on: Date())
        defaults.set(false, forKey: SettingsKey.faithEnabled)
        defaults.set("zanzibar", forKey: SettingsKey.palette)
        defaults.set(HiddenQuotes(["One", "Two"]).storedValue, forKey: SettingsKey.hiddenQuotes)
        let diary = DiaryStore(context: context, files: DiaryFiles(directory: directory.appending(path: "diary")))
        let photo = DiaryAttachment(id: UUID(), kind: .photo, fileExtension: "jpg")
        let entry = try diary.save(nil, .init(text: "A good day", prompt: "How was it?", mood: .good, place: .init(name: "Dodoma", latitude: -6.2, longitude: 35.7), media: [photo]))
        try diary.toggleFavourite(entry)
        let books = BookStore(context: context, files: DiaryFiles(directory: directory.appending(path: "books")))
        let book = try books.add(UUID(), title: "Biology", pages: 12)
        try books.add([BookMark(kind: .highlight, page: 2, color: 1, shape: [0.1, 0.2, 0.3, 0.02], text: "Cells", note: "Exam"), BookMark(kind: .pen, page: 3, shape: [0.1, 0.1, 0.2, 0.3])], to: book)
        try books.setPage(3, of: book)
        let original = try service.makeDocument()
        let file = try BackupFile.write(original, to: directory)

        try store.delete(done)
        try store.create(TaskDraft(title: "Later"))
        try goals.delete(goal)
        try money.delete(saving)
        try money.delete(loan)
        try mind.delete(subject)
        try mind.delete(first)
        try cinema.delete(night)
        try cinema.setStars(film, 1)
        try faith.delete(practice)
        try diary.delete(entry)
        try books.delete(book)
        defaults.set(true, forKey: SettingsKey.faithEnabled)
        defaults.set("Other", forKey: SettingsKey.displayName)
        defaults.removeObject(forKey: SettingsKey.hiddenQuotes)
        try cinema.setEpisodes(show, [EpisodeKey(1, 2)], false)

        try service.restore(BackupFile.read(file))

        let restored = try service.makeDocument(now: original.createdAt)
        XCTAssertEqual(Set(restored.tasks.map(\.id)), Set(original.tasks.map(\.id)))
        for task in original.tasks { XCTAssertTrue(restored.tasks.contains(task)) }
        XCTAssertEqual(restored.settings, original.settings)
        XCTAssertEqual(original.settings.hiddenQuotes, ["One", "Two"])
        XCTAssertEqual(original.cinema.movies.first?.episodes?.compactMap(\.stars), [5])
        XCTAssertEqual(restored.activities, original.activities)
        XCTAssertEqual(restored.goals, original.goals)
        XCTAssertEqual(restored.money.transactions, original.money.transactions)
        XCTAssertEqual(restored.money.savings, original.money.savings)
        XCTAssertEqual(restored.money.budgets, original.money.budgets)
        XCTAssertEqual(restored.money.repeating, original.money.repeating)
        XCTAssertEqual(restored.money.investments, original.money.investments)
        XCTAssertEqual(restored.money.loans, original.money.loans)
        XCTAssertEqual(original.money.loans?.first?.repayments.count, 1)
        XCTAssertEqual(restored.mind.subjects, original.mind.subjects)
        XCTAssertEqual(restored.mind.cards, original.mind.cards)
        XCTAssertEqual(restored.mind.quizzes, original.mind.quizzes)
        XCTAssertEqual(restored.mind.triviaAttempts, original.mind.triviaAttempts)
        XCTAssertEqual(original.mind.triviaAttempts?.count, 1)
        XCTAssertEqual(restored.mind.notes.sorted { $0.title < $1.title }, original.mind.notes.sorted { $0.title < $1.title })
        XCTAssertEqual(restored.cinema, original.cinema)
        XCTAssertEqual(restored.faith, original.faith)
        XCTAssertEqual(restored.diary, original.diary)
        XCTAssertEqual(restored.library, original.library)
        XCTAssertEqual(original.library.books.first?.marks.count, 2)
        XCTAssertEqual(restored.settings.palette, "zanzibar")
        XCTAssertEqual(original.diary.entries.first?.media.map(\.id), [photo.id])
        XCTAssertEqual(original.faith.practices.first?.doneDays.count, 1)
        XCTAssertEqual(original.settings.faith, false)
        XCTAssertNotNil(original.cinema.nights.first?.winner)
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
