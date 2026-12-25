import AnoCore
import SwiftUI

struct DiaryView: View {
    var isPushed = true

    var body: some View {
        DiaryGate { DiaryTimeline() }
            .sectionBar(.diary, "AnoDiary")
            // After the bar, because the last one added stands first.
            .brandBack(.diary, isShown: isPushed)
            .toolbar {
                BarItem(placement: .topBarTrailing) {
                    NavigationLink { DiarySettingsView() } label: { BarIcon("Diary settings", "slider.horizontal.3", .diary) }
                }
            }
    }
}

private struct DiaryTimeline: View {
    private enum Sheet: Identifiable {
        case new(String), edit(DiaryEntryRecord)
        var id: String {
            switch self {
            case .new: "new"
            case .edit(let entry): entry.id?.uuidString ?? "edit"
            }
        }
    }

    @Environment(\.managedObjectContext) private var context
    @FetchRequest(sortDescriptors: [SortDescriptor(\.date, order: .reverse)], animation: .snappy) private var entries: FetchedResults<DiaryEntryRecord>
    @AppStorage(SettingsKey.diaryReminder) private var reminds = false
    @AppStorage(SettingsKey.diaryReminderOffered) private var wasOffered = false
    @State private var query = ""
    @Environment(\.palette) private var palette
    @State private var month: Date?
    @State private var sheet: Sheet?
    @State private var prompt: ReminderPrompt?
    @State private var errorMessage: String?
    @EnvironmentObject private var services: AppServices

    var body: some View {
        let now = Date()
        SectionPage(section: .diary, title: nil) {
            if query.isEmpty { composer(now) }
        } content: {
            if query.isEmpty {
                if !entries.isEmpty && !reminds && !wasOffered { offer }
                let memories = onThisDay(now)
                if !memories.isEmpty && month == nil {
                    ForEach(memories) { entry in
                        NavigationLink { DiaryEntryView(entry: entry) } label: { MemoryCard(entry: entry, now: now) }.buttonStyle(.press)
                    }
                }
                let week = entries.filter { ($0.date ?? .distantPast) > now.addingTimeInterval(-7 * 86_400) }
                if week.count > 1 && month == nil { Panel("Your last seven days") { WeekLookBack(entries: Array(week)) } }
                if !entries.isEmpty { Panel { DiaryCalendar(entries: Array(entries), selected: $month) } }
            }
            // Only what is on screen is made, however long the diary gets.
            LazyVStack(alignment: .leading, spacing: 18) {
                ForEach(groups, id: \.day) { group in
                    VStack(alignment: .leading, spacing: 14) {
                        SectionTitle(group.day.formatted(.dateTime.weekday(.wide).day().month(.wide).year()))
                        ForEach(group.entries) { row($0).padding(.horizontal, 4) }
                    }
                }
            }
        }
        .searchable(text: $query, prompt: "Search your diary")
        .overlay { if !query.isEmpty && groups.isEmpty { ContentUnavailableView.search(text: query) } }
        .sheet(item: $sheet) { sheet in
            switch sheet {
            case .new(let prompt): DiaryEditorView(entry: nil, prompt: prompt)
            case .edit(let entry): DiaryEditorView(entry: entry)
            }
        }
        .reminderPrompt($prompt) {}
        .errorAlert($errorMessage)
    }

