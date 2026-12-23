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
        try save()
        return task
    }

    func update(_ task: TaskRecord, with draft: TaskDraft) throws {
        apply(try draft.validated(), to: task)
        try save()
    }

    func toggleCompletion(_ task: TaskRecord) throws {
        task.isCompleted.toggle()
        task.completedAt = task.isCompleted ? now() : nil
        task.updatedAt = now()
        try save()
    }

    func delete(_ task: TaskRecord) throws {
        context.delete(task)
        try save()
    }

    private func apply(_ draft: TaskDraft, to task: TaskRecord) {
        task.title = draft.title
        task.notes = draft.notes
        task.priorityRaw = draft.priority.rawValue
        task.dueDate = draft.dueDate
        task.updatedAt = now()
    }

    private func save() throws {
        do {
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
    }
}
