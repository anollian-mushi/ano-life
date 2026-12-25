import XCTest
@testable import AnoCore

/// The page for the Mac (`mac/`) has the same rules in another language. Its test writes down what it found for an
/// invented backup, and this one works it out again. When one side changes, change both and run `mac/tests/test.mjs --write`.
final class MacPageTests: XCTestCase {
    private struct Expected: Decodable {
        let now: Date
        let balance, netWorth, setAside, income, spent: String
        let categories: [[String]]
        let interest: [String]
        let streak: Int
        let quotes: [String: String]
    }

    func testBothSidesAgree() throws {
        let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../../../../mac/tests")
        let expected = try JSONDecoder().decode(Expected.self, from: Data(contentsOf: folder.appendingPathComponent("expected.json")))
        let document = try BackupDocument.decode(Data(contentsOf: folder.appendingPathComponent("demo.json")))
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "Africa/Dar_es_Salaam"))
        let now = expected.now, money = document.money
        func amount(_ text: String) throws -> Decimal { try XCTUnwrap(Decimal(storedText: text)) }

        let entries = try money.transactions.map { MoneyEntry(kind: try XCTUnwrap(TransactionKind(rawValue: $0.kind)), amount: try amount($0.amount), currency: $0.currency, category: $0.category, date: $0.date) }
        let loans: [LoanStatus] = try (money.loans ?? []).map { loan in
            let interest = try XCTUnwrap(LoanInterest(kind: loan.interestKind, percent: try amount(loan.interestPercent)))
            return LoanStatus(direction: try XCTUnwrap(LoanDirection(rawValue: loan.direction)), principal: try amount(loan.amount), currency: try XCTUnwrap(Currency(code: loan.currency)),
                              interest: interest, startedAt: loan.startedAt, settledAt: loan.settledAt, repayments: try loan.repayments.map { try amount($0.amount) },
                              affectsBalance: loan.affectsBalance, on: now, calendar: calendar)
        }
        let position = MoneyPosition(
            entries: entries, currency: "TZS", setAside: try money.savings.flatMap(\.contributions).reduce(0) { $0 + (try amount($1.amount)) },
            holdings: try money.investments.map { .init(cost: try amount($0.cost), value: try amount($0.value), returns: try amount($0.returns), paidFromBalance: $0.paidFromBalance) }, loans: loans)
        XCTAssertEqual([position.balance, position.netWorth, position.setAside], [try amount(expected.balance), try amount(expected.netWorth), try amount(expected.setAside)])
        XCTAssertEqual(loans.map(\.interest), try expected.interest.map(amount))

        let report = MoneyReport(entries: entries, currency: "TZS", period: calendar.dateInterval(of: .month, for: now))
        XCTAssertEqual([report.income, report.expenses], [try amount(expected.income), try amount(expected.spent)])
        XCTAssertEqual(report.expensesByCategory.map(\.category), expected.categories.map { $0[0] })
        XCTAssertEqual(report.expensesByCategory.map(\.amount), try expected.categories.map { try amount($0[1]) })

        let mind = document.mind
        var learned: [Date] = mind.subjects.flatMap(\.sessions).map(\.startedAt)
        learned += mind.cards.flatMap(\.reviews).map(\.date)
        learned += mind.quizzes.flatMap(\.attempts).map(\.date)
        XCTAssertEqual(LearningStats.streak(learned, now: now, calendar: calendar), expected.streak)
        for (offset, text) in expected.quotes {
            let day = try XCTUnwrap(calendar.date(byAdding: .day, value: try XCTUnwrap(Int(offset)), to: now))
            XCTAssertEqual(Quote.ofTheDay(.all, on: day, hiding: Set(document.settings.hiddenQuotes ?? []), calendar: calendar).text, text)
        }
    }
}
