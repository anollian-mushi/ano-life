import Foundation
import XCTest
@testable import AnoCore

final class WeatherTests: XCTestCase {
    private let place = WeatherPlace(name: "Town", region: "", latitude: -6.82349, longitude: 39.26951)

    func testPositionIsRounded() throws {
        XCTAssertEqual(place.latitude, -6.82)
        let url = try XCTUnwrap(OpenMeteo.forecastURL(place)).absoluteString
        XCTAssertTrue(url.contains("latitude=-6.82&longitude=39.27"))
        XCTAssertFalse(url.contains("Town"))
    }

    func testForecastWithGaps() throws {
        let data = Data("""
        {"timezone":"Africa/Dar_es_Salaam","hourly":{"time":[0,3600,7200],"temperature_2m":[20.5,null,22],"weather_code":[0,1,95],"precipitation_probability":[5,6]},
         "daily":{"time":[0],"weather_code":[61],"temperature_2m_max":[30],"temperature_2m_min":[20]}}
        """.utf8)
        let report = try OpenMeteo.report(data, place: place, now: Date(timeIntervalSince1970: 100))
        XCTAssertEqual(report.hours.map(\.code), [0, 95])
        XCTAssertNil(report.hours[1].rainChance)
        XCTAssertEqual(report.hour(at: Date(timeIntervalSince1970: 3599))?.temperature, 20.5)
        XCTAssertNil(report.hour(at: Date(timeIntervalSince1970: 3700)))
        XCTAssertNil(report.hour(at: Date(timeIntervalSince1970: 10_800)))
        XCTAssertNil(report.days[0].rain)
        XCTAssertEqual(report.day(at: Date(timeIntervalSince1970: 5000))?.high, 30)
        XCTAssertTrue(report.isCurrent(at: Date(timeIntervalSince1970: 200)))
        XCTAssertFalse(report.isCurrent(at: Date(timeIntervalSince1970: 90_000)))
        XCTAssertEqual(report.trimmed(from: Date(timeIntervalSince1970: 7300)).hours.count, 1)
        XCTAssertThrowsError(try OpenMeteo.report(Data("{}".utf8), place: place))
        XCTAssertEqual(try OpenMeteo.places(Data("{}".utf8)), [])
    }

    func testRealAnswers() throws {
        guard let folder = ProcessInfo.processInfo.environment["WEATHER_ANSWERS"] else { throw XCTSkip("No saved answers") }
        let report = try OpenMeteo.report(Data(contentsOf: URL(fileURLWithPath: "\(folder)/fc.json")), place: place)
        XCTAssertEqual(report.hours.count, 168)
        XCTAssertEqual(report.days.count, 7)
        XCTAssertFalse(report.hours.contains { WeatherCode.text($0.code) == "Unknown" })
        let found = try OpenMeteo.places(Data(contentsOf: URL(fileURLWithPath: "\(folder)/geo.json")))
        print(found.map { "\($0.name) – \($0.region)" })
        XCTAssertEqual(found.first?.name, "Dar es Salaam")
    }

    func testLockScreenReminders() {
        let now = Date(timeIntervalSince1970: 1_000_000)
        func item(_ title: String, _ offset: Double, overdue: Bool = false) -> WidgetSnapshot.Reminder {
            .init(kind: "loan", title: title, date: now.addingTimeInterval(offset), isOverdue: overdue)
        }
        var snapshot = WidgetSnapshot(openTasks: [], completions: [])
        XCTAssertEqual(snapshot.reminders(at: now), [])
        snapshot.reminders = [item("late loan", -90_000, overdue: true), item("past", -10), item("next", 10), item("later", 500)]
        XCTAssertEqual(snapshot.reminders(at: now).map(\.title), ["late loan", "next", "later"])
        XCTAssertEqual(snapshot.reminders(at: now.addingTimeInterval(20)).map(\.title), ["late loan", "later"])
        snapshot.reminders = [.init(kind: "activity", title: "Read", date: now.addingTimeInterval(-60), end: now.addingTimeInterval(60))]
        XCTAssertEqual(snapshot.reminders(at: now).count, 1, "Shown until it ends")
        XCTAssertEqual(snapshot.reminders(at: now.addingTimeInterval(60)).count, 0)
    }
}
