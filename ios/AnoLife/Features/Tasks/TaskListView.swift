import AnoCore
import SwiftUI

struct TaskListView: View {
    @FetchRequest(sortDescriptors: [SortDescriptor(\.createdAt)], animation: .snappy) private var tasks: FetchedResults<TaskRecord>
    @State private var filter = TaskFilter()
    @State private var editor: TaskEditorTarget?
    @State private var errorMessage: String?

    var body: some View {
        let shown = tasks.filter {
            filter.matches(title: $0.title, notes: $0.notes, category: $0.category, priority: $0.priority, isCompleted: $0.isCompleted)
        }
        let open = TaskOrdering.sorted(shown.filter { !$0.isCompleted })
        let done = shown.filter(\.isCompleted)
            .sorted { ($0.completedAt ?? .distantPast) > ($1.completedAt ?? .distantPast) }

        BrandList {
            if !open.isEmpty {
                Section("To do") { ForEach(open) { row($0) } }
            }
            if !done.isEmpty {
                Section("Completed") { ForEach(done) { row($0) } }
            }
        }
        .overlay {
            if tasks.isEmpty {
                ContentUnavailableView("No tasks yet", systemImage: "checklist", description: Text("Tap + to add one."))
            } else if shown.isEmpty {
                ContentUnavailableView("Nothing found", systemImage: "magnifyingglass",
                                       description: Text("Try other words or clear the filters."))
            }
        }
        .searchable(text: $filter.text, prompt: "Search tasks")
        .toolbar {
            BarItem(placement: .topBarTrailing) {
                Button { editor = .new(due: nil) } label: { BarIcon("Add task", "plus", .day) }
            }
            BarItem { filterMenu }
        }
        .taskEditor($editor)
        // The category can get another name in Settings.
        .onChange(of: Set(tasks.map(\.category))) { _, names in if let chosen = filter.category, !names.contains(chosen) { filter.category = nil } }
        .errorAlert($errorMessage)
    }

    private func row(_ task: TaskRecord) -> some View {
        TaskRow(task: task, onEdit: { editor = .existing(task) }, onError: { errorMessage = $0.userMessage })
    }

    private var filterMenu: some View {
        Menu {
            Picker("Status", selection: $filter.status) {
                ForEach(TaskFilter.Status.allCases) { Text($0.rawValue).tag($0) }
            }
            Picker("Priority", selection: $filter.priority) {
                Text("Any priority").tag(TaskPriority?.none)
                ForEach(TaskPriority.allCases) { Text($0.title).tag(Optional($0)) }
            }
            Picker("Category", selection: $filter.category) {
                Text("Any category").tag(String?.none)
                ForEach(Set(tasks.map(\.category)).filter { !$0.isEmpty }.sorted(), id: \.self) { Text($0).tag(Optional($0)) }
            }
            if filter.isNarrowed {
                Button("Clear filters", systemImage: "xmark") { filter = TaskFilter(text: filter.text) }
            }
        } label: {
            BarIcon("Filter", filter.isNarrowed ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease", .day)
        }
    }
}
