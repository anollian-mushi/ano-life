import AnoCore
import SwiftUI

struct TaskRow: View {
    @ObservedObject var task: TaskRecord
    let onEdit: () -> Void
    let onError: (Error) -> Void

    @Environment(\.managedObjectContext) private var context

    var body: some View {
        HStack(spacing: 0) {
            TickButton(title: task.title, isCompleted: task.isCompleted) { perform { try $0.toggleCompletion(task) } }
            Button(action: onEdit) {
                VStack(alignment: .leading) {
                    Text(task.title)
                        .strikethrough(task.isCompleted)
                        .foregroundStyle(task.isCompleted ? Color.secondary : Color.primary)
                    if !detail.isEmpty {
                        Text(detail).font(.footnote).foregroundStyle(Color.secondary)
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
        }
        .listRowInsets(EdgeInsets(top: 4, leading: 4, bottom: 4, trailing: 16))
        .swipeActions(edge: .leading, allowsFullSwipe: true) {
            Button(task.isCompleted ? "Not done" : "Done",
                   systemImage: task.isCompleted ? "arrow.uturn.backward" : "checkmark") {
                perform { try $0.toggleCompletion(task) }
            }
            .tint(task.isCompleted ? .orange : .green)
        }
        .swipeActions {
            Button("Delete", systemImage: "trash", role: .destructive) { perform { try $0.delete(task) } }
        }
    }

    private var detail: String {
        [
            task.priority == .normal ? nil : "\(task.priority.title) priority",
            task.dueDate.map { "Due \($0.formatted(date: .abbreviated, time: .omitted))" },
            task.recurrenceRule?.title,
            task.reminderAt.flatMap { $0 > Date() && !task.isCompleted ? "Reminder \($0.formatted(date: .abbreviated, time: .shortened))" : nil },
            task.category.isEmpty ? nil : task.category,
        ].compactMap { $0 }.joined(separator: " · ")
    }

    private func perform(_ action: (TaskStore) throws -> Void) {
        do { try action(TaskStore(context: context)) } catch { onError(error) }
    }
}

/// Which task the editor sheet is for.
enum TaskEditorTarget: Identifiable {
    case new(due: Date?)
    case existing(TaskRecord)

    var id: String {
        switch self {
        case .new: "new"
        case .existing(let task): task.objectID.uriRepresentation().absoluteString
        }
    }
}

extension View {
    func taskEditor(_ target: Binding<TaskEditorTarget?>) -> some View {
        sheet(item: target) { target in
            switch target {
            case .new(let due): TaskEditorView(task: nil, dueDate: due)
            case .existing(let task): TaskEditorView(task: task)
            }
        }
    }
}
