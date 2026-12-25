import Foundation

/// Quotations the user does not want to see again, newest first. Stored as one text, because quotations have no line breaks.
public struct HiddenQuotes: Equatable, Sendable {
    public private(set) var texts: [String]

    public init(_ texts: [String]) { self.texts = texts.filter { !$0.isEmpty } }
    public init(_ storedValue: String?) { self.init((storedValue ?? "").split(separator: "\n").map(String.init)) }

    public var storedValue: String { texts.joined(separator: "\n") }
    public var set: Set<String> { Set(texts) }

    public mutating func hide(_ text: String) { if !texts.contains(text) { texts.insert(text, at: 0) } }
    public mutating func show(_ text: String) { texts.removeAll { $0 == text } }
}
