import Foundation

public enum DashboardSection: String, CaseIterable, Identifiable, Sendable {
    case faith, overview, plan, tasks, goals, diary, money, learning, cinema

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .overview: "Today"
        case .plan: "Coming up"
        case .tasks: "Pending tasks"
        case .goals: "Goals"
        case .money: "Money this month"
        case .learning: "Learning"
        case .cinema: "Movies"
        case .faith: "Prayer"
        case .diary: "Diary"
        }
    }
}

/// The order of the Home sections and which ones are hidden. Stored as text such as
/// `overview,-goals,tasks`, where a minus means hidden.
public struct DashboardLayout: Equatable, Sendable {
    public struct Entry: Equatable, Identifiable, Sendable {
        public var section: DashboardSection
        public var isVisible: Bool
        public var id: String { section.id }
    }

    public var entries: [Entry]

    /// Unknown names are ignored and sections added in newer versions appear at the end.
    public init(storedValue: String?) {
        var entries: [Entry] = []
        for part in (storedValue ?? "").split(separator: ",") {
            let hidden = part.hasPrefix("-")
            guard let section = DashboardSection(rawValue: String(hidden ? part.dropFirst() : part)),
                  !entries.contains(where: { $0.section == section }) else { continue }
            entries.append(Entry(section: section, isVisible: !hidden))
        }
        for section in DashboardSection.allCases where !entries.contains(where: { $0.section == section }) {
            entries.append(Entry(section: section, isVisible: true))
        }
        self.entries = entries
    }

    /// Prayer first and everything else as it was. Used once for layouts saved before it moved to the top.
    public mutating func moveFaithToTop() {
        guard let index = entries.firstIndex(where: { $0.section == .faith }) else { return }
        entries.insert(entries.remove(at: index), at: 0)
    }

    public var storedValue: String {
        entries.map { ($0.isVisible ? "" : "-") + $0.section.rawValue }.joined(separator: ",")
    }

    public var visibleSections: [DashboardSection] { entries.filter(\.isVisible).map(\.section) }
}
