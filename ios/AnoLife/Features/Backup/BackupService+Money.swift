import AnoCore
import CoreData

extension BackupService {
    func makeMoney(now: Date) throws -> BackupDocument.Money {
        var money = BackupDocument.Money()
        money.transactions = try context.fetch(TransactionRecord.fetchRequest()).map {
            .init(id: $0.id ?? UUID(), kind: $0.kind.rawValue, amount: $0.amount.storedText, currency: $0.currency,
                  category: $0.category, notes: $0.notes, date: $0.date ?? now, createdAt: $0.createdAt)
        }
        money.repeating = try context.fetch(RepeatingRecord.fetchRequest()).map {
            .init(id: $0.id ?? UUID(), kind: $0.kind.rawValue, amount: $0.amount.storedText, currency: $0.currency,
                  category: $0.category, notes: $0.notes, rule: $0.recurrence.storedValue, nextDate: $0.nextDate ?? now, reminds: $0.reminds)
        }
        money.budgets = try context.fetch(BudgetRecord.fetchRequest()).map {
            .init(id: $0.id ?? UUID(), category: $0.category, amount: $0.amount.storedText, currency: $0.currency)
        }
        money.savings = try context.fetch(SavingRecord.fetchRequest()).map { saving in
            .init(id: saving.id ?? UUID(), title: saving.title, target: saving.target.storedText, currency: saving.currency,
                  targetDate: saving.targetDate, createdAt: saving.createdAt,
                  contributions: saving.history.map { .init(id: $0.id ?? UUID(), amount: $0.amount.storedText, date: $0.date ?? now) })
        }
        money.investments = try context.fetch(InvestmentRecord.fetchRequest()).map {
            .init(id: $0.id ?? UUID(), name: $0.name, category: $0.category, cost: $0.cost.storedText, value: $0.value.storedText,
                  returns: $0.returns.storedText, currency: $0.currency, purchasedAt: $0.purchasedAt ?? now,
                  valuedAt: $0.valuedAt ?? now, paidFromBalance: $0.paidFromBalance, notes: $0.notes)
        }
        money.loans = try context.fetch(LoanRecord.fetchRequest()).map { loan in
            .init(id: loan.id ?? UUID(), direction: loan.direction.rawValue, person: loan.person, amount: loan.amount.storedText,
                  currency: loan.currency, startedAt: loan.startedAt ?? now, dueAt: loan.dueAt, settledAt: loan.settledAt,
                  interestKind: loan.interest.kind, interestPercent: loan.interest.percent.storedText,
                  remindDaysBefore: loan.remindDaysBefore < 0 ? nil : Int(loan.remindDaysBefore), affectsBalance: loan.affectsBalance,
                  notes: loan.notes,
                  repayments: loan.history.map { .init(id: $0.id ?? UUID(), amount: $0.amount.storedText, date: $0.date ?? now) })
        }
        return money
    }

    /// Deletes and inserts without saving; the caller saves everything at once.
    func replaceMoney(with money: BackupDocument.Money) throws {
        for item in try context.fetch(TransactionRecord.fetchRequest()) { context.delete(item) }
        for item in try context.fetch(RepeatingRecord.fetchRequest()) { context.delete(item) }
        for item in try context.fetch(BudgetRecord.fetchRequest()) { context.delete(item) }
        for item in try context.fetch(SavingRecord.fetchRequest()) { context.delete(item) }
        for item in try context.fetch(InvestmentRecord.fetchRequest()) { context.delete(item) }

        for item in try context.fetch(LoanRecord.fetchRequest()) { context.delete(item) }

        for saved in money.transactions {
            let item = TransactionRecord(context: context)
            item.id = saved.id
            item.kindRaw = saved.kind
            item.amountText = saved.amount
            item.currency = saved.currency
            item.category = saved.category
            item.notes = saved.notes
            item.date = saved.date
            item.createdAt = saved.createdAt
        }
        for saved in money.repeating {
            let item = RepeatingRecord(context: context)
            item.id = saved.id
            item.kindRaw = saved.kind
            item.amountText = saved.amount
            item.currency = saved.currency
            item.category = saved.category
            item.notes = saved.notes
            item.rule = saved.rule
            item.nextDate = saved.nextDate
            item.reminds = saved.reminds
        }
        for saved in money.budgets {
            let item = BudgetRecord(context: context)
            item.id = saved.id
            item.category = saved.category
            item.amountText = saved.amount
            item.currency = saved.currency
        }
        for saved in money.savings {
            let item = SavingRecord(context: context)
            item.id = saved.id
            item.title = saved.title
            item.targetText = saved.target
            item.currency = saved.currency
            item.targetDate = saved.targetDate
            item.createdAt = saved.createdAt
            for part in saved.contributions {
                let contribution = ContributionRecord(context: context)
                contribution.id = part.id
                contribution.amountText = part.amount
                contribution.date = part.date
                contribution.saving = item
            }
        }
        for saved in money.loans ?? [] {
            let item = LoanRecord(context: context)
            item.id = saved.id
            item.directionRaw = saved.direction
            item.person = saved.person
            item.amountText = saved.amount
            item.currency = saved.currency
            item.startedAt = saved.startedAt
            item.dueAt = saved.dueAt
            item.settledAt = saved.settledAt
            item.interestKind = saved.interestKind
            item.interestText = saved.interestPercent
            item.remindDaysBefore = Int16(clamping: saved.remindDaysBefore ?? -1)
            item.affectsBalance = saved.affectsBalance
            item.notes = saved.notes
            for part in saved.repayments {
                let repayment = RepaymentRecord(context: context)
                repayment.id = part.id
                repayment.amountText = part.amount
                repayment.date = part.date
                repayment.loan = item
            }
        }
        for saved in money.investments {
            let item = InvestmentRecord(context: context)
            item.id = saved.id
            item.name = saved.name
            item.category = saved.category
            item.costText = saved.cost
            item.valueText = saved.value
            item.returnsText = saved.returns
            item.currency = saved.currency
            item.purchasedAt = saved.purchasedAt
            item.valuedAt = saved.valuedAt
            item.paidFromBalance = saved.paidFromBalance
            item.notes = saved.notes
        }
    }
}
