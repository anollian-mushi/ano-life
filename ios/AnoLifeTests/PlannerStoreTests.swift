import AnoCore
import CoreData
import XCTest
@testable import AnoLife

final class PlannerStoreTests: XCTestCase {
    private var controller: PersistenceController!
    private var context: NSManagedObjectContext { controller.container.viewContext }

    override func setUpWithError() throws {
        controller = try PersistenceController(location: .inMemory)
    }

    private func tasks() throws -> [TaskRecord] { try context.fetch(TaskRecord.fetchRequest()) }

    func testCompletingARepeatingTaskCreatesTheNextOne() throws {
        let store = TaskStore(context: context)
        let due = Planner.dueDay(Date())
        let reminder = due.addingTimeInterval(-3600)
        let task = try store.create(TaskDraft(title: "Water", priority: .high, dueDate: due, reminderAt: reminder,
                                              category: "Home", recurrence: RecurrenceRule(frequency: .weekly)))
        try store.toggleCompletion(task)
        let next = try XCTUnwrap(tasks().first { !$0.isCompleted })
        XCTAssertEqual(next.dueDate, Planner.move(due, byDays: 7))
        XCTAssertEqual(next.reminderAt, Planner.move(reminder, byDays: 7))
        XCTAssertEqual([next.title, next.category, next.recurrence], [task.title, task.category, task.recurrence])

        try store.toggleCompletion(task)
        XCTAssertEqual(try tasks().map(\.objectID), [task.objectID], "unticking takes the next one back")
        try store.toggleCompletion(task)
        XCTAssertEqual(try tasks().count, 2)
    }

    func testTheDayIsListedInTheOrderOfTheClock() throws {
        let day = Planner.dueDay(Date()), start = Calendar.current.startOfDay(for: day)
        func at(_ hour: Double) -> Date { start.addingTimeInterval(hour * 3600) }
        let store = TaskStore(context: context)
        let someTime = try store.create(TaskDraft(title: "Some time", priority: .high, dueDate: day))
        let late = try store.create(TaskDraft(title: "Late", priority: .high, dueDate: day, reminderAt: at(23.25)))
        let early = try store.create(TaskDraft(title: "Early", dueDate: day, reminderAt: at(1.25)))
        let meeting = try ActivityStore(context: context).create(ActivityDraft(title: "Meeting", start: at(9), end: at(10)))
        XCTAssertEqual(PlanItem.inOrder([meeting], [someTime, late, early]).map(\.id), [early, meeting, late, someTime].map(\.objectID))
    }

    func testUntickingKeepsANextTaskThatWasChanged() throws {
        let store = TaskStore(context: context)
        let task = try store.create(TaskDraft(title: "Water", dueDate: Date(), recurrence: RecurrenceRule(frequency: .daily)))
        try store.toggleCompletion(task)
        let next = try XCTUnwrap(tasks().first { !$0.isCompleted })
        try store.update(next, with: TaskDraft(title: "Water twice", dueDate: next.dueDate))
        try store.toggleCompletion(task)
        XCTAssertEqual(try tasks().count, 2)
        try store.toggleCompletion(task)
        XCTAssertEqual(try tasks().count, 2, "no duplicate")
    }

    func testActivities() throws {
        let store = ActivityStore(context: context)
        let start = Calendar.current.date(bySettingHour: 9, minute: 0, second: 0, of: Date())!
        let activity = try store.create(ActivityDraft(title: "Meet", start: start, end: start.addingTimeInterval(1800), reminderMinutes: 10))
        XCTAssertTrue(activity.occurs(on: start))
        XCTAssertEqual(activity.reminderAt, start.addingTimeInterval(-600))
        try store.move(activity, byDays: 1)
        XCTAssertFalse(activity.occurs(on: start))
        XCTAssertEqual(activity.interval?.duration, 1800)
        XCTAssertThrowsError(try store.update(activity, with: ActivityDraft(title: "x", start: start, end: start.addingTimeInterval(-1))))
        XCTAssertEqual(activity.title, "Meet")
        try store.toggleCompletion(activity)
        XCTAssertNotNil(activity.completedAt)
        try store.delete(activity)
        XCTAssertEqual(try context.count(for: ActivityRecord.fetchRequest()), 0)
    }

    func testGoalProgressAndDeletingMilestonesWithTheGoal() throws {
        let store = GoalStore(context: context)
        let goal = try store.create(GoalDraft(title: "Run 10 km"))
        XCTAssertEqual(goal.progress, 0)
        for title in ["2 km", "5 km"] { try store.addMilestone(title, to: goal) }
        XCTAssertEqual(goal.orderedMilestones.map(\.title), ["2 km", "5 km"])
        try store.toggle(goal.orderedMilestones[0])
        XCTAssertEqual(goal.progress, 0.5)
        try store.toggleCompletion(goal)
        XCTAssertEqual(goal.progress, 1)
        try store.delete(goal)
        XCTAssertEqual(try context.count(for: NSFetchRequest<MilestoneRecord>(entityName: "MilestoneRecord")), 0)
    }

    func testRenamingAndJoiningCategories() throws {
        let tasks = TaskStore(context: context), categories = CategoryStore(context: context)
        let task = try tasks.create(TaskDraft(title: "Paint", category: "House")), changed = task.updatedAt
        try tasks.create(TaskDraft(title: "Sweep", category: "Home"))
        let plan = try ActivityStore(context: context).create(ActivityDraft(title: "Repair", start: Date(), end: Date(), category: "House"))
        let goal = try GoalStore(context: context).create(GoalDraft(title: "Garden", category: "House"))
        try tasks.create(TaskDraft(title: "None"))
        XCTAssertEqual(try categories.all().map(\.name), ["Home", "House"])
        XCTAssertEqual(try categories.all().map(\.count), [1, 3])

        try categories.rename("House", to: " Building ")
        XCTAssertEqual([task.category, plan.category, goal.category], ["Building", "Building", "Building"])
        XCTAssertEqual(task.updatedAt, changed)
        try categories.rename("Building", to: "Home")
        XCTAssertEqual(try categories.all().map(\.name), ["Home"])
        XCTAssertEqual(try categories.all().map(\.count), [4])
        try categories.rename("Nothing", to: "Home")
        XCTAssertEqual(try categories.all().map(\.count), [4])
    }
}
