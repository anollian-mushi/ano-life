import AnoCore
import AppIntents
import SwiftUI
import WidgetKit

@main
struct AnoLifeWidgets: WidgetBundle {
    var body: some Widget {
        TodayWidget()
        TasksWidget()
        MoneyWidget()
        LearningWidget()
        CinemaWidget()
        QuoteWidget()
        DiaryWidget()
        LockTasksWidget()
        LockRemindersWidget()
        LockWeatherWidget()
    }
}

struct SnapshotEntry: TimelineEntry {
    let date: Date
    /// Nil when the app has not shared anything yet.
    let snapshot: WidgetSnapshot?
}

struct SnapshotProvider: TimelineProvider {
    /// Weather moves on every hour.
    var isHourly = false

    func placeholder(in context: Context) -> SnapshotEntry {
        SnapshotEntry(date: Date(), snapshot: WidgetSnapshot(openTasks: [], completions: []))
    }

    func getSnapshot(in context: Context, completion: @escaping (SnapshotEntry) -> Void) {
        completion(SnapshotEntry(date: Date(), snapshot: current()))
    }

    /// The app asks for a reload whenever tasks change. The extra entries only roll the date
    /// and counts over at midnight and move on when an activity ends.
    func getTimeline(in context: Context, completion: @escaping (Timeline<SnapshotEntry>) -> Void) {
        let now = Date()
        let calendar = Calendar.current
        let midnights = (1...3).compactMap {
            calendar.date(byAdding: .day, value: $0, to: calendar.startOfDay(for: now))
        }
        let thisHour = calendar.dateInterval(of: .hour, for: now)?.start ?? now
        // As long as the last midnight above. Then iOS asks again, and the saved forecast goes on.
        let hours = isHourly ? (1...72).map { thisHour.addingTimeInterval(Double($0) * 3600) } : []
        let snapshot = current()
        let ends = (snapshot?.events ?? []).map(\.end).filter { $0 > now }.prefix(20)
        let reminders = (snapshot?.reminders ?? []).flatMap { [$0.date, $0.end].compactMap { $0 } }.filter { $0 > now }
        completion(Timeline(entries: ([now] + Set(midnights + ends + reminders + hours).sorted()).map { SnapshotEntry(date: $0, snapshot: snapshot) }, policy: .atEnd))
    }

    private func current() -> WidgetSnapshot? {
        guard let exchange = SharedContainer.exchange else { return nil }
        guard let snapshot = exchange.snapshot() else { return nil }
        exchange.markSeen(at: Date())
        return snapshot.applying(exchange.pendingCompletions())
    }
}

struct TodayWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "TodayWidget", provider: SnapshotProvider()) { entry in
            Group {
                if let snapshot = entry.snapshot {
                    TodayWidgetView(snapshot: snapshot, date: entry.date)
                } else {
                    WidgetUnavailableView()
                }
            }
            .ground(.day, entry.snapshot)
            .widgetURL(URL(string: "anolife://day"))
        }
        .configurationDisplayName("Today")
        .description("Open and finished tasks, and what comes next.")
        .supportedFamilies([.systemSmall])
    }
}

/// What a money widget shows. Every widget on the Home Screen has its own choice.
enum MoneyTopic: String, AppEnum {
    case month, balance, budgets, savings, loans

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Figures"
    static let caseDisplayRepresentations: [MoneyTopic: DisplayRepresentation] = [
        .month: "Income and expenses", .balance: "Balance and net worth", .budgets: "Budgets left",
        .savings: "Savings goals", .loans: "Loans",
    ]

    var topic: WidgetSnapshot.Finance.Topic { .init(rawValue: rawValue) ?? .month }
}

struct MoneyWidgetSettings: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "AnoFunds"
    static let description = IntentDescription("Choose what this widget shows.")

    @Parameter(title: "Show", default: .month) var show: MoneyTopic
}

struct FundsEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot?
    let topic: WidgetSnapshot.Finance.Topic
}

