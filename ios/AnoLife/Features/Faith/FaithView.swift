import AnoCore
import SwiftUI

extension FaithEntryKind {
    var title: String {
        switch self {
        case .intention: "Prayer intentions"
        case .journal: "Prayer journal"
        case .reflection: "Reflections"
        case .reading: "Spiritual reading"
        }
    }

    var symbol: String {
        switch self {
        case .intention: "hands.sparkles"
        case .journal: "book.closed"
        case .reflection: "text.quote"
        case .reading: "books.vertical"
        }
    }

    var newTitle: String {
        switch self {
        case .intention: "New intention"
        case .journal: "New journal entry"
        case .reflection: "New reflection"
        case .reading: "New reading"
        }
    }
}

struct FaithView: View {
    @Environment(\.managedObjectContext) private var context
    @FetchRequest(sortDescriptors: [SortDescriptor(\.createdAt)], animation: .snappy) private var practices: FetchedResults<PracticeRecord>
    @FetchRequest(sortDescriptors: []) private var entries: FetchedResults<FaithEntryRecord>
    @State private var editing: PracticeRecord?
    @State private var isAdding = false
    @State private var errorMessage: String?

    var body: some View {
        TimelineView(.everyMinute) { timeline in
            List {
                Section {
                    let verse = Quote.ofTheDay(.scripture, on: timeline.date)
                    VStack(alignment: .leading, spacing: Theme.Spacing.small) {
                        Text(verse.text).font(.title3).fontDesign(.serif)
                        Text(verse.source).font(.footnote).foregroundStyle(Theme.highlight)
                    }
                    .foregroundStyle(.white)
                    .padding(.vertical, Theme.Spacing.small)
                    .listRowBackground(Theme.navy)
                    .accessibilityElement(children: .combine)
                } footer: {
                    Text("Douay-Rheims Bible.")
                }
                Section {
                    ForEach(practices) { practice in
                        PracticeRow(practice: practice, now: timeline.date) {
                            perform { try $0.toggle(practice, on: timeline.date) }
                        } edit: {
                            editing = practice
                        }
                        .swipeActions {
                            Button("Delete", systemImage: "trash", role: .destructive) { perform { try $0.delete(practice) } }
                        }
                    }
                    Button("Add practice", systemImage: "plus") { isAdding = true }
                } header: {
                    Text("My practices")
                } footer: {
                    Text(practices.isEmpty ? "Prayers and daily goals of your own, such as a morning prayer or reading a chapter." : "The dots show the last seven days.")
                }
                Section {
                    ForEach(FaithEntryKind.allCases) { kind in
                        NavigationLink {
                            FaithListView(kind: kind)
                        } label: {
                            LabeledContent {
                                Text("\(entries.filter { $0.kind == kind.rawValue && $0.completedAt == nil }.count)")
                            } label: {
                                Label { Text(kind.title) } icon: { Image(systemName: kind.symbol).foregroundStyle(Theme.highlight) }
                            }
                        }
                    }
                } footer: {
                    Text("A personal space that stays on this iPhone and in your backups. It does not replace the Church's own prayer books and calendar.")
                }
            }
        }
        .navigationTitle("AnoFaith")
        .sheet(isPresented: $isAdding) { PracticeEditorView(practice: nil) }
        .sheet(item: $editing) { PracticeEditorView(practice: $0) }
        .errorAlert($errorMessage)
    }

    private func perform(_ action: (FaithStore) throws -> Void) {
        do { try action(FaithStore(context: context)) } catch { errorMessage = error.userMessage }
    }
}

private struct PracticeRow: View {
    @ObservedObject var practice: PracticeRecord
    let now: Date
    let toggle: () -> Void
    let edit: () -> Void

    var body: some View {
        if let value = practice.practice {
            let week = value.week(until: now)
            HStack(spacing: 0) {
                TickButton(title: value.title, isCompleted: value.isDone(on: now), action: toggle)
                Button(action: edit) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(value.title)
                            Text(detail(value)).font(.footnote).foregroundStyle(Color.secondary)
                        }
                        Spacer(minLength: 8)
                        HStack(spacing: 4) {
                            ForEach(week, id: \.day) { day in
                                Circle()
                                    .fill(day.isDone ? Theme.highlight : Color.secondary.opacity(day.isPlanned ? 0.25 : 0.08))
                                    .frame(width: 8, height: 8)
                            }
                        }
                        .accessibilityElement()
                        .accessibilityLabel("Done on \(week.filter(\.isDone).count) of the last 7 days")
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint("Edits this practice")
            }
            .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 16))
        }
    }

    private func detail(_ practice: Practice) -> String {
        let days = PracticeEditorView.describe(practice.weekdays)
        guard let minute = practice.reminderMinute,
              let time = Calendar.current.date(bySettingHour: minute / 60, minute: minute % 60, second: 0, of: now) else { return days }
        return "\(days), \(time.formatted(date: .omitted, time: .shortened))"
    }
}

