import Foundation
import XCTest
@testable import AnoCore

final class WidgetSnapshotTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_773_144_000) // 2026-03-10 12:00 UTC
    private var utc: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }

    func testPendingCompletionsMoveTasksToDoneOnce() {
        let a = WidgetSnapshot.Item(id: UUID(), title: "a"), b = WidgetSnapshot.Item(id: UUID(), title: "b")
        let snapshot = WidgetSnapshot(openTasks: [a, b], completions: [])
        // The second completion is for a task the app has already recorded.
        let result = snapshot.applying([.init(taskID: a.id, completedAt: now), .init(taskID: UUID(), completedAt: now)])
        XCTAssertEqual(result.openTasks, [b])
        XCTAssertEqual(result.summary(at: now, calendar: utc).completedToday, 1)
    }

    func testCountsRollOverAtMidnightWithoutANewSnapshot() {
        let snapshot = WidgetSnapshot(openTasks: [.init(id: UUID(), title: "today", dueDate: now)], completions: [now])
        let today = snapshot.summary(at: now, calendar: utc)
        XCTAssertEqual([today.completedToday, today.dueToday, today.overdue], [1, 1, 0])
        let tomorrow = snapshot.summary(at: now.addingTimeInterval(86_400), calendar: utc)
        XCTAssertEqual([tomorrow.completedToday, tomorrow.dueToday, tomorrow.overdue], [0, 0, 1])
    }

    func testExchangeFiles() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let exchange = WidgetExchange(storage: FolderStorage(directory: directory))
        XCTAssertNil(exchange.snapshot())
        XCTAssertEqual(exchange.pendingCompletions(), [])

        let snapshot = WidgetSnapshot(openTasks: [.init(id: UUID(), title: "x")], completions: [now])
        try exchange.write(snapshot)
        XCTAssertEqual(exchange.snapshot(), snapshot)

        let completion = PendingCompletion(taskID: snapshot.openTasks[0].id, completedAt: now)
        try exchange.add(completion)
        try exchange.add(completion)
        XCTAssertEqual(exchange.pendingCompletions(), [completion])
        exchange.remove([completion])
        XCTAssertEqual(exchange.pendingCompletions(), [])

        XCTAssertNil(exchange.lastSeen())
        exchange.markSeen(at: now)
        XCTAssertEqual(exchange.lastSeen(), now)
    }
}

final class SigningProfileTests: XCTestCase {
    private func profile(_ entitlements: String) -> Data {
        Data([0x30, 0x82, 0xFF, 0x00]) + Data("""
        <?xml version="1.0" encoding="UTF-8"?><plist version="1.0"><dict><key>Entitlements</key>
        <dict>\(entitlements)</dict></dict></plist>
        """.utf8) + Data([0xA0, 0x00, 0xFF])
    }

    func testReadsGrantedGroups() throws {
        let result = try XCTUnwrap(SigningProfile(data: profile("""
        <key>application-identifier</key><string>TEAM.app</string>
        <key>keychain-access-groups</key><array><string>TEAM.*</string><string>com.apple.token</string></array>
        <key>com.apple.security.application-groups</key><array><string>group.renamed.TEAM</string></array>
        """)))
        XCTAssertEqual(result.appGroups, ["group.renamed.TEAM"])
        XCTAssertEqual(result.applicationIdentifier, "TEAM.app")
        XCTAssertEqual(result.sharedKeychainCandidates(defaultGroup: "TEAM.app"), ["TEAM.*"])
        XCTAssertEqual(result.sharedKeychainCandidates(defaultGroup: "TEAM.shared"), ["TEAM.*", "TEAM.shared"])
    }

    func testDroppedGroupsAndOtherFiles() {
        XCTAssertEqual(SigningProfile(data: profile(""))?.appGroups, [])
        XCTAssertNil(SigningProfile(data: Data("junk".utf8)))
    }
}

final class ReminderPlanTests: XCTestCase {
    func testReviewReminders() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let now = Date(timeIntervalSince1970: 1_773_144_000) // Tuesday 2026-03-10 12:00 UTC
        func plan(_ due: [Date]) -> [PlannedReminder] { ReminderPlan.reviews(dueDates: due, hour: 9, minute: 0, now: now, calendar: calendar) }
        XCTAssertEqual(plan([]), [])
        let result = plan([now, now.addingTimeInterval(3 * 86_400)])
        XCTAssertEqual(result.count, 6, "today's time has passed")
        XCTAssertEqual(result.first?.title, "1 flashcard to review")
        XCTAssertEqual(result.last?.title, "2 flashcards to review")
        XCTAssertEqual(Set(result.map(\.identifier)).count, 6)
    }

    func testKeepsSoonestFutureReminders() {
        let now = Date(timeIntervalSince1970: 0)
        let all = [30, -5, 10, 0, 20].map { PlannedReminder(kind: .task, itemID: UUID(), title: "", date: now.addingTimeInterval($0)) }
        XCTAssertEqual(ReminderPlan.upcoming(all, now: now, limit: 2).map(\.date.timeIntervalSince1970), [10, 20])
    }

    func testSuggestedReminderIsNeverAboutToPass() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 3 * 3600)!
        func suggested(_ hour: Int, _ minute: Int, _ second: Int = 0) -> [Int?] {
            let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 26, hour: hour, minute: minute, second: second))!
            let parts = calendar.dateComponents([.day, .hour, .minute, .second], from: Planner.suggestedReminder(after: now, calendar: calendar))
            return [parts.day, parts.hour, parts.minute, parts.second]
        }
        XCTAssertEqual(suggested(4, 30), [26, 5, 0, 0])
        XCTAssertEqual(suggested(4, 59, 59), [26, 6, 0, 0], "Not one second from now")
        XCTAssertEqual(suggested(5, 0), [26, 6, 0, 0])
        XCTAssertEqual(suggested(23, 55), [27, 1, 0, 0], "Over midnight")
    }
}
