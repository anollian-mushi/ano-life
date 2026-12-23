import Foundation
import XCTest
@testable import AnoCore

private func d(_ text: String) -> Decimal { Decimal(storedText: text)! }

final class DecimalTests: XCTestCase {
    func testExactAddition() {
        XCTAssertEqual((0..<10).reduce(Decimal(0)) { sum, _ in sum + d("0.1") }, 1)
    }

    func testStoredTextRoundTrip() {
        for text in ["0", "0.01", "-12.5", "999999999999999.99", "0.1"] { XCTAssertEqual(d(text).storedText, text) }
    }

    func testRejectsWhatIsNotANumber() {
        for bad in ["", "-", ".", "12abc", "1.2.3", "1,000", "1e5", "٣"] { XCTAssertNil(Decimal(storedText: bad), bad) }
    }

    func testUserInputFollowsTheRegion() {
        let us = Locale(identifier: "en_US"), de = Locale(identifier: "de_DE")
        XCTAssertEqual(Decimal(userInput: "1,234.50", locale: us), d("1234.5"))
        XCTAssertEqual(Decimal(userInput: "1.234,50", locale: de), d("1234.5"))
        XCTAssertEqual(Decimal(userInput: " 25 000 ", locale: us), 25000)
        XCTAssertNil(Decimal(userInput: "ten", locale: us))
    }

    func testCurrencies() throws {
        XCTAssertEqual(Currency(code: "jpy")?.rounded(d("10.6")), 11)
        XCTAssertEqual(Currency(code: "USD")?.rounded(d("2.345")), d("2.34"))
        XCTAssertEqual(Currency(code: "USD")?.rounded(d("2.355")), d("2.36"))
        XCTAssertEqual(Currency(code: "XOF")?.code, "XOF")
        XCTAssertNil(Currency(code: "US1"))
        XCTAssertThrowsError(try MoneyRules.validated(d("0.001"), currency: "USD")) { XCTAssertEqual($0 as? MoneyError, .amountNotPositive) }
        XCTAssertThrowsError(try MoneyRules.validated(d("9999999999999999"), currency: "USD")) { XCTAssertEqual($0 as? MoneyError, .amountTooLarge) }
        XCTAssertEqual(try MoneyRules.validated(0, currency: "TZS", allowsZero: true).0, 0)
    }
}

final class MoneyReportTests: XCTestCase {
    func testTotalsKeepCurrenciesAndPeriodsApart() {
        let start = Date(timeIntervalSince1970: 1000), end = Date(timeIntervalSince1970: 2000)
        func entry(_ kind: TransactionKind, _ amount: String, _ currency: String, _ category: String, _ time: TimeInterval) -> MoneyEntry {
            MoneyEntry(kind: kind, amount: d(amount), currency: currency, category: category, date: Date(timeIntervalSince1970: time))
        }
        let entries = [
            entry(.income, "100.10", "USD", "Salary", 1000), entry(.expense, "20.05", "USD", "Food", 1500),
            entry(.expense, "30", "USD", "Rent", 1500), entry(.expense, "9.95", "USD", "Food", 1999),
            entry(.expense, "5", "USD", "Food", 2000), entry(.expense, "7000", "TZS", "Food", 1500),
        ]
        let report = MoneyReport(entries: entries, currency: "USD", period: DateInterval(start: start, end: end))
        XCTAssertEqual(report.income, d("100.1"))
        XCTAssertEqual(report.expenses, 60)
        XCTAssertEqual(report.balance, d("40.1"))
        XCTAssertEqual(report.expensesByCategory.map(\.category), ["Food", "Rent"])
        XCTAssertEqual(MoneyReport(entries: entries, currency: "TZS").expenses, 7000)
        XCTAssertEqual(MoneyReport(entries: [], currency: "EUR").balance, 0)
    }
}

final class MoneyPositionTests: XCTestCase {
    func testNothingIsCountedTwice() {
        func entry(_ kind: TransactionKind, _ amount: Decimal) -> MoneyEntry {
            MoneyEntry(kind: kind, amount: amount, currency: "TZS", category: "", date: Date())
        }
        let position = MoneyPosition(
            entries: [entry(.opening, 1000), entry(.income, 500), entry(.expense, 200)], currency: "TZS", setAside: 100,
            holdings: [.init(cost: 300, value: 350, returns: 20, paidFromBalance: true),
                       .init(cost: 999, value: 50, returns: 0, paidFromBalance: false)])
        XCTAssertEqual(position.balance, 1020)
        XCTAssertEqual(position.available, 920)
        XCTAssertEqual(position.investments, 400)
        XCTAssertEqual(position.netWorth, 1420)
        XCTAssertEqual(MoneyReport(entries: [entry(.opening, 1000)], currency: "TZS").income, 0)
    }
}

final class InvestmentSimulationTests: XCTestCase {
    private func run(_ initial: Decimal, _ monthly: Decimal, _ years: Int, _ rate: Decimal, _ inflation: Decimal = 0,
                     _ compounding: InvestmentSimulation.Compounding) -> InvestmentSimulation.Year {
        InvestmentSimulation(initial: initial, monthly: monthly, years: years, annualReturn: rate, inflation: inflation, compounding: compounding).run().last!
    }

    func testKnownResults() {
        // 1000 × 1.1³
        XCTAssertEqual(run(1000, 0, 3, 10, 0, .yearly).value, 1331)
        // 1000 × 1.01¹² and the standard annuity 100 × (1.01¹² − 1) / 0.01
        XCTAssertEqual(run(1000, 0, 1, 12, 0, .monthly).value, d("1126.83"))
        XCTAssertEqual(run(0, 100, 1, 12, 0, .monthly).value, d("1268.25"))
        // 1000 × 1.02⁴
        XCTAssertEqual(run(1000, 0, 1, 8, 0, .quarterly).value, d("1082.43"))
    }

    func testNoReturnMeansOnlyWhatWasPaidIn() {
        for compounding in InvestmentSimulation.Compounding.allCases {
            let result = run(500, 50, 2, 0, 0, compounding)
            XCTAssertEqual(result.value, 1700)
            XCTAssertEqual(result.growth, 0)
        }
    }

    func testInflationAndLosses() {
        XCTAssertEqual(run(1100, 0, 1, 0, 10, .yearly).valueToday, 1000)
        XCTAssertEqual(run(1000, 0, 1, -50, 0, .yearly).value, 500)
    }

    func testLongRunsStayFinite() {
        let result = run(1_000_000, 100_000, 60, 30, 20, .monthly)
        XCTAssertFalse(result.value.isNaN)
        XCTAssertGreaterThan(result.value, result.paidIn)
        XCTAssertEqual(InvestmentSimulation(initial: 1, monthly: 0, years: 500, annualReturn: 1, inflation: 0, compounding: .yearly).run().count, 60)
    }
}

final class CSVTests: XCTestCase {
    func testQuotingAndFormulas() {
        XCTAssertEqual(CSV.text([["a,b", "say \"hi\"", "-5.20", "=SUM(A1)", "-cmd", "line\nbreak"]]),
                       "\"a,b\",\"say \"\"hi\"\"\",-5.20,'=SUM(A1),'-cmd,\"line\nbreak\"\r\n")
    }
}
