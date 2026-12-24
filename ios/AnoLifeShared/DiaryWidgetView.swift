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
                .font(isOnLockScreen ? .caption2 : .caption.weight(.semibold))
                .foregroundStyle(isOnLockScreen ? AnyShapeStyle(.secondary) : AnyShapeStyle(WidgetStyle.accent))
            Text(isDone ? "Today is kept. Add another moment?" : DiaryPrompt.ofTheDay(date))
                .font(isOnLockScreen ? .caption : .subheadline.weight(.medium)).fontDesign(.serif).minimumScaleFactor(0.75)
            if !isOnLockScreen {
                Spacer(minLength: 0)
                HStack(spacing: 6) {
                    ForEach(week, id: \.self) { day in
                        Circle().fill(isWritten(day) ? WidgetStyle.highlight : Color.gray.opacity(0.3)).frame(width: 9, height: 9)
                    }
                }
                .accessibilityElement()
                .accessibilityLabel("Entries on \(week.filter(isWritten).count) of the last 7 days")
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}
