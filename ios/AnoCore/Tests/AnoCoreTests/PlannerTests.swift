import Foundation
import XCTest
@testable import AnoCore

private let calendar: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Africa/Dar_es_Salaam")!
    calendar.firstWeekday = 2
    return calendar
}()

private func at(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 12, _ minute: Int = 0) -> Date {
    calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
}

final class RecurrenceTests: XCTestCase {
    private func next(_ rule: RecurrenceRule, due: Date, now: Date) -> Date {
        rule.nextDate(after: due, now: now, calendar: calendar)
    }

    func testStoredValue() {
        for rule in [RecurrenceRule(frequency: .daily), RecurrenceRule(frequency: .monthly, interval: 2, anchorDay: 31)] {
            XCTAssertEqual(RecurrenceRule(storedValue: rule.storedValue), rule)
        }
        for bad in [nil, "", "hourly/1", "daily", "daily/0", "daily/x"] { XCTAssertNil(RecurrenceRule(storedValue: bad)) }
    }

    func testOnTimeEarlyAndOverdue() {
        let weekly = RecurrenceRule(frequency: .weekly)
        XCTAssertEqual(next(weekly, due: at(2026, 3, 2), now: at(2026, 3, 2)), at(2026, 3, 9))
        XCTAssertEqual(next(weekly, due: at(2026, 3, 9), now: at(2026, 3, 5)), at(2026, 3, 16), "done early")
        XCTAssertEqual(next(weekly, due: at(2026, 3, 2), now: at(2026, 3, 19)), at(2026, 3, 23), "missed repetitions are skipped")
        XCTAssertEqual(next(RecurrenceRule(frequency: .daily, interval: 3), due: at(2026, 3, 1), now: at(2026, 3, 4)), at(2026, 3, 7))
        XCTAssertEqual(next(RecurrenceRule(frequency: .daily), due: at(2016, 1, 1), now: at(2026, 3, 4)), at(2026, 3, 5))
    }

    func testMonthEndReturnsToThe31st() {
        let rule = RecurrenceRule(frequency: .monthly, anchorDay: 31)
        let february = next(rule, due: at(2026, 1, 31), now: at(2026, 1, 31))
        XCTAssertEqual(february, at(2026, 2, 28))
        XCTAssertEqual(next(rule, due: february, now: february), at(2026, 3, 31))
    }

    func testLeapDay() {
        let rule = RecurrenceRule(frequency: .yearly, anchorDay: 29)
        XCTAssertEqual(next(rule, due: at(2024, 2, 29), now: at(2024, 2, 29)), at(2025, 2, 28))
        XCTAssertEqual(next(rule, due: at(2027, 2, 28), now: at(2027, 2, 28)), at(2028, 2, 29))
    }

    func testDraftNeedsADueDateToRepeat() throws {
        let rule = RecurrenceRule(frequency: .monthly)
        XCTAssertNil(try TaskDraft(title: "x", recurrence: rule).validated().recurrence)
        let draft = try TaskDraft(title: "x", dueDate: at(2026, 5, 31, 23), recurrence: rule).validated(calendar: calendar)
        XCTAssertEqual(draft.recurrence?.anchorDay, 31)
        XCTAssertEqual(draft.dueDate, at(2026, 5, 31, 12))
    }
}

final class PlannerTests: XCTestCase {
    func testPlannedTimeCountsOverlapsOnceAndClipsToTheDay() {
        let intervals = [
            DateInterval(start: at(2026, 3, 10, 9), end: at(2026, 3, 10, 11)),
            DateInterval(start: at(2026, 3, 10, 10), end: at(2026, 3, 10, 12)),
            DateInterval(start: at(2026, 3, 10, 10), end: at(2026, 3, 10, 10, 30)),
            DateInterval(start: at(2026, 3, 10, 23), end: at(2026, 3, 11, 2)),
            DateInterval(start: at(2026, 3, 12, 9), end: at(2026, 3, 12, 10)),
        ]
        XCTAssertEqual(Planner.plannedTime(intervals, on: at(2026, 3, 10), calendar: calendar), 4 * 3600)
        XCTAssertEqual(Planner.plannedTime(intervals, on: at(2026, 3, 11), calendar: calendar), 2 * 3600)
        XCTAssertEqual(Planner.plannedTime([], on: at(2026, 3, 11), calendar: calendar), 0)
    }

