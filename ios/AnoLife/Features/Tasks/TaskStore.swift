import AnoCore
import CoreData

/// All writes to tasks go through here. A failed save is rolled back and thrown.
struct TaskStore {
    let context: NSManagedObjectContext
    var now: () -> Date = Date.init

    @discardableResult
    func create(_ draft: TaskDraft) throws -> TaskRecord {
        let valid = try draft.validated()
        let task = TaskRecord(context: context)
        task.id = UUID()
        task.createdAt = now()
        apply(valid, to: task)
        try context.saveOrRollback()
        return task
    }

    func update(_ task: TaskRecord, with draft: TaskDraft) throws {
        apply(try draft.validated(), to: task)
        try context.saveOrRollback()
    }

    func toggleCompletion(_ task: TaskRecord) throws {
        if task.isCompleted {
            try reopen(task)
        } else {
            try complete(task, at: now())
        }
        try context.saveOrRollback()
    }

    /// Records tasks that were ticked off in a widget, in one save. Unknown tasks are ignored,
    /// and so is a tick older than the last change made in the app: the newer action wins.
    func record(_ completions: [PendingCompletion]) throws {
        for completion in completions {
            guard let task = try find(completion.taskID), !task.isCompleted,
                  completion.completedAt >= task.updatedAt ?? .distantPast else { continue }
            try complete(task, at: completion.completedAt)
        }
        if context.hasChanges { try context.saveOrRollback() }
    }

    func delete(_ task: TaskRecord) throws {
        context.delete(task)
        try context.saveOrRollback()
    }

    /// Completing a repeating task creates the next one.
    private func complete(_ task: TaskRecord, at date: Date) throws {
        task.isCompleted = true
        task.completedAt = date
        task.updatedAt = now()

        guard let rule = task.recurrenceRule, let due = task.dueDate else { return }
        if let existing = task.nextOccurrenceID, try find(existing) != nil { return }
        let nextDue = rule.nextDate(after: due, now: date)
        let next = TaskRecord(context: context)
        let created = now()
        next.id = UUID()
        next.title = task.title
        next.notes = task.notes
        next.priorityRaw = task.priorityRaw
        next.category = task.category
        next.recurrence = task.recurrence
        next.dueDate = nextDue
        if let reminder = task.reminderAt {
            let calendar = Calendar.current
            let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: due), to: calendar.startOfDay(for: nextDue)).day ?? 0
            next.reminderAt = Planner.move(reminder, byDays: days)
        }
        next.createdAt = created
        next.updatedAt = created
        task.nextOccurrenceID = next.id
    }

    /// Takes back a completion, together with the next task it created unless that was changed since.
    private func reopen(_ task: TaskRecord) throws {
        task.isCompleted = false
        task.completedAt = nil
        task.updatedAt = now()
        guard let nextID = task.nextOccurrenceID else { return }
        if let next = try find(nextID) {
            guard !next.isCompleted, next.updatedAt == next.createdAt else { return }
            context.delete(next)
        }
        task.nextOccurrenceID = nil
    }

    private func find(_ id: UUID) throws -> TaskRecord? {
        let request = TaskRecord.fetchRequest()
        request.predicate = NSPredicate(format: "id == %@", id as CVarArg)
        request.fetchLimit = 1
        return try context.fetch(request).first
    }

    private func apply(_ draft: TaskDraft, to task: TaskRecord) {
        task.title = draft.title
        task.notes = draft.notes
        task.priorityRaw = draft.priority.rawValue
        task.category = draft.category
        task.recurrence = draft.recurrence?.storedValue ?? ""
        task.dueDate = draft.dueDate
        task.reminderAt = draft.reminderAt
        task.updatedAt = now()
    }
}
