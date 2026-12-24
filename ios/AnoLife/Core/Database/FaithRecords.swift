import AnoCore
import CoreData

/// A prayer intention, journal entry, reflection or spiritual reading.
@objc(FaithEntryRecord)
final class FaithEntryRecord: NSManagedObject, Identifiable {
    @NSManaged var id: UUID?
    /// A `FaithEntryKind`.
    @NSManaged var kind: String
    @NSManaged var title: String
    @NSManaged var text: String
    /// The author or passage of a reading.
    @NSManaged var source: String
    @NSManaged var date: Date?
    /// When an intention was answered or a reading finished.
    @NSManaged var completedAt: Date?

    @nonobjc class func fetchRequest() -> NSFetchRequest<FaithEntryRecord> { NSFetchRequest(entityName: "FaithEntryRecord") }

    /// A journal entry needs no title.
    var heading: String { title.isEmpty ? text.split(separator: "\n").first.map(String.init) ?? "" : title }
}

/// Something done regularly, such as a prayer or a daily goal.
@objc(PracticeRecord)
final class PracticeRecord: NSManagedObject, Identifiable {
    @NSManaged var id: UUID?
    @NSManaged var title: String
    @NSManaged var weekdays: Int16
    /// Minutes after midnight; -1 without a reminder.
    @NSManaged var reminderMinute: Int16
    @NSManaged var createdAt: Date?
    @NSManaged var days: Set<PracticeDayRecord>?

    @nonobjc class func fetchRequest() -> NSFetchRequest<PracticeRecord> { NSFetchRequest(entityName: "PracticeRecord") }

    var practice: Practice? {
        id.map {
            Practice(id: $0, title: title, weekdays: weekdays, reminderMinute: reminderMinute < 0 ? nil : Int(reminderMinute),
                     doneDays: (days ?? []).compactMap(\.day))
        }
    }
}

@objc(PracticeDayRecord)
final class PracticeDayRecord: NSManagedObject, Identifiable {
    @NSManaged var id: UUID?
    /// Noon of the day, like a task's due date, so changing time zones does not move it.
    @NSManaged var day: Date?
    @NSManaged var practice: PracticeRecord?
}
