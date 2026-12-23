import AnoCore
import CoreData
import XCTest
@testable import AnoLife

final class MindStoreTests: XCTestCase {
    private var controller: PersistenceController!
    private var context: NSManagedObjectContext { controller.container.viewContext }
    private var store: MindStore { MindStore(context: context) }

    override func setUpWithError() throws {
        controller = try PersistenceController(location: .inMemory)
    }

    func testRelatedNotesWorkBothWaysAndCanBeRemovedFromEitherSide() throws {
        let first = try store.save(nil, title: "One", body: "", category: "", tags: "", subject: nil, related: [])
        let second = try store.save(nil, title: "Two", body: "", category: "", tags: "#a, b", subject: nil, related: [first])
        XCTAssertEqual(first.related, [second])
        XCTAssertEqual(second.tags, "a, b")
        try store.save(first, title: "One", body: "", category: "", tags: "", subject: nil, related: [])
        XCTAssertEqual(second.related, [])
    }

    func testReviewsAreScheduledAndKept() throws {
        let card = try store.save(nil, front: "q", back: "a", subject: nil)
        XCTAssertTrue(card.isDue(on: Date()))
        try store.review(card, rating: .good, maximumInterval: 365)
        XCTAssertFalse(card.isDue(on: Date()))
        XCTAssertEqual(card.interval, 1)
        try store.review(card, rating: .again, maximumInterval: 365)
        XCTAssertTrue(card.isDue(on: Date()))
        XCTAssertEqual(card.reviews?.count, 2)
        XCTAssertThrowsError(try store.save(nil, front: " ", back: "a", subject: nil))
    }

    func testDeletingASubjectKeepsItsNotesAndCards() throws {
        let subject = try store.save(nil, title: "Art", notes: "")
        try store.addObjective("Learn", to: subject)
        XCTAssertEqual(subject.progress, 0)
        try store.toggle(subject.orderedObjectives[0])
        XCTAssertEqual(subject.progress, 1)
        try store.addSession(to: subject, startedAt: Date(), minutes: 0)
        XCTAssertEqual(subject.minutes, 1)
        let note = try store.save(nil, title: "n", body: "", category: "", tags: "", subject: subject, related: [])
        try store.save(nil, front: "q", back: "a", subject: subject)
        try store.delete(subject)
        XCTAssertNil(note.subject)
        XCTAssertEqual(try context.count(for: CardRecord.fetchRequest()), 1)
        XCTAssertEqual(try context.count(for: SessionRecord.fetchRequest()), 0)
    }

    func testAttachmentLimit() throws {
        let note = try store.save(nil, title: "n", body: "", category: "", tags: "", subject: nil, related: [])
        XCTAssertThrowsError(try store.attach(Data(count: MindStore.maximumAttachment + 1), name: "big", to: note))
        for index in 0..<5 { try store.attach(Data(count: MindStore.maximumAttachment), name: "\(index)", to: note) }
        XCTAssertThrowsError(try store.attach(Data(count: 1), name: "one more", to: note))
        XCTAssertEqual(note.files.count, 5)
    }

    func testEditingAQuizReplacesItsQuestionsAndKeepsResults() throws {
        let quiz = try store.save(nil, title: "Q", subject: nil, questions: [.init(prompt: "a", answer: "1", wrongAnswers: ["2"]),
                                                                            .init(prompt: "b", answer: "1", wrongAnswers: ["2"])])
        try store.addAttempt(to: quiz, correct: 1, total: 2)
        try store.save(quiz, title: "Q", subject: nil, questions: [.init(prompt: "c", answer: "1", wrongAnswers: ["2", "3"])])
        XCTAssertEqual(quiz.orderedQuestions.map(\.prompt), ["c"])
        XCTAssertEqual(quiz.orderedQuestions[0].wrongOptions, ["2", "3"])
        XCTAssertEqual(quiz.history.count, 1)
        XCTAssertThrowsError(try store.save(nil, title: "empty", subject: nil, questions: []))
    }
}
