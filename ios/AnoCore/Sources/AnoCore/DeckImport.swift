import Foundation

/// Turns decks made elsewhere into plain question-and-answer cards.
public enum DeckImport {
    public struct Card: Equatable, Sendable {
        public var front: String
        public var back: String

        public init(front: String, back: String) {
            self.front = front
            self.back = back
        }
    }

    /// Enough for years of learning, and a limit for broken or hostile files.
    public static let maximumCards = 10_000
    static let maximumLength = 4_000

    /// One Anki note: fields separated by the unit separator. Returns no cards when nothing readable is left.
    public static func cards(fromAnkiFields text: String) -> [Card] {
        let fields = text.split(separator: "\u{1f}", omittingEmptySubsequences: false).map(String.init)
        guard let first = fields.first else { return [] }
        let extra = fields.dropFirst().map(plain).filter { !$0.isEmpty }
        if first.contains("{{c") { return clozeCards(first, extra: extra.first) }
        return card(plain(first), extra.prefix(3).joined(separator: "\n\n")).map { [$0] } ?? []
    }

    /// Text with one card per line. Tabs, semicolons or commas separate the sides, and
    /// quotation marks can enclose them. Lines starting with # are Anki's own settings.
    public static func cards(fromText text: String) -> [Card] {
        let lines = text.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
        let body = lines.split(separator: "\n", omittingEmptySubsequences: false).filter { !$0.hasPrefix("#") }.joined(separator: "\n")
        let separator: Character = ["\t", ";", ","].first { body.contains($0) } ?? "\t"
        var cards: [Card] = []
        for row in rows(body, separator: separator) where cards.count < maximumCards {
            let fields = row.map(plain)
            guard fields.count >= 2 else { continue }
            if let card = card(fields[0], fields[1]) { cards.append(card) }
        }
        return cards
    }

    private static func card(_ front: String, _ back: String) -> Card? {
        guard !front.isEmpty, !back.isEmpty else { return nil }
        return Card(front: String(front.prefix(maximumLength)), back: String(back.prefix(maximumLength)))
    }

    private static func rows(_ text: String, separator: Character) -> [[String]] {
        var rows: [[String]] = [], row: [String] = [], field = "", isQuoted = false
        var iterator = text.makeIterator(), pending: Character? = nil
        while let character = pending ?? iterator.next() {
            pending = nil
            if isQuoted {
                if character == "\"" {
                    let next = iterator.next()
                    if next == "\"" { field.append("\"") } else { isQuoted = false; pending = next }
                } else {
                    field.append(character)
                }
            } else if character == "\"" && field.isEmpty {
                isQuoted = true
            } else if character == separator {
                row.append(field)
                field = ""
            } else if character == "\n" {
                rows.append(row + [field])
                row = []
                field = ""
            } else {
                field.append(character)
            }
        }
        if !field.isEmpty || !row.isEmpty { rows.append(row + [field]) }
        return rows
    }

