import AnoCore
import SwiftUI

extension Error {
    var mindMessage: String {
        switch self {
        case let error as MindStore.MindError:
            switch error {
            case .attachmentTooLarge: "A file can be up to 10 MB."
            case .attachmentsFull: "All attachments together can be up to 50 MB, so that they fit in your backups."
            case .emptyCard: "Fill in both sides of the card."
            }
        case let error as QuizQuestionDraft.ValidationError:
            switch error {
            case .incomplete: "Every question needs a text, the right answer and at least one wrong answer."
            case .repeatedAnswer: "The answers to a question must all be different."
            }
        default: userMessage
        }
    }
}

struct MindView: View {
    @Environment(\.colorScheme) private var colorScheme
    @State private var isWriting = false
    @Environment(\.palette) private var palette
    @FetchRequest(sortDescriptors: []) private var cards: FetchedResults<CardRecord>
    @FetchRequest(sortDescriptors: []) private var sessions: FetchedResults<SessionRecord>
    @FetchRequest(sortDescriptors: []) private var reviews: FetchedResults<ReviewRecord>
    @FetchRequest(sortDescriptors: []) private var attempts: FetchedResults<AttemptRecord>
    @FetchRequest(sortDescriptors: []) private var notes: FetchedResults<NoteRecord>
    @FetchRequest(sortDescriptors: []) private var quizzes: FetchedResults<QuizRecord>

