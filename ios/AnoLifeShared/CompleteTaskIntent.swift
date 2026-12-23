import AnoCore
import AppIntents

/// Ticks off a task from a widget. The app records it in the database when it next runs.
struct CompleteTaskIntent: AppIntent {
    static let title: LocalizedStringResource = "Complete task"
    static let isDiscoverable = false

    @Parameter(title: "Task") var taskID: String

    init() {}

    init(taskID: UUID) {
        self.taskID = taskID.uuidString
    }

    func perform() async throws -> some IntentResult {
        if let id = UUID(uuidString: taskID) {
            try SharedContainer.exchange?.add(PendingCompletion(taskID: id, completedAt: Date()))
        }
        return .result()
    }
}
