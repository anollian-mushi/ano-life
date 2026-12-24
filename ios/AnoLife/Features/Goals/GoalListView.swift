import AnoCore
import SwiftUI

struct GoalListView: View {
    @Environment(\.managedObjectContext) private var context
    @FetchRequest(sortDescriptors: [SortDescriptor(\.createdAt)]) private var goals: FetchedResults<GoalRecord>
    @State private var isAdding = false
    @State private var errorMessage: String?

    var body: some View {
        let open = goals.filter { !$0.isCompleted }
            .sorted { ($0.targetDate ?? .distantFuture) < ($1.targetDate ?? .distantFuture) }
        let done = goals.filter(\.isCompleted)
            .sorted { ($0.completedAt ?? .distantPast) > ($1.completedAt ?? .distantPast) }
        BrandList {
            if !open.isEmpty { Section("In progress") { ForEach(open) { row($0) } } }
            if !done.isEmpty { Section("Reached") { ForEach(done) { row($0) } } }
        }
        .overlay {
            if goals.isEmpty {
                ContentUnavailableView("No goals yet", systemImage: "flag", description: Text("Tap + to add one."))
            }
        }
        .toolbar {
            BarItem(placement: .topBarTrailing) {
                Button { isAdding = true } label: { BarIcon("Add goal", "plus", .day) }
            }
        }
        .sheet(isPresented: $isAdding) { GoalEditorView(goal: nil) }
        .errorAlert($errorMessage)
    }

    private func row(_ goal: GoalRecord) -> some View {
        NavigationLink {
            GoalDetailView(goal: goal)
        } label: {
            GoalSummary(goal: goal)
        }
        .swipeActions {
            Button("Delete", systemImage: "trash", role: .destructive) {
                do { try GoalStore(context: context).delete(goal) } catch { errorMessage = error.userMessage }
            }
        }
    }
}

struct GoalSummary: View {
    @ObservedObject var goal: GoalRecord

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(goal.title)
            ProgressView(value: goal.progress).tint(Theme.highlight)
            Text(detail).font(.footnote).foregroundStyle(Color.secondary)
        }
        .accessibilityElement(children: .combine)
    }

    private var detail: String {
        let milestones = goal.milestones ?? []
        return [
            milestones.isEmpty ? nil : "\(milestones.filter(\.isCompleted).count) of \(milestones.count) milestones",
            goal.targetDate.map { "By \($0.formatted(date: .abbreviated, time: .omitted))" },
            goal.category.isEmpty ? nil : goal.category,
        ].compactMap { $0 }.joined(separator: " · ")
    }
}

struct GoalDetailView: View {
    @ObservedObject var goal: GoalRecord

    @Environment(\.managedObjectContext) private var context
    @State private var newMilestone = ""
    @State private var isEditing = false
    @State private var errorMessage: String?

    var body: some View {
        // The goal can be deleted elsewhere while this page is open.
        if goal.isDeleted || goal.managedObjectContext == nil {
            ContentUnavailableView("This goal was deleted", systemImage: "flag.slash")
        } else {
            content
        }
    }

    private var content: some View {
        BrandList {
            Section {
                GoalSummary(goal: goal)
                if !goal.notes.isEmpty { Text(goal.notes) }
            }
            Section("Milestones") {
                ForEach(goal.orderedMilestones) { milestone in
                    HStack(spacing: 0) {
                        TickButton(title: milestone.title, isCompleted: milestone.isCompleted) { perform { try $0.toggle(milestone) } }
                        Text(milestone.title)
                            .strikethrough(milestone.isCompleted)
                            .foregroundStyle(milestone.isCompleted ? Color.secondary : Color.primary)
                    }
                    .listRowInsets(EdgeInsets(top: 4, leading: 4, bottom: 4, trailing: 16))
                }
                .onDelete { offsets in
                    let milestones = goal.orderedMilestones
                    perform { try $0.delete(offsets.map { milestones[$0] }) }
                }
                HStack {
                    TextField("New milestone", text: $newMilestone).onSubmit(add)
                    Button("Add", action: add)
                        .disabled(newMilestone.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            Section {
                Button(goal.isCompleted ? "Mark as not reached" : "Mark as reached",
                       systemImage: goal.isCompleted ? "arrow.uturn.backward" : "flag.checkered") {
                    perform { try $0.toggleCompletion(goal) }
                }
            }
        }
        .navigationTitle("Goal")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { Button("Edit") { isEditing = true } }
        .sheet(isPresented: $isEditing) { GoalEditorView(goal: goal) }
        .errorAlert($errorMessage)
    }

    private func add() {
        perform {
            try $0.addMilestone(newMilestone, to: goal)
            newMilestone = ""
        }
    }

    private func perform(_ action: (GoalStore) throws -> Void) {
        do { try action(GoalStore(context: context)) } catch { errorMessage = error.userMessage }
    }
}

struct GoalEditorView: View {
    let goal: GoalRecord?

    @Environment(\.managedObjectContext) private var context
    @Environment(\.dismiss) private var dismiss
    @FetchRequest(sortDescriptors: []) private var all: FetchedResults<GoalRecord>
    @State private var draft: GoalDraft
    @State private var hasTarget: Bool
    @State private var targetDate: Date
    @State private var prompt: ReminderPrompt?
    @State private var errorMessage: String?

    init(goal: GoalRecord?) {
        self.goal = goal
        let draft = goal.map {
            GoalDraft(title: $0.title, notes: $0.notes, category: $0.category, targetDate: $0.targetDate,
                      remindsOnTargetDate: $0.remindsOnTargetDate)
        } ?? GoalDraft()
        _draft = State(initialValue: draft)
        _hasTarget = State(initialValue: draft.targetDate != nil)
        _targetDate = State(initialValue: draft.targetDate ?? Planner.move(Date(), byDays: 30))
    }

    var body: some View {
        NavigationStack {
            BrandForm {
                Section {
                    TextField("Goal", text: $draft.title).accessibilityIdentifier("goalTitle")
                    TextField("Why it matters", text: $draft.notes, axis: .vertical).lineLimit(2...8)
                }
                Section {
                    Toggle("Target date", isOn: $hasTarget)
                    if hasTarget {
                        DatePicker("Reach it by", selection: $targetDate, displayedComponents: .date)
                        Toggle("Remind me that morning", isOn: $draft.remindsOnTargetDate)
                    }
                }
                Section { CategoryField(category: $draft.category, used: all.map(\.category)) }
            }
            .navigationTitle(goal == nil ? "New goal" : "Edit goal")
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
        var result = draft
        result.targetDate = hasTarget ? Planner.dueDay(targetDate) : nil
        do {
            let store = GoalStore(context: context)
            if let goal {
                try store.update(goal, with: result)
            } else {
                try store.create(result)
            }
        } catch {
            errorMessage = error.userMessage
            return
        }
        guard hasTarget, draft.remindsOnTargetDate else { return dismiss() }
        Task {
            prompt = await ReminderPrompt.needed()
            if prompt == nil { dismiss() }
        }
    }
}
