import Foundation
import XCTest
@testable import AnoCore

private let calendar: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Africa/Dar_es_Salaam")!
    return calendar
}()

private func day(_ day: Int, _ hour: Int = 12) -> Date {
    calendar.date(from: DateComponents(year: 2026, month: 3, day: day, hour: hour))!
}

final class CardScheduleTests: XCTestCase {
    private func intervals(_ ratings: [CardSchedule.Rating], maximum: Int = 365) -> [Int] {
        var card = CardSchedule()
        return ratings.map { rating in
            card = card.rated(rating, maximumInterval: maximum)
            return card.interval
        }
    }

    func testKnownSequences() {
        XCTAssertEqual(intervals([.good, .good, .good, .good]), [1, 6, 15, 37])
        XCTAssertEqual(intervals([.good, .good, .again, .good, .good]), [1, 6, 0, 1, 6])
        XCTAssertEqual(intervals([.good, .good, .hard]), [1, 6, 7])
        XCTAssertEqual(intervals([.good, .good, .good, .good, .good], maximum: 30), [1, 6, 15, 30, 30])
    }

    func testBetterRatingsNeverComeBackSooner() {
        for start in [CardSchedule(), .init(streak: 1, interval: 1), .init(streak: 4, interval: 20, ease: 1300), .init(streak: 9, interval: 100, ease: 3500)] {
            let next = CardSchedule.Rating.allCases.map { start.rated($0).interval }
            XCTAssertEqual(next, next.sorted(), "\(start)")
        }
    }

    func testEaseStaysInRange() {
        var card = CardSchedule()
        for _ in 0..<50 { card = card.rated(.again) }
        XCTAssertEqual(card.ease, 1300)
        for _ in 0..<50 { card = card.rated(.easy) }
        XCTAssertEqual(card.ease, 3500)
        XCTAssertEqual(card.interval, 365)
    }

    func testDueByDay() {
        XCTAssertEqual(CardSchedule(streak: 1, interval: 1).dueDate(from: day(10, 23), calendar: calendar), day(11, 0))
        XCTAssertEqual(CardSchedule().dueDate(from: day(10, 23), calendar: calendar), day(10, 0))
    }
}

final class LearningHelpersTests: XCTestCase {
    func testStreak() {
        func streak(_ days: [Int]) -> Int { LearningStats.streak(days.map { day($0) }, now: day(10), calendar: calendar) }
        XCTAssertEqual(streak([]), 0)
        XCTAssertEqual(streak([10, 10, 9, 8, 6]), 3)
        XCTAssertEqual(streak([9, 8]), 2, "today can still be done")
        XCTAssertEqual(streak([8, 7]), 0)
    }

    func testChallengeIsStableForADayAndVaries() {
        let items = (0..<20).map { DailyChallenge.Candidate(kind: .note, id: UUID(), title: "\($0)") }
        let first = DailyChallenge.pick(from: items, on: day(10, 1), calendar: calendar)
        XCTAssertEqual(first, DailyChallenge.pick(from: items.shuffled(), on: day(10, 23), calendar: calendar))
        let month = Set((1...28).compactMap { DailyChallenge.pick(from: items, on: day($0), calendar: calendar)?.candidate.id })
        XCTAssertGreaterThan(month.count, 5)
        XCTAssertNil(DailyChallenge.pick(from: [], on: day(10), calendar: calendar))
    }

    func testTagsAndSearch() {
        XCTAssertEqual(Tags.parse("#Swift, iOS ,swift,, history of art"), ["Swift", "iOS", "history of art"])
        XCTAssertTrue(TextSearch.matches("elan ART", in: ["History of art", "Élan"]))
        XCTAssertFalse(TextSearch.matches("music", in: ["art"]))
        XCTAssertTrue(TextSearch.matches("  ", in: ["art"]))
    }

    func testQuizQuestions() throws {
        let valid = try QuizQuestionDraft(prompt: " 2+2? ", answer: "4", wrongAnswers: ["3", " ", "5"]).validated()
        XCTAssertEqual(valid, QuizQuestionDraft(prompt: "2+2?", answer: "4", wrongAnswers: ["3", "5"]))
        XCTAssertThrowsError(try QuizQuestionDraft(prompt: "x", answer: "a").validated()) { XCTAssertEqual($0 as? QuizQuestionDraft.ValidationError, .incomplete) }
        XCTAssertThrowsError(try QuizQuestionDraft(prompt: "x", answer: "A", wrongAnswers: ["a"]).validated()) { XCTAssertEqual($0 as? QuizQuestionDraft.ValidationError, .repeatedAnswer) }
    }
}
