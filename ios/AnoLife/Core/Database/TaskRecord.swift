import AnoCore
import CoreData

@objc(TaskRecord)
final class TaskRecord: NSManagedObject, Identifiable {
    @NSManaged var id: UUID?
    @NSManaged var title: String
    @NSManaged var notes: String
    @NSManaged var priorityRaw: Int16
    @NSManaged var category: String
    /// A stored `RecurrenceRule`, or empty.
    @NSManaged var recurrence: String
    /// The task created when this repeating one was completed.
    @NSManaged var nextOccurrenceID: UUID?
    @NSManaged var isCompleted: Bool
    @NSManaged var dueDate: Date?
    @NSManaged var reminderAt: Date?
    @NSManaged var completedAt: Date?
    @NSManaged var createdAt: Date?
    @NSManaged var updatedAt: Date?

    @nonobjc class func fetchRequest() -> NSFetchRequest<TaskRecord> {
        NSFetchRequest<TaskRecord>(entityName: "TaskRecord")
    }
}

extension TaskRecord: TaskSummarizable {
    var priority: TaskPriority { TaskPriority(rawValue: priorityRaw) ?? .normal }
    var recurrenceRule: RecurrenceRule? { RecurrenceRule(storedValue: recurrence) }
}
