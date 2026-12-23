import Foundation

/// When to show a flashcard again. A simplified SM-2, described in docs/LEARNING.md.
public struct CardSchedule: Equatable, Sendable {
    public enum Rating: Int16, CaseIterable, Identifiable, Sendable {
        case again = 0, hard = 1, good = 2, easy = 3

        public var id: Int16 { rawValue }
        public var title: String {
            switch self {
            case .again: "Again"
            case .hard: "Hard"
            case .good: "Good"
            case .easy: "Easy"
            }
        }
        /// "Again" is the only rating that means the answer was not known.
        public var isCorrect: Bool { self != .again }
    }

    public static let startingEase = 2500
    public static let easeRange = 1300...3500

    /// Correct answers in a row.
    public var streak: Int
    /// Days until the next review; 0 means today.
    public var interval: Int
    /// How fast the interval grows, in thousandths: 2500 means ×2.5.
    public var ease: Int

    public init(streak: Int = 0, interval: Int = 0, ease: Int = startingEase) {
        self.streak = max(0, streak)
        self.interval = max(0, interval)
        self.ease = min(max(ease, Self.easeRange.lowerBound), Self.easeRange.upperBound)
    }

    /// `maximumInterval` is the user's limit, in days.
    public func rated(_ rating: Rating, maximumInterval: Int = 365) -> CardSchedule {
        let change = switch rating {
        case .again: -200
        case .hard: -150
        case .good: 0
        case .easy: 150
        }
        let newEase = min(max(ease + change, Self.easeRange.lowerBound), Self.easeRange.upperBound)
        guard rating.isCorrect else { return CardSchedule(streak: 0, interval: 0, ease: newEase) }

        let next: Int
        switch (streak, rating) {
        case (0, .easy): next = 3
        case (0, _): next = 1
        case (1, .hard): next = 3
        case (1, .easy): next = 8
        case (1, _): next = 6
        case (_, .hard): next = interval * 12 / 10
        case (_, .easy): next = interval * newEase / 1000 * 13 / 10
        default: next = interval * newEase / 1000
        }
        // A correct answer always moves the card further away.
        let grown = max(next, interval + 1)
        return CardSchedule(streak: streak + 1, interval: min(grown, max(1, maximumInterval)), ease: newEase)
    }

    /// The day the card returns. Cards are due by day, not by the hour.
    public func dueDate(from now: Date, calendar: Calendar = .current) -> Date {
        let today = calendar.startOfDay(for: now)
        return calendar.date(byAdding: .day, value: interval, to: today) ?? today
    }
}

public enum LearningStats {
    /// Days in a row with learning, ending today or yesterday, so the streak is not lost
    /// before the day is over.
    public static func streak(_ dates: [Date], now: Date, calendar: Calendar = .current) -> Int {
        let days = Set(dates.map { calendar.startOfDay(for: $0) })
        var day = calendar.startOfDay(for: now)
        if !days.contains(day) { day = previous(day, calendar) }
        var count = 0
        while days.contains(day) {
            count += 1
            day = previous(day, calendar)
        }
        return count
    }

    private static func previous(_ day: Date, _ calendar: Calendar) -> Date {
        calendar.date(byAdding: .day, value: -1, to: day).map { calendar.startOfDay(for: $0) } ?? .distantPast
    }
}

/// One small exercise a day from the user's own material. Works without AI or internet.
public struct DailyChallenge: Equatable, Sendable {
    public enum Kind: Equatable, Sendable {
        case card, note, quiz
    }

    public struct Candidate: Equatable, Sendable {
        public var kind: Kind
        public var id: UUID
        public var title: String

        public init(kind: Kind, id: UUID, title: String) {
            self.kind = kind
            self.id = id
            self.title = title
        }
    }

    public var candidate: Candidate
    public var prompt: String

    /// The same choice all day, whatever order the material comes in.
    public static func pick(from candidates: [Candidate], on date: Date, calendar: Calendar = .current) -> DailyChallenge? {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        let day = "\(parts.year ?? 0)-\(parts.month ?? 0)-\(parts.day ?? 0)"
        guard let chosen = candidates.min(by: { score($0, day) < score($1, day) }) else { return nil }
        let prompt = switch chosen.kind {
        case .card: "Answer this card without looking: \(chosen.title)"
        case .note: "Explain “\(chosen.title)” in your own words, then compare with your note."
        case .quiz: "Take the quiz “\(chosen.title)” again and try to beat your last result."
        }
        return DailyChallenge(candidate: chosen, prompt: prompt)
    }

    /// FNV-1a. Swift's own hashing changes at every launch.
    private static func score(_ candidate: Candidate, _ day: String) -> UInt64 {
        (day + candidate.id.uuidString).utf8.reduce(0xcbf2_9ce4_8422_2325) { ($0 ^ UInt64($1)) &* 0x0000_0100_0000_01b3 }
    }
}

/// Tags are typed as text: commas or spaces with # both work.
public enum Tags {
    public static func parse(_ text: String) -> [String] {
        var seen = Set<String>()
        return text.replacingOccurrences(of: "#", with: ",")
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty && seen.insert($0.lowercased()).inserted }
    }

    public static func text(_ tags: [String]) -> String { tags.joined(separator: ", ") }
}

/// Finds text where every word appears somewhere. Case and accents are ignored.
public enum TextSearch {
    public static func matches(_ query: String, in fields: [String]) -> Bool {
        let haystack = fold(fields.joined(separator: " "))
        return fold(query).split(separator: " ").allSatisfy { haystack.contains($0) }
    }

    private static func fold(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
    }
}

/// A multiple-choice question. The first option is the right one; the app shuffles them.
public struct QuizQuestionDraft: Equatable, Sendable {
    public var prompt: String
    public var answer: String
    public var wrongAnswers: [String]

    public init(prompt: String = "", answer: String = "", wrongAnswers: [String] = ["", "", ""]) {
        self.prompt = prompt
        self.answer = answer
        self.wrongAnswers = wrongAnswers
    }

    public enum ValidationError: Error, Equatable {
        case incomplete
        case repeatedAnswer
    }

    public func validated() throws -> QuizQuestionDraft {
        func trim(_ text: String) -> String { text.trimmingCharacters(in: .whitespacesAndNewlines) }
        let copy = QuizQuestionDraft(prompt: trim(prompt), answer: trim(answer), wrongAnswers: wrongAnswers.map(trim).filter { !$0.isEmpty })
        guard !copy.prompt.isEmpty, !copy.answer.isEmpty, !copy.wrongAnswers.isEmpty else { throw ValidationError.incomplete }
        let all = ([copy.answer] + copy.wrongAnswers).map { $0.lowercased() }
        guard Set(all).count == all.count else { throw ValidationError.repeatedAnswer }
        return copy
    }
}
