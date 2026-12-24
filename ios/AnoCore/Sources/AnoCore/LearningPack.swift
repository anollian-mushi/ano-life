import Foundation

/// Ready-made lessons, flashcards and a quiz on one topic, bundled with the app.
public struct LearningPack: Codable, Equatable, Identifiable, Sendable {
    public struct Lesson: Codable, Equatable, Sendable {
        public var title: String
        public var text: String
    }

    public struct Card: Codable, Equatable, Sendable {
        public var front: String
        public var back: String
    }

    public struct Question: Codable, Equatable, Sendable {
        public var prompt: String
        public var answer: String
        public var wrong: [String]
    }

    public struct Source: Codable, Equatable, Sendable {
        public var title: String
        public var url: String
    }

    public var id: String
    public var title: String
    public var summary: String
    public var symbol: String
    public var lessons: [Lesson]
    public var cards: [Card]
    public var quiz: [Question]
    public var sources: [Source]

    /// Problems that would confuse a learner. Checked by a test for every bundled pack.
    public var problems: [String] {
        var result: [String] = []
        func repeated(_ values: [String]) -> [String] {
            Dictionary(grouping: values, by: { $0.lowercased() }).filter { $0.value.count > 1 }.map(\.key)
        }
        if lessons.isEmpty || cards.isEmpty || quiz.isEmpty || sources.isEmpty { result.append("a part is missing") }
        result += repeated(cards.map(\.front)).map { "repeated card: \($0)" }
        result += repeated(quiz.map(\.prompt)).map { "repeated question: \($0)" }
        for card in cards where card.front.isEmpty || card.back.isEmpty { result.append("empty card: \(card.front)\(card.back)") }
        for question in quiz {
            let draft = QuizQuestionDraft(prompt: question.prompt, answer: question.answer, wrongAnswers: question.wrong)
            if (try? draft.validated()) != draft || question.wrong.count != 3 { result.append("bad question: \(question.prompt)") }
        }
        for source in sources where URL(string: source.url)?.scheme != "https" { result.append("bad source: \(source.url)") }
        return result
    }

    /// The same identifier every time, so that adding a pack twice never makes copies.
    public func identifier(_ part: String, _ index: Int = 0) -> UUID { StableID.make("pack/\(id)/\(part)/\(index)") }
}

public enum StableID {
    /// An identifier that depends only on the text.
    public static func make(_ text: String) -> UUID {
        func hash(_ seed: UInt64) -> UInt64 {
            text.utf8.reduce(seed) { ($0 ^ UInt64($1)) &* 0x0000_0100_0000_01b3 }
        }
        var bytes = withUnsafeBytes(of: hash(0xcbf2_9ce4_8422_2325).bigEndian, Array.init)
            + withUnsafeBytes(of: hash(0x9e37_79b9_7f4a_7c15).bigEndian, Array.init)
        // Marked as a name-based identifier (version 8), so it never meets a random one.
        bytes[6] = bytes[6] & 0x0F | 0x80
        bytes[8] = bytes[8] & 0x3F | 0x80
        return UUID(uuid: (bytes[0], bytes[1], bytes[2], bytes[3], bytes[4], bytes[5], bytes[6], bytes[7],
                           bytes[8], bytes[9], bytes[10], bytes[11], bytes[12], bytes[13], bytes[14], bytes[15]))
    }
}

public enum NewCards {
    /// Spreads new cards over the coming days, so that a big deck never buries the learner.
    public static func dueDate(index: Int, perDay: Int, from now: Date, calendar: Calendar = .current) -> Date {
        let today = calendar.startOfDay(for: now)
        return calendar.date(byAdding: .day, value: index / max(1, perDay), to: today) ?? today
    }
}
