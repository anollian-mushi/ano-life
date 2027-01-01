import AnoCore
import SwiftUI
import WidgetKit

enum LockShape {
    case circle, rectangle, line
}

struct LockTasksView: View {
    let snapshot: WidgetSnapshot
    let date: Date
    let shape: LockShape

    var body: some View {
        let tasks = TaskOrdering.sorted(snapshot.openTasks), summary = snapshot.summary(at: date)
        switch shape {
        case .line:
            Label(tasks.first.map { tasks.count > 1 ? "\($0.title) +\(tasks.count - 1)" : $0.title } ?? "All done", systemImage: "checklist")
                .privacySensitive()
        case .circle:
            let all = summary.open + summary.completedToday
            Gauge(value: Double(summary.completedToday), in: 0...Double(max(1, all))) {
                Image(systemName: "checklist")
            } currentValueLabel: {
                if summary.open == 0 { Image(systemName: "checkmark") } else { Text("\(summary.open)") }
            }
            .gaugeStyle(.accessoryCircular)
            .accessibilityLabel("\(summary.open) open tasks, \(summary.completedToday) done today")
        case .rectangle:
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 4) {
                    Label("\(summary.open) open", systemImage: "checklist").font(.headline).widgetAccentable()
                    if summary.overdue > 0 { Text("\(summary.overdue) late").font(.caption2) }
                }
                if tasks.isEmpty { Text("Nothing pending").font(.caption) }
                ForEach(tasks.prefix(2)) { Text($0.title).font(.caption).lineLimit(1).privacySensitive() }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        }
    }
}

struct LockRemindersView: View {
    let snapshot: WidgetSnapshot
    let date: Date
    let shape: LockShape

    var body: some View {
        let items = snapshot.reminders(at: date)
        if shape == .line {
            if let next = items.first {
                Label(next.isOverdue ? next.title : "\(when(next.date)) \(next.title)", systemImage: symbol(next)).privacySensitive()
            } else {
                Label("No reminders", systemImage: "bell")
            }
        } else {
            // The same shape as Apple's Calendar widget: a bar, the time, then the title.
            HStack(spacing: 6) {
                Capsule().frame(width: 3).widgetAccentable().accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 0) {
                    if let next = items.first {
                        Label(time(next), systemImage: symbol(next)).font(.caption.weight(.semibold)).lineLimit(1).foregroundStyle(.secondary)
                        Text(next.title).font(.subheadline).lineLimit(2).privacySensitive()
                    } else {
                        Text("Reminders").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                        Text("Nothing coming up").font(.subheadline)
                    }
                }
                Spacer(minLength: 0)
            }
            .accessibilityElement(children: .combine)
        }
    }

    private func time(_ item: WidgetSnapshot.Reminder) -> String {
        if item.isOverdue { return "Since \(when(item.date))" }
        guard let end = item.end, Calendar.current.isDate(item.date, inSameDayAs: date) else { return when(item.date) }
        return "\(when(item.date))–\(end.formatted(date: .omitted, time: .shortened))"
    }

    /// The time for today, otherwise the day.
    private func when(_ moment: Date) -> String {
        if Calendar.current.isDate(moment, inSameDayAs: date) { return moment.formatted(date: .omitted, time: .shortened) }
        return moment.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated))
    }

    private func symbol(_ item: WidgetSnapshot.Reminder) -> String {
        switch PlannedReminder.Kind(rawValue: item.kind) {
        case .task: "checklist"
        case .activity: "calendar"
        case .goal: "flag"
        case .payment: "banknote"
        case .loan: item.isOverdue ? "exclamationmark.circle" : "arrow.left.arrow.right"
        case .review: "brain"
        case .night: "popcorn"
        case .practice: "book"
        case .diary: "square.and.pencil"
        case .quote: "quote.opening"
        case nil: "bell"
        }
    }
}

struct LockWeatherView: View {
    let report: WeatherReport?
    let date: Date
    let shape: LockShape

    var body: some View {
        if let report, let hour = report.hour(at: date) {
            let night = WeatherFormat.isNight(hour.date, report.timeZone), symbol = WeatherCode.symbol(hour.code, isNight: night)
            let day = report.day(at: date)
            switch shape {
            case .line:
                // Above the clock there is only room for a symbol and the temperature.
                Label(WeatherFormat.degrees(hour.temperature), systemImage: symbol)
                    .accessibilityLabel("\(WeatherFormat.degrees(hour.temperature)), \(WeatherCode.text(hour.code))")
            case .circle:
                VStack(spacing: 0) {
                    Image(systemName: symbol).font(.caption)
                    Text(WeatherFormat.degrees(hour.temperature)).font(.title3.bold())
                    if let rain = hour.rainChance { Text("\(rain)%").font(.caption2) }
                }
                .accessibilityElement()
                .accessibilityLabel("\(WeatherFormat.degrees(hour.temperature)), \(WeatherCode.text(hour.code)), chance of rain \(hour.rainChance ?? 0) percent")
            case .rectangle:
                VStack(alignment: .leading, spacing: 1) {
                    Label("\(WeatherFormat.degrees(hour.temperature)) \(report.place)", systemImage: symbol).font(.headline).widgetAccentable().lineLimit(1)
                    Text([WeatherCode.text(hour.code), WeatherFormat.age(report, at: date)?.lowercasedFirst].compactMap { $0 }.joined(separator: ", ")).font(.caption).lineLimit(1)
                    if let day {
                        Text("\(WeatherFormat.degrees(day.low))–\(WeatherFormat.degrees(day.high))" + (day.rainChance.map { " · rain \($0)%" } ?? "")).font(.caption)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            }
        } else if shape == .circle {
            Image(systemName: "cloud.sun").accessibilityLabel("Open AnoLife to update the weather")
        } else {
            Label(shape == .line ? "–°" : "Open AnoLife", systemImage: "cloud.sun")
        }
    }
}

enum WeatherFormat {
    static func degrees(_ value: Double) -> String { "\(Int(value.rounded()))°" }

    /// "Saved Thursday" once a forecast is more than a day old.
    static func age(_ report: WeatherReport, at date: Date) -> String? {
        report.isOld(at: date) ? "Saved \(report.fetchedAt.formatted(.dateTime.weekday(.wide)))" : nil
    }

    /// Roughly, which is enough to choose between a sun and a moon.
    static func isNight(_ date: Date, _ timeZone: String) -> Bool {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: timeZone) ?? .current
        let hour = calendar.component(.hour, from: date)
        return hour < 6 || hour >= 19
    }
}

private extension String {
    var lowercasedFirst: String { prefix(1).lowercased() + dropFirst() }
}
