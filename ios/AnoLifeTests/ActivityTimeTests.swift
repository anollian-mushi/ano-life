import XCTest
@testable import AnoLife

final class ActivityTimeTests: XCTestCase {
    /// Late in the evening, a new activity for today used to be proposed for tomorrow, and seemed to vanish.
    func testANewActivityStaysOnTheChosenDay() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "Africa/Dar_es_Salaam"))
        func time(_ hour: Int, _ minute: Int, day: Int = 24) throws -> Date {
            try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute)))
        }
        let today = try time(0, 0)
        XCTAssertEqual(ActivityEditorView.defaultStart(on: today, now: try time(14, 20), calendar: calendar), try time(15, 0))
        XCTAssertEqual(ActivityEditorView.defaultStart(on: today, now: try time(23, 47), calendar: calendar), try time(23, 47))
        XCTAssertEqual(ActivityEditorView.defaultStart(on: try time(0, 0, day: 26), now: try time(23, 47), calendar: calendar), try time(9, 0, day: 26))
    }
}
