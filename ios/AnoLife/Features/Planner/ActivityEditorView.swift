import AnoCore
import SwiftUI

struct ActivityEditorView: View {
    private static let reminders = [0, 5, 10, 15, 30, 60, 24 * 60]

    let activity: ActivityRecord?

    @Environment(\.managedObjectContext) private var context
    @Environment(\.dismiss) private var dismiss
    @FetchRequest(sortDescriptors: []) private var all: FetchedResults<ActivityRecord>
    @State private var draft: ActivityDraft
    @State private var prompt: ReminderPrompt?
    @State private var errorMessage: String?

    init(activity: ActivityRecord?, day: Date) {
        self.activity = activity
        let start = Self.defaultStart(on: day)
        let draft = activity.map {
            ActivityDraft(title: $0.title, notes: $0.notes, start: $0.startAt ?? start, end: $0.endAt ?? start,
                          priority: $0.priority, category: $0.category,
                          reminderMinutes: $0.reminderMinutes < 0 ? nil : Int($0.reminderMinutes))
        } ?? ActivityDraft(start: start, end: start.addingTimeInterval(3600))
        _draft = State(initialValue: draft)
    }

    var body: some View {
        NavigationStack {
            BrandForm {
                Section {
                    TextField("Title", text: $draft.title).accessibilityIdentifier("activityTitle")
                    TextField("Description", text: $draft.notes, axis: .vertical).lineLimit(2...8)
                }
                Section {
                    // Moving the start moves the end too, so the length stays the same.
                    DatePicker("Starts", selection: Binding(get: { draft.start }, set: { new in
                        draft.end = new.addingTimeInterval(draft.end.timeIntervalSince(draft.start))
                        draft.start = new
                    }))
                    DatePicker("Ends", selection: $draft.end, in: draft.start...)
                    Picker("Reminder", selection: $draft.reminderMinutes) {
                        Text("None").tag(Int?.none)
                        ForEach(Self.reminders, id: \.self) { Text(Self.label($0)).tag(Optional($0)) }
                    }
                }
                Section {
                    Picker("Priority", selection: $draft.priority) {
                        ForEach(TaskPriority.allCases) { Text($0.title).tag($0) }
                    }
                    CategoryField(category: $draft.category, used: all.map(\.category))
                }
            }
            .navigationTitle(activity == nil ? "New activity" : "Edit activity")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save)
                        .disabled(draft.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .reminderPrompt($prompt) { dismiss() }
            .errorAlert($errorMessage)
        }
    }

    private func save() {
        do {
            let store = ActivityStore(context: context)
            if let activity {
                try store.update(activity, with: draft)
            } else {
                try store.create(draft)
            }
        } catch {
            errorMessage = error.userMessage
            return
        }
        guard draft.reminderMinutes != nil else { return dismiss() }
        Task {
            prompt = await ReminderPrompt.needed()
            if prompt == nil { dismiss() }
        }
    }

    private static func label(_ minutes: Int) -> String {
        switch minutes {
        case 0: "At the start"
        case 60: "1 hour before"
        case 24 * 60: "1 day before"
        default: "\(minutes) minutes before"
        }
    }

    /// The next full hour today, or nine in the morning on another day.
    /// The next full hour today, or nine on another day. In the last hour of today it is the present moment,
    /// because the next full hour would be tomorrow.
    static func defaultStart(on day: Date, now: Date = Date(), calendar: Calendar = .current) -> Date {
        if calendar.isDate(day, inSameDayAs: now),
           let next = calendar.nextDate(after: now, matching: DateComponents(minute: 0), matchingPolicy: .nextTime) {
            return calendar.isDate(next, inSameDayAs: now) ? next : calendar.dateInterval(of: .minute, for: now)?.start ?? now
        }
        return calendar.date(bySettingHour: 9, minute: 0, second: 0, of: day) ?? day
    }
}
