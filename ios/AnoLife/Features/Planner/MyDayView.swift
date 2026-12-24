import SwiftUI

struct MyDayView: View {
    private enum Page: String, CaseIterable, Identifiable {
        case plan = "Plan", tasks = "Tasks", goals = "Goals"
        var id: String { rawValue }
    }

    @State private var page: Page = .plan
    @State private var day = Calendar.current.startOfDay(for: Date())

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 14) {
                if page == .plan { DaySky(day: $day) }
                Picker("Page", selection: $page) {
                    ForEach(Page.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                // On the coloured sky, so always the version for dark grounds.
                .environment(\.colorScheme, .dark)
            }
            .sectionHeader(.day)
            .zIndex(1)
            Group {
                switch page {
                case .plan: PlanView(day: $day)
                case .tasks: TaskListView()
                case .goals: GoalListView()
                }
            }
            .contentMargins(.top, Theme.Spacing.small, for: .scrollContent)
        }
        .background(Theme.page)
        .navigationTitle("AnoDay")
        .sectionBar(.day)
    }
}

/// The chosen day under a sky, where the sun stands as it does outside.
private struct DaySky: View {
    @Binding var day: Date
    @FetchRequest(sortDescriptors: []) private var activities: FetchedResults<ActivityRecord>
    @FetchRequest(sortDescriptors: []) private var tasks: FetchedResults<TaskRecord>

    var body: some View {
        TimelineView(.everyMinute) { timeline in
            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(day, format: .dateTime.weekday(.wide)).font(.brand(36, relativeTo: .largeTitle)).tracking(-1.5).lineLimit(1).minimumScaleFactor(0.6)
                    Text(left).font(.subheadline.weight(.semibold))
                }
                .accessibilityElement(children: .combine)
                WeekStrip(day: $day)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(alignment: .top) { sun(timeline.date) }
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    private var left: String {
        let calendar = Calendar.current
        let count = activities.filter { !$0.isCompleted && $0.occurs(on: day) }.count
            + tasks.filter { !$0.isCompleted && ($0.dueDate.map { calendar.isDate($0, inSameDayAs: day) } ?? false) }.count
        let date = day.formatted(.dateTime.day().month(.wide))
        return count == 0 ? "\(date), nothing left to do" : "\(date), \(count) \(count == 1 ? "thing" : "things") to do"
    }

    /// From the left at six in the morning to the right at six in the evening. The moon does the same at night.
    private func sun(_ now: Date) -> some View {
        let parts = Calendar.current.dateComponents([.hour, .minute], from: now)
        let hour = Double(parts.hour ?? 12) + Double(parts.minute ?? 0) / 60, isNight = hour < 6 || hour >= 18
        let progress = isNight ? (hour >= 18 ? hour - 18 : hour + 6) / 12 : (hour - 6) / 12
        return GeometryReader { area in
            // Kept in the right part, clear of the weekday.
            let x = area.size.width * (0.66 + 0.28 * progress), y = 34 - 22 * sin(progress * .pi)
            Circle().fill(Color(rgb: 0xFFF3C4)).frame(width: isNight ? 34 : 44)
                .overlay { if isNight { Circle().fill(Color(rgb: 0xE3D9AE)).frame(width: 9).offset(x: 6, y: -5) } }
                .background { Circle().fill(Color(rgb: 0xFFE9A8).opacity(0.25)).frame(width: 78, height: 78) }
                .position(x: x, y: y)
        }
        .frame(height: 60)
        .accessibilityHidden(true)
    }
}
