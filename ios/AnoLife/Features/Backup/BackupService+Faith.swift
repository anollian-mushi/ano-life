import AnoCore
import CoreData

extension BackupService {
    func makeFaith(now: Date) throws -> BackupDocument.Faith {
        var faith = BackupDocument.Faith()
        faith.entries = try context.fetch(FaithEntryRecord.fetchRequest()).map { entry in
            .init(id: entry.id ?? UUID(), kind: (FaithEntryKind(rawValue: entry.kind) ?? .journal).rawValue, title: entry.title, text: entry.text,
                  source: entry.source, date: entry.date ?? now, completedAt: entry.completedAt)
        }
        faith.practices = try context.fetch(PracticeRecord.fetchRequest()).map { practice in
            .init(id: practice.id ?? UUID(), title: practice.title, weekdays: min(max(practice.weekdays, 1), Practice.everyDay),
                  reminderMinute: (0..<1440).contains(practice.reminderMinute) ? Int(practice.reminderMinute) : nil, createdAt: practice.createdAt,
                  doneDays: (practice.days ?? []).compactMap(\.day).sorted())
        }
        return faith
    }

    /// Deletes and inserts without saving; the caller saves everything at once.
    func replaceFaith(with faith: BackupDocument.Faith) throws {
        for item in try context.fetch(FaithEntryRecord.fetchRequest()) { context.delete(item) }
        for item in try context.fetch(PracticeRecord.fetchRequest()) { context.delete(item) }
        for saved in faith.entries {
            let entry = FaithEntryRecord(context: context)
            entry.id = saved.id
            entry.kind = saved.kind
            entry.title = saved.title
            entry.text = saved.text
            entry.source = saved.source
            entry.date = saved.date
            entry.completedAt = saved.completedAt
        }
        for saved in faith.practices {
            let practice = PracticeRecord(context: context)
            practice.id = saved.id
            practice.title = saved.title
            practice.weekdays = saved.weekdays
            practice.reminderMinute = Int16(clamping: saved.reminderMinute ?? -1)
            practice.createdAt = saved.createdAt
            for date in saved.doneDays {
                let day = PracticeDayRecord(context: context)
                day.id = UUID()
                day.day = date
                day.practice = practice
            }
        }
    }
}
