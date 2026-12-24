import AnoCore
import CoreData

/// Prepares every topic a money widget can show, in the main currency.
struct MoneyWidgetFigures {
    let context: NSManagedObjectContext

    func make(currency: String, now: Date) throws -> WidgetSnapshot.Finance {
        typealias Line = WidgetSnapshot.Finance.Line
        let period = Calendar.current.dateInterval(of: .month, for: now) ?? DateInterval(start: now, duration: 0)
        let entries = try context.fetch(TransactionRecord.fetchRequest()).map(\.entry)
        let report = MoneyReport(entries: entries, currency: currency, period: period)
        let savings = try context.fetch(SavingRecord.fetchRequest()).filter { $0.currency == currency }
        let holdings = try context.fetch(InvestmentRecord.fetchRequest()).filter { $0.currency == currency }.map(\.holding)
        let loans = try context.fetch(LoanRecord.fetchRequest()).filter { $0.currency == currency }
        let budgets = try context.fetch(BudgetRecord.fetchRequest()).filter { $0.currency == currency }
        let position = MoneyPosition(entries: entries, currency: currency, setAside: savings.reduce(0) { $0 + $1.saved },
                                     holdings: holdings, loans: loans.map { $0.status(on: now) })

        var balance = [Line("Recorded balance", position.balance.money(currency)), Line("Net worth (estimate)", position.netWorth.money(currency))]
        if position.setAside != 0 { balance.append(Line("Available", position.available.money(currency))) }
        if position.investments != 0 { balance.append(Line("Investments", position.investments.money(currency))) }

        let spent = Dictionary(uniqueKeysWithValues: report.expensesByCategory.map { ($0.category, $0.amount) })
        let budgetLines = budgets.map { budget -> (Double, Line) in
            let used = spent[budget.category] ?? 0, left = budget.amount - used
            let share = budget.amount > 0 ? NSDecimalNumber(decimal: used / budget.amount).doubleValue : 0
            let text = left < 0 ? "\((-left).money(currency)) over" : "\(left.money(currency)) left"
            return (share, Line(budget.category, text, progress: share, isWarning: left < 0))
        }
        let open = loans.filter(\.isOpen).sorted { ($0.dueAt ?? .distantFuture) < ($1.dueAt ?? .distantFuture) }

        return .init(month: period.start, topics: [
            .month: [Line("Income", report.income.money(currency)), Line("Expenses", report.expenses.money(currency)),
                     Line("Difference", report.balance.money(currency))],
            .balance: balance,
            // The tightest budget first.
            .budgets: budgetLines.sorted { $0.0 > $1.0 }.map(\.1),
            .savings: savings.map { Line($0.title, $0.saved.money(currency), progress: $0.progress) },
            .loans: open.map { loan in
                Line(loan.direction == .lent ? "\(loan.person) owes you" : "You owe \(loan.person)",
                     loan.status(on: now).outstanding.money(currency), isWarning: loan.isOverdue)
            },
        ])
    }
}
