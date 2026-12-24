import Foundation

/// A quotation that comes with the app, so the widget works without internet. See `QuoteTexts`.
public struct Quote: Equatable, Sendable {
    public enum Topic: String, CaseIterable, Sendable {
        /// Both of the others in turn, which gives almost two years without a repeat.
        case all
        case everyday, scripture
    }

    /// What the Lock Screen and a small widget show in full.
    public static let lockScreenLength = 95
    public static let smallWidgetLength = 140

    public var text: String
    public var source: String

    /// One for each calendar day. The list is used up before any comes back.
    /// `maximumLength` leaves out quotations that do not fit a small space.
    public static func ofTheDay(_ topic: Topic, on date: Date, maximumLength: Int = .max, calendar: Calendar = .current) -> Quote {
        let list = all(topic).filter { $0.text.count <= maximumLength }
        // Counted from a fixed day in the user's calendar, so it changes at local midnight.
        let start = calendar.date(from: DateComponents(year: 2026, month: 1, day: 1)) ?? .distantPast
        let day = calendar.dateComponents([.day], from: start, to: calendar.startOfDay(for: date)).day ?? 0
        return list[((day % list.count) + list.count) % list.count]
    }

    public static func all(_ topic: Topic) -> [Quote] {
        switch topic {
        case .everyday: everyday
        case .scripture: scripture
        case .all: mixed
        }
    }

    private static let everyday = parse(QuoteTexts.everyday)
    private static let scripture = parse(QuoteTexts.scripture)
    private static let mixed: [Quote] = {
        let count = min(everyday.count, scripture.count)
        return zip(everyday, scripture).flatMap { [$0, $1] } + everyday.dropFirst(count) + scripture.dropFirst(count)
    }()

    private static func parse(_ text: String) -> [Quote] {
        text.split(separator: "\n").compactMap { line in
            let parts = line.split(separator: "|")
            return parts.count == 2 ? Quote(text: String(parts[0]), source: String(parts[1])) : nil
        }
    }
}
