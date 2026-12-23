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