    func testOccursOn() {
        func occurs(_ start: Date, _ end: Date) -> Bool { Planner.occurs(start: start, end: end, on: at(2026, 3, 11), calendar: calendar) }
        XCTAssertTrue(occurs(at(2026, 3, 10, 23), at(2026, 3, 11, 1)))
        XCTAssertFalse(occurs(at(2026, 3, 10, 23), at(2026, 3, 11, 0)))
        XCTAssertTrue(occurs(at(2026, 3, 11, 0), at(2026, 3, 11, 0)), "zero length at midnight")
        XCTAssertFalse(occurs(at(2026, 3, 12, 0), at(2026, 3, 12, 1)))
    }

    func testWeekStartsOnTheCalendarsFirstDay() {
        let week = Planner.week(containing: at(2026, 3, 11), calendar: calendar)
        XCTAssertEqual(week.count, 7)
        XCTAssertEqual(week.first, at(2026, 3, 9, 0))
    }

    func testDrafts() {
        let start = at(2026, 3, 11, 9)
        XCTAssertThrowsError(try ActivityDraft(title: "x", start: start, end: start.addingTimeInterval(-1)).validated()) {
            XCTAssertEqual($0 as? DraftError, .endsBeforeStart)
        }
        XCTAssertThrowsError(try GoalDraft(title: " ").validated())
        XCTAssertEqual(try GoalDraft(title: "x", remindsOnTargetDate: true).validated().remindsOnTargetDate, false)
    }

    func testProgress() {
        XCTAssertEqual(Planner.progress(completed: 1, total: 4, isFinished: false), 0.25)
        XCTAssertEqual(Planner.progress(completed: 0, total: 0, isFinished: false), 0)
        XCTAssertEqual(Planner.progress(completed: 1, total: 4, isFinished: true), 1)
    }
}

final class TaskFilterTests: XCTestCase {
    private func matches(_ filter: TaskFilter) -> Bool {
        filter.matches(title: "Buy café beans", notes: "at the market", category: "Home", priority: .high, isCompleted: false)
    }

    func testFilter() {
        XCTAssertTrue(matches(TaskFilter()))
        XCTAssertTrue(matches(TaskFilter(text: "MARKET cafe")))
        XCTAssertFalse(matches(TaskFilter(text: "market tea")))
        XCTAssertTrue(matches(TaskFilter(status: .open, priority: .high, category: "Home")))
        XCTAssertFalse(matches(TaskFilter(status: .done)))
        XCTAssertFalse(matches(TaskFilter(priority: .low)))
        XCTAssertFalse(matches(TaskFilter(category: "Work")))
    }
}

final class DashboardLayoutTests: XCTestCase {
    func testLayout() {
        XCTAssertEqual(DashboardLayout(storedValue: nil).visibleSections, DashboardSection.allCases)
        let layout = DashboardLayout(storedValue: "tasks,-overview,future,tasks")
        XCTAssertEqual(layout.visibleSections, [.tasks, .faith, .plan, .goals, .diary, .money, .learning, .cinema])
        var old = DashboardLayout(storedValue: "tasks,-money,faith")
        old.moveFaithToTop()
        XCTAssertEqual(Array(old.visibleSections.prefix(2)), [.faith, .tasks])
        XCTAssertFalse(old.visibleSections.contains(.money))
        XCTAssertEqual(DashboardLayout(storedValue: layout.storedValue), layout)
    }
}
