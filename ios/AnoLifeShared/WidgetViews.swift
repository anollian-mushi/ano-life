import AnoCore
import SwiftUI

/// Shown until the app has shared its first snapshot.
struct WidgetUnavailableView: View {
    @Environment(\.widgetSkin) private var skin

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: "checklist").font(.title2)
            Text(SharedContainer.exchange == nil
                ? "No access to your tasks. See Settings → Widgets in AnoLife."
                : "Open AnoLife to set up this widget.")
                .font(.footnote)
                .multilineTextAlignment(.center)
                .foregroundStyle(skin.soft)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct LearningWidgetView: View {
    @Environment(\.widgetSkin) private var skin
    let snapshot: WidgetSnapshot
    let date: Date

    var body: some View {
        let learning = snapshot.learning
        let due = (learning?.dueDates ?? []).filter { $0 <= date }.count
        let streak = LearningStats.streak(learning?.days ?? [], now: date)
        let challenge = learning?.challenges.first { Calendar.current.isDate($0.day, inSameDayAs: date) }
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("AnoMind").font(.brand(11, relativeTo: .caption))
                Spacer()
                Label("\(streak)", systemImage: "flame").font(.caption.weight(.semibold)).accessibilityLabel("Streak: \(streak) days")
            }
            Text(challenge?.prompt ?? "Add notes or flashcards in AnoMind to get a daily challenge.")
                .font(.subheadline.weight(.semibold))
                .lineLimit(4)
                .minimumScaleFactor(0.75)
            Spacer(minLength: 0)
            Text(due > 0 ? "\(due) to review" : next(learning)).font(.caption2).foregroundStyle(skin.soft)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func next(_ learning: WidgetSnapshot.Learning?) -> String {
        guard let next = learning?.dueDates.first(where: { $0 > date }) else { return "Nothing to review" }
        return "Next review \(next.formatted(.dateTime.day().month(.abbreviated)))"
    }
}

struct CinemaWidgetView: View {
    @Environment(\.widgetSkin) private var skin
    let snapshot: WidgetSnapshot
    let date: Date