    private func composer(_ now: Date) -> some View {
        let written = entries.first.flatMap(\.date).map { Calendar.current.isDate($0, inSameDayAs: now) } ?? false
        let own = (try? DiaryStore(context: context).today(now)).map(DiaryPrompt.questions)?.first
        let question = own ?? DiaryPrompt.ofTheDay(now)
        return Button { sheet = .new(question) } label: {
            VStack(alignment: .leading, spacing: 20) {
                Text(question).font(.motto(38, relativeTo: .largeTitle)).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 14) {
                    Text(written ? "Add another moment" : "One line is enough").foregroundStyle(Color.secondary)
                    Spacer(minLength: 0)
                    Image(systemName: "photo").font(.title3).foregroundStyle(palette.accent(.diary))
                    Image(systemName: "mic.fill").foregroundStyle(Theme.card).frame(width: 40, height: 40).background(palette.accent(.diary), in: Circle())
                }
                .padding(.leading, 20).padding(.trailing, 7)
                .frame(minHeight: 54)
                .background(Theme.card, in: Capsule())
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 14)
        }
        .buttonStyle(.press)
        .accessibilityIdentifier("diaryComposer")
    }

    private var offer: some View {
        Panel {
            Text("Shall AnoLife ask you one small question each evening? Only on days when you have not added anything yet.")
            HStack(spacing: 10) {
                Button("Yes, at 9 in the evening") {
                    (reminds, wasOffered) = (true, true)
                    services.refresh(reschedulingReminders: true)
                    Task { prompt = await ReminderPrompt.needed() }
                }
                .buttonStyle(.brand)
                Button("No") { wasOffered = true }.frame(minHeight: 44).padding(.horizontal, 12)
            }
        }
    }

    private func row(_ entry: DiaryEntryRecord) -> some View {
        NavigationLink { DiaryEntryView(entry: entry) } label: { DiaryRow(entry: entry).contentShape(Rectangle()) }
            .buttonStyle(.plain)
            .contextMenu {
                Button(entry.isFavourite ? "Not favourite" : "Favourite", systemImage: entry.isFavourite ? "heart.slash" : "heart") {
                    do { try DiaryStore(context: context).toggleFavourite(entry) } catch { errorMessage = error.userMessage }
                }
            }
    }

    private var groups: [(day: Date, entries: [DiaryEntryRecord])] {
        let calendar = Calendar.current
        let shown = entries.filter { entry in
            guard let date = entry.date else { return false }
            if !query.isEmpty { return TextSearch.matches(query, in: [entry.text, entry.prompt, entry.placeName]) }
            return month.map { calendar.isDate(date, equalTo: $0, toGranularity: .day) } ?? true
        }
        return Dictionary(grouping: shown) { calendar.startOfDay(for: $0.date ?? .distantPast) }.map { (day: $0.key, entries: $0.value) }.sorted { $0.day > $1.day }
    }

    private func onThisDay(_ now: Date) -> [DiaryEntryRecord] {
        let calendar = Calendar.current, today = calendar.dateComponents([.month, .day, .year], from: now)
        return entries.filter { entry in
            guard let date = entry.date else { return false }
            let parts = calendar.dateComponents([.month, .day, .year], from: date)
            return parts.month == today.month && parts.day == today.day && parts.year != today.year
        }
    }
}

struct DiaryRow: View {
    @ObservedObject var entry: DiaryEntryRecord

    var body: some View {
        let media = entry.ordered, pictures = media.filter { $0.kind != DiaryMediaKind.audio.rawValue }
        HStack(alignment: .top, spacing: 12) {
            if let mood = DiaryMood(rawValue: entry.mood) { Text(mood.emoji).font(.system(size: 30)).accessibilityLabel(mood.title) }
            VStack(alignment: .leading, spacing: 4) {
                if !entry.text.isEmpty { Text(entry.text).fontWeight(.medium).lineLimit(4).multilineTextAlignment(.leading) }
                HStack(spacing: 6) {
                    Text([entry.date?.formatted(date: .omitted, time: .shortened), entry.hasPlace ? entry.placeName : nil].compactMap { $0 }.joined(separator: ", "))
                        .font(.footnote).foregroundStyle(Color.secondary).lineLimit(1)
                    if entry.isFavourite { Image(systemName: "heart.fill").font(.footnote).foregroundStyle(.pink).accessibilityLabel("Favourite") }
                    if media.contains(where: { $0.kind == DiaryMediaKind.audio.rawValue }) {
                        Image(systemName: "waveform").font(.footnote).foregroundStyle(.tint).accessibilityLabel("Voice note")
                    }
                }
            }
            Spacer(minLength: 0)
            if let first = pictures.first, let name = first.fileName {
                DiaryThumbnail(name: name, kind: DiaryMediaKind(rawValue: first.kind) ?? .photo, side: 72)
                    .frame(width: 72)
                    .overlay(alignment: .bottomTrailing) {
                        if pictures.count > 1 {
                            Text("+\(pictures.count - 1)").font(.caption2.bold()).foregroundStyle(.white).padding(4).background(.black.opacity(0.6), in: Capsule()).padding(4)
                        }
                    }
            }
        }
        .padding(.vertical, 2)
    }
}

/// What happened on this day in another year, over its photo or over a sunset.
private struct MemoryCard: View {
    @ObservedObject var entry: DiaryEntryRecord
    let now: Date

