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
        case .intention: "heart"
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

/// The first thing on Home: a word for the day, and today's practices to tick off.
struct FaithHero: View {
    let now: Date
    @Environment(\.managedObjectContext) private var context
    @FetchRequest(sortDescriptors: [SortDescriptor(\.createdAt)]) private var practices: FetchedResults<PracticeRecord>
    /// Refreshes the card when a practice is ticked.
    @FetchRequest(sortDescriptors: []) private var days: FetchedResults<PracticeDayRecord>
    @State private var isAddingIntention = false
    @State private var errorMessage: String?

    var body: some View {
        let quote = Quote.ofTheDay(.all, on: now)
        let today = practices.filter { $0.practice?.isPlanned(on: now) ?? false }
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    Rectangle().fill(Theme.highlight).frame(width: 22, height: 2)
                    Text("WORD OF THE DAY").font(.caption2.weight(.heavy)).tracking(1.5).foregroundStyle(Theme.highlight)
                }
                .accessibilityHidden(true)
                Text(quote.text).font(quote.text.count > 130 ? .body : .title3).fontDesign(.serif).fontWeight(.medium)
                    .foregroundStyle(.white).fixedSize(horizontal: false, vertical: true)
                Text(quote.source).font(.footnote).foregroundStyle(.white.opacity(0.7))
            }
            .accessibilityElement(children: .combine)
            if !today.isEmpty {
                Rectangle().fill(.white.opacity(0.15)).frame(height: 1)
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(today) { practice in
                        let isDone = days.contains { $0.practice == practice && ($0.day.map { Calendar.current.isDate($0, inSameDayAs: now) } ?? false) }
                        Button { toggle(practice) } label: {
                            HStack(spacing: 10) {
                                Image(systemName: isDone ? "checkmark.circle.fill" : "circle").font(.title3)
                                    .foregroundStyle(isDone ? Theme.highlight : .white.opacity(0.7))
                                Text(practice.title).foregroundStyle(.white.opacity(isDone ? 0.6 : 1)).strikethrough(isDone)
                                Spacer(minLength: 0)
                            }
                            .frame(minHeight: 40)
                            .contentShape(Rectangle())
                        }
                        .accessibilityLabel(isDone ? "Mark \(practice.title) as not done" : "Mark \(practice.title) as done")
                    }
                }
            }
            HStack(spacing: 12) {
                NavigationLink { FaithView() } label: {
                    Text(practices.isEmpty ? "Start praying" : "Pray").fontWeight(.bold).foregroundStyle(Theme.navy)
                        .padding(.horizontal, 22).padding(.vertical, 10).background(Theme.highlight, in: Capsule())
                }
                .accessibilityLabel("Open AnoFaith")
                Button { isAddingIntention = true } label: {
                    Label("Intention", systemImage: "heart").foregroundStyle(.white)
                        .padding(.horizontal, 16).padding(.vertical, 10).background(.white.opacity(0.14), in: Capsule())
                }
                .accessibilityLabel("Add a prayer intention")
            }
            .font(.subheadline)
        }
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
        .background {
            ZStack(alignment: .topTrailing) {
                LinearGradient(colors: [Theme.navy, Color(red: 0.18, green: 0.145, blue: 0.565)], startPoint: .bottomLeading, endPoint: .topTrailing)
                Text("”").font(.system(size: 190, weight: .black, design: .serif)).foregroundStyle(Theme.highlight.opacity(0.16)).offset(x: 6, y: -34)
            }
            .accessibilityHidden(true)
        }
        .clipShape(RoundedRectangle(cornerRadius: 24))
        .shadow(color: Theme.navy.opacity(0.25), radius: 12, y: 6)
        .sensoryFeedback(.impact(weight: .light), trigger: days.count)
        .sheet(isPresented: $isAddingIntention) { FaithEntryEditor(kind: .intention, entry: nil) }
        .errorAlert($errorMessage)
    }

    private func toggle(_ practice: PracticeRecord) {
        do { try FaithStore(context: context).toggle(practice, on: now) } catch { errorMessage = error.userMessage }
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
