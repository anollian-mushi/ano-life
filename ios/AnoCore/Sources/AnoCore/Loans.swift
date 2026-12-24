import Foundation

public enum LoanDirection: String, CaseIterable, Identifiable, Sendable {
    /// Money given out, which should come back.
    case lent
    /// Money received, which must be paid back.
    case borrowed

    public var id: String { rawValue }
    public var title: String { self == .lent ? "I lent" : "I borrowed" }
}

public enum LoanInterest: Equatable, Sendable {
    case none
    /// One charge for the whole loan, in percent of the amount.
    case flat(Decimal)
    /// Simple interest on the original amount, in percent per year, counted by day.
    case yearly(Decimal)

    public init?(kind: String, percent: Decimal) {
        switch kind {
        case "none": self = .none
        case "flat" where percent > 0 && percent <= 1000: self = .flat(percent)
        case "yearly" where percent > 0 && percent <= 1000: self = .yearly(percent)
        default: return nil
        }
    }

    public var kind: String {
        switch self {
        case .none: "none"
        case .flat: "flat"
        case .yearly: "yearly"
        }
    }

    public var percent: Decimal {
        switch self {
        case .none: 0
        case .flat(let percent), .yearly(let percent): percent
        }
    }
}

/// What a loan amounts to on a given day.
public struct LoanStatus: Equatable, Sendable {
    public let direction: LoanDirection
    public let principal: Decimal
    public let interest: Decimal
    public let repaid: Decimal
    /// Never negative. Zero once the loan is settled, even if not everything was paid.
    public let outstanding: Decimal
    public let affectsBalance: Bool

    public var total: Decimal { principal + interest }

    /// Interest stops on the day the loan was settled.
    public init(direction: LoanDirection, principal: Decimal, currency: Currency, interest: LoanInterest, startedAt: Date,
                settledAt: Date?, repayments: [Decimal], affectsBalance: Bool, on date: Date, calendar: Calendar = .current) {
        self.direction = direction
        self.principal = principal
        self.affectsBalance = affectsBalance
        repaid = repayments.reduce(0, +)
        switch interest {
        case .none: self.interest = 0
        case .flat(let percent): self.interest = currency.rounded(principal * percent / 100)
        case .yearly(let percent):
            let end = min(date, settledAt ?? date)
            let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: startedAt), to: calendar.startOfDay(for: end)).day ?? 0
            self.interest = currency.rounded(principal * percent / 100 * Decimal(max(0, days)) / 365)
        }
        outstanding = settledAt == nil ? max(0, principal + self.interest - repaid) : 0
    }

    public var progress: Double {
        total > 0 ? min(1, max(0, NSDecimalNumber(decimal: repaid / total).doubleValue)) : 0
    }

    /// How the loan changed the money at hand: lending takes it away, repayments bring it back.
    public var effectOnBalance: Decimal {
        guard affectsBalance else { return 0 }
        return direction == .lent ? repaid - principal : principal - repaid
    }
}

public enum LoanReminders {
    /// Some days before, on the due day, and three days after, each at nine in the morning.
    public static func plan(id: UUID, title: String, dueAt: Date?, daysBefore: Int?, calendar: Calendar = .current) -> [PlannedReminder] {
        guard let dueAt, let daysBefore else { return [] }
        let days = daysBefore > 0 ? [-daysBefore, 0, 3] : [0, 3]
        return days.compactMap { offset in
            guard let day = calendar.date(byAdding: .day, value: offset, to: dueAt),
                  let date = calendar.date(bySettingHour: 9, minute: 0, second: 0, of: day) else { return nil }
            let when = offset < 0 ? "due in \(-offset) \(offset == -1 ? "day" : "days")" : offset == 0 ? "due today" : "overdue"
            return PlannedReminder(kind: .loan, itemID: id, title: "\(title): \(when)", date: date,
                                   variant: offset < 0 ? "before" : offset == 0 ? "due" : "after")
        }
    }
}
