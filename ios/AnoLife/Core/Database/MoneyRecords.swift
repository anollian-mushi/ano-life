import AnoCore
import CoreData

// Amounts are stored as text. SQLite would otherwise keep them as binary floating point,
// which cannot hold 0.10 exactly.

@objc(TransactionRecord)
final class TransactionRecord: NSManagedObject, Identifiable {
    @NSManaged var id: UUID?
    @NSManaged var kindRaw: String
    @NSManaged var amountText: String
    @NSManaged var currency: String
    @NSManaged var category: String
    @NSManaged var notes: String
    @NSManaged var date: Date?
    @NSManaged var createdAt: Date?

    @nonobjc class func fetchRequest() -> NSFetchRequest<TransactionRecord> { NSFetchRequest(entityName: "TransactionRecord") }

    var kind: TransactionKind { TransactionKind(rawValue: kindRaw) ?? .expense }
    var amount: Decimal { Decimal(storedText: amountText) ?? 0 }
    var entry: MoneyEntry {
        MoneyEntry(kind: kind, amount: amount, currency: currency, category: category, date: date ?? .distantPast)
    }
}

/// Income or an expense that returns on a schedule. It is recorded only when the user says so.
@objc(RepeatingRecord)
final class RepeatingRecord: NSManagedObject, Identifiable {
    @NSManaged var id: UUID?
    @NSManaged var kindRaw: String
    @NSManaged var amountText: String
    @NSManaged var currency: String
    @NSManaged var category: String
    @NSManaged var notes: String
    @NSManaged var rule: String
    @NSManaged var nextDate: Date?
    @NSManaged var reminds: Bool

    @nonobjc class func fetchRequest() -> NSFetchRequest<RepeatingRecord> { NSFetchRequest(entityName: "RepeatingRecord") }

    var kind: TransactionKind { TransactionKind(rawValue: kindRaw) ?? .expense }
    var amount: Decimal { Decimal(storedText: amountText) ?? 0 }
    var recurrence: RecurrenceRule { RecurrenceRule(storedValue: rule) ?? RecurrenceRule(frequency: .monthly) }
    var name: String { notes.isEmpty ? (category.isEmpty ? kind.title : category) : notes }
    var reminderAt: Date? {
        guard reminds, let nextDate else { return nil }
        return Calendar.current.date(bySettingHour: 9, minute: 0, second: 0, of: nextDate)
    }
}

/// A monthly limit for one category.
@objc(BudgetRecord)
final class BudgetRecord: NSManagedObject, Identifiable {
    @NSManaged var id: UUID?
    @NSManaged var category: String
    @NSManaged var amountText: String
    @NSManaged var currency: String

    @nonobjc class func fetchRequest() -> NSFetchRequest<BudgetRecord> { NSFetchRequest(entityName: "BudgetRecord") }

    var amount: Decimal { Decimal(storedText: amountText) ?? 0 }
}

@objc(SavingRecord)
final class SavingRecord: NSManagedObject, Identifiable {
    @NSManaged var id: UUID?
    @NSManaged var title: String
    @NSManaged var targetText: String
    @NSManaged var currency: String
    @NSManaged var targetDate: Date?
    @NSManaged var createdAt: Date?
    @NSManaged var contributions: Set<ContributionRecord>?

    @nonobjc class func fetchRequest() -> NSFetchRequest<SavingRecord> { NSFetchRequest(entityName: "SavingRecord") }

    var target: Decimal { Decimal(storedText: targetText) ?? 0 }
    var saved: Decimal { (contributions ?? []).reduce(0) { $0 + $1.amount } }
    var history: [ContributionRecord] {
        (contributions ?? []).sorted { ($0.date ?? .distantPast) > ($1.date ?? .distantPast) }
    }
    /// For drawing only.
    var progress: Double {
        target > 0 ? min(1, max(0, NSDecimalNumber(decimal: saved / target).doubleValue)) : 0
    }
}

