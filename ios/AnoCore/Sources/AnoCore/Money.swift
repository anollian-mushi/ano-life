import Foundation

/// A currency with the number of decimals it is normally written with.
public struct Currency: Equatable, Hashable, Identifiable, Sendable {
    public let code: String
    public let decimals: Int
    public var id: String { code }

    public static let common: [Currency] = [
        Currency(code: "TZS", decimals: 2), Currency(code: "USD", decimals: 2), Currency(code: "EUR", decimals: 2),
        Currency(code: "GBP", decimals: 2), Currency(code: "JPY", decimals: 0), Currency(code: "KES", decimals: 2),
        Currency(code: "UGX", decimals: 0), Currency(code: "ZAR", decimals: 2), Currency(code: "INR", decimals: 2),
        Currency(code: "CNY", decimals: 2),
    ]

    /// Any three-letter code is allowed. Currencies not listed above get two decimals.
    public init?(code: String) {
        let code = code.trimmingCharacters(in: .whitespaces).uppercased()
        guard code.count == 3, code.allSatisfy({ $0.isASCII && $0.isLetter }) else { return nil }
        self = Self.common.first { $0.code == code } ?? Currency(code: code, decimals: 2)
    }

    private init(code: String, decimals: Int) {
        self.code = code
        self.decimals = decimals
    }

    /// Rounds halves to the even neighbour, so many roundings do not drift upwards.
    public func rounded(_ amount: Decimal) -> Decimal { amount.rounded(decimals) }
}

extension Decimal {
    public func rounded(_ scale: Int) -> Decimal {
        var value = self, result = Decimal()
        NSDecimalRound(&result, &value, scale, .bankers)
        return result
    }

    /// Exact text for storage, independent of the region: a dot and no grouping.
    public var storedText: String { NSDecimalNumber(decimal: self).description(withLocale: Locale(identifier: "en_US_POSIX")) }

    public init?(storedText: String) {
        guard Self.isPlainNumber(storedText, separator: "."),
              let value = Decimal(string: storedText, locale: Locale(identifier: "en_US_POSIX")) else { return nil }
        self = value
    }

    /// What a person typed. Spaces and the region's grouping separator are ignored.
    public init?(userInput: String, locale: Locale = .current) {
        let decimal = locale.decimalSeparator ?? ".", grouping = locale.groupingSeparator ?? ","
        var text = userInput.filter { !$0.isWhitespace }
        if grouping != decimal { text = text.replacingOccurrences(of: grouping, with: "") }
        text = text.replacingOccurrences(of: decimal, with: ".")
        self.init(storedText: text)
    }

    /// `Decimal(string:)` accepts "12abc" as 12, which must never happen with money.
    private static func isPlainNumber(_ text: String, separator: Character) -> Bool {
        let digits = text.hasPrefix("-") ? text.dropFirst() : text[...]
        let parts = digits.split(separator: separator, omittingEmptySubsequences: false)
        return digits.contains(where: \.isNumber) && parts.count <= 2 && digits.count <= 30
            && digits.allSatisfy { $0 == separator || ("0"..."9").contains($0) }
    }
}

public enum TransactionKind: String, CaseIterable, Identifiable, Sendable {
    case income, expense
    /// Money that was already there when recording began. It is not income.
    case opening

    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .income: "Income"
        case .expense: "Expense"
        case .opening: "Starting balance"
        }
    }
}

public enum MoneyError: Error, Equatable {
    case amountNotPositive
    case amountTooLarge
    case unknownCurrency
}

public enum MoneyRules {
    /// Large enough for any personal amount and small enough to stay exact when added up.
    public static let maximum = Decimal(string: "1000000000000000")!

    public static func validated(_ amount: Decimal, currency code: String, allowsZero: Bool = false) throws -> (Decimal, Currency) {
        guard let currency = Currency(code: code) else { throw MoneyError.unknownCurrency }
        let rounded = currency.rounded(amount)
        guard rounded > 0 || allowsZero && rounded == 0 else { throw MoneyError.amountNotPositive }
        guard rounded <= maximum else { throw MoneyError.amountTooLarge }
        return (rounded, currency)
    }
}

/// The fields that reports are made from.
public struct MoneyEntry: Equatable, Sendable {
    public var kind: TransactionKind
    public var amount: Decimal
    public var currency: String
    public var category: String
    public var date: Date

    public init(kind: TransactionKind, amount: Decimal, currency: String, category: String, date: Date) {
        self.kind = kind
        self.amount = amount
        self.currency = currency
        self.category = category
        self.date = date
    }
}

/// Totals for one currency. Different currencies are never added together, because that
/// would need an exchange rate.
public struct MoneyReport: Equatable, Sendable {
    public struct CategoryTotal: Equatable, Identifiable, Sendable {
        public var category: String
        public var amount: Decimal
        public var id: String { category }
    }

    public let income: Decimal
    public let expenses: Decimal
    public let expensesByCategory: [CategoryTotal]
    public var balance: Decimal { income - expenses }

