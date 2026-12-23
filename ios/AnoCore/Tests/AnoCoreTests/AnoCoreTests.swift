import Foundation
import XCTest
@testable import AnoCore

private struct Sample: TaskSummarizable {
    var name = ""
    var isCompleted = false
    var completedAt: Date?
    var dueDate: Date?
    var priority: TaskPriority = .normal
    var createdAt: Date?
}

private var utc: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "UTC")!
    return calendar
}()

private func date(_ day: Int, _ hour: Int = 12) -> Date {
    utc.date(from: DateComponents(year: 2026, month: 3, day: day, hour: hour))!
}

final class AppearancePreferenceTests: XCTestCase {
    func testStoredValues() {
        XCTAssertEqual(AppearancePreference(storedValue: "dark"), .dark)
        XCTAssertEqual(AppearancePreference(storedValue: nil), .system)
        XCTAssertEqual(AppearancePreference(storedValue: "sepia"), .system)
    }
}

final class GreetingTests: XCTestCase {
    func testTimeOfDayBoundaries() {
        func greet(_ hour: Int) -> String { Greeting.text(for: date(1, hour), name: "", calendar: utc) }
        XCTAssertEqual(greet(4), "Good evening")
        XCTAssertEqual(greet(5), "Good morning")
        XCTAssertEqual(greet(12), "Good afternoon")
        XCTAssertEqual(greet(18), "Good evening")
    }

    func testUsesTimeZoneOfCalendar() {
        var daresSalaam = utc
        daresSalaam.timeZone = TimeZone(identifier: "Africa/Dar_es_Salaam")!
        // 10:00 UTC is 13:00 in Dar es Salaam.
        XCTAssertEqual(Greeting.text(for: date(1, 10), name: " Sam ", calendar: daresSalaam), "Good afternoon, Sam")
    }
}

final class TaskDraftTests: XCTestCase {
    func testTrimsWhitespace() throws {
        let draft = try TaskDraft(title: "  Read  ", notes: "\n note \n").validated()
        XCTAssertEqual(draft.title, "Read")
        XCTAssertEqual(draft.notes, "note")
    }

    func testRejectsBlankAndOverlongTitles() {
        XCTAssertThrowsError(try TaskDraft(title: "   ").validated()) {
            XCTAssertEqual($0 as? TaskDraft.ValidationError, .emptyTitle)
        }
        let long = String(repeating: "a", count: TaskDraft.maximumTitleLength + 1)
        XCTAssertThrowsError(try TaskDraft(title: long).validated()) {
            XCTAssertEqual($0 as? TaskDraft.ValidationError, .titleTooLong)
        }
    }
}

final class DailySummaryTests: XCTestCase {
    func testCounts() {
        let tasks = [
            Sample(isCompleted: true, completedAt: date(10, 0)),
            Sample(isCompleted: true, completedAt: date(9, 23)),
            Sample(dueDate: date(10, 0)),
            Sample(dueDate: date(9, 23)),
            Sample(dueDate: date(11)),
            Sample(),
        ]
        let summary = DailySummary(tasks: tasks, now: date(10, 15), calendar: utc)
        XCTAssertEqual(summary.completedToday, 1)
        XCTAssertEqual(summary.open, 4)
        XCTAssertEqual(summary.dueToday, 1)
        XCTAssertEqual(summary.overdue, 1)
    }
}

final class TaskOrderingTests: XCTestCase {
    func testOrder() {
        let tasks = [
            Sample(name: "undated high", priority: .high),
            Sample(name: "tomorrow", dueDate: date(11)),
            Sample(name: "today normal, newer", dueDate: date(10, 8), createdAt: date(2)),
            Sample(name: "today normal, older", dueDate: date(10, 20), createdAt: date(1)),
            Sample(name: "today high", dueDate: date(10, 23), priority: .high),
        ]
        XCTAssertEqual(TaskOrdering.sorted(tasks, calendar: utc).map(\.name), [
            "today high", "today normal, older", "today normal, newer", "tomorrow", "undated high",
        ])
    }
}