    var body: some View {
        let years = Calendar.current.dateComponents([.year], from: Calendar.current.startOfDay(for: entry.date ?? now), to: now).year ?? 1
        let picture = entry.ordered.first { $0.kind != DiaryMediaKind.audio.rawValue }
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(years <= 1 ? "A year ago today" : "\(years) years ago today")
            ZStack(alignment: .bottomLeading) {
                Sunset()
                if let picture, let name = picture.fileName { DiaryThumbnail(name: name, kind: DiaryMediaKind(rawValue: picture.kind) ?? .photo, side: 176) }
                LinearGradient(colors: [.clear, .black.opacity(0.55)], startPoint: .center, endPoint: .bottom)
                Text(entry.text.isEmpty ? (entry.hasPlace ? entry.placeName : "Look back") : entry.text)
                    .font(.motto(24, relativeTo: .title3)).foregroundStyle(.white).lineLimit(3).multilineTextAlignment(.leading).padding(18)
            }
            .frame(height: 176)
            .clipShape(RoundedRectangle(cornerRadius: 26))
        }
        .accessibilityElement(children: .combine)
    }
}

private struct Sunset: View {
    var body: some View {
        LinearGradient(colors: [Color(rgb: 0xFFB347), Color(rgb: 0xFF5E62)], startPoint: .top, endPoint: .bottom).overlay {
            GeometryReader { area in
                let (w, h) = (area.size.width, area.size.height)
                Circle().fill(Color(rgb: 0xFFF3C4)).frame(width: 60, height: 60).position(x: w * 0.72, y: h * 0.52)
                Path { hill in
                    hill.move(to: CGPoint(x: 0, y: h * 0.74))
                    hill.addQuadCurve(to: CGPoint(x: w * 0.45, y: h * 0.68), control: CGPoint(x: w * 0.22, y: h * 0.5))
                    hill.addQuadCurve(to: CGPoint(x: w, y: h * 0.7), control: CGPoint(x: w * 0.75, y: h * 0.52))
                    hill.addLine(to: CGPoint(x: w, y: h)); hill.addLine(to: CGPoint(x: 0, y: h)); hill.closeSubpath()
                }
                .fill(Color(rgb: 0x5B1A55))
            }
        }
        .accessibilityHidden(true)
    }
}

private struct WeekLookBack: View {
    let entries: [DiaryEntryRecord]

    var body: some View {
        let days = Set(entries.compactMap(\.date).map { Calendar.current.startOfDay(for: $0) }).count
        let pictures = entries.flatMap(\.ordered).filter { $0.kind != DiaryMediaKind.audio.rawValue }.prefix(8)
        VStack(alignment: .leading, spacing: 10) {
            Text("\(entries.count) moments on \(days) \(days == 1 ? "day" : "days")").font(.headline)
            let moods = entries.reversed().compactMap { DiaryMood(rawValue: $0.mood)?.emoji }
            if !moods.isEmpty { Text(moods.joined(separator: " ")).font(.title2) }
            if !pictures.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack { ForEach(Array(pictures)) { item in
                        if let name = item.fileName { DiaryThumbnail(name: name, kind: DiaryMediaKind(rawValue: item.kind) ?? .photo, side: 84).frame(width: 84) }
                    } }
                }
            }
        }
        .padding(.vertical, 4)
    }
}

/// A month with a dot on days that have an entry. Tapping a day shows only that day.
private struct DiaryCalendar: View {
    @Environment(\.palette) private var palette
    let entries: [DiaryEntryRecord]
    @Binding var selected: Date?
    @State private var shown = Date()

