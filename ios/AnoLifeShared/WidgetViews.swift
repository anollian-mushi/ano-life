import AnoCore
import SwiftUI
import UIKit

enum WidgetStyle {
    static let highlight = Color(red: 0xE5 / 255, green: 0x94 / 255, blue: 0x1F / 255)
    static let accent = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0xE5 / 255, green: 0x94 / 255, blue: 0x1F / 255, alpha: 1)
            : UIColor(red: 0x2E / 255, green: 0x25 / 255, blue: 0x90 / 255, alpha: 1)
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

struct LearningWidgetView: View {
    let snapshot: WidgetSnapshot
    let date: Date

    var body: some View {
        let learning = snapshot.learning
        let due = (learning?.dueDates ?? []).filter { $0 <= date }.count
        let streak = LearningStats.streak(learning?.days ?? [], now: date)
        let challenge = learning?.challenges.first { Calendar.current.isDate($0.day, inSameDayAs: date) }
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("AnoMind").font(.brand(11, relativeTo: .caption)).foregroundStyle(WidgetStyle.accent)
                Spacer()
                Label("\(streak)", systemImage: "flame").font(.caption.weight(.semibold)).accessibilityLabel("Streak: \(streak) days")
            }
            Text(challenge?.prompt ?? "Add notes or flashcards in AnoMind to get a daily challenge.")
                .font(.footnote)
                .lineLimit(4)
                .minimumScaleFactor(0.85)
            Spacer(minLength: 0)
            Text(due > 0 ? "\(due) to review" : next(learning)).font(.caption2).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func next(_ learning: WidgetSnapshot.Learning?) -> String {
        guard let next = learning?.dueDates.first(where: { $0 > date }) else { return "Nothing to review" }
        return "Next review \(next.formatted(.dateTime.day().month(.abbreviated)))"
    }
}

struct CinemaWidgetView: View {
    let snapshot: WidgetSnapshot
    let date: Date

    var body: some View {
        let cinema = snapshot.cinema
        let night = cinema?.nights.first { $0.date.addingTimeInterval(4 * 3600) > date }
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("AnoCinema").font(.brand(11, relativeTo: .caption)).foregroundStyle(WidgetStyle.accent)
                Spacer()
                Label("\(cinema?.watchlistCount ?? 0)", systemImage: "bookmark").font(.caption.weight(.semibold))
                    .accessibilityLabel("\(cinema?.watchlistCount ?? 0) on your watchlist")
            }
            if let night {
                Text(night.movie ?? night.title).font(.subheadline.bold()).lineLimit(3)
                Text(night.date, format: .dateTime.weekday().day().month().hour().minute()).font(.footnote).foregroundStyle(.secondary)
                Spacer(minLength: 0)
                Text(night.movie == nil ? "No movie chosen yet" : night.title).font(.caption2).foregroundStyle(.secondary)
            } else if let title = cinema?.featured {
                Text(title).font(.subheadline.bold()).lineLimit(3)
                Text(cinema?.reason ?? "").font(.footnote).foregroundStyle(.secondary).lineLimit(3)
                Spacer(minLength: 0)
            } else {
                Text("Add movies to your watchlist to see one here.").font(.footnote).foregroundStyle(.secondary)
                Spacer(minLength: 0)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

/// Money figures on the topic chosen in Edit Widget. Empty until allowed in the app.
struct MoneyWidgetView: View {
    let snapshot: WidgetSnapshot
    let date: Date
    let topic: WidgetSnapshot.Finance.Topic
    /// How many lines fit the chosen size.
    let limit: Int
    var isWide = false

    var body: some View {
        VStack(alignment: .leading, spacing: isWide ? 6 : 3) {
            HStack {
                Text(topic.title).font(.brand(11, relativeTo: .caption)).foregroundStyle(WidgetStyle.accent)
                Spacer()
                if isWide && topic.isMonthly { Text(date, format: .dateTime.month(.wide)).font(.caption).foregroundStyle(.secondary) }
            }
            if let finance = snapshot.finance {
                let lines = finance.lines(topic)
                if topic.isMonthly && !Calendar.current.isDate(finance.month, equalTo: date, toGranularity: .month) {
                    message("Open AnoLife to update.")
                } else if lines.isEmpty {
                    message("Nothing here yet.")
                } else {
                    ForEach(Array(lines.prefix(limit).enumerated()), id: \.offset) { row($0.element) }
                    Spacer(minLength: 0)
                }
            } else {
                message("Turn this on in AnoLife: Settings → Widgets.")
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func message(_ text: String) -> some View {
        Text(text).font(.footnote).foregroundStyle(.secondary).frame(maxHeight: .infinity)
    }

    private func row(_ line: WidgetSnapshot.Finance.Line) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            if isWide {
                HStack {
                    Text(line.label).font(.subheadline).lineLimit(1)
                    Spacer()
                    value(line, .subheadline)
                }
            } else {
                Text(line.label).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                value(line, .footnote)
            }
            if let progress = line.progress {
                // Plain shapes, which every widget style and the test pictures can draw.
                Capsule().fill(.quaternary).frame(height: 5)
                    .overlay {
                        Capsule().fill(line.isWarning ? Color.red : WidgetStyle.highlight)
                            .scaleEffect(x: min(1, max(0, progress)), anchor: .leading)
                    }
                    .clipShape(Capsule())
                    .accessibilityHidden(true)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func value(_ line: WidgetSnapshot.Finance.Line, _ font: Font) -> some View {
        Text(line.value).font(font.weight(.semibold)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
            .foregroundStyle(line.isWarning ? Color.red : Color.primary)
            .privacySensitive()
    }
}

extension WidgetSnapshot.Finance.Topic {
    var title: String {
        switch self {
        case .month: "This month"
        case .balance: "Balance"
        case .budgets: "Budgets left"
        case .savings: "Savings goals"
        case .loans: "Loans"
        }
    }

    var isMonthly: Bool { self == .month || self == .budgets }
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
