import AnoCore
import CoreData

/// Categories of AnoDay: free text on tasks, plans and goals.
struct CategoryStore {
    let context: NSManagedObjectContext

    /// Every category in use, by name, with how many things have it.
    func all() throws -> [(name: String, count: Int)] {
        let names = try context.fetch(TaskRecord.fetchRequest()).map(\.category) + context.fetch(ActivityRecord.fetchRequest()).map(\.category)
            + context.fetch(GoalRecord.fetchRequest()).map(\.category)
        return Dictionary(names.filter { !$0.isEmpty }.map { ($0, 1) }, uniquingKeysWith: +)
            .map { (name: $0.key, count: $0.value) }.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    /// Changes the name everywhere at once. With the name of another category the two become one; an empty name takes it away.
    /// `updatedAt` stays: nothing about the things themselves has changed.
    func rename(_ old: String, to new: String) throws {
        let new = new.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !old.isEmpty, new != old else { return }
        let isOld = NSPredicate(format: "category == %@", old)
        func matching<Record: NSManagedObject>(_ request: NSFetchRequest<Record>) throws -> [Record] {
            request.predicate = isOld
            return try context.fetch(request)
        }
        for item in try matching(TaskRecord.fetchRequest()) { item.category = new }
        for item in try matching(ActivityRecord.fetchRequest()) { item.category = new }
        for item in try matching(GoalRecord.fetchRequest()) { item.category = new }
        try context.saveOrRollback()
    }
}