@objc(ContributionRecord)
final class ContributionRecord: NSManagedObject, Identifiable {
    @NSManaged var id: UUID?
    @NSManaged var amountText: String
    @NSManaged var date: Date?
    @NSManaged var saving: SavingRecord?

    var amount: Decimal { Decimal(storedText: amountText) ?? 0 }
}

@objc(InvestmentRecord)
final class InvestmentRecord: NSManagedObject, Identifiable {
    @NSManaged var id: UUID?
    @NSManaged var name: String
    @NSManaged var category: String
    @NSManaged var costText: String
    @NSManaged var valueText: String
    /// Money received from it, such as interest or dividends.
    @NSManaged var returnsText: String
    @NSManaged var currency: String
    @NSManaged var purchasedAt: Date?
    @NSManaged var valuedAt: Date?
    @NSManaged var paidFromBalance: Bool
    @NSManaged var notes: String

    @nonobjc class func fetchRequest() -> NSFetchRequest<InvestmentRecord> { NSFetchRequest(entityName: "InvestmentRecord") }

    var cost: Decimal { Decimal(storedText: costText) ?? 0 }
    var value: Decimal { Decimal(storedText: valueText) ?? 0 }
    var returns: Decimal { Decimal(storedText: returnsText) ?? 0 }
    var gain: Decimal { value + returns - cost }
    var holding: MoneyPosition.Holding {
        .init(cost: cost, value: value, returns: returns, paidFromBalance: paidFromBalance)
    }
}

@objc(LoanRecord)
final class LoanRecord: NSManagedObject, Identifiable {
    @NSManaged var id: UUID?
    @NSManaged var directionRaw: String
    @NSManaged var person: String
    @NSManaged var amountText: String
    @NSManaged var currency: String
    @NSManaged var startedAt: Date?
    @NSManaged var dueAt: Date?
    /// Set when the loan is closed, fully paid or forgiven.
    @NSManaged var settledAt: Date?
    @NSManaged var interestKind: String
    @NSManaged var interestText: String
    /// Negative means no reminders.
    @NSManaged var remindDaysBefore: Int16
    @NSManaged var affectsBalance: Bool
    @NSManaged var notes: String
    @NSManaged var repayments: Set<RepaymentRecord>?

    @nonobjc class func fetchRequest() -> NSFetchRequest<LoanRecord> { NSFetchRequest(entityName: "LoanRecord") }

    var direction: LoanDirection { LoanDirection(rawValue: directionRaw) ?? .lent }
    var amount: Decimal { Decimal(storedText: amountText) ?? 0 }
    var interest: LoanInterest { LoanInterest(kind: interestKind, percent: Decimal(storedText: interestText) ?? 0) ?? .none }
    var history: [RepaymentRecord] { (repayments ?? []).sorted { ($0.date ?? .distantPast) > ($1.date ?? .distantPast) } }

    func status(on date: Date = Date()) -> LoanStatus {
        LoanStatus(direction: direction, principal: amount, currency: Currency(code: currency) ?? Currency.common[0], interest: interest,
                   startedAt: startedAt ?? date, settledAt: settledAt, repayments: (repayments ?? []).map(\.amount),
                   affectsBalance: affectsBalance, on: date)
    }

    var isOpen: Bool { settledAt == nil && status().outstanding > 0 }
    var isOverdue: Bool { isOpen && (dueAt.map { $0 < Calendar.current.startOfDay(for: Date()) } ?? false) }

    var reminderTitle: String { direction == .lent ? "\(person) owes you" : "You owe \(person)" }

    var reminders: [PlannedReminder] {
        guard isOpen, let id else { return [] }
        return LoanReminders.plan(id: id, title: reminderTitle, dueAt: dueAt, daysBefore: remindDaysBefore < 0 ? nil : Int(remindDaysBefore))
    }
}

@objc(RepaymentRecord)
final class RepaymentRecord: NSManagedObject, Identifiable {
    @NSManaged var id: UUID?
    @NSManaged var amountText: String
    @NSManaged var date: Date?
    @NSManaged var loan: LoanRecord?

    var amount: Decimal { Decimal(storedText: amountText) ?? 0 }
}
