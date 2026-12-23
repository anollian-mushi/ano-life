import AnoCore
import CoreData

struct ActivityStore {
    let context: NSManagedObjectContext

    @discardableResult
    func create(_ draft: ActivityDraft) throws -> ActivityRecord {
        let valid = try draft.validated()
        let activity = ActivityRecord(context: context)
        activity.id = UUID()
        activity.createdAt = Date()
        apply(valid, to: activity)
        try context.saveOrRollback()
        return activity
    }

    func update(_ activity: ActivityRecord, with draft: ActivityDraft) throws {
        apply(try draft.validated(), to: activity)
        try context.saveOrRollback()
    }

    func toggleCompletion(_ activity: ActivityRecord) throws {
        activity.isCompleted.toggle()
        activity.completedAt = activity.isCompleted ? Date() : nil
        activity.updatedAt = Date()
        try context.saveOrRollback()
    }

    /// Keeps the clock times and length.
    func move(_ activity: ActivityRecord, byDays days: Int) throws {
        activity.startAt = activity.startAt.map { Planner.move($0, byDays: days) }
        activity.endAt = activity.endAt.map { Planner.move($0, byDays: days) }
        activity.updatedAt = Date()
        try context.saveOrRollback()
    }

    func delete(_ activity: ActivityRecord) throws {
        context.delete(activity)
        try context.saveOrRollback()
    }

    private func apply(_ draft: ActivityDraft, to activity: ActivityRecord) {
        activity.title = draft.title
        activity.notes = draft.notes
        activity.category = draft.category
        activity.priorityRaw = draft.priority.rawValue
        activity.startAt = draft.start
        activity.endAt = draft.end
        activity.reminderMinutes = Int16(draft.reminderMinutes ?? -1)
        activity.updatedAt = Date()
    }
}
