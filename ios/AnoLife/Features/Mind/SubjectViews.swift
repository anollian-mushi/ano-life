import AnoCore
import SwiftUI

struct SubjectListView: View {
    @Environment(\.managedObjectContext) private var context
    @FetchRequest(sortDescriptors: [SortDescriptor(\.title)], animation: .snappy) private var subjects: FetchedResults<SubjectRecord>
    @State private var isAdding = false
    @State private var errorMessage: String?

    var body: some View {
        BrandList {
            ForEach(subjects) { subject in
                NavigationLink { SubjectDetailView(subject: subject) } label: {
                    VStack(alignment: .leading, spacing: 6) {
                        LabeledContent(subject.title, value: PlanView.duration(Double(subject.minutes) * 60))
                        if !(subject.objectives ?? []).isEmpty { ProgressView(value: subject.progress).tint(Theme.highlight) }
                    }
                }
                .swipeActions {
                    Button("Delete", systemImage: "trash", role: .destructive) {
                        do { try MindStore(context: context).delete(subject) } catch { errorMessage = error.mindMessage }
                    }
                }
            }
        }
        .overlay {
            if subjects.isEmpty {
                ContentUnavailableView("No subjects yet", systemImage: "books.vertical", description: Text("Tap + to add what you are learning."))
            }
        }
        .navigationTitle("Subjects")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { Button("Add subject", systemImage: "plus") { isAdding = true } }
        .sheet(isPresented: $isAdding) { SubjectEditorView(subject: nil) }
        .errorAlert($errorMessage)
    }
}

private struct SubjectEditorView: View {
    let subject: SubjectRecord?

    @Environment(\.managedObjectContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var title: String
    @State private var notes: String
    @State private var errorMessage: String?

    init(subject: SubjectRecord?) {
        self.subject = subject
        _title = State(initialValue: subject?.title ?? "")
        _notes = State(initialValue: subject?.notes ?? "")
    }

    var body: some View {
        NavigationStack {
            BrandForm {
                TextField("Subject", text: $title)
                TextField("What do you want to be able to do?", text: $notes, axis: .vertical).lineLimit(2...6)
            }
            .navigationTitle(subject == nil ? "New subject" : "Edit subject")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        do {
                            try MindStore(context: context).save(subject, title: title, notes: notes)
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
    }
}

struct SubjectDetailView: View {
    @ObservedObject var subject: SubjectRecord

    @Environment(\.managedObjectContext) private var context
    /// Kept outside the page, so the timer goes on when the app is closed.
    @AppStorage(SettingsKey.sessionSubject) private var runningSubject = ""
    @AppStorage(SettingsKey.sessionStart) private var runningSince = 0.0
    @State private var newObjective = ""
    @State private var minutes = 30
    @State private var isEditing = false
    @State private var isAddingNote = false
    @State private var isAddingCard = false
    @State private var errorMessage: String?

    var body: some View {
        if subject.isDeleted || subject.managedObjectContext == nil {
            ContentUnavailableView("This subject was deleted", systemImage: "books.vertical")
        } else {
            content
        }
    }

    private var content: some View {
        BrandList {
            if !subject.notes.isEmpty { Text(subject.notes) }
            Section("Study time") {
                LabeledContent("Total", value: PlanView.duration(Double(subject.minutes) * 60))
                if runningSubject == subject.id?.uuidString {
                    let start = Date(timeIntervalSinceReferenceDate: runningSince)
                    HStack {
                        Text(start, style: .timer).font(.title2.bold()).monospacedDigit()
                        Spacer()
                        Button("Discard", role: .destructive) { runningSubject = "" }
                        Button("Finish") {
                            perform {
                                try $0.addSession(to: subject, startedAt: start, minutes: Int(Date().timeIntervalSince(start) / 60))
                                runningSubject = ""
                            }
                        }
                        .bold()
                    }
                    .buttonStyle(.borderless)
                } else if runningSubject.isEmpty {
                    Button("Start studying", systemImage: "play.fill") {
                        runningSince = Date().timeIntervalSinceReferenceDate
                        runningSubject = subject.id?.uuidString ?? ""
                    }
                } else {
                    Text("A session is running for another subject.").foregroundStyle(Color.secondary)
                    Button("Discard that session", role: .destructive) { runningSubject = "" }
                }
                Stepper("\(minutes) minutes", value: $minutes, in: 5...600, step: 5)
                Button("Add these minutes to today") {
                    perform { try $0.addSession(to: subject, startedAt: Date(), minutes: minutes) }
                }
            }
            Section("Objectives") {
                ForEach(subject.orderedObjectives) { objective in
                    HStack(spacing: 0) {
                        TickButton(title: objective.title, isCompleted: objective.completedAt != nil) { perform { try $0.toggle(objective) } }
                        Text(objective.title)
                            .strikethrough(objective.completedAt != nil)
                            .foregroundStyle(objective.completedAt != nil ? Color.secondary : Color.primary)
                    }
                    .listRowInsets(EdgeInsets(top: 4, leading: 4, bottom: 4, trailing: 16))
                    .swipeActions {
                        Button("Delete", systemImage: "trash", role: .destructive) { perform { try $0.delete(objective) } }
                    }
                }
                HStack {
                    TextField("New objective", text: $newObjective).onSubmit(addObjective)
                    Button("Add", action: addObjective).disabled(newObjective.isEmpty)
                }
            }
            Section("Material") {
                ForEach((subject.notesList ?? []).sorted { $0.title < $1.title }) { note in
                    NavigationLink { NoteDetailView(note: note) } label: { Label(note.title, systemImage: "note.text") }
                }
                ForEach((subject.quizzes ?? []).sorted { $0.title < $1.title }) { quiz in
                    NavigationLink { QuizDetailView(quiz: quiz) } label: { Label(quiz.title, systemImage: "questionmark.circle") }
                }
                LabeledContent("Flashcards", value: "\(subject.cards?.count ?? 0)")
                Button("Add note", systemImage: "note.text.badge.plus") { isAddingNote = true }
                Button("Add flashcard", systemImage: "rectangle.badge.plus") { isAddingCard = true }
            }
            if !subject.history.isEmpty {
                Section("Sessions") {
                    ForEach(subject.history.prefix(20)) { session in
                        LabeledContent(session.startedAt?.formatted(date: .abbreviated, time: .shortened) ?? "",
                                       value: PlanView.duration(Double(session.minutes) * 60))
                            .swipeActions {
                                Button("Delete", systemImage: "trash", role: .destructive) { perform { try $0.delete(session) } }
                            }
                    }
                }
            }
        }
        .navigationTitle(subject.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { Button("Edit") { isEditing = true } }
        .sheet(isPresented: $isEditing) { SubjectEditorView(subject: subject) }
        .sheet(isPresented: $isAddingNote) { NoteEditorView(note: nil, subject: subject) }
        .sheet(isPresented: $isAddingCard) { CardEditorView(card: nil, subject: subject) }
        .errorAlert($errorMessage)
    }

    private func addObjective() {
        perform {
            try $0.addObjective(newObjective, to: subject)
            newObjective = ""
        }
    }

    private func perform(_ action: (MindStore) throws -> Void) {
        do { try action(MindStore(context: context)) } catch { errorMessage = error.mindMessage }
    }
}
