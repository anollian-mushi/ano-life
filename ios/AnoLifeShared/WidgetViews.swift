import AnoCore
import SwiftUI
import UIKit

enum WidgetStyle {
    static let accent = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0xA5 / 255, green: 0xA2 / 255, blue: 1, alpha: 1)
            : UIColor(red: 0x3D / 255, green: 0x3A / 255, blue: 0xA8 / 255, alpha: 1)
    })
}

/// Shown until the app has shared its first snapshot.
struct WidgetUnavailableView: View {
    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: "checklist").font(.title2).foregroundStyle(WidgetStyle.accent)
            Text(SharedContainer.exchange == nil
                ? "No access to your tasks. See Settings → Widgets in AnoLife."
                : "Open AnoLife to set up this widget.")
                .font(.footnote)
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct TodayWidgetView: View {
    let snapshot: WidgetSnapshot
    let date: Date

    var body: some View {
        let summary = snapshot.summary(at: date)
        VStack(alignment: .leading, spacing: 4) {
            Text(date, format: .dateTime.weekday(.abbreviated).day().month(.abbreviated))
                .font(.caption.weight(.semibold))
                .foregroundStyle(WidgetStyle.accent)
            HStack(alignment: .firstTextBaseline, spacing: 14) {
                figure(summary.open, "Open")
                figure(summary.completedToday, "Done")
            }
            Spacer(minLength: 0)
            if let event = snapshot.nextEvent(at: date) {
                Text(event.start, format: .dateTime.hour().minute()).font(.caption2).foregroundStyle(.secondary)
                Text(event.title).font(.footnote.weight(.medium)).lineLimit(1)
            } else if let next = TaskOrdering.sorted(snapshot.openTasks).first {
                Text(next.title).font(.footnote.weight(.medium)).lineLimit(2)
            } else {
                Text("Nothing pending").font(.footnote).foregroundStyle(.secondary)
            }
            if summary.overdue > 0 {
                Text("\(summary.overdue) overdue").font(.caption2).foregroundStyle(.red)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func figure(_ value: Int, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(value, format: .number).font(.title.bold()).monospacedDigit().minimumScaleFactor(0.6).lineLimit(1)
            Text(label).font(.caption2).foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }
}

struct TasksWidgetView: View {
    let snapshot: WidgetSnapshot
    let date: Date
    let limit: Int

    var body: some View {
        let tasks = TaskOrdering.sorted(snapshot.openTasks)
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Tasks").font(.headline).foregroundStyle(WidgetStyle.accent)
                Spacer()
                if tasks.count > limit {
                    Text("+\(tasks.count - limit) more").font(.caption).foregroundStyle(.secondary)
                }
            }
            if tasks.isEmpty {
                Text("Nothing pending").foregroundStyle(.secondary)
            }
            ForEach(tasks.prefix(limit)) { task in
                HStack(spacing: 8) {
                    Button(intent: CompleteTaskIntent(taskID: task.id)) {
                        Image(systemName: "circle").font(.title3).foregroundStyle(WidgetStyle.accent)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Mark \(task.title) as done")
                    Text(task.title).font(.subheadline).lineLimit(1)
                    Spacer(minLength: 0)
                    if let due = task.dueDate {
                        Text(due, format: .dateTime.day().month(.abbreviated))
                            .font(.caption2)
                            .foregroundStyle(due < Calendar.current.startOfDay(for: date) ? Color.red : Color.secondary)
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}
