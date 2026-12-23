import AnoCore
import SwiftUI

struct TaskEditorView: View {
    let task: TaskRecord?

    @Environment(\.managedObjectContext) private var context
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var services: AppServices
    @State private var draft: TaskDraft
    @State private var hasDueDate: Bool
    @State private var dueDate: Date
    @State private var hasReminder: Bool
    @State private var reminderAt: Date
    @State private var permissionPrompt: PermissionPrompt?
    @State private var errorMessage: String?

    private enum PermissionPrompt {
        case explain, denied
    }

    init(task: TaskRecord?) {
        self.task = task
        let draft = task.map {
            TaskDraft(title: $0.title, notes: $0.notes, priority: $0.priority, dueDate: $0.dueDate,
                      reminderAt: $0.reminderAt)
        } ?? TaskDraft()
        _draft = State(initialValue: draft)
        _hasDueDate = State(initialValue: draft.dueDate != nil)
        _dueDate = State(initialValue: draft.dueDate ?? Date())
        // A reminder that has already fired is not offered again.
        let upcoming = draft.reminderAt.flatMap { $0 > Date() ? $0 : nil }
        _hasReminder = State(initialValue: upcoming != nil)
        _reminderAt = State(initialValue: upcoming ?? Self.nextFullHour())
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
                if let task, task.isCompleted {
                    Section {
                        Button("Mark as not done", systemImage: "arrow.uturn.backward") { reopen(task) }
                    }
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
                Section {
                    Toggle("Remind me", isOn: $hasReminder)
                    if hasReminder {
                        DatePicker("Time", selection: $reminderAt, in: Date()...)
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
            .alert("Allow reminders?", isPresented: isPrompting(.explain)) {
                Button("Continue") {
                    Task {
                        _ = await NotificationPermission.request()
                        services.refresh()
                        dismiss()
                    }
                }
                Button("Not now", role: .cancel) { dismiss() }
            } message: {
                Text("Your task is saved. To remind you at the time you chose, AnoLife needs permission to send notifications. It uses them only for reminders you set.")
            }
            .alert("Reminders are turned off", isPresented: isPrompting(.denied)) {
                Button("Open Settings") {
                    NotificationPermission.openSettings()
                    dismiss()
                }
                Button("OK", role: .cancel) { dismiss() }
            } message: {
                Text("Your task is saved, but notifications for AnoLife are off in iPhone Settings, so the reminder won't appear.")
            }
            .alert("Could not save", isPresented: .constant(errorMessage != nil)) {
                Button("OK") { errorMessage = nil }
            } message: {
                Text(errorMessage ?? "")
            }
        }
    }

    private func reopen(_ task: TaskRecord) {
        do {
            try TaskStore(context: context).toggleCompletion(task)
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func save() {
        var result = draft
        result.dueDate = hasDueDate ? dueDate : nil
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
            finish()
        } catch TaskDraft.ValidationError.titleTooLong {
            errorMessage = "Titles can be up to \(TaskDraft.maximumTitleLength) characters."
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Permission is asked only once a reminder is really needed, and after explaining why.
    private func finish() {
        guard hasReminder else { return dismiss() }
        Task {
            switch await NotificationPermission.status() {
            case .notDetermined: permissionPrompt = .explain
            case .denied: permissionPrompt = .denied
            default: dismiss()
            }
        }
    }

    private func isPrompting(_ prompt: PermissionPrompt) -> Binding<Bool> {
        Binding(get: { permissionPrompt == prompt }, set: { if !$0 { permissionPrompt = nil } })
    }

    private static func nextFullHour() -> Date {
        Calendar.current.nextDate(after: Date(), matching: DateComponents(minute: 0), matchingPolicy: .nextTime)
            ?? Date().addingTimeInterval(3600)
    }
}
