import AnoCore
import SwiftUI

/// Today's question. It never shows anything that was written.
struct DiaryWidgetView: View {
    let writtenDays: [Date]
    let date: Date
    var isOnLockScreen = false

    var body: some View {
        let calendar = Calendar.current
        let week = (-6...0).compactMap { calendar.date(byAdding: .day, value: $0, to: calendar.startOfDay(for: date)) }
        let isWritten = { (day: Date) in writtenDays.contains { calendar.isDate($0, inSameDayAs: day) } }
        let isDone = isWritten(date)
        VStack(alignment: .leading, spacing: isOnLockScreen ? 1 : 8) {
            Label(isOnLockScreen ? "Diary" : "AnoDiary", systemImage: isDone ? "checkmark" : "square.and.pencil")
                .font(isOnLockScreen ? .caption2 : .brand(11, relativeTo: .caption))
                .foregroundStyle(isOnLockScreen ? AnyShapeStyle(.secondary) : AnyShapeStyle(.white.opacity(0.85)))
            Text(isDone ? "Today is kept. Add another moment?" : DiaryPrompt.ofTheDay(date))
                .font(isOnLockScreen ? .system(.caption, design: .serif) : .motto(21, relativeTo: .headline)).minimumScaleFactor(0.6)
                .foregroundStyle(isOnLockScreen ? AnyShapeStyle(.primary) : AnyShapeStyle(.white))
            if !isOnLockScreen {
                Spacer(minLength: 0)
                HStack(spacing: 6) {
                    ForEach(week, id: \.self) { day in
                        Circle().fill(isWritten(day) ? Color(rgb: 0xFFD98A) : .white.opacity(0.3)).frame(width: 9, height: 9)
                    }
                }
                .accessibilityElement()
                .accessibilityLabel("Entries on \(week.filter(isWritten).count) of the last 7 days")
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

struct DiaryWidgetBackground: View {
    let palette: Palette
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        LinearGradient(colors: palette.adapted(toDark: colorScheme == .dark).diary.map { Color(rgb: $0) }, startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}
