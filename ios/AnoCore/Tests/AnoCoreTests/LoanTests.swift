import Foundation
import XCTest
@testable import AnoCore

final class LoanTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Africa/Dar_es_Salaam")!
        return calendar
    }
    private let tzs = Currency(code: "TZS")!

    private func day(_ month: Int, _ day: Int, year: Int = 2026) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12))!
    }

    private func status(_ direction: LoanDirection = .lent, _ interest: LoanInterest = .none, repaid: [Decimal] = [], settled: Date? = nil,
                        affects: Bool = true, on date: Date? = nil) -> LoanStatus {
        LoanStatus(direction: direction, principal: 100_000, currency: tzs, interest: interest, startedAt: day(1, 1), settledAt: settled,
                   repayments: repaid, affectsBalance: affects, on: date ?? day(3, 1), calendar: calendar)
    }

    func testWithoutInterest() {
        let loan = status(repaid: [30_000, 20_000])
        XCTAssertEqual(loan.outstanding, 50_000)
        XCTAssertEqual(loan.progress, 0.5)
        XCTAssertEqual(status(repaid: [120_000]).outstanding, 0, "paying too much is not a new debt")
    }

    func testInterest() {
        XCTAssertEqual(status(.lent, .flat(10)).total, 110_000)
        XCTAssertEqual(status(.lent, .yearly(12), on: day(1, 1, year: 2027)).interest, 12_000)
        XCTAssertEqual(status(.lent, .yearly(12), on: day(1, 1)).interest, 0)
        XCTAssertEqual(status(.lent, .yearly(12), on: day(12, 31, year: 2025)).interest, 0, "before it began")
        XCTAssertEqual(status(.lent, .yearly(Decimal(string: "36.5")!), settled: day(1, 11), on: day(6, 1)).interest, 1_000, "stops when settled")
        for bad in ["weekly", "flat"] { XCTAssertNil(LoanInterest(kind: bad, percent: 0)) }
    }

    func testLoansNeverLookLikeIncomeAndKeepNetWorthRight() {
        let salary = MoneyEntry(kind: .income, amount: 500_000, currency: "TZS", category: "", date: day(1, 1))
        func position(_ loans: [LoanStatus]) -> MoneyPosition {
            MoneyPosition(entries: [salary], currency: "TZS", setAside: 0, holdings: [], loans: loans)
        }
        let lent = position([status(repaid: [40_000])])
        XCTAssertEqual([lent.balance, lent.owedToMe, lent.netWorth], [440_000, 60_000, 500_000])
        let borrowed = position([status(.borrowed, repaid: [40_000])])
        XCTAssertEqual([borrowed.balance, borrowed.owedByMe, borrowed.netWorth], [560_000, 60_000, 500_000])
        XCTAssertEqual(position([status(settled: day(2, 1))]).netWorth, 400_000, "a forgiven loan is a loss")
        XCTAssertEqual(position([status(affects: false)]).balance, 500_000)
        XCTAssertEqual(MoneyReport(entries: [salary], currency: "TZS").income, 500_000)
    }

    func testReminders() {
        let id = UUID()
        let plan = LoanReminders.plan(id: id, title: "Asha", dueAt: day(5, 10), daysBefore: 2, calendar: calendar)
        XCTAssertEqual(plan.map(\.title), ["Asha: due in 2 days", "Asha: due today", "Asha: overdue"])
        XCTAssertEqual(plan.map { calendar.component(.day, from: $0.date) }, [8, 10, 13])
        XCTAssertEqual(plan.map { calendar.component(.hour, from: $0.date) }, [9, 9, 9])
        XCTAssertEqual(Set(plan.map(\.identifier)).count, 3)
        XCTAssertTrue(plan.allSatisfy { PlannedReminder.isOwn($0.identifier) })
        XCTAssertEqual(LoanReminders.plan(id: id, title: "", dueAt: day(5, 10), daysBefore: 0, calendar: calendar).count, 2)
        XCTAssertEqual(LoanReminders.plan(id: id, title: "", dueAt: day(5, 10), daysBefore: nil, calendar: calendar), [])
        XCTAssertEqual(LoanReminders.plan(id: id, title: "", dueAt: nil, daysBefore: 1, calendar: calendar), [])
    }
}
