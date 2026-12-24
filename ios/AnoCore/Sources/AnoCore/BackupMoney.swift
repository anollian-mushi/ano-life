import Foundation

extension BackupDocument {
    /// Everything in AnoFunds. Amounts are text, so they stay exact.
    public struct Money: Codable, Equatable, Sendable {
        public struct Transaction: Codable, Equatable, Sendable {
            public var id: UUID
            public var kind: String
            public var amount: String
            public var currency: String
            public var category: String
            public var notes: String
            public var date: Date
            public var createdAt: Date?

            public init(id: UUID, kind: String, amount: String, currency: String, category: String, notes: String, date: Date, createdAt: Date?) {
                self.id = id
                self.kind = kind
                self.amount = amount
                self.currency = currency
                self.category = category
                self.notes = notes
                self.date = date
                self.createdAt = createdAt
            }
        }

        public struct Repeating: Codable, Equatable, Sendable {
            public var id: UUID
            public var kind: String
            public var amount: String
            public var currency: String
            public var category: String
            public var notes: String
            public var rule: String
            public var nextDate: Date
            public var reminds: Bool

            public init(id: UUID, kind: String, amount: String, currency: String, category: String, notes: String, rule: String, nextDate: Date, reminds: Bool) {
                self.id = id
                self.kind = kind
                self.amount = amount
                self.currency = currency
                self.category = category
                self.notes = notes
                self.rule = rule
                self.nextDate = nextDate
                self.reminds = reminds
            }
        }

        public struct Budget: Codable, Equatable, Sendable {
            public var id: UUID
            public var category: String
            public var amount: String
            public var currency: String

            public init(id: UUID, category: String, amount: String, currency: String) {
                self.id = id
                self.category = category
                self.amount = amount
                self.currency = currency
            }
        }

        public struct Contribution: Codable, Equatable, Sendable {
            public var id: UUID
            /// Negative when money was taken out again.
            public var amount: String
            public var date: Date

            public init(id: UUID, amount: String, date: Date) {
                self.id = id
                self.amount = amount
                self.date = date
            }
        }

        public struct Saving: Codable, Equatable, Sendable {
            public var id: UUID
            public var title: String
            public var target: String
            public var currency: String
            public var targetDate: Date?
            public var createdAt: Date?
            public var contributions: [Contribution]

            public init(id: UUID, title: String, target: String, currency: String, targetDate: Date?, createdAt: Date?, contributions: [Contribution]) {
                self.id = id
                self.title = title
                self.target = target
                self.currency = currency
                self.targetDate = targetDate
                self.createdAt = createdAt
                self.contributions = contributions
            }
        }

        public struct Investment: Codable, Equatable, Sendable {
            public var id: UUID
            public var name: String
            public var category: String
            public var cost: String
            public var value: String
            public var returns: String
            public var currency: String
            public var purchasedAt: Date
            public var valuedAt: Date
            public var paidFromBalance: Bool
            public var notes: String

            public init(id: UUID, name: String, category: String, cost: String, value: String, returns: String, currency: String,
                        purchasedAt: Date, valuedAt: Date, paidFromBalance: Bool, notes: String) {
                self.id = id
                self.name = name
                self.category = category
                self.cost = cost
                self.value = value
                self.returns = returns
                self.currency = currency
                self.purchasedAt = purchasedAt
                self.valuedAt = valuedAt
                self.paidFromBalance = paidFromBalance
                self.notes = notes
            }
        }

        public struct Loan: Codable, Equatable, Sendable {
            public var id: UUID
            public var direction: String
            public var person: String
            public var amount: String
            public var currency: String
            public var startedAt: Date
            public var dueAt: Date?
            public var settledAt: Date?
            public var interestKind: String
            public var interestPercent: String
            public var remindDaysBefore: Int?
            public var affectsBalance: Bool
            public var notes: String
            public var repayments: [Contribution]

