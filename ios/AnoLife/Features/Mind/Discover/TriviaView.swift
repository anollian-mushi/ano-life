import AnoCore
import SwiftUI

struct TriviaView: View {
    private static let topics: [(id: Int?, name: String)] = [
        (nil, "Everything"), (9, "General knowledge"), (23, "History"), (22, "Geography"), (17, "Science and nature"), (18, "Computers"),
        (19, "Mathematics"), (24, "Politics"), (20, "Mythology"), (25, "Art"), (10, "Books"), (11, "Film"), (12, "Music"), (21, "Sports"), (27, "Animals"),
    ]
    /// Unused questions, for when there is no internet.
    private static let offline = OfflineCopy<[TriviaResponse.Question]>(name: "trivia")

    @Environment(\.managedObjectContext) private var context
    @AppStorage("triviaTopic") private var topic = 0
    @State private var questions: [TriviaResponse.Question] = []
    @State private var options: [String] = []
    @State private var index = 0
    @State private var chosen: String?
    @State private var correct = 0
    @State private var missed: [TriviaResponse.Question] = []
    @State private var isLoading = false
    @State private var isOffline = false
    @State private var savedCards: Int?
    @State private var errorMessage: String?

    var body: some View {
        BrandList {
            if questions.isEmpty {
                start
            } else if index < questions.count {
                question(questions[index])
            } else {
                result
            }
        }
        .navigationTitle("Trivia")
        .navigationBarTitleDisplayMode(.inline)
        .alert("Trivia", isPresented: $errorMessage.isPresent()) { Button("OK") {} } message: { Text(errorMessage ?? "") }
    }

    @ViewBuilder
    private var start: some View {
        Section {
            Picker("Topic", selection: $topic) {
                ForEach(Self.topics, id: \.name) { Text($0.name).tag($0.id ?? 0) }
            }
            Button(action: load) {
                HStack {
                    Label("Start 10 questions", systemImage: "play.fill")
                    if isLoading { Spacer(); ProgressView() }
                }
            }
            .disabled(isLoading)
        } footer: {
            VStack(alignment: .leading, spacing: 6) {
                Text("Written by volunteers, so a question can be wrong or out of date.")
                Link("Open Trivia Database, CC BY-SA 4.0", destination: URL(string: "https://opentdb.com")!)
            }
        }
    }

    @ViewBuilder
    private func question(_ item: TriviaResponse.Question) -> some View {
        Section {
            Text(item.question).font(.title3.bold())
        } header: {
            Text("Question \(index + 1) of \(questions.count)")
        } footer: {
            Text(isOffline ? "\(item.category) · saved earlier, you're offline" : item.category)
        }
        Section {
            ForEach(options, id: \.self) { option in
                Button {
                    chosen = option
                    if option == item.correct { correct += 1 } else { missed.append(item) }
                } label: {
                    HStack {
                        Text(option).foregroundStyle(Color.primary)
                        Spacer()
                        if chosen != nil, option == item.correct {
                            Image(systemName: "checkmark.circle.fill").foregroundStyle(.green).accessibilityLabel("Right answer")
                        } else if option == chosen {
                            Image(systemName: "xmark.circle.fill").foregroundStyle(.red).accessibilityLabel("Your answer, wrong")
                        }
                    }
                    .contentShape(Rectangle())
                }
                .disabled(chosen != nil)
            }
        }
        if chosen != nil {
            Button(index + 1 < questions.count ? "Next question" : "See result") { next() }.bold()
        }
    }

    @ViewBuilder
    private var result: some View {
        Section {
            ContentUnavailableView("\(correct) of \(questions.count) right", systemImage: correct * 2 >= questions.count ? "star.fill" : "book")
        }
        if !missed.isEmpty {
            Section {
                if let savedCards {
                    Label("\(savedCards) flashcards added", systemImage: "checkmark")
                } else {
                    Button("Learn the \(missed.count) I missed", systemImage: "rectangle.badge.plus", action: saveMissed)
                }
            } footer: {
                Text("Turns them into flashcards, so that you remember them next time.")
            }
        }
        Button("Play again", systemImage: "arrow.clockwise") { reset() }
    }

    private func load() {
        isLoading = true
        Task {
            defer { isLoading = false }
            do {
                let data = try await WebService().get(TriviaResponse.url(amount: 40, category: topic == 0 ? nil : topic))
                begin(try TriviaResponse.questions(from: data), offline: false)
            } catch WebService.WebError.offline {
                let saved = Self.offline.load() ?? []
                if saved.isEmpty { errorMessage = WebService.WebError.offline.discoverMessage } else { begin(saved, offline: true) }
            } catch TriviaResponse.ServiceError.notEnoughQuestions {
                await loadFewer()
            } catch {
                errorMessage = error.discoverMessage
            }
        }
    }

    /// Small topics do not have 40 questions. The service allows one request every five seconds.
    private func loadFewer() async {
        do {
            try await Task.sleep(for: .seconds(5.5))
            let data = try await WebService().get(TriviaResponse.url(amount: 10, category: topic == 0 ? nil : topic))
            begin(try TriviaResponse.questions(from: data), offline: false)
        } catch {
            errorMessage = error.discoverMessage
        }
    }

    private func begin(_ all: [TriviaResponse.Question], offline: Bool) {
        reset()
        isOffline = offline
        questions = Array(all.prefix(10))
        let rest = Array(all.dropFirst(10))
        if offline || !rest.isEmpty { Self.offline.save(rest) }
        options = questions.first.map { ($0.incorrect + [$0.correct]).shuffled() } ?? []
    }

    private func next() {
        chosen = nil
        index += 1
        if index < questions.count {
            options = (questions[index].incorrect + [questions[index].correct]).shuffled()
        } else {
            do { try MindStore(context: context).addAttempt(to: nil, correct: correct, total: questions.count) } catch { errorMessage = error.mindMessage }
        }
    }

    private func saveMissed() {
        do {
            savedCards = try DiscoverStore(context: context).add(missed.map { .init(front: $0.question, back: $0.correct) }, named: "Trivia", perDay: 10)
        } catch {
            errorMessage = error.discoverMessage
        }
    }

    private func reset() {
        questions = []
        index = 0
        correct = 0
        chosen = nil
        missed = []
        savedCards = nil
    }
}
