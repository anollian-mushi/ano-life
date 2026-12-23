import AnoCore
import SwiftUI

struct TaskEditorView: View {
    let task: TaskRecord?

    @Environment(\.managedObjectContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var draft: TaskDraft
    @State private var hasDueDate: Bool
    @State private var dueDate: Date
    @State private var errorMessage: String?

    init(task: TaskRecord?) {
        self.task = task
        let draft = task.map {
            TaskDraft(title: $0.title, notes: $0.notes, priority: $0.priority, dueDate: $0.dueDate)
        } ?? TaskDraft()
        _draft = State(initialValue: draft)
        _hasDueDate = State(initialValue: draft.dueDate != nil)
        _dueDate = State(initialValue: draft.dueDate ?? Date())
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Title", text: $draft.title)
                        .accessibilityIdentifier("taskTitle")
                    TextField("Notes", text: $draft.notes, axis: .vertical)
                        .lineLimit(3...8)
                }
                Section {
                    Picker("Priority", selection: $draft.priority) {
                        ForEach(TaskPriority.allCases) { Text($0.title).tag($0) }
                    }
                    Toggle("Due date", isOn: $hasDueDate)
                    if hasDueDate {
                        DatePicker("Due", selection: $dueDate, displayedComponents: .date)
                    }
                }
            }
            .navigationTitle(task == nil ? "New task" : "Edit task")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save)
                        .disabled(draft.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .alert("Could not save", isPresented: .constant(errorMessage != nil)) {
                Button("OK") { errorMessage = nil }
            } message: {
                Text(errorMessage ?? "")
            }
        }
    }

    private func save() {
        var result = draft
        result.dueDate = hasDueDate ? dueDate : nil
        do {
            let store = TaskStore(context: context)
            if let task {
                try store.update(task, with: result)
            } else {
                try store.create(result)
            }
            dismiss()
        } catch TaskDraft.ValidationError.titleTooLong {
            errorMessage = "Titles can be up to \(TaskDraft.maximumTitleLength) characters."
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
