import AnoCore
import CoreData
import SwiftUI

/// The plan for one day or one week: activities, and tasks due then.
struct PlanView: View {
    @Environment(\.managedObjectContext) private var context
    @FetchRequest(sortDescriptors: [SortDescriptor(\.startAt)], animation: .snappy) private var activities: FetchedResults<ActivityRecord>
    @FetchRequest(sortDescriptors: [SortDescriptor(\.createdAt)], animation: .snappy) private var tasks: FetchedResults<TaskRecord>
    @Binding var day: Date
    @State private var showsWeek = false
    @State private var activityEditor: ActivityEditorTarget?
    @State private var taskEditor: TaskEditorTarget?
    @State private var errorMessage: String?

    var body: some View {
        List {
            Group {
                if showsWeek {
                    ForEach(Planner.week(containing: day), id: \.self) { date in
                        SectionTitle(date.formatted(.dateTime.weekday(.wide).day().month())).padding(.top, 10)
                        rows(on: date, emptyText: "Nothing planned")
                    }
                } else {
                    rows(on: day, emptyText: "Nothing planned. Tap + to add an activity.")
                    let planned = Planner.plannedTime(activities.compactMap(\.interval), on: day)
                    if planned > 0 { Text("\(Self.duration(planned)) planned").font(.footnote).foregroundStyle(Color.secondary).padding(.leading, 64) }
                }
            }
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
            .listRowInsets(EdgeInsets(top: 4, leading: 16, bottom: 5, trailing: 20))
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .toolbar {
            BarItem(placement: .topBarTrailing) {
                Button { activityEditor = .new(day: day) } label: { BarIcon("Add activity", "plus", .day) }
            }
            BarItem(placement: .topBarTrailing) {
                Button { showsWeek.toggle() } label: {
                    BarIcon(showsWeek ? "Show day" : "Show week", showsWeek ? "calendar.day.timeline.left" : "calendar", .day)
                }
            }
        }
        .sheet(item: $activityEditor) { target in
            switch target {
            case .new(let day): ActivityEditorView(activity: nil, day: day)
            case .existing(let activity): ActivityEditorView(activity: activity, day: day)
            }
        }
        .taskEditor($taskEditor)
        .errorAlert($errorMessage)
    }

    static func duration(_ interval: TimeInterval) -> String {
        Duration.seconds(interval).formatted(.units(allowed: [.hours, .minutes], width: .abbreviated))
    }

    @ViewBuilder
    private func rows(on date: Date, emptyText: String) -> some View {
        let planned = activities.filter { $0.occurs(on: date) }
        let due = TaskOrdering.sorted(tasks.filter { task in
            task.dueDate.map { Calendar.current.isDate($0, inSameDayAs: date) } ?? false
        })
        if planned.isEmpty && due.isEmpty {
            Text(emptyText).foregroundStyle(Color.secondary).padding(.leading, 4)
        }
        ForEach(PlanItem.inOrder(planned, due)) { item in
            switch item {
            case .activity(let activity):
                ActivityRow(activity: activity) { activityEditor = .existing(activity) } onAction: { action in
                    do { try action(ActivityStore(context: context)) } catch { errorMessage = error.userMessage }
                }
            case .task(let task):
                PlannedTaskRow(task: task) { taskEditor = .existing(task) } onAction: { action in
                    do { try action(TaskStore(context: context)) } catch { errorMessage = error.userMessage }
                }
            }
        }
    }
}

/// Something on the day's plan. Activities and tasks stand together in the order of the clock; tasks without a time come last.
enum PlanItem: Identifiable {
    case activity(ActivityRecord), task(TaskRecord)

    var id: NSManagedObjectID {
        switch self {
        case .activity(let activity): activity.objectID
        case .task(let task): task.objectID
        }
    }

    private var time: Date? {
        switch self {
        case .activity(let activity): activity.startAt
        case .task(let task): task.plannedTime
        }
    }