    /// `{{c1::Dodoma::city}}` becomes a question with [city] and an answer with the word filled in.
    private static func clozeCards(_ text: String, extra: String?) -> [Card] {
        guard let pattern = try? NSRegularExpression(pattern: #"\{\{c(\d{1,3})::(.*?)(?:::(.*?))?\}\}"#, options: [.dotMatchesLineSeparators]) else { return [] }
        let source = text as NSString
        let matches = pattern.matches(in: text, range: NSRange(location: 0, length: source.length))
        func fill(hiding number: String?) -> String {
            var result = "", position = 0
            for match in matches {
                result += source.substring(with: NSRange(location: position, length: match.range.location - position))
                let hint = match.range(at: 3).location == NSNotFound ? "…" : source.substring(with: match.range(at: 3))
                result += source.substring(with: match.range(at: 1)) == number ? "[\(hint)]" : source.substring(with: match.range(at: 2))
                position = match.range.location + match.range.length
            }
            return plain(result + source.substring(from: position))
        }
        var seen = Set<String>()
        let numbers = matches.map { source.substring(with: $0.range(at: 1)) }.filter { seen.insert($0).inserted }
        let answer = [fill(hiding: nil), extra ?? ""].filter { !$0.isEmpty }.joined(separator: "\n\n")
        return numbers.compactMap { card(fill(hiding: $0), answer) }
    }

    /// Removes markup, pictures and sounds.
    static func plain(_ html: String) -> String {
        var text = html
        for (pattern, replacement) in [
            (#"(?is)<(style|script)\b.*?</\1>"#, ""), (#"\[sound:[^\]]*\]"#, ""), (#"(?i)<br\s*/?>|</(div|p|li|tr|h\d)>"#, "\n"),
            (#"(?i)<li\b[^>]*>"#, "• "), (#"<[^>]*>"#, ""),
        ] { text = text.replacingOccurrences(of: pattern, with: replacement, options: .regularExpression) }
        for (entity, character) in [("&nbsp;", " "), ("&lt;", "<"), ("&gt;", ">"), ("&quot;", "\""), ("&#39;", "'"), ("&#x27;", "'"), ("&amp;", "&")] {
            text = text.replacingOccurrences(of: entity, with: character)
        }
        text = text.replacingOccurrences(of: "\u{a0}", with: " ")
            .replacingOccurrences(of: #"[ \t]+"#, with: " ", options: .regularExpression)
            .replacingOccurrences(of: #" ?\n ?"#, with: "\n", options: .regularExpression)
            .replacingOccurrences(of: #"\n{3,}"#, with: "\n\n", options: .regularExpression)
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

/// Reads single files out of a ZIP archive. Every number in the file is checked before use,
/// because the archive may be damaged or made to cause harm.
public struct ZipArchive {
    public enum ZipError: Error, Equatable {
        case notAnArchive
        case damaged
        case tooLarge
        case unsupported
    }

    private struct Entry {
        let method: Int
        let compressedSize: Int
        let size: Int
        let offset: Int
    }

    private let bytes: [UInt8]
    private var entries: [String: Entry] = [:]

    public var names: [String] { Array(entries.keys) }

    public init(data: Data) throws {
        bytes = [UInt8](data)
        // The directory is described at the very end, after a comment of at most 65535 bytes.
        guard bytes.count >= 22 else { throw ZipError.notAnArchive }
        guard let end = stride(from: bytes.count - 22, through: max(0, bytes.count - 22 - 65_535), by: -1)
            .first(where: { read32($0) == 0x0605_4b50 }) else { throw ZipError.notAnArchive }
        let count = read16(end + 10)
        var position = read32(end + 16)
        for _ in 0..<count {
            guard position >= 0, position + 46 <= bytes.count, read32(position) == 0x0201_4b50 else { throw ZipError.damaged }
            let nameLength = read16(position + 28), skip = read16(position + 30) + read16(position + 32)
            guard position + 46 + nameLength + skip <= bytes.count else { throw ZipError.damaged }
            let name = String(decoding: bytes[(position + 46)..<(position + 46 + nameLength)], as: UTF8.self)
            entries[name] = Entry(method: read16(position + 10), compressedSize: read32(position + 20), size: read32(position + 24),
                                  offset: read32(position + 42))
            position += 46 + nameLength + skip
        }
    }

    /// `inflate` gets the compressed bytes and the exact size to expect.
    public func file(_ name: String, maximumSize: Int, inflate: (Data, Int) -> Data?) throws -> Data? {
        guard let entry = entries[name] else { return nil }
        guard entry.size <= maximumSize, entry.compressedSize <= maximumSize else { throw ZipError.tooLarge }
        guard entry.offset + 30 <= bytes.count, read32(entry.offset) == 0x0403_4b50 else { throw ZipError.damaged }
        let start = entry.offset + 30 + read16(entry.offset + 26) + read16(entry.offset + 28)
        guard start + entry.compressedSize <= bytes.count else { throw ZipError.damaged }
        let content = Data(bytes[start..<(start + entry.compressedSize)])
        switch entry.method {
        case 0: return content
        case 8:
            guard let result = inflate(content, entry.size), result.count == entry.size else { throw ZipError.damaged }
            return result
        default: throw ZipError.unsupported
        }
    }

    private func read16(_ position: Int) -> Int { Int(bytes[position]) | Int(bytes[position + 1]) << 8 }
    private func read32(_ position: Int) -> Int { read16(position) | read16(position + 2) << 16 }
}
