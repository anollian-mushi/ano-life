import AnoCore
import SwiftUI

struct CardListView: View {
    @Environment(\.managedObjectContext) private var context
    @AppStorage(SettingsKey.maximumInterval) private var maximumInterval = SettingsKey.defaultMaximumInterval
    @AppStorage(SettingsKey.dailyReviewLimit) private var dailyLimit = SettingsKey.defaultDailyReviewLimit
    @FetchRequest(sortDescriptors: [SortDescriptor(\.createdAt, order: .reverse)], animation: .snappy) private var cards: FetchedResults<CardRecord>
    @FetchRequest(sortDescriptors: []) private var reviews: FetchedResults<ReviewRecord>
    @State private var search = ""
    @State private var editing: CardRecord?
    @State private var isAdding = false
    @State private var errorMessage: String?

    var body: some View {
        let due = cards.filter { $0.isDue(on: Date()) }.count
        BrandList {
            Section {
                NavigationLink { ReviewView() } label: { LabeledContent("Review now", value: "\(due) due") }.disabled(due == 0)
                if !reviews.isEmpty {
                    let correct = reviews.filter(\.rating.isCorrect).count
                    LabeledContent("Answers known", value: "\(correct) of \(reviews.count)")
                }
            }
            Section("Cards") {
                ForEach(cards.filter { TextSearch.matches(search, in: [$0.front, $0.back, $0.subject?.title ?? ""]) }) { card in
                    Button { editing = card } label: {
                        VStack(alignment: .leading) {
                            Text(card.front).lineLimit(2)
                            Text(card.isDue(on: Date()) ? "Due" : "Next \(card.dueAt?.formatted(date: .abbreviated, time: .omitted) ?? "")")
                                .font(.footnote).foregroundStyle(Color.secondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .foregroundStyle(Color.primary)
                    .swipeActions {
                        Button("Delete", systemImage: "trash", role: .destructive) {
                            do { try MindStore(context: context).delete(card) } catch { errorMessage = error.mindMessage }
                        }
                    }
                }
                if cards.isEmpty { Text("Tap + to add a card").foregroundStyle(Color.secondary) }
            }
            Section {
                Stepper("Up to \(dailyLimit) cards at once", value: $dailyLimit, in: 5...200, step: 5)
                Stepper("Longest wait: \(maximumInterval) days", value: $maximumInterval, in: 30...730, step: 5)
            } header: {
                Text("Schedule")
            } footer: {
                Text("Cards you know come back later and later. Cards you miss come back the same day.")
            }
        }
        .searchable(text: $search, prompt: "Search cards")
        .navigationTitle("Flashcards")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { Button("Add card", systemImage: "plus") { isAdding = true } }
        .sheet(isPresented: $isAdding) { CardEditorView(card: nil) }
        .sheet(item: $editing) { CardEditorView(card: $0) }
        .errorAlert($errorMessage)
    }
}

struct CardEditorView: View {
    let card: CardRecord?

    @Environment(\.managedObjectContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var front: String
    @State private var back: String
    @State private var subject: SubjectRecord?
    @State private var errorMessage: String?

    init(card: CardRecord?, subject: SubjectRecord? = nil) {
        self.card = card
        _front = State(initialValue: card?.front ?? "")
        _back = State(initialValue: card?.back ?? "")
        _subject = State(initialValue: card?.subject ?? subject)
    }

    var body: some View {
        NavigationStack {
            BrandForm {
                Section("Question") {
                    TextField("Front of the card", text: $front, axis: .vertical).lineLimit(2...6)
                        .accessibilityIdentifier("cardFront")
                }
                Section("Answer") {
                    TextField("Back of the card", text: $back, axis: .vertical).lineLimit(2...8)
                        .accessibilityIdentifier("cardBack")
                }
                SubjectPicker(subject: $subject)
            }
            .navigationTitle(card == nil ? "New card" : "Edit card")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        do {
                            try MindStore(context: context).save(card, front: front, back: back, subject: subject)
                            dismiss()
                        } catch {
                            errorMessage = error.mindMessage
                        }
                    }
                    .disabled(front.isEmpty || back.isEmpty)
                }
            }
            .errorAlert($errorMessage)
        }
    }
}

struct ReviewView: View {
    @Environment(\.managedObjectContext) private var context
    @AppStorage(SettingsKey.maximumInterval) private var maximumInterval = SettingsKey.defaultMaximumInterval
    @AppStorage(SettingsKey.dailyReviewLimit) private var dailyLimit = SettingsKey.defaultDailyReviewLimit
    /// The cards still to do. Fixed at the start, so ratings do not reshuffle it.
    @State private var queue: [CardRecord]?
    @State private var isRevealed = false
    @State private var done = 0
    @State private var errorMessage: String?
    private let only: CardRecord?

