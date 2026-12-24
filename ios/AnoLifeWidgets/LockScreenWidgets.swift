import AnoCore
import SwiftUI
import WidgetKit

/// Lock Screen widgets. iOS draws them in one colour, and tapping one opens AnoLife.
struct LockTasksWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "LockTasksWidget", provider: SnapshotProvider()) { entry in
            LockContent(entry: entry) { LockTasksView(snapshot: $0, date: entry.date, shape: $1) }
                .widgetURL(URL(string: "anolife://day"))
        }
        .configurationDisplayName("Tasks")
        .description("What is still open today.")
        .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

struct LockRemindersWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "LockRemindersWidget", provider: SnapshotProvider()) { entry in
            LockContent(entry: entry) { LockRemindersView(snapshot: $0, date: entry.date, shape: $1) }
                .widgetURL(URL(string: "anolife://day"))
        }
        .configurationDisplayName("Coming up")
        .description("Your next plan or reminder, including loans and payments. Amounts are never shown.")
        .supportedFamilies([.accessoryRectangular, .accessoryInline])
    }
}

struct LockWeatherWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "LockWeatherWidget", provider: SnapshotProvider(isHourly: true)) { entry in
            LockContent(entry: entry) { LockWeatherView(report: $0.weather, date: entry.date, shape: $1) }
                .widgetURL(URL(string: "anolife://weather"))
        }
        .configurationDisplayName("Weather")
        .description("Temperature and chance of rain for the town chosen in AnoLife.")
        .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

private struct LockContent<Content: View>: View {
    @Environment(\.widgetFamily) private var family
    let entry: SnapshotEntry
    @ViewBuilder let content: (WidgetSnapshot, LockShape) -> Content

    var body: some View {
        Group {
            if let snapshot = entry.snapshot {
                content(snapshot, family == .accessoryCircular ? .circle : family == .accessoryInline ? .line : .rectangle)
            } else {
                Text("Open AnoLife").minimumScaleFactor(0.6)
            }
        }
        .containerBackground(.clear, for: .widget)
    }
}
