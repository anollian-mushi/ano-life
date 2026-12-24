import AnoCore
import CoreData

/// All writes to AnoFunds. Every amount is checked and rounded to its currency first.
struct MoneyStore {
    let context: NSManagedObjectContext

    enum SavingError: Error {
        case moreThanSaved
    }

    // MARK: Transactions

    @discardableResult
    func save(_ record: TransactionRecord?, kind: TransactionKind, amount: Decimal, currency: String,
              category: String, notes: String, date: Date) throws -> TransactionRecord {
        let (amount, currency) = try MoneyRules.validated(amount, currency: currency)
        let item = record ?? make { (new: TransactionRecord) in
            new.id = UUID()
            new.createdAt = Date()
        }
        item.kindRaw = kind.rawValue
        item.amountText = amount.storedText
        item.currency = currency.code
        item.category = kind == .opening ? "" : trimmed(category)
        item.notes = trimmed(notes)
        item.date = date
        try context.saveOrRollback()
        return item
    }

    // MARK: Repeating

    @discardableResult
    func save(_ record: RepeatingRecord?, kind: TransactionKind, amount: Decimal, currency: String, category: String,
              notes: String, frequency: RecurrenceRule.Frequency, interval: Int, nextDate: Date, reminds: Bool) throws -> RepeatingRecord {
        let (amount, currency) = try MoneyRules.validated(amount, currency: currency)
        let item = record ?? make { (new: RepeatingRecord) in new.id = UUID() }
        item.kindRaw = kind.rawValue
        item.amountText = amount.storedText
        item.currency = currency.code
        item.category = trimmed(category)
        item.notes = trimmed(notes)
        item.nextDate = Planner.dueDay(nextDate)
        item.rule = RecurrenceRule(frequency: frequency, interval: interval,
                                   anchorDay: Calendar.current.component(.day, from: nextDate)).storedValue
        item.reminds = reminds
        try context.saveOrRollback()
        return item
    }

    /// Records this payment, or skips it, and moves on to the next date. Missed dates are not
    /// skipped: each one stays due until the user decides.
    func settle(_ item: RepeatingRecord, recording: Bool) throws {
        guard let due = item.nextDate else { return }
        if recording {
            let (amount, currency) = try MoneyRules.validated(item.amount, currency: item.currency)
            _ = make { (new: TransactionRecord) in
                new.id = UUID()
                new.createdAt = Date()
                new.kindRaw = item.kindRaw
                new.amountText = amount.storedText
                new.currency = currency.code
                new.category = item.category
                new.notes = item.notes
                new.date = due
            }
        }
        item.nextDate = item.recurrence.nextDate(after: due, now: due)
        try context.saveOrRollback()
    }

    // MARK: Budgets

    /// One budget per category and currency: saving again replaces the amount.
    func saveBudget(category: String, amount: Decimal, currency: String) throws {
        let (amount, currency) = try MoneyRules.validated(amount, currency: currency)
        let category = trimmed(category)
        if category.isEmpty { throw DraftError.emptyTitle }
        let existing = try context.fetch(BudgetRecord.fetchRequest())
            .first { $0.currency == currency.code && $0.category == category }
        let item = existing ?? make { (new: BudgetRecord) in
            new.id = UUID()
            new.category = category
            new.currency = currency.code
        }
        item.amountText = amount.storedText
        try context.saveOrRollback()
    }

    // MARK: Savings

    @discardableResult
    func save(_ record: SavingRecord?, title: String, target: Decimal, currency: String, targetDate: Date?) throws -> SavingRecord {
        let (target, currency) = try MoneyRules.validated(target, currency: currency)
        let title = try GoalDraft(title: title).validated().title
        let item = record ?? make { (new: SavingRecord) in
            new.id = UUID()
            new.createdAt = Date()
        }
        item.title = title
        item.targetText = target.storedText
        // Changing the currency would change what the saved amounts mean.
        if (item.contributions ?? []).isEmpty { item.currency = currency.code }
        item.targetDate = targetDate.map { Planner.dueDay($0) }
        try context.saveOrRollback()
        return item
    }

    func contribute(_ amount: Decimal, to saving: SavingRecord, takingOut: Bool = false) throws {
        let (amount, _) = try MoneyRules.validated(amount, currency: saving.currency)
        if takingOut, amount > saving.saved { throw SavingError.moreThanSaved }
        _ = make { (new: ContributionRecord) in
            new.id = UUID()
            new.amountText = (takingOut ? -amount : amount).storedText
            new.date = Date()
            new.saving = saving
        }
        try context.saveOrRollback()
        context.refresh(saving, mergeChanges: true)
    }

    // MARK: Investments

    @discardableResult
    func save(_ record: InvestmentRecord?, name: String, category: String, cost: Decimal, value: Decimal, returns: Decimal,
              currency: String, purchasedAt: Date, paidFromBalance: Bool, notes: String) throws -> InvestmentRecord {
        let (cost, currency) = try MoneyRules.validated(cost, currency: currency)
        let (value, _) = try MoneyRules.validated(value, currency: currency.code, allowsZero: true)
        let (returns, _) = try MoneyRules.validated(returns, currency: currency.code, allowsZero: true)
        let name = try GoalDraft(title: name).validated().title
        let item = record ?? make { (new: InvestmentRecord) in new.id = UUID() }
        if item.valuedAt == nil || item.value != value { item.valuedAt = Date() }
        item.name = name
        item.category = trimmed(category)
        item.costText = cost.storedText
        item.valueText = value.storedText
        item.returnsText = returns.storedText
        item.currency = currency.code
        item.purchasedAt = purchasedAt
        item.paidFromBalance = paidFromBalance
        item.notes = trimmed(notes)
        try context.saveOrRollback()
        return item
    }

    func delete(_ object: NSManagedObject) throws {
        context.delete(object)
        try context.saveOrRollback()
    }

    private func make<Record: NSManagedObject>(_ setUp: (Record) -> Void) -> Record {
        let record = Record(context: context)
        setUp(record)
        return record
    }

    private func trimmed(_ text: String) -> String { text.trimmingCharacters(in: .whitespacesAndNewlines) }
}