            public init(id: UUID, direction: String, person: String, amount: String, currency: String, startedAt: Date, dueAt: Date?,
                        settledAt: Date?, interestKind: String, interestPercent: String, remindDaysBefore: Int?, affectsBalance: Bool,
                        notes: String, repayments: [Contribution]) {
                (self.id, self.direction, self.person, self.amount, self.currency) = (id, direction, person, amount, currency)
                (self.startedAt, self.dueAt, self.settledAt) = (startedAt, dueAt, settledAt)
                (self.interestKind, self.interestPercent, self.remindDaysBefore) = (interestKind, interestPercent, remindDaysBefore)
                (self.affectsBalance, self.notes, self.repayments) = (affectsBalance, notes, repayments)
            }
        }

        public var transactions: [Transaction] = []
        public var repeating: [Repeating] = []
        public var budgets: [Budget] = []
        public var savings: [Saving] = []
        public var investments: [Investment] = []
        /// Missing in files older than version 6.
        public var loans: [Loan]?

        public init() {}

        var isConsistent: Bool {
            func unique(_ ids: [UUID]) -> Bool { Set(ids).count == ids.count }
            let loans = loans ?? []
            guard unique(loans.map(\.id)), loans.allSatisfy({ loan in
                LoanDirection(rawValue: loan.direction) != nil && Currency(code: loan.currency) != nil
                    && Decimal(storedText: loan.amount) != nil && loan.repayments.allSatisfy { Decimal(storedText: $0.amount) != nil }
                    && Decimal(storedText: loan.interestPercent).flatMap { LoanInterest(kind: loan.interestKind, percent: $0) } != nil
            }) else { return false }
            let amounts = transactions.map(\.amount) + repeating.map(\.amount) + budgets.map(\.amount) + savings.map(\.target)
                + savings.flatMap(\.contributions).map(\.amount) + investments.flatMap { [$0.cost, $0.value, $0.returns] }
            let currencies = transactions.map(\.currency) + repeating.map(\.currency) + budgets.map(\.currency)
                + savings.map(\.currency) + investments.map(\.currency)
            return unique(transactions.map(\.id)) && unique(repeating.map(\.id)) && unique(budgets.map(\.id))
                && unique(savings.map(\.id)) && unique(savings.flatMap(\.contributions).map(\.id)) && unique(investments.map(\.id))
                && amounts.allSatisfy { Decimal(storedText: $0) != nil }
                && currencies.allSatisfy { Currency(code: $0) != nil }
                && (transactions.map(\.kind) + repeating.map(\.kind)).allSatisfy { TransactionKind(rawValue: $0) != nil }
                && repeating.allSatisfy { RecurrenceRule(storedValue: $0.rule) != nil }
        }
    }
}

/// A backup locked with a password. The app does the encryption; this is only the wrapper.
public struct LockedBackup: Codable, Equatable, Sendable {
    public static let formatIdentifier = "com.anodomino.anolife.backup.locked"
    public static let currentVersion = 1
    /// More rounds make guessing passwords slower. The upper limit keeps a crafted file
    /// from blocking the phone.
    public static let rounds = 600_000
    static let acceptedRounds = 100_000...5_000_000

    public let format: String
    public let version: Int
    public let salt: Data
    public let rounds: Int
    public let sealed: Data

    public init(salt: Data, rounds: Int = Self.rounds, sealed: Data) {
        format = Self.formatIdentifier
        version = Self.currentVersion
        self.salt = salt
        self.rounds = rounds
        self.sealed = sealed
    }

    /// Nil when the file is not a locked backup at all.
    public static func decode(_ data: Data) throws -> LockedBackup? {
        struct Header: Decodable {
            let format: String
            let version: Int
        }
        guard data.count <= 2 * BackupDocument.maximumFileSize else { throw BackupDocument.ReadError.tooLarge }
        guard let header = try? JSONDecoder().decode(Header.self, from: data), header.format == formatIdentifier else { return nil }
        guard header.version <= currentVersion else { throw BackupDocument.ReadError.newerVersion(header.version) }
        guard let file = try? JSONDecoder().decode(LockedBackup.self, from: data),
              file.salt.count >= 16, acceptedRounds.contains(file.rounds) else { throw BackupDocument.ReadError.damaged }
        return file
    }
}