    var body: some View {
        let calendar = Calendar.current
        let written = Set(entries.compactMap(\.date).map { calendar.startOfDay(for: $0) })
        VStack(spacing: 10) {
            HStack {
                Button("Previous month", systemImage: "chevron.left") { move(-1) }
                Spacer()
                Text(shown, format: .dateTime.month(.wide).year()).font(.headline)
                Spacer()
                Button("Next month", systemImage: "chevron.right") { move(1) }.disabled(calendar.isDate(shown, equalTo: Date(), toGranularity: .month))
            }
            .labelStyle(.iconOnly).buttonStyle(.borderless)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 7), spacing: 6) {
                ForEach(Array(days(calendar).enumerated()), id: \.offset) { _, day in
                    if let day {
                        let hasEntry = written.contains(day), isSelected = selected == day
                        Button { selected = isSelected ? nil : day } label: {
                            Text(day, format: .dateTime.day())
                                .font(.subheadline.weight(hasEntry ? .bold : .regular))
                                .foregroundStyle(hasEntry ? Theme.card : Color.secondary)
                                .frame(maxWidth: .infinity, minHeight: 34)
                                .background(isSelected ? AnyShapeStyle(Theme.highlight) : hasEntry ? AnyShapeStyle(palette.accent(.diary)) : AnyShapeStyle(.clear), in: Circle())
                        }
                        .buttonStyle(.plain)
                        .disabled(!hasEntry)
                    } else {
                        Color.clear.frame(height: 34)
                    }
                }
            }
            if selected != nil { Button("Show every day") { selected = nil }.font(.footnote).buttonStyle(.borderless) }
        }
        .padding(.vertical, 4)
    }

    private func move(_ months: Int) {
        shown = Calendar.current.date(byAdding: .month, value: months, to: shown) ?? shown
        selected = nil
    }

    /// Empty places come first, so that the month begins under its weekday.
    private func days(_ calendar: Calendar) -> [Date?] {
        guard let month = calendar.dateInterval(of: .month, for: shown), let count = calendar.range(of: .day, in: .month, for: shown)?.count else { return [] }
        let empty = (calendar.component(.weekday, from: month.start) - calendar.firstWeekday + 7) % 7
        return Array(repeating: nil, count: empty) + (0..<count).map { calendar.date(byAdding: .day, value: $0, to: month.start) }
    }
}

struct DiaryEntryView: View {
    @Environment(\.palette) private var palette
    @ObservedObject var entry: DiaryEntryRecord

    @Environment(\.managedObjectContext) private var context
    @Environment(\.dismiss) private var dismiss
    @StateObject private var player = VoicePlayer()
    @State private var viewing: DiaryAttachment?
    @State private var isEditing = false
    @State private var isDeleting = false
    @State private var errorMessage: String?

    var body: some View {
        if entry.isDeleted || entry.managedObjectContext == nil {
            ContentUnavailableView("This entry was deleted", systemImage: "book.closed")
        } else {
            content
        }
    }

    private var content: some View {
        let draft = DiaryStore.draft(of: entry)
        return ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    if let mood = draft.mood { Text(mood.emoji).font(.largeTitle).accessibilityLabel(mood.title) }
                    VStack(alignment: .leading) {
                        Text(draft.date, format: .dateTime.weekday(.wide).day().month(.wide).year()).font(.headline)
                        Text(draft.date, format: .dateTime.hour().minute()).font(.footnote).foregroundStyle(Color.secondary)
                    }
                }
                if !draft.prompt.isEmpty { Text(draft.prompt).font(.motto(26, relativeTo: .title2)).foregroundStyle(.tint) }
                if !draft.text.isEmpty { Text(draft.text).font(.title3).textSelection(.enabled) }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 8)], spacing: 8) {
                    ForEach(draft.media.filter { $0.kind != .audio }) { item in
                        Button { viewing = item } label: { DiaryThumbnail(name: item.fileName, kind: item.kind, side: 160) }.buttonStyle(.plain)
                    }
                }
                ForEach(draft.media.filter { $0.kind == .audio }) { VoiceNoteRow(name: $0.fileName, duration: $0.duration, player: player, files: DiaryFiles()) }
                if let place = draft.place {
                    Button {
                        if let url = URL(string: "https://maps.apple.com/?ll=\(place.latitude),\(place.longitude)") { UIApplication.shared.open(url) }
                    } label: { Label(place.name, systemImage: "mappin.circle.fill") }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
        }
        .background(palette.page(.diary))
        .tint(palette.accent(.diary))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            Button(entry.isFavourite ? "Not favourite" : "Favourite", systemImage: entry.isFavourite ? "heart.fill" : "heart") {
                perform { try $0.toggleFavourite(entry) }
            }
            Menu("More", systemImage: "ellipsis.circle") {
                Button("Edit", systemImage: "pencil") { isEditing = true }
                Button("Delete", systemImage: "trash", role: .destructive) { isDeleting = true }
            }
        }
        .confirmationDialog("Delete this entry with its photos and voice notes?", isPresented: $isDeleting, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                perform { try $0.delete(entry) }
                dismiss()
            }
        }
        .sheet(isPresented: $isEditing) { DiaryEditorView(entry: entry) }
        .sheet(item: $viewing) { DiaryMediaViewer(item: $0) }
        .onDisappear { player.stop() }
        .errorAlert($errorMessage)
    }

    private func perform(_ action: (DiaryStore) throws -> Void) {
        do { try action(DiaryStore(context: context)) } catch { errorMessage = error.userMessage }
    }
}

