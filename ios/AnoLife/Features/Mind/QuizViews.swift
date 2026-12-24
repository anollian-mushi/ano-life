import AnoCore
import SwiftUI

struct QuizListView: View {
    @Environment(\.managedObjectContext) private var context
    @FetchRequest(sortDescriptors: [SortDescriptor(\.title)], animation: .snappy) private var quizzes: FetchedResults<QuizRecord>
    @State private var isAdding = false
    @State private var errorMessage: String?

    var body: some View {
        BrandList {
            ForEach(quizzes) { quiz in
                NavigationLink { QuizDetailView(quiz: quiz) } label: {
                    LabeledContent(quiz.title, value: quiz.history.first.map { "\($0.correct) of \($0.total)" } ?? "New")
                }
                .swipeActions {
                    Button("Delete", systemImage: "trash", role: .destructive) {
                        do { try MindStore(context: context).delete(quiz) } catch { errorMessage = error.mindMessage }
                    }
                }
            }
        }
        .overlay {
            if quizzes.isEmpty {
                ContentUnavailableView("No quizzes yet", systemImage: "questionmark.circle", description: Text("Tap + to write one."))
            }
        }
        .navigationTitle("Quizzes")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { Button("Add quiz", systemImage: "plus") { isAdding = true } }
        .sheet(isPresented: $isAdding) { QuizEditorView(quiz: nil) }
        .errorAlert($errorMessage)
    }
}

struct QuizDetailView: View {
    @ObservedObject var quiz: QuizRecord
    @State private var isEditing = false
    @State private var isPlaying = false

    var body: some View {
        if quiz.isDeleted || quiz.managedObjectContext == nil {
            ContentUnavailableView("This quiz was deleted", systemImage: "questionmark.circle")
        } else {
            BrandList {
                Section {
                    LabeledContent("Questions", value: "\(quiz.questions?.count ?? 0)")
                    Button("Start", systemImage: "play.fill") { isPlaying = true }.disabled(quiz.questions?.isEmpty ?? true)
                }
                Section("Results") {
                    ForEach(quiz.history) { attempt in
                        LabeledContent(attempt.date?.formatted(date: .abbreviated, time: .shortened) ?? "", value: "\(attempt.correct) of \(attempt.total)")
                    }
                    if quiz.history.isEmpty { Text("Not taken yet").foregroundStyle(Color.secondary) }
                }
            }
            .navigationTitle(quiz.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Edit") { isEditing = true } }
            .sheet(isPresented: $isEditing) { QuizEditorView(quiz: quiz) }
            .sheet(isPresented: $isPlaying) { QuizPlayView(quiz: quiz) }
        }
    }
}

private struct QuizPlayView: View {
    private struct Question {
        let prompt: String
        let answer: String
        let options: [String]
    }

    let quiz: QuizRecord

    @Environment(\.managedObjectContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var questions: [Question] = []
    @State private var index = 0
    @State private var chosen: String?
    @State private var correct = 0
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            BrandList {
                if questions.indices.contains(index) {
                    let question = questions[index]
                    Section("Question \(index + 1) of \(questions.count)") { Text(question.prompt).font(.title3.bold()) }
                    Section {
                        ForEach(question.options, id: \.self) { option in
                            Button { choose(option, question) } label: {
                                HStack {
                                    Text(option).foregroundStyle(Color.primary)
                                    Spacer()
                                    mark(option, question)
                                }
                                .contentShape(Rectangle())
                            }
                            .disabled(chosen != nil)
                        }
                    }
                    if chosen != nil { Button(index + 1 < questions.count ? "Next question" : "See result", action: next).bold() }
                } else if !questions.isEmpty {
                    ContentUnavailableView("\(correct) of \(questions.count) right", systemImage: "checkmark.seal")
                }
            }
            .navigationTitle(quiz.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Close") { dismiss() } }
            .errorAlert($errorMessage)
        }
        .onAppear {
            guard questions.isEmpty else { return }
            questions = quiz.orderedQuestions.map {
                Question(prompt: $0.prompt, answer: $0.answer, options: ([$0.answer] + $0.wrongOptions).shuffled())
            }
        }
    }

    @ViewBuilder
    private func mark(_ option: String, _ question: Question) -> some View {
        if chosen != nil, option == question.answer {
            Image(systemName: "checkmark.circle.fill").foregroundStyle(.green).accessibilityLabel("Right answer")
        } else if option == chosen {
            Image(systemName: "xmark.circle.fill").foregroundStyle(.red).accessibilityLabel("Your answer, wrong")
        }
    }

    private func choose(_ option: String, _ question: Question) {
        chosen = option
        if option == question.answer { correct += 1 }
    }

    private func next() {
        chosen = nil
        index += 1
        guard index == questions.count else { return }
        do {
            try MindStore(context: context).addAttempt(to: quiz, correct: correct, total: questions.count)
        } catch {
            errorMessage = error.mindMessage
        }
    }
}

private struct QuizEditorView: View {
    /// Identified, so that removing one never leaves a field pointing at nothing.
    private struct Item: Identifiable {
        let id = UUID()
        var draft = QuizQuestionDraft()
    }

    let quiz: QuizRecord?

    @Environment(\.managedObjectContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var title: String
    @State private var subject: SubjectRecord?
    @State private var questions: [Item]
    @State private var errorMessage: String?

    init(quiz: QuizRecord?) {
        self.quiz = quiz
        _title = State(initialValue: quiz?.title ?? "")
        _subject = State(initialValue: quiz?.subject)
        let existing = quiz?.orderedQuestions.map { question in
            QuizQuestionDraft(prompt: question.prompt, answer: question.answer,
                              wrongAnswers: question.wrongOptions + Array(repeating: "", count: max(0, 3 - question.wrongOptions.count)))
        } ?? []
        _questions = State(initialValue: existing.isEmpty ? [Item()] : existing.map { Item(draft: $0) })
    }

    var body: some View {
        NavigationStack {
            BrandForm {
                Section {
                    TextField("Quiz title", text: $title)
                    SubjectPicker(subject: $subject)
                }
                ForEach($questions) { $item in
                    Section("Question \((questions.firstIndex { $0.id == item.id } ?? 0) + 1)") {
                        TextField("Question", text: $item.draft.prompt, axis: .vertical)
                        TextField("Right answer", text: $item.draft.answer)
                        ForEach(item.draft.wrongAnswers.indices, id: \.self) { wrong in
                            TextField("Wrong answer \(wrong + 1)", text: $item.draft.wrongAnswers[wrong])
                        }
                    }
                }
                Section {
                    Button("Add question", systemImage: "plus") { questions.append(Item()) }
                    if questions.count > 1 {
                        Button("Remove last question", systemImage: "minus", role: .destructive) { questions.removeLast() }
                    }
                }
            }
            .navigationTitle(quiz == nil ? "New quiz" : "Edit quiz")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        do {
                            try MindStore(context: context).save(quiz, title: title, subject: subject, questions: questions.map(\.draft))
                            dismiss()
                        } catch {
                            errorMessage = error.mindMessage
                        }
                    }
                    .disabled(title.isEmpty)
                }
            }
            .errorAlert($errorMessage)
        }
        .interactiveDismissDisabled()
    }
}