    var body: some View {
        let cinema = snapshot.cinema
        let night = cinema?.nights.first { $0.date.addingTimeInterval(4 * 3600) > date }
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("AnoCinema").font(.brand(11, relativeTo: .caption))
                Spacer()
                Label("\(cinema?.watchlistCount ?? 0)", systemImage: "bookmark").font(.caption.weight(.semibold))
                    .accessibilityLabel("\(cinema?.watchlistCount ?? 0) on your watchlist")
            }
            if let night {
                Text(night.movie ?? night.title).font(.brand(14, relativeTo: .subheadline)).lineLimit(3).minimumScaleFactor(0.7)
                Text(night.date, format: .dateTime.weekday().day().month().hour().minute()).font(.footnote).foregroundStyle(skin.soft)
                Spacer(minLength: 0)
                Text(night.movie == nil ? "No movie chosen yet" : night.title).font(.caption2).foregroundStyle(skin.soft)
            } else if let title = cinema?.featured {
                Text(title).font(.brand(14, relativeTo: .subheadline)).lineLimit(3).minimumScaleFactor(0.7)
                Text(cinema?.reason ?? "").font(.footnote).foregroundStyle(skin.soft).lineLimit(3)
                Spacer(minLength: 0)
            } else {
                Text("Add movies to your watchlist to see one here.").font(.footnote).foregroundStyle(skin.soft)
                Spacer(minLength: 0)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

/// Money figures on the topic chosen in Edit Widget. Empty until allowed in the app.
struct MoneyWidgetView: View {
    @Environment(\.widgetSkin) private var skin
    let snapshot: WidgetSnapshot
    let date: Date
    let topic: WidgetSnapshot.Finance.Topic
    /// How many lines fit the chosen size.
    let limit: Int
    var isWide = false

    var body: some View {
        VStack(alignment: .leading, spacing: isWide ? 6 : 3) {
            HStack {
                Text(topic.title).font(.brand(11, relativeTo: .caption))
                Spacer()
                if isWide && topic.isMonthly { Text(date, format: .dateTime.month(.wide)).font(.caption).foregroundStyle(skin.soft) }
            }
            if let finance = snapshot.finance {
                let lines = finance.lines(topic)
                if topic.isMonthly && !Calendar.current.isDate(finance.month, equalTo: date, toGranularity: .month) {
                    message("Open AnoLife to update.")
                } else if lines.isEmpty {
                    message("Nothing here yet.")
                } else if topic == .month && !isWide && lines.count == 3 {
                    month(lines)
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

    /// The small one: what is left of the month, large, and below it what came in and went out.
    private func month(_ lines: [WidgetSnapshot.Finance.Line]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Spacer(minLength: 0)
            Text(lines[2].label).font(.caption2.weight(.semibold)).foregroundStyle(skin.soft)
            Text(lines[2].value).font(.brand(20, relativeTo: .title3)).lineLimit(1).minimumScaleFactor(0.45)
                .foregroundStyle(lines[2].isWarning ? skin.warning : skin.main).privacySensitive()
            Spacer(minLength: 0)
            ForEach([("arrow.down.left", lines[0]), ("arrow.up.right", lines[1])], id: \.0) { symbol, line in
                HStack(spacing: 5) {
                    Image(systemName: symbol).font(.system(size: 10, weight: .bold)).foregroundStyle(skin.soft).accessibilityHidden(true)
                    Text(line.value).font(.footnote.weight(.semibold)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6).privacySensitive()
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(line.label): \(line.value)")
                .padding(.top, 3)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func message(_ text: String) -> some View {
        Text(text).font(.footnote).foregroundStyle(skin.soft).frame(maxHeight: .infinity)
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
                Text(line.label).font(.caption2).foregroundStyle(skin.soft).lineLimit(1)
                value(line, .footnote)
            }
            if let progress = line.progress {
                // Plain shapes, which every widget style and the test pictures can draw.
                Capsule().fill(skin.main.opacity(0.2)).frame(height: 6)
                    .overlay {
                        Capsule().fill(line.isWarning ? skin.warning : skin.main)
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
            .foregroundStyle(line.isWarning ? skin.warning : skin.main)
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
    @Environment(\.widgetSkin) private var skin
    let snapshot: WidgetSnapshot
    let date: Date

    var body: some View {
        let summary = snapshot.summary(at: date)
        VStack(alignment: .leading, spacing: 4) {
            Text(date, format: .dateTime.weekday(.abbreviated).day().month(.abbreviated))
                .font(.brand(11, relativeTo: .caption))
            HStack(alignment: .firstTextBaseline, spacing: 14) {
                figure(summary.open, "Open")
                figure(summary.completedToday, "Done")
            }
            Spacer(minLength: 0)
            if let event = snapshot.nextEvent(at: date) {
                Text(event.start, format: .dateTime.hour().minute()).font(.caption2).foregroundStyle(skin.soft)
                Text(event.title).font(.footnote.weight(.semibold)).lineLimit(1)
            } else if let next = TaskOrdering.sorted(snapshot.openTasks).first {
                Text(next.title).font(.footnote.weight(.semibold)).lineLimit(2)
            } else {
                Text("Nothing pending").font(.footnote).foregroundStyle(skin.soft)
            }
            if summary.overdue > 0 {
                Text("\(summary.overdue) overdue").font(.caption2.weight(.semibold)).foregroundStyle(skin.warning)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func figure(_ value: Int, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(value, format: .number).font(.brand(30, relativeTo: .title)).minimumScaleFactor(0.6).lineLimit(1)
            Text(label).font(.caption2).foregroundStyle(skin.soft)
        }
        .accessibilityElement(children: .combine)
    }
}

struct TasksWidgetView: View {
    @Environment(\.widgetSkin) private var skin
    let snapshot: WidgetSnapshot
    let date: Date
    let limit: Int

    var body: some View {
        let tasks = TaskOrdering.sorted(snapshot.openTasks)
        HStack(alignment: .top, spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                Text("Tasks").font(.brand(11, relativeTo: .caption)).fixedSize()
                Spacer(minLength: 0)
                Text(tasks.count, format: .number).font(.brand(34, relativeTo: .largeTitle)).lineLimit(1).minimumScaleFactor(0.5)
                Text("open").font(.caption2.weight(.semibold)).foregroundStyle(skin.soft)
            }
            .accessibilityElement(children: .combine)
            .frame(width: TasksWidgetGround.panel - 30, alignment: .leading)
            .padding(.trailing, 32)
            VStack(alignment: .leading, spacing: 11) {
                if tasks.isEmpty {
                    Label("All done", systemImage: "checkmark").font(.subheadline.weight(.semibold)).frame(maxHeight: .infinity)
                }
                ForEach(tasks.prefix(limit)) { row($0) }
            }
            .foregroundStyle(skin.cardText)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: limit > 3 ? .topLeading : .leading)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func row(_ task: WidgetSnapshot.Item) -> some View {
        HStack(spacing: 9) {
            Button(intent: CompleteTaskIntent(taskID: task.id)) {
                Image(systemName: "circle").font(.title3).foregroundStyle(skin.cardAccent)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Mark \(task.title) as done")
            Text(task.title).font(.subheadline.weight(.medium)).lineLimit(1)
            Spacer(minLength: 0)
            if let due = task.dueDate {
                Text(due, format: .dateTime.day().month(.abbreviated))
                    .font(.caption2.weight(.semibold)).lineLimit(1).fixedSize()
                    .foregroundStyle(due < Calendar.current.startOfDay(for: date) ? skin.cardWarning : skin.cardText.opacity(0.6))
            }
        }
    }
}