struct PracticeEditorView: View {
    let practice: PracticeRecord?

    @Environment(\.managedObjectContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var title: String
    @State private var weekdays: Int16
    @State private var reminds: Bool
    @State private var minute: Int
    @State private var prompt: ReminderPrompt?
    @State private var errorMessage: String?

    init(practice: PracticeRecord?) {
        self.practice = practice
        let value = practice?.practice
        _title = State(initialValue: value?.title ?? "")
        _weekdays = State(initialValue: value?.weekdays ?? Practice.everyDay)
        _reminds = State(initialValue: value?.reminderMinute != nil)
        _minute = State(initialValue: value?.reminderMinute ?? 7 * 60)
    }

    static func describe(_ weekdays: Int16) -> String {
        if weekdays == Practice.everyDay { return "Every day" }
        return ordered.filter { Practice.includes($0, in: weekdays) }.map { Calendar.current.shortWeekdaySymbols[$0 - 1] }.joined(separator: ", ")
    }

    /// Weekday numbers in the order of the user's calendar.
    private static var ordered: [Int] { (0..<7).map { (Calendar.current.firstWeekday - 1 + $0) % 7 + 1 } }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Such as Morning prayer", text: $title).accessibilityIdentifier("practiceTitle")
                }
                Section("Days") {
                    HStack(spacing: 6) {
                        ForEach(Self.ordered, id: \.self) { day in
                            let isOn = Practice.includes(day, in: weekdays)
                            Button { weekdays ^= 1 << (day - 1) } label: {
                                Text(Calendar.current.veryShortWeekdaySymbols[day - 1])
                                    .font(.subheadline.weight(.semibold))
                                    .frame(maxWidth: .infinity, minHeight: 40)
                                    .foregroundStyle(isOn ? Color.white : Color.primary)
                                    .background(isOn ? Theme.navy : Color.secondary.opacity(0.15), in: Circle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(Calendar.current.weekdaySymbols[day - 1])
                            .accessibilityAddTraits(isOn ? .isSelected : [])
                        }
                    }
                }
                Section {
                    Toggle("Remind me", isOn: $reminds)
                    if reminds {
                        DatePicker("Time", selection: Binding(get: {
                            Calendar.current.date(bySettingHour: minute / 60, minute: minute % 60, second: 0, of: Date()) ?? Date()
                        }, set: { new in
                            let parts = Calendar.current.dateComponents([.hour, .minute], from: new)
                            minute = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
                        }), displayedComponents: .hourAndMinute)
                    }
                } footer: {
                    if reminds { Text("Reminders are planned a week ahead, so open AnoLife at least once a week.") }
                }
            }
            .navigationTitle(practice == nil ? "New practice" : "Edit practice")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save).disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || weekdays == 0)
                }
            }
            .reminderPrompt($prompt) { dismiss() }
            .errorAlert($errorMessage)
        }
    }

    private func save() {
        do {
            try FaithStore(context: context).save(practice, title: title, weekdays: weekdays, reminderMinute: reminds ? minute : nil)
        } catch {
            errorMessage = error.userMessage
            return
        }
        guard reminds else { return dismiss() }
        Task {
            prompt = await ReminderPrompt.needed()
            if prompt == nil { dismiss() }
        }
    }
}

/// On Home.
struct FaithCard: View {
    let now: Date
    @FetchRequest(sortDescriptors: [SortDescriptor(\.createdAt)]) private var practices: FetchedResults<PracticeRecord>
    /// Refreshes the card when a practice is ticked.
    @FetchRequest(sortDescriptors: []) private var days: FetchedResults<PracticeDayRecord>

    var body: some View {
        let done = Set(days.filter { $0.day.map { Calendar.current.isDate($0, inSameDayAs: now) } ?? false }.compactMap { $0.practice?.id })
        let left = practices.compactMap(\.practice).filter { $0.isPlanned(on: now) && !done.contains($0.id) }
        Card(title: DashboardSection.faith.title, systemImage: "hands.sparkles") {
            if left.isEmpty {
                Text(practices.isEmpty ? "A quiet place for prayer and reflection." : "Nothing left for today.").foregroundStyle(Color.secondary)
            }
            ForEach(left.prefix(3), id: \.id) { Text($0.title).lineLimit(2) }
            NavigationLink("Open AnoFaith") { FaithView() }
        }
    }
}

struct FaithSettingsView: View {
    @EnvironmentObject private var services: AppServices
    @AppStorage(SettingsKey.faithEnabled) private var isOn = true

    var body: some View {
        Form {
            Section {
                Toggle("AnoFaith", isOn: $isOn)
                if isOn { NavigationLink("Open AnoFaith") { FaithView() } }
            } footer: {
                Text("Turning it off hides it from Home and stops its reminders. What you wrote is kept.")
            }
        }
        .navigationTitle("AnoFaith")
        .onChange(of: isOn) { services.refresh() }
    }
}