struct MoneyProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> FundsEntry {
        FundsEntry(date: Date(), snapshot: WidgetSnapshot(openTasks: [], completions: []), topic: .month)
    }

    func snapshot(for configuration: MoneyWidgetSettings, in context: Context) async -> FundsEntry {
        FundsEntry(date: Date(), snapshot: SharedContainer.exchange?.snapshot(), topic: configuration.show.topic)
    }

    func timeline(for configuration: MoneyWidgetSettings, in context: Context) async -> Timeline<FundsEntry> {
        let now = Date(), snapshot = SharedContainer.exchange?.snapshot()
        SharedContainer.exchange?.markSeen(at: now)
        // The next entry is at the start of the next day, when monthly figures may be out of date.
        let tomorrow = Calendar.current.dateInterval(of: .day, for: now)?.end ?? now.addingTimeInterval(86_400)
        return Timeline(entries: [now, tomorrow].map { FundsEntry(date: $0, snapshot: snapshot, topic: configuration.show.topic) }, policy: .atEnd)
    }
}

struct MoneyWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "MoneyWidget", intent: MoneyWidgetSettings.self, provider: MoneyProvider()) { entry in
            MoneyWidgetContent(entry: entry)
                .ground(.funds, entry.snapshot)
                .widgetURL(URL(string: "anolife://money"))
        }
        .configurationDisplayName("AnoFunds")
        .description("Your money at a glance. Hold the widget and tap Edit Widget to choose what it shows.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

private struct MoneyWidgetContent: View {
    @Environment(\.widgetFamily) private var family
    let entry: FundsEntry

    var body: some View {
        if let snapshot = entry.snapshot {
            MoneyWidgetView(snapshot: snapshot, date: entry.date, topic: entry.topic,
                            limit: family == .systemLarge ? 8 : 3, isWide: family != .systemSmall)
        } else {
            WidgetUnavailableView()
        }
    }
}

struct LearningWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "LearningWidget", provider: SnapshotProvider()) { entry in
            Group {
                if let snapshot = entry.snapshot {
                    LearningWidgetView(snapshot: snapshot, date: entry.date)
                } else {
                    WidgetUnavailableView()
                }
            }
            .ground(.mind, entry.snapshot)
            .widgetURL(URL(string: "anolife://mind"))
        }
        .configurationDisplayName("AnoMind")
        .description("Your daily challenge, learning streak and flashcards to review.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct CinemaWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "CinemaWidget", provider: SnapshotProvider()) { entry in
            Group {
                if let snapshot = entry.snapshot {
                    CinemaWidgetView(snapshot: snapshot, date: entry.date)
                } else {
                    WidgetUnavailableView()
                }
            }
            .ground(.cinema, entry.snapshot)
            .widgetURL(URL(string: "anolife://cinema"))
        }
        .configurationDisplayName("AnoCinema")
        .description("A movie to watch, your watchlist and your next movie night.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct TasksWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "TasksWidget", provider: SnapshotProvider()) { entry in
            TasksWidgetContent(entry: entry)
                .widgetSkin(.day, .named(entry.snapshot?.palette))
                .containerBackground(for: .widget) {
                    if entry.snapshot == nil { WidgetGround(section: .day, palette: .named(nil)) } else { TasksWidgetGround(palette: .named(entry.snapshot?.palette)) }
                }
                .widgetURL(URL(string: "anolife://day"))
        }
        .configurationDisplayName("Tasks")
        .description("Your pending tasks. Tap a circle to tick one off.")
        .supportedFamilies([.systemMedium, .systemLarge])
    }
}

private struct TasksWidgetContent: View {
    @Environment(\.widgetFamily) private var family
    let entry: SnapshotEntry

    var body: some View {
        if let snapshot = entry.snapshot {
            TasksWidgetView(snapshot: snapshot, date: entry.date, limit: family == .systemLarge ? 9 : 3)
        } else {
            WidgetUnavailableView()
        }
    }
}

private extension View {
    /// The section's colours, from the set chosen in the app.
    func ground(_ section: AnoSection, _ snapshot: WidgetSnapshot?) -> some View {
        let palette = Palette.named(snapshot?.palette)
        return widgetSkin(section, palette).containerBackground(for: .widget) { WidgetGround(section: section, palette: palette) }
    }
}
