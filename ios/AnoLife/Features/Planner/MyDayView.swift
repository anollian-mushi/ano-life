import CoreData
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
            DayHeader(day: $day).sectionHeader(.day).zIndex(1)
            Picker("Page", selection: $page) {
                ForEach(Page.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 20)
            .padding(.bottom, 6)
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
        .followingToday($day)
        .sectionBar(.day, "AnoDay")
    }
}

/// The chosen day under the sky, and its week. Tapping the name of the day opens a calendar.
private struct DayHeader: View {
    @Binding var day: Date
    @State private var isChoosing = false
    @FetchRequest(sortDescriptors: []) private var activities: FetchedResults<ActivityRecord>
    @FetchRequest(sortDescriptors: []) private var tasks: FetchedResults<TaskRecord>
    @Environment(\.managedObjectContext) private var context
    /// Counts again after every change, also when only a tick changed.
    @State private var changes = 0

    var body: some View {
        let _ = changes
        VStack(alignment: .leading, spacing: 20) {
            Button { isChoosing = true } label: {
                VStack(alignment: .leading, spacing: 5) {
                    Text(day, format: .dateTime.weekday(.wide)).font(.brand(42, relativeTo: .largeTitle)).tracking(-2).lineLimit(1).minimumScaleFactor(0.6)
                    Text(left).font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.8)
                }
                .padding(.trailing, 88)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint("Opens a calendar")
            WeekStrip(day: $day).padding(.horizontal, -8)
        }
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .onReceive(NotificationCenter.default.publisher(for: .NSManagedObjectContextObjectsDidChange, object: context)) { _ in changes += 1 }
        .sheet(isPresented: $isChoosing) {
            VStack {
                DatePicker("Day", selection: Binding(get: { day }, set: { day = Calendar.current.startOfDay(for: $0); isChoosing = false }), displayedComponents: .date)
                    .datePickerStyle(.graphical).labelsHidden()
                Button("Today") { day = Calendar.current.startOfDay(for: Date()); isChoosing = false }.buttonStyle(.brand)
            }
            .padding()
            .presentationDetents([.medium, .large])
        }
    }

    private var left: String {
        let calendar = Calendar.current
        let count = activities.filter { !$0.isCompleted && $0.occurs(on: day) }.count
            + tasks.filter { !$0.isCompleted && ($0.dueDate.map { calendar.isDate($0, inSameDayAs: day) } ?? false) }.count
        let words = ["Nothing", "One thing", "Two things", "Three things", "Four things", "Five things"]
        let things = count < words.count ? words[count] : "\(count) things"
        if calendar.isDateInToday(day) { return "\(things) left today" }
        return "\(things) on \(day.formatted(.dateTime.day().month(.wide)))"
    }
}

/// An app left open overnight shows the new day, unless another day was chosen.
private struct FollowingToday: ViewModifier {
    @Binding var date: Date
    @State private var today = Date()
    @Environment(\.scenePhase) private var scenePhase

    func body(content: Content) -> some View {
        content
            .onChange(of: scenePhase) { if scenePhase == .active { follow() } }
            .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged).receive(on: RunLoop.main)) { _ in follow() }
    }

    private func follow() {
        let calendar = Calendar.current, now = Date()
        guard !calendar.isDate(now, inSameDayAs: today) else { return }
        if calendar.isDate(date, inSameDayAs: today) { date = calendar.startOfDay(for: now) }
        today = now
    }
}

extension View {
    func followingToday(_ date: Binding<Date>) -> some View { modifier(FollowingToday(date: date)) }
}
