import AnoCore
import SwiftUI

struct DashboardView: View {
    @Binding var selection: AppTab
    @Environment(\.palette) private var palette
    @AppStorage(SettingsKey.displayName) private var displayName = ""
    @AppStorage(SettingsKey.dashboard) private var layout = ""
    @AppStorage(SettingsKey.faithEnabled) private var faithIsOn = true
    @FetchRequest(sortDescriptors: []) private var tasks: FetchedResults<TaskRecord>
    @FetchRequest(sortDescriptors: [SortDescriptor(\.startAt)]) private var activities: FetchedResults<ActivityRecord>
    @FetchRequest(sortDescriptors: []) private var goals: FetchedResults<GoalRecord>
    @FetchRequest(sortDescriptors: []) private var transactions: FetchedResults<TransactionRecord>
    @AppStorage(SettingsKey.currency) private var currency = SettingsKey.defaultCurrency

    var body: some View {
        // Re-evaluated every minute so the greeting and "today" stay correct.
        TimelineView(.everyMinute) { timeline in
            let sections = DashboardLayout(storedValue: layout).visibleSections
            SectionPage(section: .home, title: Greeting.text(for: timeline.date, name: displayName),
                        detail: timeline.date.formatted(.dateTime.weekday(.wide).day().month(.wide))) {
                HomeHeader(now: timeline.date, showsPrayer: faithIsOn && sections.contains(.faith))
            } content: {
                QuickWrite()
                ForEach(sections) { section in card(section, now: timeline.date) }
            }
        }
        .toolbar {
            BarItem(placement: .topBarTrailing) {
                NavigationLink {
                    SettingsView()
                } label: {
                    BarIcon("Settings", "gearshape", .home)
                }
            }
        }
    }

    @ViewBuilder
    private func card(_ section: DashboardSection, now: Date) -> some View {
        switch section {
        case .overview: overview(now)
        case .plan: plan(now)
        case .tasks: pendingTasks
        case .goals: openGoals
        case .money: money(now)
        case .learning: LearningCard(now: now) { selection = .mind }
        case .cinema: CinemaCard(now: now) { selection = .entertainment }
        // At the top, in the header.
        case .faith: EmptyView()
        case .diary: DiaryCard(now: now)
        }
    }

