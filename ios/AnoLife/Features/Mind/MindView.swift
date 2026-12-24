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
    @FetchRequest(sortDescriptors: []) private var cards: FetchedResults<CardRecord>
    @FetchRequest(sortDescriptors: []) private var sessions: FetchedResults<SessionRecord>
    @FetchRequest(sortDescriptors: []) private var reviews: FetchedResults<ReviewRecord>
    @FetchRequest(sortDescriptors: []) private var attempts: FetchedResults<AttemptRecord>
    @FetchRequest(sortDescriptors: []) private var notes: FetchedResults<NoteRecord>
    @FetchRequest(sortDescriptors: []) private var quizzes: FetchedResults<QuizRecord>

    var body: some View {
        let overview = LearningOverview(cards: Array(cards), sessions: Array(sessions), reviews: Array(reviews),
                                        attempts: Array(attempts), notes: Array(notes), quizzes: Array(quizzes), now: Date())
        List {
            Section("Today") {
                if overview.dueCount > 0 {
                    NavigationLink { ReviewView() } label: {
                        LabeledContent("Review flashcards", value: "\(overview.dueCount) due")
                    }
                } else {
                    LabeledContent("Flashcards") {
                        if let next = overview.nextDue {
                            Text("Next \(next.formatted(date: .abbreviated, time: .omitted))")
                        } else {
                            Text(cards.isEmpty ? "None yet" : "Nothing due")
                        }
                    }
                }
                LabeledContent("Learning streak", value: "\(overview.streak) \(overview.streak == 1 ? "day" : "days")")
                LabeledContent("Studied this week", value: PlanView.duration(Double(overview.minutesThisWeek) * 60))
            }
            Section("Daily challenge") {
                if let challenge = overview.challenge {
                    NavigationLink { destination(challenge) } label: { Text(challenge.prompt) }
                } else {
                    Text("Add something from Discover, or write a note, and a small challenge will appear here every day.")
                        .foregroundStyle(Color.secondary)
                }
            }
            Section {
                NavigationLink { DiscoverView() } label: { Label("Discover", systemImage: "sparkle.magnifyingglass") }
                NavigationLink { DiaryView() } label: { Label("Diary", systemImage: "book.closed") }
                NavigationLink { NoteListView() } label: { Label("Notes", systemImage: "note.text") }
                NavigationLink { CardListView() } label: { Label("Flashcards", systemImage: "rectangle.on.rectangle") }
                NavigationLink { SubjectListView() } label: { Label("Subjects", systemImage: "books.vertical") }
                NavigationLink { QuizListView() } label: { Label("Quizzes", systemImage: "questionmark.circle") }
            }
        }
        .navigationTitle("AnoMind")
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
