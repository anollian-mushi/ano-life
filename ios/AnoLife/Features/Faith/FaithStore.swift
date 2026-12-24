import AnoCore
import CoreData

struct FaithStore {
    let context: NSManagedObjectContext

    @discardableResult
    func save(_ entry: FaithEntryRecord?, kind: FaithEntryKind, title: String, text: String, source: String = "", date: Date) throws -> FaithEntryRecord {
        let title = title.trimmingCharacters(in: .whitespacesAndNewlines), text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty || !text.isEmpty else { throw DraftError.emptyTitle }
        let record = entry ?? FaithEntryRecord(context: context)
        if entry == nil { record.id = UUID() }
        record.kind = kind.rawValue
        record.title = title
        record.text = text
        record.source = source.trimmingCharacters(in: .whitespacesAndNewlines)
        record.date = date
        try context.saveOrRollback()
        return record
    }

    func toggle(_ entry: FaithEntryRecord) throws {
        entry.completedAt = entry.completedAt == nil ? Date() : nil
        try context.saveOrRollback()
    }

    func delete(_ entry: FaithEntryRecord) throws {
        context.delete(entry)
        try context.saveOrRollback()
    }

    @discardableResult
    func save(_ practice: PracticeRecord?, title: String, weekdays: Int16, reminderMinute: Int?) throws -> PracticeRecord {
        let title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { throw DraftError.emptyTitle }
        let record = practice ?? PracticeRecord(context: context)
        if practice == nil {
            record.id = UUID()
            record.createdAt = Date()
        }
        record.title = title
        record.weekdays = weekdays & Practice.everyDay == 0 ? Practice.everyDay : weekdays & Practice.everyDay
        record.reminderMinute = Int16(clamping: reminderMinute ?? -1)
        try context.saveOrRollback()
        return record
    }

    func toggle(_ practice: PracticeRecord, on date: Date) throws {
        let done = (practice.days ?? []).filter { day in day.day.map { Calendar.current.isDate($0, inSameDayAs: date) } ?? true }
        if done.isEmpty {
            let day = PracticeDayRecord(context: context)
            day.id = UUID()
            day.day = Planner.dueDay(date)
            day.practice = practice
        } else {
            done.forEach(context.delete)
        }
        try context.saveOrRollback()
    }

    func delete(_ practice: PracticeRecord) throws {
        context.delete(practice)
        try context.saveOrRollback()
    }
}