    init(only: CardRecord? = nil) {
        self.only = only
    }

    var body: some View {
        Group {
            if let card = queue?.first {
                question(card)
            } else if queue != nil {
                ContentUnavailableView("All done", systemImage: "checkmark.circle", description: Text("You answered \(done) \(done == 1 ? "card" : "cards")."))
            } else {
                // Something must be on screen, or `onAppear` never runs and nothing loads.
                ProgressView()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.page)
        .navigationTitle(queue.map { $0.isEmpty ? "Review" : "\($0.count) left" } ?? "Review")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear(perform: load)
        .errorAlert($errorMessage)
    }

    private func question(_ card: CardRecord) -> some View {
        VStack(spacing: Theme.Spacing.large) {
            ScrollView {
                VStack(spacing: Theme.Spacing.large) {
                    Text(card.front).font(.brand(21, relativeTo: .title2))
                    if isRevealed {
                        Divider()
                        Text(card.back).font(.title3)
                    }
                }
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, minHeight: 200)
                .padding(Theme.Spacing.large)
                .background(Theme.card, in: RoundedRectangle(cornerRadius: 26))
            }
            if isRevealed {
                Text("How well did you know it?").font(.footnote).foregroundStyle(Color.secondary)
                ViewThatFits {
                    HStack { ratings(card) }
                    VStack { ratings(card) }
                }
            } else {
                Button { isRevealed = true } label: { Text("Show answer").frame(maxWidth: .infinity, minHeight: 32) }
                    .buttonStyle(.brand)
            }
        }
        .padding(Theme.Spacing.medium)
    }

    private func ratings(_ card: CardRecord) -> some View {
        ForEach(CardSchedule.Rating.allCases) { rating in
            let days = card.schedule.rated(rating, maximumInterval: maximumInterval).interval
            Button { answer(card, rating) } label: {
                VStack {
                    Text(rating.title).bold()
                    Text(days == 0 ? "today" : "\(days) d").font(.caption)
                }
                .frame(maxWidth: .infinity, minHeight: 40)
            }
            .buttonStyle(.bordered)
            .accessibilityLabel("\(rating.title), again \(days == 0 ? "today" : "in \(days) days")")
        }
    }

    private func load() {
        guard queue == nil else { return }
        if let only {
            queue = [only]
            return
        }
        let request = CardRecord.fetchRequest()
        request.sortDescriptors = [NSSortDescriptor(key: "dueAt", ascending: true)]
        do {
            queue = Array(try context.fetch(request).filter { $0.isDue(on: Date()) }.prefix(dailyLimit))
        } catch {
            errorMessage = error.mindMessage
        }
    }

    private func answer(_ card: CardRecord, _ rating: CardSchedule.Rating) {
        do {
            try MindStore(context: context).review(card, rating: rating, maximumInterval: maximumInterval)
            queue?.removeFirst()
            // A card that was not known comes round again at the end.
            if !rating.isCorrect { queue?.append(card) }
            done += 1
            isRevealed = false
        } catch {
            errorMessage = error.mindMessage
        }
    }
}
