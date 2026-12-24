import XCTest
@testable import AnoCore

final class FaithTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Africa/Dar_es_Salaam")!
        return calendar
    }

    /// 24 December 2026 is a Thursday.
    private func date(_ day: Int, _ hour: Int = 0, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
    }

    func testPracticeDays() {
        let sundays = Practice(id: UUID(), title: "Mass", weekdays: 1, doneDays: [date(20, 12)])
        XCTAssertTrue(sundays.isPlanned(on: date(20), calendar: calendar))
        XCTAssertFalse(sundays.isPlanned(on: date(24), calendar: calendar))
        let week = sundays.week(until: date(24, 9), calendar: calendar)
        XCTAssertEqual(week.map(\.day).last, date(24))
        XCTAssertEqual(week.map(\.isDone), [false, false, true, false, false, false, false])
        XCTAssertEqual(week.map(\.isPlanned), week.map(\.isDone))
    }

    func testReminders() {
        let id = UUID()
        func plan(_ practice: Practice, _ now: Date) -> [PlannedReminder] { ReminderPlan.practices([practice], now: now, calendar: calendar) }
        let daily = Practice(id: id, title: "Rosary", reminderMinute: 19 * 60 + 30)
        XCTAssertEqual(plan(daily, date(24, 12)).map(\.date), (24...30).map { date($0, 19, 30) })
        XCTAssertEqual(plan(daily, date(24, 20)).first?.date, date(25, 19, 30), "Today's time has passed")
        XCTAssertEqual(Set(plan(daily, date(24, 12)).map(\.identifier)).count, 7)
        XCTAssertTrue(plan(daily, date(24, 12)).allSatisfy { PlannedReminder.isOwn($0.identifier) })

        var done = daily
        done.doneDays = [date(24, 12)]
        XCTAssertEqual(plan(done, date(24, 13)).first?.date, date(25, 19, 30), "No reminder for what is done")
        XCTAssertEqual(plan(Practice(id: id, title: "Mass", weekdays: 1, reminderMinute: 420), date(24)).map(\.date), [date(27, 7)])
        XCTAssertEqual(plan(Practice(id: id, title: "Fast"), date(24)), [])
    }

    func testQuotes() {
        for topic in Quote.Topic.allCases {
            let all = Quote.all(topic)
            XCTAssertEqual(Set(all.map(\.text)).count, all.count, "No doubles")
            XCTAssertTrue(all.allSatisfy { !$0.source.isEmpty && $0.text.count <= 220 })
            XCTAssertGreaterThan(all.count, 300)
            let days = (0..<all.count).map { calendar.date(byAdding: .day, value: $0, to: date(24, 23))! }
            XCTAssertEqual(Set(days.map { Quote.ofTheDay(topic, on: $0, calendar: calendar).text }).count, all.count, "Each comes once before any returns")
            XCTAssertEqual(Quote.ofTheDay(topic, on: date(24), calendar: calendar), Quote.ofTheDay(topic, on: date(24, 23, 59), calendar: calendar))
            let short = days.map { Quote.ofTheDay(topic, on: $0, maximumLength: Quote.lockScreenLength, calendar: calendar).text }
            XCTAssertTrue(short.allSatisfy { $0.count <= Quote.lockScreenLength })
            XCTAssertGreaterThan(Set(short).count, 200, "Enough variety")
            XCTAssertFalse(Quote.ofTheDay(topic, on: .distantPast, calendar: calendar).text.isEmpty)
        }
    }
}
