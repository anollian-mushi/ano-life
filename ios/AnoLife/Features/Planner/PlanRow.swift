import SwiftUI

/// One thing on the day's plan: its time on the left, and a card as tall as the time it takes.
struct PlanRow: View {
    let title: String
    let detail: String
    var start: Date?
    var end: Date?
    let isDone: Bool
    let isImportant: Bool
    let toggle: () -> Void
    let edit: () -> Void

    var body: some View {
        let color = isImportant ? AnyShapeStyle(Color.red) : AnyShapeStyle(.tint)
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .trailing, spacing: 2) {
                if let start {
                    Text(start, format: .dateTime.hour(.defaultDigits(amPM: .omitted)).minute()).font(.brand(14, relativeTo: .subheadline))
                    if let end { Text(end, format: .dateTime.hour().minute()).font(.system(size: 11)).foregroundStyle(Color.secondary) }
                }
            }
            .lineLimit(1).minimumScaleFactor(0.7)
            .frame(width: 52, alignment: .trailing)
            .padding(.top, 13)
            HStack(alignment: .top, spacing: 0) {
                Button(action: edit) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(title).font(.body.weight(.semibold)).strikethrough(isDone).foregroundStyle(Color.primary)
                        if !detail.isEmpty { Text(detail).font(.footnote).foregroundStyle(Color.secondary) }
                    }
                    .multilineTextAlignment(.leading)
                    .padding(.vertical, 12)
                    .padding(.leading, 20)
                    .frame(maxWidth: .infinity, minHeight: height, alignment: .topLeading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                TickButton(title: title, isCompleted: isDone, action: toggle).padding(.top, 5)
            }
            .tint(isImportant ? Color.red : nil)
            .background(Theme.card)
            .overlay(alignment: .leading) { Rectangle().fill(color).frame(width: 6).accessibilityHidden(true) }
            .clipShape(RoundedRectangle(cornerRadius: 18))
            .opacity(isDone ? 0.62 : 1)
        }
    }

    /// An hour is a normal card; longer plans grow, up to three hours.
    private var height: CGFloat {
        guard let start, let end else { return 60 }
        return 60 + max(0, min(end.timeIntervalSince(start) / 60, 180) - 45) * 0.42
    }
}