    /// What is left today, on the page itself: time, colour and name.
    private func overview(_ now: Date) -> some View {
        let calendar = Calendar.current
        let planned = activities.filter { $0.occurs(on: now) }
        let due = tasks.filter { $0.dueDate.map { calendar.isDate($0, inSameDayAs: now) } ?? false }
        let done = planned.filter(\.isCompleted).count + due.filter(\.isCompleted).count
        let left = planned.filter { !$0.isCompleted && ($0.endAt ?? now) >= now }, open = due.filter { !$0.isCompleted }
        let overdue = DailySummary(tasks: Array(tasks), now: now).overdue
        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                SectionTitle(calendar.component(.hour, from: now) >= 18 ? "Tonight" : "Today").padding(.leading, -4)
                Spacer()
                if !planned.isEmpty || !due.isEmpty {
                    Text("\(done) of \(planned.count + due.count) done").font(.footnote.weight(.medium)).foregroundStyle(Color.secondary)
                }
            }
            if left.isEmpty && open.isEmpty { Text("Nothing more planned.").foregroundStyle(Color.secondary) }
            ForEach(left.prefix(4)) { line($0.startAt, $0.title, isImportant: $0.priority == .high) }
            ForEach(open.prefix(3)) { line(nil, $0.title, isImportant: $0.priority == .high) }
            if overdue > 0 {
                Text("\(overdue) \(overdue == 1 ? "task is" : "tasks are") overdue").font(.subheadline.weight(.semibold)).foregroundStyle(Color.red)
            }
        }
        .padding(.horizontal, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .onTapGesture { selection = .day }
        .accessibilityAction(named: "Open AnoDay") { selection = .day }
    }

    private func line(_ time: Date?, _ title: String, isImportant: Bool) -> some View {
        HStack(spacing: 12) {
            Group {
                if let time { Text(time, format: .dateTime.hour(.defaultDigits(amPM: .omitted)).minute()).font(.brand(14)) } else {
                    Text("Task").font(.footnote.weight(.semibold)).foregroundStyle(Color.secondary)
                }
            }
            .frame(width: 52, alignment: .leading)
            Capsule().fill(isImportant ? Color.red : palette.accent(.day)).frame(width: 4, height: 34)
            Text(title).fontWeight(.semibold).lineLimit(2)
        }
        .accessibilityElement(children: .combine)
    }

    /// The next days, only when something is planned there.
    @ViewBuilder
    private func plan(_ now: Date) -> some View {
        let tomorrow = Calendar.current.startOfDay(for: now).addingTimeInterval(86_400 + 3600)
        let next = activities.filter { !$0.isCompleted && ($0.startAt ?? now) >= Calendar.current.startOfDay(for: tomorrow) }.prefix(3)
        if !next.isEmpty {
            Card(title: DashboardSection.plan.title, systemImage: "calendar", section: .day) {
                ForEach(next) { activity in
                    HStack(alignment: .firstTextBaseline) {
                        Text(activity.title).lineLimit(2)
                        Spacer(minLength: 8)
                        Text(activity.startAt ?? now, format: .dateTime.weekday().day().hour().minute()).font(.footnote).foregroundStyle(Color.secondary)
                    }
                    .accessibilityElement(children: .combine)
                }
                Button("Open AnoDay") { selection = .day }
            }
        }
    }

    private var pendingTasks: some View {
        let pending = TaskOrdering.sorted(tasks.filter { !$0.isCompleted })
        return Card(title: DashboardSection.tasks.title, systemImage: "checklist", section: .day) {
            if pending.isEmpty {
                Text("Nothing pending.").foregroundStyle(Color.secondary)
            }
            ForEach(pending.prefix(3)) { Text($0.title).lineLimit(2) }
            if pending.count > 3 {
                Text("And \(pending.count - 3) more").font(.footnote).foregroundStyle(Color.secondary)
            }
        }
    }

    private var openGoals: some View {
        let open = goals.filter { !$0.isCompleted }
            .sorted { ($0.targetDate ?? .distantFuture) < ($1.targetDate ?? .distantFuture) }
        return Card(title: DashboardSection.goals.title, systemImage: "flag", section: .day) {
            if open.isEmpty {
                Text("No goals in progress.").foregroundStyle(Color.secondary)
            }
            ForEach(open.prefix(3)) { GoalSummary(goal: $0) }
        }
    }

    private func money(_ now: Date) -> some View {
        let report = MoneyReport(entries: transactions.map(\.entry), currency: currency,
                                 period: Calendar.current.dateInterval(of: .month, for: now))
        return Card(title: DashboardSection.money.title, systemImage: "banknote", section: .funds) {
            LabeledContent("Income") { Text(report.income.money(currency)).font(.brand(15)).foregroundStyle(Color.primary) }
            LabeledContent("Expenses") { Text(report.expenses.money(currency)).font(.brand(15)).foregroundStyle(Color.primary) }
            Button("Open AnoFunds") { selection = .money }
        }
    }
}

private struct LearningCard: View {
    let now: Date
    let open: () -> Void

    @FetchRequest(sortDescriptors: []) private var cards: FetchedResults<CardRecord>
    @FetchRequest(sortDescriptors: []) private var sessions: FetchedResults<SessionRecord>
    @FetchRequest(sortDescriptors: []) private var reviews: FetchedResults<ReviewRecord>
    @FetchRequest(sortDescriptors: []) private var attempts: FetchedResults<AttemptRecord>
    @FetchRequest(sortDescriptors: []) private var notes: FetchedResults<NoteRecord>
    @FetchRequest(sortDescriptors: []) private var quizzes: FetchedResults<QuizRecord>

    var body: some View {
        let overview = LearningOverview(cards: Array(cards), sessions: Array(sessions), reviews: Array(reviews),
                                        attempts: Array(attempts), notes: Array(notes), quizzes: Array(quizzes), now: now)
        Card(title: DashboardSection.learning.title, systemImage: "brain", section: .mind) {
            LabeledContent("Flashcards due", value: "\(overview.dueCount)")
            LabeledContent("Streak", value: "\(overview.streak) \(overview.streak == 1 ? "day" : "days")")
            if let challenge = overview.challenge { Text(challenge.prompt).foregroundStyle(Color.secondary) }
            Button("Open AnoMind", action: open)
        }
    }
}