    public init(entries: [MoneyEntry], currency: String, period: DateInterval? = nil) {
        let relevant = entries.filter { entry in
            // The end of a period belongs to the next one.
            entry.currency == currency && (period.map { entry.date >= $0.start && entry.date < $0.end } ?? true)
        }
        income = relevant.filter { $0.kind == .income }.reduce(0) { $0 + $1.amount }
        let spent = relevant.filter { $0.kind == .expense }
        expenses = spent.reduce(0) { $0 + $1.amount }
        expensesByCategory = Dictionary(grouping: spent, by: \.category)
            .map { CategoryTotal(category: $0.key, amount: $0.value.reduce(0) { $0 + $1.amount }) }
            .sorted { ($1.amount, $0.category) < ($0.amount, $1.category) }
    }
}

/// Where things stand in one currency, from what was recorded.
public struct MoneyPosition: Equatable, Sendable {
    /// Starting balance and income, less expenses and investments paid from it, plus returns received.
    public let balance: Decimal
    /// The part of the balance set aside for savings goals.
    public let setAside: Decimal
    /// The values the user last entered.
    public let investments: Decimal
    /// Still to come back from people.
    public let owedToMe: Decimal
    /// Still to be paid back.
    public let owedByMe: Decimal

    public var available: Decimal { balance - setAside }
    /// An estimate: it depends on complete records and up-to-date valuations.
    public var netWorth: Decimal { balance + investments + owedToMe - owedByMe }

    public struct Holding: Equatable, Sendable {
        public var cost: Decimal
        public var value: Decimal
        public var returns: Decimal
        public var paidFromBalance: Bool

        public init(cost: Decimal, value: Decimal, returns: Decimal, paidFromBalance: Bool) {
            self.cost = cost
            self.value = value
            self.returns = returns
            self.paidFromBalance = paidFromBalance
        }
    }

    public init(entries: [MoneyEntry], currency: String, setAside: Decimal, holdings: [Holding], loans: [LoanStatus] = []) {
        let recorded = entries.filter { $0.currency == currency }.reduce(Decimal(0)) {
            $0 + ($1.kind == .expense ? -$1.amount : $1.amount)
        }
        let withHoldings = holdings.reduce(recorded) { $0 + $1.returns - ($1.paidFromBalance ? $1.cost : 0) }
        balance = loans.reduce(withHoldings) { $0 + $1.effectOnBalance }
        owedToMe = loans.filter { $0.direction == .lent }.reduce(0) { $0 + $1.outstanding }
        owedByMe = loans.filter { $0.direction == .borrowed }.reduce(0) { $0 + $1.outstanding }
        self.setAside = setAside
        investments = holdings.reduce(0) { $0 + $1.value }
    }
}

/// A what-if calculation. It uses assumptions, not market data, and predicts nothing.
public struct InvestmentSimulation: Equatable, Sendable {
    public enum Compounding: Int, CaseIterable, Identifiable, Sendable {
        case yearly = 1, quarterly = 4, monthly = 12
        public var id: Int { rawValue }
        public var title: String {
            switch self {
            case .yearly: "Yearly"
            case .quarterly: "Quarterly"
            case .monthly: "Monthly"
            }
        }
    }

    public struct Year: Equatable, Identifiable, Sendable {
        public var number: Int
        public var paidIn: Decimal
        public var value: Decimal
        /// What the value would buy in today's money.
        public var valueToday: Decimal
        public var id: Int { number }
        public var growth: Decimal { value - paidIn }
    }

    public static let maximumYears = 60

    public var initial: Decimal
    /// Paid at the end of every month.
    public var monthly: Decimal
    public var years: Int
    /// Percent per year.
    public var annualReturn: Decimal
    public var inflation: Decimal
    public var compounding: Compounding

    public init(initial: Decimal, monthly: Decimal, years: Int, annualReturn: Decimal, inflation: Decimal, compounding: Compounding) {
        self.initial = initial
        self.monthly = monthly
        self.years = years
        self.annualReturn = annualReturn
        self.inflation = inflation
        self.compounding = compounding
    }

    /// Contributions join the balance at once but earn only from the next compounding period.
    public func run() -> [Year] {
        let rate = annualReturn / 100 / Decimal(compounding.rawValue)
        let monthsPerPeriod = 12 / compounding.rawValue
        var value = initial, paidIn = initial, waiting: Decimal = 0, priceLevel: Decimal = 1
        var result: [Year] = []
        for year in 1...min(max(years, 1), Self.maximumYears) {
            for month in 1...12 {
                waiting += monthly
                paidIn += monthly
                if month % monthsPerPeriod == 0 {
                    // Rounding the working value keeps it exact and far finer than any coin.
                    value = (value * (1 + rate) + waiting).rounded(12)
                    waiting = 0
                }
            }
            priceLevel = (priceLevel * (1 + inflation / 100)).rounded(20)
            result.append(Year(number: year, paidIn: paidIn, value: value.rounded(2),
                               valueToday: priceLevel > 0 ? (value / priceLevel).rounded(2) : value.rounded(2)))
        }
        return result
    }
}

/// Text for spreadsheets.
public enum CSV {
    public static func text(_ rows: [[String]]) -> String {
        rows.map { $0.map(field).joined(separator: ",") }.joined(separator: "\r\n") + "\r\n"
    }

    private static func field(_ value: String) -> String {
        var value = value
        // A cell that starts like a formula could run when opened in a spreadsheet.
        if let first = value.first, "=+@\t\r".contains(first) || first == "-" && Decimal(storedText: value) == nil {
            value = "'" + value
        }
        guard value.contains(where: { ",\"\n\r".contains($0) || $0 == "\r\n" }) else { return value }
        return "\"" + value.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }
}
