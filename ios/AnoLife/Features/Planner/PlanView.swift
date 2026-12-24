import AnoCore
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
        BrandList {
            if showsWeek {
                ForEach(Planner.week(containing: day), id: \.self) { date in
                    Section(date.formatted(.dateTime.weekday(.wide).day().month())) {
                        rows(on: date, emptyText: "Nothing planned")
                    }
                }
            } else {
                Section {
                    rows(on: day, emptyText: "Nothing planned. Tap + to add an activity.")
                } footer: {
                    let planned = Planner.plannedTime(activities.compactMap(\.interval), on: day)
                    if planned > 0 { Text("\(Self.duration(planned)) planned") }
                }
            }
        }
        .listRowSpacing(8)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button("Add activity", systemImage: "plus") { activityEditor = .new(day: day) }
            }
            ToolbarItem(placement: .topBarLeading) {
                Button(showsWeek ? "Show day" : "Show week", systemImage: showsWeek ? "calendar.day.timeline.left" : "calendar") {
                    showsWeek.toggle()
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
            Text(emptyText).foregroundStyle(Color.secondary)
        }
        ForEach(planned) { activity in
            ActivityRow(activity: activity) { activityEditor = .existing(activity) } onAction: { action in
                do { try action(ActivityStore(context: context)) } catch { errorMessage = error.userMessage }
            }
        }
        ForEach(due) { task in
            TaskRow(task: task, onEdit: { taskEditor = .existing(task) }, onError: { errorMessage = $0.userMessage })
        }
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
        HStack(spacing: 0) {
            TickButton(title: activity.title, isCompleted: activity.isCompleted) {
                onAction { try $0.toggleCompletion(activity) }
            }
            Button(action: onEdit) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(activity.title).fontWeight(.semibold)
                        .strikethrough(activity.isCompleted)
                        .foregroundStyle(activity.isCompleted ? Color.secondary : Color.primary)
                    if let time { Text(time).font(.brand(13, relativeTo: .footnote)) }
                    if !detail.isEmpty { Text(detail).font(.footnote).foregroundStyle(Color.secondary) }
                }
                .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
        }
        .overlay(alignment: .leading) { DayEdge(isImportant: activity.priority == .high) }
        .listRowInsets(EdgeInsets(top: 4, leading: 4, bottom: 4, trailing: 16))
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

    private var time: String? {
        activity.interval.map { interval in
            let day = Calendar.current.isDate(interval.start, inSameDayAs: interval.end)
            return "\(interval.start.formatted(date: .omitted, time: .shortened)) – \(interval.end.formatted(date: day ? .omitted : .abbreviated, time: .shortened))"
        }
    }

    private var detail: String {
        [activity.priority == .normal ? nil : "\(activity.priority.title) priority",
                activity.category.isEmpty ? nil : activity.category].compactMap { $0 }.joined(separator: " · ")
    }
}

/// The coloured edge of something on the plan. Red only for what is important.
struct DayEdge: View {
    let isImportant: Bool

    var body: some View {
        UnevenRoundedRectangle(topLeadingRadius: 0, bottomLeadingRadius: 0, bottomTrailingRadius: 4, topTrailingRadius: 4)
            .fill(isImportant ? AnyShapeStyle(Color.red) : AnyShapeStyle(.tint)).frame(width: 5).padding(.vertical, 6).padding(.leading, -4)
            .accessibilityHidden(true)
    }
}

/// Seven days to pick from, with arrows for other weeks. On the coloured sky.
struct WeekStrip: View {
    @Binding var day: Date

    var body: some View {
        VStack(spacing: Theme.Spacing.small) {
            HStack {
                arrow("Previous week", "chevron.left", days: -7)
                Spacer()
                Button {
                    day = Calendar.current.startOfDay(for: Date())
                } label: {
                    Text(day, format: .dateTime.month(.wide).year()).font(.headline)
                }
                .accessibilityHint("Goes to today")
                Spacer()
                arrow("Next week", "chevron.right", days: 7)
            }
            HStack(spacing: 0) {
                ForEach(Planner.week(containing: day), id: \.self) { date in
                    let isSelected = Calendar.current.isDate(date, inSameDayAs: day)
                    Button { day = date } label: {
                        VStack(spacing: 2) {
                            Text(date, format: .dateTime.weekday(.narrow)).font(.caption2.weight(.semibold))
                            Text(date, format: .dateTime.day()).font(.brand(15))
                            Circle().frame(width: 4, height: 4).opacity(Calendar.current.isDateInToday(date) ? 1 : 0)
                        }
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .foregroundStyle(isSelected ? Color(rgb: Palette.navy) : .white)
                        .background(isSelected ? .white : .clear, in: RoundedRectangle(cornerRadius: 14))
                        .contentShape(Rectangle())
                    }
                    .accessibilityLabel(date.formatted(date: .complete, time: .omitted))
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
        }
        .buttonStyle(.borderless)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    private func arrow(_ title: String, _ icon: String, days: Int) -> some View {
        Button { day = Planner.move(day, byDays: days) } label: {
            Label(title, systemImage: icon).labelStyle(.iconOnly).frame(minWidth: 44, minHeight: 36).contentShape(Rectangle())
        }
    }
}
