import Foundation

/// The user's own stars, for the episodes of a season or a series.
public enum StarRating {
    /// Nil without any rating.
    public static func average(_ stars: [Int]) -> Double? {
        let given = stars.filter { (1...5).contains($0) }
        return given.isEmpty ? nil : Double(given.reduce(0, +)) / Double(given.count)
    }
}

/// Categories are free text on tasks, plans and goals, so a category exists as long as something uses it.
public enum CategoryNames {
    /// The other category that a new name would join. Capital letters make no difference.
    public static func existing(_ name: String, among all: [String], renaming old: String) -> String? {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return all.first { $0 != old && !$0.isEmpty && $0.compare(name, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame }
    }
}
