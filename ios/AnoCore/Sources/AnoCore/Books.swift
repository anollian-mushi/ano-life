import Foundation

/// Something the user marked in a PDF.
///
/// Positions are parts of the page, from 0 to 1 and from its lower left corner, so they fit every screen and zoom.
public struct BookMark: Equatable, Identifiable, Sendable {
    public enum Kind: String, CaseIterable, Sendable {
        /// Text that was selected. The shape has four numbers for each line: x, y, width, height.
        case highlight
        /// One stroke. The shape has two numbers for each point.
        case pen, marker
        /// The page itself; no shape.
        case bookmark
    }

    public var id: UUID
    public var kind: Kind
    /// Counted from zero.
    public var page: Int
    public var color: Int
    public var shape: [Double]
    public var text: String
    public var note: String

    public init(id: UUID = UUID(), kind: Kind, page: Int, color: Int = 0, shape: [Double] = [], text: String = "", note: String = "") {
        (self.id, self.kind, self.page, self.color, self.shape, self.text, self.note) = (id, kind, page, color, shape, text, note)
    }

    /// Widths of the lines, as part of the page's width.
    public var lineWidth: Double { kind == .marker ? 0.034 : 0.005 }

    /// Whether a finger at this point touches it. `reach` is part of the page's width; `ratio` is the page's height divided by its width.
    public func isTouched(x: Double, y: Double, reach: Double, ratio: Double) -> Bool {
        switch kind {
        case .bookmark: return false
        case .highlight:
            return stride(from: 0, to: shape.count - 3, by: 4).contains { i in
                x >= shape[i] - reach && x <= shape[i] + shape[i + 2] + reach && (y - shape[i + 1]) * ratio >= -reach && (y - shape[i + 1] - shape[i + 3]) * ratio <= reach
            }
        case .pen, .marker:
            let limit = reach + lineWidth / 2, points = stride(from: 0, to: shape.count - 1, by: 2).map { (x: shape[$0], y: shape[$0 + 1] * ratio) }
            let y = y * ratio
            return points.indices.contains { i in
                let a = points[i], b = points[min(i + 1, points.count - 1)], dx = b.x - a.x, dy = b.y - a.y, length = dx * dx + dy * dy
                let t = length == 0 ? 0 : min(1, max(0, ((x - a.x) * dx + (y - a.y) * dy) / length)), px = a.x + t * dx - x, py = a.y + t * dy - y
                return px * px + py * py <= limit * limit
            }
        }
    }

    /// Numbers a backup may contain: finite, near the page, and as many as the kind needs.
    public static func isValid(_ shape: [Double], for kind: Kind) -> Bool {
        guard shape.allSatisfy({ $0.isFinite && abs($0) <= 10 }) else { return false }
        return switch kind {
        case .highlight: !shape.isEmpty && shape.count % 4 == 0
        case .pen, .marker: shape.count >= 2 && shape.count % 2 == 0
        case .bookmark: shape.isEmpty
        }
    }

    /// Four decimals are finer than any screen, and keep backups small.
    public static func rounded(_ shape: [Double]) -> [Double] { shape.map { ($0 * 10_000).rounded() / 10_000 } }
}

public enum Books {
    public static func fileName(_ id: UUID) -> String { DiaryFile.name(id, "pdf") }

    /// From 0 to 1. The last page means finished.
    public static func progress(page: Int, of count: Int) -> Double { count <= 0 ? 0 : count == 1 ? 1 : min(1, max(0, Double(page) / Double(count - 1))) }

    /// A name for a new book, from its file's name.
    public static func title(fromFile name: String) -> String {
        let base = name.lowercased().hasSuffix(".pdf") ? String(name.dropLast(4)) : name
        let words = base.replacingOccurrences(of: "_", with: " ").split(separator: " ").joined(separator: " ")
        return words.isEmpty ? "PDF" : String(words.prefix(200))
    }

    public struct Match: Equatable, Sendable {
        /// Where it is in the page's text.
        public var range: NSRange
        /// Some words around it.
        public var snippet: String
    }

    /// Everywhere the words are found on one page. Capital letters and accents make no difference.
    public static func find(_ query: String, in text: String, limit: Int = 20) -> [Match] {
        let query = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return [] }
        var found: [Match] = [], start = text.startIndex
        while found.count < limit, let range = text.range(of: query, options: [.caseInsensitive, .diacriticInsensitive], range: start..<text.endIndex) {
            let from = text.index(range.lowerBound, offsetBy: -40, limitedBy: text.startIndex) ?? text.startIndex
            let to = text.index(range.upperBound, offsetBy: 60, limitedBy: text.endIndex) ?? text.endIndex
            let words = text[from..<to].split(whereSeparator: \.isWhitespace).joined(separator: " ")
            found.append(.init(range: NSRange(range, in: text), snippet: (from > text.startIndex ? "…" : "") + words + (to < text.endIndex ? "…" : "")))
            start = range.upperBound
        }
        return found
    }

    /// All words the user marked or wrote, in the order of the book, to keep as a note.
    public static func summary(_ marks: [BookMark]) -> String {
        marks.filter { !$0.text.isEmpty || !$0.note.isEmpty }.sorted { ($0.page, $1.shape.dropFirst().first ?? 0) < ($1.page, $0.shape.dropFirst().first ?? 0) }.map { mark in
            [mark.text.isEmpty ? nil : "“\(mark.text)”", mark.note.isEmpty ? nil : mark.note, "Page \(mark.page + 1)"].compactMap { $0 }.joined(separator: "\n")
        }.joined(separator: "\n\n")
    }
}

extension BackupDocument {
    /// The user's PDFs. The files go into the media backup, like the diary's photos.
    public struct Library: Codable, Equatable, Sendable {
        public struct Mark: Codable, Equatable, Sendable {
            public var id: UUID
            /// A `BookMark.Kind`.
            public var kind: String
            public var page: Int
            public var color: Int
            public var shape: [Double]
            public var text: String
            public var note: String
            public var createdAt: Date?
            public init(id: UUID, kind: String, page: Int, color: Int, shape: [Double], text: String, note: String, createdAt: Date?) {
                (self.id, self.kind, self.page, self.color, self.shape) = (id, kind, page, color, shape)
                (self.text, self.note, self.createdAt) = (text, note, createdAt)
            }
        }

        public struct Book: Codable, Equatable, Sendable {
            public var id: UUID
            public var title: String
            public var addedAt: Date?
            public var openedAt: Date?
            public var page: Int
            public var pageCount: Int
            public var marks: [Mark]
            public init(id: UUID, title: String, addedAt: Date?, openedAt: Date?, page: Int, pageCount: Int, marks: [Mark]) {
                (self.id, self.title, self.addedAt, self.openedAt) = (id, title, addedAt, openedAt)
                (self.page, self.pageCount, self.marks) = (page, pageCount, marks)
            }
        }

        public var books: [Book] = []

        public init() {}

        var isConsistent: Bool {
            func unique(_ ids: [UUID]) -> Bool { Set(ids).count == ids.count }
            let marks = books.flatMap(\.marks)
            return unique(books.map(\.id)) && unique(marks.map(\.id)) && books.allSatisfy { $0.page >= 0 && $0.pageCount >= 0 }
                && marks.allSatisfy { mark in mark.page >= 0 && (BookMark.Kind(rawValue: mark.kind).map { BookMark.isValid(mark.shape, for: $0) } ?? false) }
        }
    }
}
