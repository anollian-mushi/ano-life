import SwiftUI
import WidgetKit

struct DiaryWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "DiaryWidget", provider: SnapshotProvider()) { entry in
            DiaryWidgetContent(entry: entry)
                .containerBackground(.background, for: .widget)
                .widgetURL(URL(string: "anolife://diary"))
        }
        .configurationDisplayName("AnoDiary")
        .description("One small question a day. It never shows what you wrote.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular])
    }
}

private struct DiaryWidgetContent: View {
    @Environment(\.widgetFamily) private var family
    let entry: SnapshotEntry

    var body: some View {
        DiaryWidgetView(writtenDays: entry.snapshot?.diaryDays ?? [], date: entry.date, isOnLockScreen: family == .accessoryRectangular)
    }
}
