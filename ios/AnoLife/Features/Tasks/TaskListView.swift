import AnoCore
import SwiftUI

struct TaskListView: View {
    @Environment(\.managedObjectContext) private var context
    @FetchRequest(sortDescriptors: [SortDescriptor(\.createdAt)]) private var tasks: FetchedResults<TaskRecord>
    @State private var editor: EditorTarget?
    @State private var errorMessage: String?

    private enum EditorTarget: Identifiable {
        case new
        case existing(TaskRecord)

        var id: String {
            switch self {
            case .new: "new"
            case .existing(let task): task.objectID.uriRepresentation().absoluteString
            }
        }
    }

    var body: some View {
        let open = TaskOrdering.sorted(tasks.filter { !$0.isCompleted })
        let done = tasks.filter(\.isCompleted)
            .sorted { ($0.completedAt ?? .distantPast) > ($1.completedAt ?? .distantPast) }

        List {
            if !open.isEmpty {
                Section("To do") { ForEach(open) { row($0) } }
            }
            if !done.isEmpty {
                Section("Completed") { ForEach(done) { row($0) } }
            }
        }
        .overlay {
            if tasks.isEmpty {
                ContentUnavailableView("No tasks yet", systemImage: "checklist",
                                       description: Text("Tap + to add one."))
            }
        }
        .navigationTitle("My Day")
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button("Add task", systemImage: "plus") { editor = .new }
            }
        }
        .sheet(item: $editor) { target in
            switch target {
            case .new: TaskEditorView(task: nil)
            case .existing(let task): TaskEditorView(task: task)
            }
        }
        .alert("Could not save", isPresented: .constant(errorMessage != nil)) {
            Button("OK") { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private func row(_ task: TaskRecord) -> some View {
        HStack(spacing: 0) {
            Button {
                perform { try $0.toggleCompletion(task) }
            } label: {
                Image(systemName: task.isCompleted ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    // The whole area up to the title reacts, not only the drawn circle.
                    .frame(minWidth: 56, minHeight: 48)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .accessibilityLabel(task.isCompleted ? "Mark \(task.title) as not done" : "Mark \(task.title) as done")

            Button {
                editor = .existing(task)
            } label: {
                VStack(alignment: .leading) {
                    Text(task.title)
                        .strikethrough(task.isCompleted)
                        .foregroundStyle(task.isCompleted ? Color.secondary : Color.primary)
                    detail(task)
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
            Button("Delete", systemImage: "trash", role: .destructive) {
                perform { try $0.delete(task) }
            }
        }
    }

    @ViewBuilder
    private func detail(_ task: TaskRecord) -> some View {
        let parts: [String] = [
            task.priority == .normal ? nil : "\(task.priority.title) priority",
            task.dueDate.map { "Due \($0.formatted(date: .abbreviated, time: .omitted))" },
            task.reminderAt.flatMap { $0 > Date() && !task.isCompleted ? "Reminder \($0.formatted(date: .abbreviated, time: .shortened))" : nil },
        ].compactMap { $0 }
        if !parts.isEmpty {
            Text(parts.joined(separator: " · "))
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    private func perform(_ action: (TaskStore) throws -> Void) {
        do {
            try action(TaskStore(context: context))
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
