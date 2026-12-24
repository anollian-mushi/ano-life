import SwiftUI

struct MyDayView: View {
    private enum Page: String, CaseIterable, Identifiable {
        case plan = "Plan", tasks = "Tasks", goals = "Goals"
        var id: String { rawValue }
    }

    @State private var page: Page = .plan

    var body: some View {
        Group {
            switch page {
            case .plan: PlanView()
            case .tasks: TaskListView()
            case .goals: GoalListView()
            }
        }
        .contentMargins(.top, Theme.Spacing.small, for: .scrollContent)
        .safeAreaInset(edge: .top) {
            Picker("Page", selection: $page) {
                ForEach(Page.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, Theme.Spacing.medium)
            .padding(.vertical, Theme.Spacing.small)
        }
        .navigationTitle("AnoDay")
        .navigationBarTitleDisplayMode(.inline)
    }
}