    var body: some View {
        let overview = LearningOverview(cards: Array(cards), sessions: Array(sessions), reviews: Array(reviews),
                                        attempts: Array(attempts), notes: Array(notes), quizzes: Array(quizzes), now: Date())
        SectionPage(section: .mind, title: "AnoMind") {
            header(overview)
        } content: {
            HStack(spacing: 10) {
                VStack(alignment: .leading) {
                    Text("\(overview.streak)").font(.brand(40, relativeTo: .largeTitle)).tracking(-2)
                    Spacer(minLength: 0)
                    Text(overview.streak == 1 ? "day in a row" : "days in a row").font(.subheadline.weight(.semibold))
                }
                .foregroundStyle(.white)
                .tile(Color(rgb: colorScheme == .dark ? 0x2E2590 : Palette.navy))
                .accessibilityElement(children: .combine)
                Button { isWriting = true } label: {
                    VStack(alignment: .leading) {
                        Image(systemName: "note.text").font(.system(size: 26, weight: .medium)).accessibilityHidden(true)
                        Spacer(minLength: 0)
                        Text("Write a note").font(.subheadline.weight(.bold))
                    }
                    .foregroundStyle(Color(rgb: Palette.navy))
                    .tile(Color(rgb: palette.gold))
                }
                .buttonStyle(.press)
            }
            Panel("Daily challenge") {
                if let challenge = overview.challenge {
                    NavigationLink { destination(challenge) } label: {
                        HStack {
                            Text(challenge.prompt).multilineTextAlignment(.leading)
                            Spacer(minLength: 8)
                            Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(.tint).accessibilityHidden(true)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                } else {
                    Text("Add something from Discover, or write a note, and a small challenge will appear here every day.")
                        .foregroundStyle(Color.secondary)
                }
            }
            TileGrid {
                LinkTile(title: "Diary", symbol: "book.closed") { DiaryView() }
                LinkTile(title: "Books", symbol: "book") { ShelfView() }
                LinkTile(title: "Notes", symbol: "note.text") { NoteListView() }
                LinkTile(title: "Flashcards", symbol: "rectangle.on.rectangle") { CardListView() }
                LinkTile(title: "Discover", symbol: "sparkle.magnifyingglass") { DiscoverView() }
                LinkTile(title: "Subjects", symbol: "books.vertical") { SubjectListView() }
                LinkTile(title: "Quizzes", symbol: "questionmark.circle") { QuizListView() }
            }
            if !notes.isEmpty {
                VStack(alignment: .leading, spacing: 0) {
                    SectionTitle("Notes").padding(.bottom, 4).padding(.leading, -4)
                    ForEach(notes.sorted { ($0.updatedAt ?? .distantPast) > ($1.updatedAt ?? .distantPast) }.prefix(3)) { note in
                        NavigationLink { NoteDetailView(note: note) } label: {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(note.title).fontWeight(.semibold).lineLimit(1)
                                Text([note.category.isEmpty ? nil : note.category, note.updatedAt?.formatted(.relative(presentation: .named))].compactMap { $0 }.joined(separator: ", "))
                                    .font(.footnote).foregroundStyle(Color.secondary).lineLimit(1)
                            }
                            .padding(.vertical, 10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        Divider()
                    }
                }
                .padding(.horizontal, 4)
            }
        }
        .sheet(isPresented: $isWriting) { NoteEditorView(note: nil) }
    }

    /// The next card, lying on a stack.
    private func header(_ overview: LearningOverview) -> some View {
        let next = cards.filter { $0.isDue(on: Date()) }.min { ($0.dueAt ?? .distantPast) < ($1.dueAt ?? .distantPast) }
        return VStack(spacing: 22) {
            NavigationLink {
                if overview.dueCount > 0 { ReviewView() } else { CardListView() }
            } label: {
                VStack(alignment: .leading, spacing: 12) {
                    Text(next?.front ?? (cards.isEmpty ? "Your first card is waiting" : "All done for now")).font(.brand(20, relativeTo: .title2)).lineLimit(5).minimumScaleFactor(0.7)
                    Spacer(minLength: 0)
                    HStack {
                        Text(next == nil ? "" : next?.subject?.title ?? "").lineLimit(1)
                        Spacer(minLength: 8)
                        Text(next == nil ? "Open flashcards" : "Turn over")
                    }
                    .font(.subheadline.weight(.semibold)).foregroundStyle(palette.accent(.mind))
                }
                .multilineTextAlignment(.leading)
                .foregroundStyle(Color.primary)
                .padding(24)
                .frame(maxWidth: .infinity, minHeight: 190, alignment: .topLeading)
                .background(Theme.card, in: RoundedRectangle(cornerRadius: 26))
                .background { RoundedRectangle(cornerRadius: 26).fill(Color(rgb: palette.diary[1])).rotationEffect(.degrees(4)) }
                .background { RoundedRectangle(cornerRadius: 26).fill(Color(rgb: palette.gold)).rotationEffect(.degrees(-6)) }
                .contentShape(Rectangle())
            }
            .buttonStyle(.press)
            .accessibilityLabel(overview.dueCount > 0 ? "\(overview.dueCount) due. Review flashcards" : "Open flashcards")
            .padding(.horizontal, 28)
            Group {
                if overview.dueCount > 0 {
                    Text("\(overview.dueCount) \(overview.dueCount == 1 ? "card" : "cards") today")
                } else if let date = overview.nextDue {
                    Text("Next cards \(date.formatted(.dateTime.weekday(.wide).day().month()))")
                } else {
                    Text("Make a card, or add a pack from Discover")
                }
            }
            .font(.subheadline.weight(.semibold))
            .frame(maxWidth: .infinity)
        }
        .padding(.top, 22)
        .padding(.bottom, 10)
    }

    @ViewBuilder
    private func destination(_ challenge: DailyChallenge) -> some View {
        let id = challenge.candidate.id
        switch challenge.candidate.kind {
        case .card:
            if let card = cards.first(where: { $0.id == id }) { ReviewView(only: card) }
        case .note:
            if let note = notes.first(where: { $0.id == id }) { NoteDetailView(note: note, startsHidden: true) }
        case .quiz:
            if let quiz = quizzes.first(where: { $0.id == id }) { QuizDetailView(quiz: quiz) }
        }
    }
}

struct SubjectPicker: View {
    @Binding var subject: SubjectRecord?
    @FetchRequest(sortDescriptors: [SortDescriptor(\.title)]) private var subjects: FetchedResults<SubjectRecord>

    var body: some View {
        Picker("Subject", selection: $subject) {
            Text("None").tag(SubjectRecord?.none)
            ForEach(subjects) { Text($0.title).tag(Optional($0)) }
        }
    }
}

private extension View {
    func tile(_ color: Color) -> some View {
        padding(16).frame(maxWidth: .infinity, minHeight: 122, maxHeight: 122, alignment: .topLeading).background(color, in: RoundedRectangle(cornerRadius: 22))
    }
}
