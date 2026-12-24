import XCTest
@testable import AnoCore

final class DiaryTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Africa/Dar_es_Salaam")!
        return calendar
    }

    private func date(_ day: Int, _ hour: Int = 0) -> Date { calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour))! }

    func testQuestions() {
        XCTAssertEqual(DiaryPrompt.questions(for: .init()), [])
        let day = DiaryPrompt.questions(for: .init(tasksDone: 1, movie: "Two Rivers", goal: "Run 5 km", learned: true, prayed: true))
        XCTAssertEqual(day.count, 5)
        XCTAssertTrue(day[0].contains("Run 5 km") && day[1].contains("Two Rivers") && day[2].contains("1 task today"))
        XCTAssertEqual(Set(DiaryPrompt.general).count, DiaryPrompt.general.count)
        let month = (0..<DiaryPrompt.general.count).map { DiaryPrompt.ofTheDay(calendar.date(byAdding: .day, value: $0, to: date(1))!, calendar: calendar) }
        XCTAssertEqual(Set(month).count, DiaryPrompt.general.count)
        XCTAssertNotEqual(DiaryPrompt.ofTheDay(date(24), calendar: calendar), DiaryPrompt.ofTheDay(date(24), skipping: 1, calendar: calendar))
    }

    func testEveningReminder() {
        let plan = ReminderPlan.diary(writtenDays: [date(24, 9), date(26, 9)], minute: 21 * 60, now: date(24, 12), calendar: calendar)
        XCTAssertEqual(plan.map(\.date), [25, 27, 28, 29, 30].map { date($0, 21) }, "Quiet on days that have an entry")
        XCTAssertEqual(Set(plan.map(\.identifier)).count, plan.count)
        XCTAssertTrue(plan.allSatisfy { PlannedReminder.isOwn($0.identifier) && !$0.title.isEmpty })
        XCTAssertEqual(ReminderPlan.diary(writtenDays: [], minute: 21 * 60, now: date(24, 22), calendar: calendar).first?.date, date(25, 21))
    }
}