struct DiarySettingsView: View {
    @EnvironmentObject private var services: AppServices
    @Environment(\.managedObjectContext) private var context
    @AppStorage(SettingsKey.diaryLocked) private var isLocked = true
    @AppStorage(SettingsKey.diaryReminder) private var reminds = false
    @AppStorage(SettingsKey.diaryReminderTime) private var time = SettingsKey.defaultDiaryReminderTime
    @State private var prompt: ReminderPrompt?
    @State private var size: Int64 = 0

    var body: some View {
        BrandForm {
            Section {
                Toggle("Lock with Face ID or passcode", isOn: $isLocked)
            } footer: {
                Text("The diary closes again whenever you leave AnoLife. It needs a passcode on your iPhone.")
            }
            Section {
                Toggle("One question each evening", isOn: $reminds)
                if reminds {
                    DatePicker("Time", selection: Binding(get: {
                        Calendar.current.date(bySettingHour: time / 60, minute: time % 60, second: 0, of: Date()) ?? Date()
                    }, set: { new in
                        let parts = Calendar.current.dateComponents([.hour, .minute], from: new)
                        time = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
                    }), displayedComponents: .hourAndMinute)
                }
            } footer: {
                Text("Not on days when you already added something.")
            }
            Section {
                LabeledContent("Photos, videos and voice notes") { Text(size, format: .byteCount(style: .file)) }
                NavigationLink("Back them up") { MediaBackupView() }
            } footer: {
                Text("Your words are part of the normal backup. Photos, videos and voice notes have a backup of their own.")
            }
        }
        .navigationTitle("Diary settings")
        .onChange(of: time) { services.refresh() }
        .onChange(of: reminds) {
            services.refresh(reschedulingReminders: true)
            if reminds { Task { prompt = await ReminderPrompt.needed() } }
        }
        .reminderPrompt($prompt) {}
        .task {
            let names = ((try? context.fetch(DiaryMediaRecord.fetchRequest())) ?? []).compactMap(\.fileName)
            size = await Task.detached { DiaryFiles().size(names) }.value
        }
    }
}

/// On Home. What was written stays behind the lock; only whether there is an entry is shown.
struct DiaryCard: View {
    let now: Date
    @Environment(\.managedObjectContext) private var context
    @FetchRequest(sortDescriptors: [SortDescriptor(\.date, order: .reverse)]) private var entries: FetchedResults<DiaryEntryRecord>
    @State private var isWriting = false

    var body: some View {
        let calendar = Calendar.current
        let days = Set(entries.prefix(60).compactMap(\.date).map { calendar.startOfDay(for: $0) })
        let week = (-6...0).compactMap { calendar.date(byAdding: .day, value: $0, to: calendar.startOfDay(for: now)) }
        let question = (try? DiaryStore(context: context).today(now)).map(DiaryPrompt.questions)?.first ?? DiaryPrompt.ofTheDay(now)
        Card(title: DashboardSection.diary.title, systemImage: "book.closed", section: .diary) {
            Text(question).font(.motto(23, relativeTo: .title3))
            HStack(spacing: 6) {
                ForEach(week, id: \.self) { day in
                    Circle().fill(days.contains(day) ? AnyShapeStyle(.tint) : AnyShapeStyle(Color.secondary.opacity(0.2))).frame(width: 10, height: 10)
                }
            }
            .accessibilityElement()
            .accessibilityLabel("Entries on \(week.filter(days.contains).count) of the last 7 days")
            HStack {
                Button("Write one line", systemImage: "square.and.pencil") { isWriting = true }.buttonStyle(.brand)
                Spacer()
                NavigationLink("Open AnoDiary") { DiaryView() }
            }
        }
        .sheet(isPresented: $isWriting) { DiaryEditorView(entry: nil, prompt: question) }
    }
}
