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
            let verse = Quote.ofTheDay(.scripture, on: timeline.date)
            SectionPage(section: .faith) {
                VStack(spacing: 10) {
                    Text(verse.text).font(.motto(verse.text.count > 150 ? 25 : 32)).fixedSize(horizontal: false, vertical: true)
                    Text(verse.source).font(.footnote.weight(.semibold)).foregroundStyle(Color(rgb: 0xFFD98A))
                }
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.top, 330)
                .accessibilityElement(children: .combine)
            } content: {
                Panel("My practices", footer: practices.isEmpty
                    ? "Prayers and daily goals of your own, such as a morning prayer or reading a chapter."
                    : "The windows show the last seven days. Hold a practice to delete it.") {
                    ForEach(practices) { practice in
                        PracticeRow(practice: practice, now: timeline.date) {
                            perform { try $0.toggle(practice, on: timeline.date) }
                        } edit: {
                            editing = practice
                        }
                        .contextMenu {
                            Button("Edit", systemImage: "pencil") { editing = practice }
                            Button("Delete", systemImage: "trash", role: .destructive) { perform { try $0.delete(practice) } }
                        }
                    }
                    Button("Add practice", systemImage: "plus") { isAdding = true }.fontWeight(.semibold)
                }
                TileGrid {
                    ForEach(FaithEntryKind.allCases) { kind in
                        LinkTile(title: kind.title, symbol: kind.symbol,
                                 detail: "\(entries.filter { $0.kind == kind.rawValue && $0.completedAt == nil }.count)") { FaithListView(kind: kind) }
                    }
                }
                Text("Douay-Rheims Bible. This is a personal space that stays on this iPhone and in your backups. It does not replace the Church's own prayer books and calendar.")
                    .font(.footnote).foregroundStyle(Color.secondary).padding(.horizontal, 4)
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
    @Environment(\.palette) private var palette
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
                            ForEach(Array(week.enumerated()), id: \.offset) { index, day in
                                UnevenRoundedRectangle(topLeadingRadius: 5.5, topTrailingRadius: 5.5)
                                    .fill(day.isDone ? Color(rgb: palette.glass[[1, 4, 5, 8, 2, 6, 10][index % 7]]) : Color.secondary.opacity(day.isPlanned ? 0.25 : 0.08))
                                    .frame(width: 11, height: 16)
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
            .padding(.leading, -14)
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

    @Environment(\.palette) private var palette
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
            BrandForm {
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
                                    .foregroundStyle(isOn ? Theme.card : Color.primary)
                                    .background(isOn ? AnyShapeStyle(palette.accent(.faith)) : AnyShapeStyle(Color.secondary.opacity(0.15)), in: Circle())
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

/// The top of Home: the greeting, a word for the day, and today's practices to tick off.
struct HomeHeader: View {
    let now: Date
    let name: String
    let showsPrayer: Bool
    @Environment(\.managedObjectContext) private var context
    @Environment(\.palette) private var palette
    @FetchRequest(sortDescriptors: [SortDescriptor(\.createdAt)]) private var practices: FetchedResults<PracticeRecord>
    /// Refreshes the header when a practice is ticked.
    @FetchRequest(sortDescriptors: []) private var days: FetchedResults<PracticeDayRecord>
    @State private var errorMessage: String?

    var body: some View {
        let quote = Quote.ofTheDay(showsPrayer ? .all : .everyday, on: now)
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(Greeting.text(for: now, name: name)).font(.brand(21, relativeTo: .title2)).fixedSize(horizontal: false, vertical: true)
                    Text(now, format: .dateTime.weekday(.wide).day().month(.wide)).font(.subheadline.weight(.semibold))
                }
                .shadow(color: Color(rgb: Palette.night), radius: 6)
                Spacer(minLength: 8)
                WeatherButton(now: now)
            }
            VStack(alignment: .leading, spacing: 8) {
                Text(quote.text).font(.motto(quote.text.count > 150 ? 25 : 33)).fixedSize(horizontal: false, vertical: true)
                Text(quote.source).font(.footnote.weight(.semibold)).foregroundStyle(Color(rgb: 0xFFD98A))
            }
            .padding(.top, 104)
            .accessibilityElement(children: .combine)
            if showsPrayer { prayers.padding(.top, 16) }
        }
        .sensoryFeedback(.impact(weight: .light), trigger: days.count)
        .errorAlert($errorMessage)
    }

    private var prayers: some View {
        FlowLayout(spacing: 8) {
            ForEach(practices.filter { $0.practice?.isPlanned(on: now) ?? false }) { practice in
                let isDone = days.contains { $0.practice == practice && ($0.day.map { Calendar.current.isDate($0, inSameDayAs: now) } ?? false) }
                Button { toggle(practice) } label: {
                    HStack(spacing: 7) {
                        Image(systemName: isDone ? "checkmark" : "circle").fontWeight(.bold)
                        Text(practice.title).lineLimit(1)
                    }
                    .pill(isFilled: isDone, gold: Color(rgb: palette.gold))
                }
                .accessibilityLabel(isDone ? "Mark \(practice.title) as not done" : "Mark \(practice.title) as done")
            }
            NavigationLink { FaithView() } label: {
                HStack(spacing: 7) {
                    Text(practices.isEmpty ? "Start praying" : "AnoFaith")
                    Image(systemName: "chevron.right").font(.caption.weight(.bold))
                }
                .pill(isFilled: practices.isEmpty, gold: Color(rgb: palette.gold))
            }
            .accessibilityLabel("Open AnoFaith")
        }
        .buttonStyle(.plain)
    }

    private func toggle(_ practice: PracticeRecord) {
        do { try FaithStore(context: context).toggle(practice, on: now) } catch { errorMessage = error.userMessage }
    }
}

private extension View {
    func pill(isFilled: Bool, gold: Color) -> some View {
        font(.subheadline.weight(.semibold))
            .foregroundStyle(isFilled ? Color(rgb: Palette.navy) : .white)
            .padding(.horizontal, 15)
            .frame(minHeight: 44)
            .background(isFilled ? AnyShapeStyle(gold) : AnyShapeStyle(Color(rgb: Palette.night).opacity(0.5)), in: Capsule())
            .overlay { if !isFilled { Capsule().strokeBorder(.white.opacity(0.45), lineWidth: 1.5) } }
            .contentShape(Capsule())
    }
}

struct FaithSettingsView: View {
    @EnvironmentObject private var services: AppServices
    @AppStorage(SettingsKey.faithEnabled) private var isOn = true

    var body: some View {
        BrandForm {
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
