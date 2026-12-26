import AnoCore
import SwiftUI

struct TaskEditorView: View {
    let task: TaskRecord?

    @Environment(\.managedObjectContext) private var context
    @Environment(\.dismiss) private var dismiss
    @FetchRequest(sortDescriptors: []) private var allTasks: FetchedResults<TaskRecord>
    @State private var draft: TaskDraft
    @State private var hasDueDate: Bool
    @State private var dueDate: Date
    @State private var frequency: RecurrenceRule.Frequency?
    @State private var interval: Int
    @State private var hasReminder: Bool
    @State private var reminderAt: Date
    @State private var prompt: ReminderPrompt?
    @State private var errorMessage: String?

    init(task: TaskRecord?, dueDate: Date? = nil) {
        self.task = task
        let draft = task.map {
            TaskDraft(title: $0.title, notes: $0.notes, priority: $0.priority, dueDate: $0.dueDate,
                      reminderAt: $0.reminderAt, category: $0.category, recurrence: $0.recurrenceRule)
        } ?? TaskDraft(dueDate: dueDate)
        _draft = State(initialValue: draft)
        _hasDueDate = State(initialValue: draft.dueDate != nil)
        _dueDate = State(initialValue: draft.dueDate ?? Date())
        _frequency = State(initialValue: draft.recurrence?.frequency)
        _interval = State(initialValue: draft.recurrence?.interval ?? 1)
        // A reminder that has already fired is not offered again.
        let upcoming = draft.reminderAt.flatMap { $0 > Date() ? $0 : nil }
        _hasReminder = State(initialValue: upcoming != nil)
        _reminderAt = State(initialValue: upcoming ?? Planner.suggestedReminder(after: Date()))
    }

    var body: some View {
        NavigationStack {
            BrandForm {
                Section {
                    TextField("Title", text: $draft.title)
                        .accessibilityIdentifier("taskTitle")
                    TextField("Notes", text: $draft.notes, axis: .vertical)
                        .lineLimit(2...8)
                }
                if let task, task.isCompleted {
                    Section {
                        Button("Mark as not done", systemImage: "arrow.uturn.backward") { reopen(task) }
                    }
                }
                Section {
                    Toggle("Due date", isOn: $hasDueDate)
                    if hasDueDate {
                        DatePicker("Due", selection: $dueDate, displayedComponents: .date)
                        Picker("Repeat", selection: $frequency) {
                            Text("Never").tag(RecurrenceRule.Frequency?.none)
                            ForEach(RecurrenceRule.Frequency.allCases) {
                                Text($0.title(interval: 1)).tag(Optional($0))
                            }
                        }
                        if let frequency {
                            Stepper(frequency.title(interval: interval), value: $interval, in: RecurrenceRule.intervals)
                        }
                    }
                }
                Section {
                    Toggle("Remind me", isOn: $hasReminder)
                        // The time suggested when the task was opened may have passed.
                        .onChange(of: hasReminder) { if hasReminder && reminderAt <= Date() { reminderAt = Planner.suggestedReminder(after: Date()) } }
                    if hasReminder {
                        DatePicker("Time", selection: $reminderAt, in: Date()...)
                    }
                }
                Section {
                    Picker("Priority", selection: $draft.priority) {
                        ForEach(TaskPriority.allCases) { Text($0.title).tag($0) }
                    }
                    CategoryField(category: $draft.category, used: allTasks.map(\.category))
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
            .reminderPrompt($prompt) { dismiss() }
            .errorAlert($errorMessage)
        }
    }

    private func reopen(_ task: TaskRecord) {
        do {
            try TaskStore(context: context).toggleCompletion(task)
            dismiss()
        } catch {
            errorMessage = error.userMessage
        }
    }

    private func save() {
        var result = draft
        result.dueDate = hasDueDate ? dueDate : nil
        result.recurrence = frequency.map { RecurrenceRule(frequency: $0, interval: interval) }
        result.reminderAt = hasReminder ? reminderAt : nil
        if hasReminder, reminderAt <= Date() {
            errorMessage = "Choose a reminder time in the future."
            return
        }
        do {
            let store = TaskStore(context: context)
            if let task {
                try store.update(task, with: result)
            } else {
                try store.create(result)
            }
        } catch {
            errorMessage = error.userMessage
            return
        }
        guard hasReminder else { return dismiss() }
        Task {
            prompt = await ReminderPrompt.needed()
            if prompt == nil { dismiss() }
        }
    }
}
