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

    func testHiddenQuotes() {
        func day(_ offset: Int) -> Date { calendar.date(byAdding: .day, value: offset, to: date(24))! }
        func quote(_ offset: Int, _ hidden: Set<String> = []) -> String { Quote.ofTheDay(.all, on: day(offset), hiding: hidden, calendar: calendar).text }
        let gone = quote(0), other = quote(0, [gone])
        XCTAssertNotEqual(other, gone)
        XCTAssertEqual((1...60).map { quote($0) }, (1...60).map { quote($0, [gone]) }, "Other days stay the same")
        XCTAssertFalse((-60...60).map { quote($0) }.contains(other), "Not one from these weeks")
        XCTAssertFalse([gone, other].contains(quote(0, [gone, other])))
        XCTAssertEqual(quote(0, Set(Quote.all(.all).map(\.text))), gone, "Never empty")

        var hidden = HiddenQuotes(nil)
        hidden.hide("One")
        hidden.hide("Two")
        hidden.hide("One")
        XCTAssertEqual(HiddenQuotes(hidden.storedValue).texts, ["Two", "One"])
        hidden.show("Two")
        XCTAssertEqual(hidden.set, ["One"])
        XCTAssertFalse(Quote.all(.all).contains { $0.text.contains("\n") }, "They are stored line by line")
    }

    func testCategoryNamesAndAverages() {
        let all = ["Home", "House", "Study"]
        XCTAssertEqual(CategoryNames.existing(" home ", among: all, renaming: "House"), "Home")
        XCTAssertNil(CategoryNames.existing("home", among: all, renaming: "Home"), "Only the capital changes")
        XCTAssertNil(CategoryNames.existing("Garden", among: all, renaming: "House"))
        XCTAssertNil(StarRating.average([0, 0]))
        XCTAssertEqual(StarRating.average([4, 5, 0, 4]) ?? 0, 13.0 / 3, accuracy: 0.0001)
    }

    func testHourlyQuotes() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Africa/Dar_es_Salaam")!
        let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 31, hour: 9, minute: 30))!
        let pool = Quote.of(Quote.Category.usual)
        let quotes = ReminderPlan.quotes(from: pool, first: 8, to: 21, now: now, calendar: calendar)
        XCTAssertEqual(calendar.component(.hour, from: quotes[0].date), 10, "Not the hours that have passed")
        XCTAssertEqual(quotes.count, 12 + 6 * 14)
        XCTAssertEqual(Set(quotes.map(\.identifier)).count, quotes.count)
        XCTAssertEqual(Set(quotes.map(\.message)).count, quotes.count, "None comes twice in a week")
        XCTAssertTrue(quotes.allSatisfy { $0.message.count <= Quote.notificationLength })
        let without = ReminderPlan.quotes(from: pool, first: 8, to: 21, hiding: [quotes[0].message], now: now, calendar: calendar)
        XCTAssertFalse(without.map(\.message).contains(quotes[0].message))
        XCTAssertTrue(ReminderPlan.quotes(from: pool, first: 9, to: 8, now: now, calendar: calendar).isEmpty)

        let task = PlannedReminder(kind: .task, itemID: UUID(), title: "Later", date: now.addingTimeInterval(30 * 86_400))
        let filled = ReminderPlan.filling([task], with: quotes, now: now)
        XCTAssertEqual(filled.count, ReminderPlan.limit)
        XCTAssertEqual(filled.first, task, "A quote never pushes a reminder out")
    }

    func testQuoteCategories() {
        for category in Quote.Category.allCases {
            let list = Quote.of(category)
            XCTAssertFalse(list.isEmpty, "\(category) has no quotations")
            XCTAssertTrue(list.allSatisfy { !$0.text.isEmpty && !$0.source.isEmpty }, "\(category)")
        }
        XCTAssertEqual(Quote.of(Set(Quote.Category.allCases)).count, Quote.Category.allCases.reduce(0) { $0 + Quote.of($1).count })

        XCTAssertEqual(Quote.Category.chosen(nil, faithEnabled: false), Quote.Category.usual)
        XCTAssertEqual(Quote.Category.chosen(nil, faithEnabled: true), Quote.Category.usual.union([.bible]))
        XCTAssertEqual(Quote.Category.chosen("science,quran", faithEnabled: true), [.science, .quran])
        XCTAssertEqual(Quote.Category.chosen("not-a-topic", faithEnabled: true), [])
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