private struct CinemaCard: View {
    let now: Date
    let open: () -> Void

    @Environment(\.managedObjectContext) private var context
    /// Refreshes the card when a movie changes.
    @FetchRequest(sortDescriptors: []) private var movies: FetchedResults<MovieRecord>
    @FetchRequest(sortDescriptors: [SortDescriptor(\.date)]) private var nights: FetchedResults<NightRecord>

    var body: some View {
        let waiting = movies.filter(\.isWatchlisted).count
        let featured = try? CinemaStore(context: context).featured(on: now)
        Card(title: DashboardSection.cinema.title, systemImage: "film", section: .cinema) {
            if let night = nights.first(where: { ($0.date ?? .distantPast) > now }), let date = night.date {
                LabeledContent(night.title) { Text(date, format: .dateTime.weekday().day().month().hour().minute()) }
            }
            if let featured {
                VStack(alignment: .leading, spacing: 2) {
                    Text(featured.title).bold()
                    Text(featured.reason).font(.footnote).foregroundStyle(Color.secondary)
                }
                .accessibilityElement(children: .combine)
            }
            let going = movies.filter { $0.isSeries && $0.isGoingOn }.max { ($0.lastWatched ?? .distantPast) < ($1.lastWatched ?? .distantPast) }
            if let going, let next = going.progress?.next { LabeledContent(going.title, value: next.title) }
            LabeledContent("On your watchlist", value: "\(waiting)")
            Button("Open AnoCinema", action: open)
        }
    }
}

/// The things people write down most, one tap away.
private struct QuickWrite: View {
    private enum Kind: String, CaseIterable, Identifiable {
        case diary = "Diary", note = "Note", task = "Task", money = "Expense"
        var id: String { rawValue }
        var symbol: String {
            switch self {
            case .diary: "book.closed"
            case .note: "note.text"
            case .task: "checklist"
            case .money: "banknote"
            }
        }
        var section: AnoSection {
            switch self {
            case .diary: .diary
            case .note: .mind
            case .task: .day
            case .money: .funds
            }
        }
    }

    @Environment(\.palette) private var palette

    @AppStorage(SettingsKey.currency) private var currency = SettingsKey.defaultCurrency
    @State private var kind: Kind?

    var body: some View {
        HStack(spacing: 10) {
            ForEach(Kind.allCases) { item in
                Button { kind = item } label: {
                    VStack(alignment: .leading, spacing: 8) {
                        Image(systemName: item.symbol).font(.title3.weight(.semibold)).foregroundStyle(palette.accent(item.section)).frame(height: 26)
                            .accessibilityHidden(true)
                        Text(item.rawValue).font(.caption.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.7)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
                    .background(Theme.card, in: RoundedRectangle(cornerRadius: Theme.cornerRadius))
                }
                .buttonStyle(.press)
                .accessibilityLabel("Write: \(item.rawValue)")
            }
        }
        .sheet(item: $kind) { item in
            switch item {
            case .diary: DiaryEditorView(entry: nil)
            case .note: NoteEditorView(note: nil)
            case .task: TaskEditorView(task: nil)
            case .money: TransactionEditorView(item: nil, currency: currency)
            }
        }
    }
}

/// Chooses which sections appear on Home, and their order.
struct DashboardSettingsView: View {
    @AppStorage(SettingsKey.dashboard) private var stored = ""

    var body: some View {
        let layout = Binding(get: { DashboardLayout(storedValue: stored) }, set: { stored = $0.storedValue })
        BrandList {
            Section {
                ForEach(layout.entries) { $entry in
                    Toggle(entry.section.title, isOn: $entry.isVisible)
                }
                .onMove { from, to in layout.wrappedValue.entries.move(fromOffsets: from, toOffset: to) }
            } footer: {
                Text("Turn sections off, or tap Edit and drag to change their order. Prayer is always at the top.")
            }
        }
        .navigationTitle("Home screen")
        .toolbar { EditButton() }
    }
}
