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
        SectionPage(section: .mind) {
            header(overview)
        } content: {
            TileGrid {
                figure("\(overview.streak)", overview.streak == 1 ? "day of learning in a row" : "days of learning in a row")
                figure(PlanView.duration(Double(overview.minutesThisWeek) * 60), "studied this week")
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
                LinkTile(title: "Notes", symbol: "note.text") { NoteListView() }
                LinkTile(title: "Flashcards", symbol: "rectangle.on.rectangle") { CardListView() }
                LinkTile(title: "Discover", symbol: "sparkle.magnifyingglass") { DiscoverView() }
                LinkTile(title: "Subjects", symbol: "books.vertical") { SubjectListView() }
                LinkTile(title: "Quizzes", symbol: "questionmark.circle") { QuizListView() }
            }
        }
        .navigationTitle("AnoMind")
    }

    /// The cards that are due, lying on a stack.
    private func header(_ overview: LearningOverview) -> some View {
        NavigationLink {
            if overview.dueCount > 0 { ReviewView() } else { CardListView() }
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                if overview.dueCount > 0 {
                    Text("\(overview.dueCount) due").font(.brand(34, relativeTo: .largeTitle))
                    Text("Review flashcards").font(.headline)
                } else {
                    Text(cards.isEmpty ? "No cards yet" : "All done").font(.brand(24, relativeTo: .title))
                    if let next = overview.nextDue {
                        Text("Next cards \(next.formatted(date: .abbreviated, time: .omitted))").font(.subheadline)
                    } else {
                        Text("Make your first flashcard, or add a pack from Discover.").font(.subheadline)
                    }
                }
            }
            .multilineTextAlignment(.leading)
            .foregroundStyle(Color(rgb: Palette.navy))
            .padding(24)
            .frame(maxWidth: .infinity, minHeight: 168, alignment: .leading)
            .background(.white, in: RoundedRectangle(cornerRadius: 26))
            .background { RoundedRectangle(cornerRadius: 26).fill(Color(rgb: palette.diary[1])).rotationEffect(.degrees(4)) }
            .background { RoundedRectangle(cornerRadius: 26).fill(Color(rgb: palette.gold)).rotationEffect(.degrees(-6)) }
            .padding(.horizontal, 26)
            .padding(.vertical, 28)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func figure(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(value).font(.brand(26, relativeTo: .title)).foregroundStyle(.tint).lineLimit(1).minimumScaleFactor(0.5)
            Text(label).font(.footnote.weight(.semibold)).foregroundStyle(Color.secondary)
        }
        .frame(maxWidth: .infinity, minHeight: 74, alignment: .leading)
        .padding(14)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: Theme.cornerRadius))
        .accessibilityElement(children: .combine)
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
