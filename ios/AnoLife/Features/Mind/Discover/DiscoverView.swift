import AnoCore
import SwiftUI
import UniformTypeIdentifiers

/// Material to learn from that the user did not have to write.
struct DiscoverView: View {
    @Environment(\.managedObjectContext) private var context
    /// Refreshes the page when a pack is added or its subject deleted.
    @FetchRequest(sortDescriptors: []) private var subjects: FetchedResults<SubjectRecord>
    @AppStorage(SettingsKey.newCardsPerDay) private var perDay = SettingsKey.defaultNewCardsPerDay
    @State private var isImporting = false
    @State private var isReading = false
    @State private var deck: Deck?
    @State private var errorMessage: String?

    private struct Deck: Identifiable {
        let id = UUID()
        let name: String
        let cards: [DeckImport.Card]
    }

    var body: some View {
        let added = Set(subjects.compactMap(\.id))
        BrandList {
            Section("Every day") {
                NavigationLink { TriviaView() } label: { row("Trivia", "10 questions on a topic you choose", "questionmark.bubble") }
                NavigationLink { WikipediaView() } label: { row("Article of the day", "From Wikipedia, with this day in history", "newspaper") }
            }
            Section {
                ForEach(DiscoverStore.packs) { pack in
                    NavigationLink { PackView(pack: pack) } label: {
                        HStack {
                            row(pack.title, "\(pack.lessons.count) lessons · \(pack.cards.count) cards · quiz", pack.symbol)
                            if added.contains(pack.identifier("subject")) {
                                Spacer()
                                Image(systemName: "checkmark.circle.fill").foregroundStyle(.green).accessibilityLabel("Added")
                            }
                        }
                    }
                }
            } header: {
                Text("Learning packs")
            } footer: {
                Text("They work without internet. Written for AnoLife, with the sources listed in every pack. If something looks wrong, check the source and edit your copy.")
            }
            Section {
                Button("Import a deck", systemImage: "square.and.arrow.down") { isImporting = true }
            } footer: {
                Text("Anki decks (.apkg) or text files with one card per line. Only text is taken, not pictures or sound. Decks belong to the people who made them: use only ones you are allowed to.")
            }
            Section {
                Stepper("\(perDay) new cards a day", value: $perDay, in: 1...50)
            } footer: {
                Text("Cards from packs and decks arrive a few at a time, so reviews never pile up. This applies to what you add from now on.")
            }
        }
        .navigationTitle("Discover")
        .navigationBarTitleDisplayMode(.inline)
        .disabled(isReading)
        .overlay { if isReading { ProgressView("Reading the deck…") } }
        .fileImporter(isPresented: $isImporting, allowedContentTypes: Self.deckTypes) { result in
            switch result {
            case .success(let url): read(url)
            case .failure(let error): errorMessage = error.discoverMessage
            }
        }
        .sheet(item: $deck) { DeckPreview(name: $0.name, cards: $0.cards, perDay: perDay) }
        .alert("Discover", isPresented: $errorMessage.isPresent()) { Button("OK") {} } message: { Text(errorMessage ?? "") }
    }

    private static let deckTypes: [UTType] = [UTType(filenameExtension: "apkg"), UTType(filenameExtension: "colpkg"), .plainText, .commaSeparatedText, .tabSeparatedText]
        .compactMap { $0 }

    private func row(_ title: String, _ detail: String, _ symbol: String) -> some View {
        Label {
            VStack(alignment: .leading) {
                Text(title)
                Text(detail).font(.footnote).foregroundStyle(Color.secondary)
            }
        } icon: {
            Image(systemName: symbol).foregroundStyle(Theme.highlight)
        }
    }

    private func read(_ url: URL) {
        isReading = true
        Task {
            defer { isReading = false }
            do {
                let cards = try await Task.detached { try DiscoverStore.cards(in: url) }.value
                deck = Deck(name: url.deletingPathExtension().lastPathComponent.replacingOccurrences(of: "_", with: " "), cards: cards)
            } catch {
                errorMessage = error.discoverMessage
            }
        }
    }
}

private struct DeckPreview: View {
    @State var name: String
    let cards: [DeckImport.Card]
    let perDay: Int

    @Environment(\.managedObjectContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var result: String?
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            BrandForm {
                Section {
                    TextField("Subject", text: $name)
                    LabeledContent("Cards found", value: "\(cards.count)")
                } footer: {
                    Text("\(perDay) a day, so all of them will have arrived in about \((cards.count + perDay - 1) / perDay) days.")
                }
                Section("Examples") {
                    ForEach(Array(cards.prefix(5).enumerated()), id: \.offset) { _, card in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(card.front).bold().lineLimit(3)
                            Text(card.back).foregroundStyle(Color.secondary).lineLimit(4)
                        }
                    }
                }
            }
            .navigationTitle("Import deck")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        do {
                            let added = try DiscoverStore(context: context).add(cards, named: name, perDay: perDay)
                            result = added == cards.count ? "\(added) cards were added." : "\(added) cards were added. The others were already in AnoMind."
                        } catch {
                            errorMessage = error.discoverMessage
                        }
                    }
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .alert("Deck added", isPresented: $result.isPresent()) { Button("OK") { dismiss() } } message: { Text(result ?? "") }
            .errorAlert($errorMessage)
        }
    }
}

private struct PackView: View {
    let pack: LearningPack

    @Environment(\.managedObjectContext) private var context
    @FetchRequest(sortDescriptors: []) private var subjects: FetchedResults<SubjectRecord>
    @AppStorage(SettingsKey.newCardsPerDay) private var perDay = SettingsKey.defaultNewCardsPerDay
    @State private var errorMessage: String?

    var body: some View {
        let subject = subjects.first { $0.id == pack.identifier("subject") }
        BrandList {
            Section {
                Text(pack.summary)
                if let subject {
                    NavigationLink("Open in Subjects") { SubjectDetailView(subject: subject) }
                } else {
                    Button("Add to AnoMind", systemImage: "plus.circle.fill") {
                        do { try DiscoverStore(context: context).add(pack, perDay: perDay) } catch { errorMessage = error.discoverMessage }
                    }
                    .bold()
                }
            }
            Section("Lessons") {
                ForEach(pack.lessons, id: \.title) { lesson in
                    DisclosureGroup(lesson.title) { Text(lesson.text).textSelection(.enabled) }
                }
            }
            Section("Example cards") {
                ForEach(pack.cards.prefix(3), id: \.front) { card in
                    VStack(alignment: .leading) {
                        Text(card.front).bold()
                        Text(card.back).foregroundStyle(Color.secondary)
                    }
                }
            }
            Section("Sources") {
                ForEach(pack.sources, id: \.url) { source in
                    if let url = URL(string: source.url) { Link(source.title, destination: url) }
                }
            }
        }
        .navigationTitle(pack.title)
        .navigationBarTitleDisplayMode(.inline)
        .errorAlert($errorMessage)
    }
}
