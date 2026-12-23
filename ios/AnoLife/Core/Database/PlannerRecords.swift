import AnoCore
import CoreData

@objc(ActivityRecord)
final class ActivityRecord: NSManagedObject, Identifiable {
    @NSManaged var id: UUID?
    @NSManaged var title: String
    @NSManaged var notes: String
    @NSManaged var category: String
    @NSManaged var priorityRaw: Int16
    @NSManaged var startAt: Date?
    @NSManaged var endAt: Date?
    /// Minutes before the start; negative means no reminder.
    @NSManaged var reminderMinutes: Int16
    @NSManaged var isCompleted: Bool
    @NSManaged var completedAt: Date?
    @NSManaged var createdAt: Date?
    @NSManaged var updatedAt: Date?

    @nonobjc class func fetchRequest() -> NSFetchRequest<ActivityRecord> {
        NSFetchRequest<ActivityRecord>(entityName: "ActivityRecord")
    }

    var priority: TaskPriority { TaskPriority(rawValue: priorityRaw) ?? .normal }

    var interval: DateInterval? {
        guard let startAt, let endAt, endAt >= startAt else { return nil }
        return DateInterval(start: startAt, end: endAt)
    }

    var reminderAt: Date? {
        reminderMinutes < 0 ? nil : startAt?.addingTimeInterval(-Double(reminderMinutes) * 60)
    }

    func occurs(on day: Date) -> Bool {
        interval.map { Planner.occurs(start: $0.start, end: $0.end, on: day) } ?? false
    }
}

@objc(GoalRecord)
final class GoalRecord: NSManagedObject, Identifiable {
    @NSManaged var id: UUID?
    @NSManaged var title: String
    @NSManaged var notes: String
    @NSManaged var category: String
    @NSManaged var targetDate: Date?
    @NSManaged var remindsOnTargetDate: Bool
    @NSManaged var completedAt: Date?
    @NSManaged var createdAt: Date?
    @NSManaged var updatedAt: Date?
    @NSManaged var milestones: Set<MilestoneRecord>?

    @nonobjc class func fetchRequest() -> NSFetchRequest<GoalRecord> {
        NSFetchRequest<GoalRecord>(entityName: "GoalRecord")
    }

    var isCompleted: Bool { completedAt != nil }

    var orderedMilestones: [MilestoneRecord] {
        (milestones ?? []).sorted { ($0.position, $0.title) < ($1.position, $1.title) }
    }

    var progress: Double {
        let all = milestones ?? []
        return Planner.progress(completed: all.filter(\.isCompleted).count, total: all.count, isFinished: isCompleted)
    }

    /// Nine in the morning of the target date.
    var reminderAt: Date? {
        guard remindsOnTargetDate, let targetDate else { return nil }
        return Calendar.current.date(bySettingHour: 9, minute: 0, second: 0, of: targetDate)
    }
}

@objc(MilestoneRecord)
final class MilestoneRecord: NSManagedObject, Identifiable {
    @NSManaged var id: UUID?
    @NSManaged var title: String
    @NSManaged var position: Int16
    @NSManaged var completedAt: Date?
    @NSManaged var goal: GoalRecord?

    var isCompleted: Bool { completedAt != nil }
}

extension NSManagedObjectContext {
    /// Saves, or puts everything back as it was and reports the error.
    func saveOrRollback() throws {
        do {
            try save()
        } catch {
            rollback()
            throw error
        }
    }
}
