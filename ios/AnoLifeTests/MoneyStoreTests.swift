import AnoCore
import CoreData
import XCTest
@testable import AnoLife

final class MoneyStoreTests: XCTestCase {
    private var controller: PersistenceController!
    private var context: NSManagedObjectContext { controller.container.viewContext }
    private var store: MoneyStore { MoneyStore(context: context) }

    override func setUpWithError() throws {
        controller = try PersistenceController(location: .inMemory)
    }

    func testAmountsStayExactInTheDatabase() throws {
        for _ in 0..<10 {
            try store.save(nil, kind: .income, amount: Decimal(string: "0.1")!, currency: "USD", category: "", notes: "", date: Date())
        }
        context.reset()
        let entries = try context.fetch(TransactionRecord.fetchRequest()).map(\.entry)
        XCTAssertEqual(MoneyReport(entries: entries, currency: "USD").income, 1)
    }

    func testInvalidAmountsAreNotSaved() throws {
        for amount in [Decimal(0), -5, Decimal(string: "0.001")!] {
            XCTAssertThrowsError(try store.save(nil, kind: .expense, amount: amount, currency: "USD", category: "", notes: "", date: Date()))
        }
        XCTAssertEqual(try context.count(for: TransactionRecord.fetchRequest()), 0)
        XCTAssertThrowsError(try MoneyInput.amount("12abc"))
    }

    func testRepeatingPaymentsAreRecordedOnlyOnRequest() throws {
        let start = Planner.dueDay(Calendar.current.date(from: DateComponents(year: 2026, month: 1, day: 31))!)
        let rent = try store.save(nil, kind: .expense, amount: 300, currency: "TZS", category: "Rent", notes: "",
                                  frequency: .monthly, interval: 1, nextDate: start, reminds: false)
        XCTAssertEqual(try context.count(for: TransactionRecord.fetchRequest()), 0)
        try store.settle(rent, recording: true)
        let recorded = try XCTUnwrap(context.fetch(TransactionRecord.fetchRequest()).first)
        XCTAssertEqual(recorded.date, start)
        XCTAssertEqual(recorded.amount, 300)
        // Overdue months are offered one by one, and the 31st survives February.
        XCTAssertEqual(Calendar.current.dateComponents([.month, .day], from: try XCTUnwrap(rent.nextDate)), DateComponents(month: 2, day: 28))
        try store.settle(rent, recording: false)
        XCTAssertEqual(Calendar.current.dateComponents([.month, .day], from: try XCTUnwrap(rent.nextDate)), DateComponents(month: 3, day: 31))
        XCTAssertEqual(try context.count(for: TransactionRecord.fetchRequest()), 1)
    }

    func testSavings() throws {
        let saving = try store.save(nil, title: "Laptop", target: 1000, currency: "TZS", targetDate: nil)
        try store.contribute(400, to: saving)
        try store.contribute(150, to: saving, takingOut: true)
        XCTAssertEqual(saving.saved, 250)
        XCTAssertEqual(saving.progress, 0.25, accuracy: 0.0001)
        XCTAssertThrowsError(try store.contribute(251, to: saving, takingOut: true))
        try store.save(saving, title: "Laptop", target: 1000, currency: "USD", targetDate: nil)
        XCTAssertEqual(saving.currency, "TZS", "the currency is fixed once money was added")
    }

    func testSavingABudgetAgainReplacesIt() throws {
        try store.saveBudget(category: "Food", amount: 100, currency: "TZS")
        try store.saveBudget(category: " Food ", amount: 200, currency: "TZS")
        try store.saveBudget(category: "Food", amount: 5, currency: "USD")
        let budgets = try context.fetch(BudgetRecord.fetchRequest())
        XCTAssertEqual(budgets.count, 2)
        XCTAssertEqual(budgets.first { $0.currency == "TZS" }?.amount, 200)
    }

    func testInvestmentGainAndExport() throws {
        let item = try store.save(nil, name: "Fund", category: "", cost: 100, value: 90, returns: 15, currency: "TZS",
                                  purchasedAt: Date(), paidFromBalance: true, notes: "")
        XCTAssertEqual(item.gain, 5)
        let transaction = try store.save(nil, kind: .expense, amount: Decimal(string: "7.50")!, currency: "USD", category: "A,B",
                                         notes: "=1+1", date: Date())
        let lines = MoneyReportView.csv([transaction]).components(separatedBy: "\r\n")
        XCTAssertTrue(lines[1].hasSuffix("Expense,-7.5,USD,\"A,B\",'=1+1"), lines[1])
    }

    func testLoanIsClosedWhenPaidAndCanBeReopened() throws {
        let loan = try store.save(nil, direction: .lent, person: " Asha ", amount: 1000, currency: "TZS", startedAt: Date(),
                                  dueAt: Planner.move(Date(), byDays: 5), interest: .flat(10), remindDaysBefore: 1, affectsBalance: true, notes: "")
        XCTAssertEqual(loan.person, "Asha")
        XCTAssertEqual(loan.reminders.count, 3)
        try store.repay(loan, amount: 600, date: Date())
        XCTAssertEqual(loan.status().outstanding, 500)
        XCTAssertThrowsError(try store.repay(loan, amount: 501, date: Date()))
        try store.repay(loan, amount: 500, date: Date())
        XCTAssertNotNil(loan.settledAt)
        XCTAssertFalse(loan.isOpen)
        XCTAssertEqual(loan.reminders, [])
        try store.delete(try XCTUnwrap(loan.history.first { $0.amount == 500 }), from: loan)
        XCTAssertTrue(loan.isOpen)
        XCTAssertEqual(loan.status().outstanding, 500)
    }

    func testOverdueLoansAndWidgetFigures() throws {
        try store.save(nil, direction: .borrowed, person: "Bank", amount: 1000, currency: "TZS", startedAt: Planner.move(Date(), byDays: -30),
                       dueAt: Planner.move(Date(), byDays: -2), interest: .none, remindDaysBefore: nil, affectsBalance: false, notes: "")
        try store.saveBudget(category: "Food", amount: 100, currency: "TZS")
        try store.save(nil, kind: .expense, amount: 150, currency: "TZS", category: "Food", notes: "", date: Date())
        let loan = try XCTUnwrap(context.fetch(LoanRecord.fetchRequest()).first)
        XCTAssertTrue(loan.isOverdue)
        let finance = try MoneyWidgetFigures(context: context).make(currency: "TZS", now: Date())
        XCTAssertEqual(finance.lines(.loans).map(\.isWarning), [true])
        XCTAssertEqual(finance.lines(.budgets).first?.isWarning, true)
        XCTAssertEqual(finance.lines(.savings), [])
        XCTAssertFalse(finance.lines(.balance).isEmpty)
    }
}