    static func inOrder(_ activities: [ActivityRecord], _ tasks: [TaskRecord]) -> [PlanItem] {
        (activities.map(PlanItem.activity) + tasks.map(PlanItem.task)).enumerated().sorted { a, b in
            let (first, second) = (a.element.time ?? .distantFuture, b.element.time ?? .distantFuture)
            return first == second ? a.offset < b.offset : first < second
        }.map(\.element)
    }
}

extension TaskRecord {
    /// The reminder's time, when it is on the day the task is due.
    var plannedTime: Date? {
        guard let reminder = reminderAt, let due = dueDate, Calendar.current.isDate(reminder, inSameDayAs: due) else { return nil }
        return reminder
    }
}

enum ActivityEditorTarget: Identifiable {
    case new(day: Date)
    case existing(ActivityRecord)

    var id: String {
        switch self {
        case .new: "new"
        case .existing(let activity): activity.objectID.uriRepresentation().absoluteString
        }
    }
}

private struct ActivityRow: View {
    @ObservedObject var activity: ActivityRecord
    let onEdit: () -> Void
    let onAction: ((ActivityStore) throws -> Void) -> Void

    var body: some View {
        PlanRow(title: activity.title, detail: detail, start: activity.startAt, end: activity.endAt, isDone: activity.isCompleted,
                isImportant: activity.priority == .high, toggle: { onAction { try $0.toggleCompletion(activity) } }, edit: onEdit)
        .swipeActions(edge: .leading) {
            Button("Tomorrow", systemImage: "arrow.right") { onAction { try $0.move(activity, byDays: 1) } }.tint(.blue)
        }
        .swipeActions {
            Button("Delete", systemImage: "trash", role: .destructive) { onAction { try $0.delete(activity) } }
        }
        .contextMenu {
            Button("Move to the next day", systemImage: "arrow.right") { onAction { try $0.move(activity, byDays: 1) } }
            Button("Move to next week", systemImage: "arrow.right.to.line") { onAction { try $0.move(activity, byDays: 7) } }
        }
    }

    private var detail: String {
        [activity.category.isEmpty ? nil : activity.category, activity.priority == .high ? "important" : nil].compactMap { $0 }.joined(separator: ", ")
    }
}

private struct PlannedTaskRow: View {
    @ObservedObject var task: TaskRecord
    let onEdit: () -> Void
    let onAction: ((TaskStore) throws -> Void) -> Void

    var body: some View {
        PlanRow(title: task.title, detail: detail, start: task.plannedTime, isDone: task.isCompleted, isImportant: task.priority == .high,
                toggle: { onAction { try $0.toggleCompletion(task) } }, edit: onEdit)
            .swipeActions {
                Button("Delete", systemImage: "trash", role: .destructive) { onAction { try $0.delete(task) } }
            }
    }

    private var detail: String {
        ["Task", task.priority == .high ? "important" : nil, task.category.isEmpty ? nil : task.category].compactMap { $0 }.joined(separator: ", ")
    }
}

/// Seven days to pick from, on the coloured sky. Swiping goes to another week.
struct WeekStrip: View {
    @Binding var day: Date

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Planner.week(containing: day), id: \.self) { date in
                let isSelected = Calendar.current.isDate(date, inSameDayAs: day)
                Button { day = date } label: {
                    VStack(spacing: 3) {
                        Text(date, format: .dateTime.weekday(.narrow)).font(.caption2.weight(.semibold))
                        Text(date, format: .dateTime.day()).font(.brand(15))
                        Circle().frame(width: 4, height: 4).opacity(Calendar.current.isDateInToday(date) ? 1 : 0)
                    }
                    .foregroundStyle(isSelected ? Color(rgb: Palette.navy) : .white)
                    .padding(.top, 8).padding(.bottom, 5)
                    .frame(width: 44)
                    .background(isSelected ? .white : .clear, in: RoundedRectangle(cornerRadius: 16))
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle())
                }
                .accessibilityLabel(date.formatted(date: .complete, time: .omitted))
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .buttonStyle(.plain)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .simultaneousGesture(DragGesture(minimumDistance: 30).onEnded { drag in
            guard abs(drag.translation.width) > abs(drag.translation.height) else { return }
            withAnimation(.snappy) { day = Planner.move(day, byDays: drag.translation.width < 0 ? 7 : -7) }
        })
        .accessibilityAction(named: "Next week") { day = Planner.move(day, byDays: 7) }
        .accessibilityAction(named: "Previous week") { day = Planner.move(day, byDays: -7) }
    }
}
