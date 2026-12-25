import AnoCore
import AppIntents
import SwiftUI
import WidgetKit

enum QuoteTopic: String, AppEnum {
    case all, everyday, scripture

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Quotes"
    static let caseDisplayRepresentations: [QuoteTopic: DisplayRepresentation] = [
        .all: "Everything", .everyday: "Philosophers, saints and leaders", .scripture: "The Bible",
    ]

    var topic: Quote.Topic { .init(rawValue: rawValue) ?? .all }
}

struct QuoteWidgetSettings: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Quote of the day"
    static let description = IntentDescription("Choose where the quotes come from.")

    @Parameter(title: "From", default: .all) var from: QuoteTopic
}

struct QuoteEntry: TimelineEntry {
    let date: Date
    let topic: Quote.Topic
}

struct QuoteProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> QuoteEntry { entry(.all, Date()) }

    func snapshot(for configuration: QuoteWidgetSettings, in context: Context) async -> QuoteEntry { entry(configuration.from, Date()) }

    /// A new quote at every midnight for a week.
    func timeline(for configuration: QuoteWidgetSettings, in context: Context) async -> Timeline<QuoteEntry> {
        let now = Date(), calendar = Calendar.current
        let days = (1...7).compactMap { calendar.date(byAdding: .day, value: $0, to: calendar.startOfDay(for: now)) }
        return Timeline(entries: ([now] + days).map { entry(configuration.from, $0) }, policy: .atEnd)
    }

    private func entry(_ from: QuoteTopic, _ date: Date) -> QuoteEntry { QuoteEntry(date: date, topic: from.topic) }
}

struct QuoteWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "QuoteWidget", intent: QuoteWidgetSettings.self, provider: QuoteProvider()) { entry in
            QuoteWidgetContent(entry: entry).containerBackground(for: .widget) {
                QuoteWidgetBackground(palette: .named(SharedContainer.exchange?.snapshot()?.palette))
            }
        }
        .configurationDisplayName("Quote of the day")
        .description("A new quote every day, without internet. Hold the widget and tap Edit Widget to choose where they come from.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular])
    }
}

private struct QuoteWidgetContent: View {
    @Environment(\.widgetFamily) private var family
    let entry: QuoteEntry

    var body: some View {
        let isOnLockScreen = family == .accessoryRectangular
        QuoteWidgetView(quote: .ofTheDay(entry.topic, on: entry.date, maximumLength: isOnLockScreen ? Quote.lockScreenLength : family == .systemSmall ? Quote.smallWidgetLength : .max,
                                         hiding: Set(SharedContainer.exchange?.snapshot()?.hiddenQuotes ?? [])),
                        isOnLockScreen: isOnLockScreen, isLarge: family == .systemMedium)
    }
}
