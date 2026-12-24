import AnoCore
import SwiftUI
import WidgetKit

@main
struct AnoLifeWidgets: WidgetBundle {
    var body: some Widget {
        TodayWidget()
        TasksWidget()
        MoneyWidget()
        LearningWidget()
    }
}

struct SnapshotEntry: TimelineEntry {
    let date: Date
    /// Nil when the app has not shared anything yet.
    let snapshot: WidgetSnapshot?
}

struct SnapshotProvider: TimelineProvider {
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
        let snapshot = current()
        let ends = (snapshot?.events ?? []).map(\.end).filter { $0 > now }.prefix(20)
        completion(Timeline(entries: ([now] + Set(midnights + ends).sorted()).map { SnapshotEntry(date: $0, snapshot: snapshot) }, policy: .atEnd))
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
            .containerBackground(.background, for: .widget)
            .widgetURL(URL(string: "anolife://day"))
        }
        .configurationDisplayName("Today")
        .description("Open and finished tasks, and what comes next.")
        .supportedFamilies([.systemSmall])
    }
}

struct MoneyWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "MoneyWidget", provider: SnapshotProvider()) { entry in
            Group {
                if let snapshot = entry.snapshot {
                    MoneyWidgetView(snapshot: snapshot, date: entry.date)
                } else {
                    WidgetUnavailableView()
                }
            }
            .containerBackground(.background, for: .widget)
            .widgetURL(URL(string: "anolife://money"))
        }
        .configurationDisplayName("AnoFunds")
        .description("This month's income and expenses. Off until you allow it in AnoLife.")
        .supportedFamilies([.systemSmall])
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
            .containerBackground(.background, for: .widget)
            .widgetURL(URL(string: "anolife://mind"))
        }
        .configurationDisplayName("AnoMind")
        .description("Your daily challenge, learning streak and flashcards to review.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct TasksWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "TasksWidget", provider: SnapshotProvider()) { entry in
            TasksWidgetContent(entry: entry)
                .containerBackground(.background, for: .widget)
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
