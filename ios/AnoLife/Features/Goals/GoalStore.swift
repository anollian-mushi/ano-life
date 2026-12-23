import AnoCore
import CoreData

struct GoalStore {
    let context: NSManagedObjectContext

    @discardableResult
    func create(_ draft: GoalDraft) throws -> GoalRecord {
        let valid = try draft.validated()
        let goal = GoalRecord(context: context)
        goal.id = UUID()
        goal.createdAt = Date()
        apply(valid, to: goal)
        try context.saveOrRollback()
        return goal
    }

    func update(_ goal: GoalRecord, with draft: GoalDraft) throws {
        apply(try draft.validated(), to: goal)
        try context.saveOrRollback()
    }

    func toggleCompletion(_ goal: GoalRecord) throws {
        goal.completedAt = goal.isCompleted ? nil : Date()
        goal.updatedAt = Date()
        try context.saveOrRollback()
    }

    func delete(_ goal: GoalRecord) throws {
        context.delete(goal)
        try context.saveOrRollback()
    }

    func addMilestone(_ title: String, to goal: GoalRecord) throws {
        let valid = try GoalDraft(title: title).validated()
        let milestone = MilestoneRecord(context: context)
        milestone.id = UUID()
        milestone.title = valid.title
        milestone.position = (goal.orderedMilestones.last?.position ?? -1) + 1
        milestone.goal = goal
        goal.updatedAt = Date()
        try context.saveOrRollback()
    }

    func toggle(_ milestone: MilestoneRecord) throws {
        milestone.completedAt = milestone.isCompleted ? nil : Date()
        milestone.goal?.updatedAt = Date()
        try context.saveOrRollback()
    }

    func delete(_ milestones: [MilestoneRecord]) throws {
        milestones.first?.goal?.updatedAt = Date()
        milestones.forEach(context.delete)
        try context.saveOrRollback()
    }

    private func apply(_ draft: GoalDraft, to goal: GoalRecord) {
        goal.title = draft.title
        goal.notes = draft.notes
        goal.category = draft.category
        goal.targetDate = draft.targetDate
        goal.remindsOnTargetDate = draft.remindsOnTargetDate
        goal.updatedAt = Date()
    }
}
