import AnoCore
import SwiftUI

struct DashboardView: View {
    @Binding var selection: AppTab
    @AppStorage(SettingsKey.displayName) private var displayName = ""
    @FetchRequest(sortDescriptors: []) private var tasks: FetchedResults<TaskRecord>

    var body: some View {
        // Re-evaluated every minute so the greeting and "today" stay correct.
        TimelineView(.everyMinute) { timeline in
            content(now: timeline.date)
        }
        .navigationTitle("AnoLife")
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                NavigationLink {
                    SettingsView()
                } label: {
                    Label("Settings", systemImage: "gearshape")
                }
            }
        }
    }

    private func content(now: Date) -> some View {
        let all = Array(tasks)
        let summary = DailySummary(tasks: all, now: now)
        let pending = TaskOrdering.sorted(all.filter { !$0.isCompleted })

        return ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.medium) {
                VStack(alignment: .leading, spacing: Theme.Spacing.small) {
                    Text(Greeting.text(for: now, name: displayName))
                        .font(.title2.bold())
                    Text(now, format: .dateTime.weekday(.wide).day().month(.wide))
                        .foregroundStyle(.secondary)
                }

                Card(title: "Today", systemImage: "sun.max") {
                    ViewThatFits {
                        HStack(spacing: Theme.Spacing.large) { figures(summary) }
                        VStack(alignment: .leading, spacing: Theme.Spacing.small) { figures(summary) }
                    }
                }

                Card(title: "Pending tasks", systemImage: "checklist") {
                    if pending.isEmpty {
                        Text("Nothing pending.").foregroundStyle(.secondary)
                    } else {
                        ForEach(pending.prefix(3)) { task in
                            Text(task.title).lineLimit(2)
                        }
                    }
                    Button("Open My Day") { selection = .day }
                }
            }
            .padding(Theme.Spacing.medium)
        }
        .background(Color(.systemGroupedBackground))
    }

    @ViewBuilder
    private func figures(_ summary: DailySummary) -> some View {
        figure(summary.completedToday, "Done today")
        figure(summary.open, "Open")
        figure(summary.overdue, "Overdue")
    }

    private func figure(_ value: Int, _ label: String) -> some View {
        VStack(alignment: .leading) {
            Text(value, format: .number).font(.title.bold()).monospacedDigit()
            Text(label).font(.footnote).foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }
}
