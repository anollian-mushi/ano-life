import AnoCore
import SwiftUI
import UIKit

extension AITask {
    var title: String {
        switch self {
        case .general: "Ask anything"
        case .planning: "Plan my days"
        case .learning: "Explain something"
        case .summary: "Summarise a note"
        case .flashcards: "Make flashcards"
        case .finance: "Understand my money"
        case .movies: "Find a movie"
        }
    }

    var symbol: String {
        switch self {
        case .general: "bubble.left"
        case .planning: "calendar"
        case .learning: "lightbulb"
        case .summary: "text.alignleft"
        case .flashcards: "rectangle.on.rectangle"
        case .finance: "banknote"
        case .movies: "film"
        }
    }

    /// Sent when the user only attaches a note.
    var defaultQuestion: String {
        switch self {
        case .summary: "Summarise this note."
        case .flashcards: "Make flashcards from this note."
        default: ""
        }
    }
}

/// One conversation. It is gone when the screen closes, unless answers are saved as notes.
@MainActor
final class AssistantModel: ObservableObject {
    struct Entry: Identifiable {
        let id = UUID()
        var message: AIMessage
        var task: AITask
        /// Who wrote the answer.
        var byline = ""
        var isCut = false
        var savedAs: String?
    }

    @Published private(set) var entries: [Entry] = []
    @Published private(set) var isWaiting = false
    @Published private(set) var providers: AIGateway.Providers?
    @Published var problem: String?
    private var asking: Task<Void, Never>?

    func loadProviders() async {
        do {
            providers = try await AssistantService().providers()
        } catch where error.isCancelled {
        } catch {
            problem = error.assistantMessage
        }
    }

    func ask(_ text: String, task: AITask, context: [String: String], provider: String?, model: String?, allowFallback: Bool) {
        guard !isWaiting else { return }
        problem = nil
        // An unanswered question is asked again rather than sent twice.
        if entries.last?.message.role == .user { entries.removeLast() }
        entries.append(Entry(message: AIMessage(.user, text), task: task))
        isWaiting = true
        let question = AIGateway.Question(task: task, messages: AIMessage.recent(entries.map(\.message)), context: context,
                                          provider: provider, model: model, allowFallback: allowFallback)
        asking = Task {
            defer { isWaiting = false }
            do {
                let answer = try await AssistantService().ask(question)
                guard !Task.isCancelled else { return }
                var byline = "\(providerName(answer.provider)), \(answer.model)"
                if let first = answer.fallbackFrom { byline += ", because \(providerName(first)) did not answer" }
                entries.append(Entry(message: AIMessage(.assistant, answer.text), task: task, byline: byline, isCut: answer.isCut))
            } catch where error.isCancelled {
            } catch {
                problem = error.assistantMessage
            }
        }
    }

    private func providerName(_ id: String) -> String { providers?.providers.first { $0.id == id }?.name ?? id }

    func markSaved(_ entry: Entry, as name: String) {
        if let index = entries.firstIndex(where: { $0.id == entry.id }) { entries[index].savedAs = name }
    }

    func startAgain() {
        asking?.cancel()
        entries = []
        problem = nil
    }
}

struct AssistantView: View {
    @Environment(\.managedObjectContext) private var context
    @AppStorage(SettingsKey.assistantEnabled) private var isEnabled = true
    @AppStorage(SettingsKey.assistantProvider) private var provider = ""
    @AppStorage(SettingsKey.assistantModel) private var model = ""
    @AppStorage(SettingsKey.assistantFallback) private var allowsFallback = false
    @AppStorage(SettingsKey.currency) private var currency = SettingsKey.defaultCurrency
    @FetchRequest(sortDescriptors: [SortDescriptor(\.updatedAt, order: .reverse)]) private var notes: FetchedResults<NoteRecord>
    @StateObject private var chat = AssistantModel()
    @State private var isConnected = AssistantConnection.current != nil
    @State private var task = AITask.general
    @State private var text = ""
    @State private var attaches = false
    @State private var note: NoteRecord?
    @State private var isPreviewing = false
    @State private var errorMessage: String?
    @FocusState private var isTyping: Bool

    var body: some View {
        Group {
            if !isEnabled {
                explanation("AnoAI is switched off", "Everything else in AnoLife works without it.")
            } else if !isConnected {
                explanation("Connect AnoAI", "AnoAI answers through your own small server, so that no AI key is ever inside this app. Everything else works without it.")
            } else {
                conversation
            }
        }
        .navigationTitle("AnoAI")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                NavigationLink { AssistantSettingsView() } label: { Label("AnoAI settings", systemImage: "slider.horizontal.3") }
            }
        }
        .onAppear { isConnected = AssistantConnection.current != nil }
        .errorAlert($errorMessage)
    }

    private func explanation(_ title: String, _ detail: String) -> some View {
        ContentUnavailableView {
            Label(title, systemImage: "sparkles")
        } description: {
            Text(detail)
        } actions: {
            NavigationLink("AnoAI settings") { AssistantSettingsView() }.buttonStyle(.brand)
        }
    }

    private var answering: AIGateway.Provider? { chat.providers?.chosen(provider) }

    /// What goes along with the question. Empty unless switched on.
    private var attachment: [String: String] {
        guard attaches, answering?.acceptsPersonal == true else { return [:] }
        let source = AssistantContext(context: context)
        switch task.attachment {
        case .none: return [:]
        case .plans: return (try? source.plans()) ?? [:]
        case .money: return (try? source.money(currency: currency)) ?? [:]
        case .note: return note.map(source.note) ?? [:]
        }
    }

    private var conversation: some View {
        ScrollViewReader { scroll in
            BrandList {
                if chat.entries.isEmpty {
                    Section("What can I help with?") {
                        ForEach(AITask.allCases) { item in
                            Button { choose(item) } label: {
                                HStack {
                                    Label { Text(item.title).foregroundStyle(Color.primary) } icon: { Image(systemName: item.symbol).foregroundStyle(Theme.highlight) }
                                    Spacer()
                                    if item == task { Image(systemName: "checkmark").foregroundStyle(Theme.accent) }
                                }
                                .contentShape(Rectangle())
                            }
                            .accessibilityAddTraits(item == task ? .isSelected : [])
                        }
                    }
                }
                ForEach(chat.entries) { entry in
                    AssistantEntryView(entry: entry, saveNote: { saveNote(entry) }, addCards: { addCards(entry, $0) })
                        .listRowSeparator(.hidden)
                        .id(entry.id)
                }
                if chat.isWaiting { HStack { ProgressView(); Text("Thinking…").foregroundStyle(Color.secondary) }.listRowSeparator(.hidden) }
                if let problem = chat.problem {
                    VStack(alignment: .leading, spacing: Theme.Spacing.small) {
                        Label(problem, systemImage: "exclamationmark.triangle").foregroundStyle(Color.red)
                        if let last = chat.entries.last, last.message.role == .user {
                            Button("Try again") { send(last.message.content) }
                        } else if chat.providers == nil {
                            Button("Try again") {
                                chat.problem = nil
                                Task { await chat.loadProviders() }
                            }
                        }
                    }
                    .buttonStyle(.borderless)
                    .listRowSeparator(.hidden)
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: chat.entries.count) {
                if let last = chat.entries.last { withAnimation { scroll.scrollTo(last.id, anchor: .top) } }
            }
        }
        .safeAreaInset(edge: .bottom) { composer }
        .toolbar {
            if !chat.entries.isEmpty {
                ToolbarItem(placement: .topBarLeading) {
                    Button("New conversation", systemImage: "square.and.pencil") { chat.startAgain() }
                }
            }
        }
        .sheet(isPresented: $isPreviewing) { AttachmentPreview(attachment: attachment) }
        .task { if chat.providers == nil { await chat.loadProviders() } }
    }

    private var composer: some View {
        VStack(alignment: .leading, spacing: 8) {
            if task.attachment != .none { attachmentRow }
            HStack(alignment: .bottom, spacing: 8) {
                TextField(task.title, text: $text, axis: .vertical)
                    .lineLimit(1...5)
                    .focused($isTyping)
                    .padding(.horizontal, 14).padding(.vertical, 9)
                    .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 20))
                    .accessibilityIdentifier("question")
                Button { send(text) } label: {
                    Image(systemName: "arrow.up.circle.fill").font(.title).frame(minWidth: 44, minHeight: 40)
                }
                .disabled(!canSend)
                .accessibilityLabel("Send")
            }
            if let answering {
                Text(answering.acceptsPersonal
                     ? "What you write goes to \(answering.name). Answers can be wrong."
                     : "What you write goes to \(answering.name), where people may read it. Leave out personal things. Answers can be wrong.")
                    .font(.caption2).foregroundStyle(Color.secondary)
            } else if chat.providers != nil {
                Text("No AI provider is set up on your server yet.").font(.caption2).foregroundStyle(Color.red)
            }
        }
        .padding(.horizontal).padding(.vertical, 8)
        .background(.bar)
    }

    @ViewBuilder
    private var attachmentRow: some View {
        if let answering, !answering.acceptsPersonal {
            Label("\(answering.name) is not set up as private, so your own data can't be attached.", systemImage: "lock")
                .font(.footnote).foregroundStyle(Color.secondary)
        } else {
            HStack {
                switch task.attachment {
                case .plans: Toggle("Attach my tasks, plans and goals", isOn: $attaches)
                case .money: Toggle("Attach monthly totals", isOn: $attaches)
                case .note:
                    Picker("Note", selection: Binding(get: { note }, set: { note = $0; attaches = $0 != nil })) {
                        Text("No note").tag(NoteRecord?.none)
                        ForEach(notes) { Text($0.title).tag(Optional($0)) }
                    }
                    Spacer(minLength: 0)
                case .none: EmptyView()
                }
                if attaches { Button("See it") { isPreviewing = true }.buttonStyle(.bordered) }
            }
            .font(.footnote)
        }
    }

    private var question: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }

    private var canSend: Bool {
        answering != nil && !chat.isWaiting && (!question.isEmpty || (!task.defaultQuestion.isEmpty && !attachment.isEmpty))
    }

    private func choose(_ item: AITask) {
        task = item
        attaches = false
        note = nil
        isTyping = true
    }

    private func send(_ text: String) {
        let typed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        chat.ask(typed.isEmpty ? task.defaultQuestion : typed, task: task, context: attachment,
                 provider: provider.isEmpty ? nil : answering?.id, model: model.isEmpty || answering?.id != provider ? nil : model, allowFallback: allowsFallback)
        self.text = ""
        isTyping = false
    }

    private func saveNote(_ entry: AssistantModel.Entry) {
        let question = chat.entries.last { $0.message.role == .user && $0.task == entry.task }?.message.content ?? "Answer"
        do {
            try MindStore(context: context).save(nil, title: String(question.prefix(80)), body: "\(entry.message.content)\n\nWritten by AI (\(entry.byline)). Check it.",
                                                 category: "", tags: "AnoAI", subject: nil, related: [])
            chat.markSaved(entry, as: "Saved in Notes")
        } catch {
            errorMessage = error.mindMessage
        }
    }

    private func addCards(_ entry: AssistantModel.Entry, _ cards: [DeckImport.Card]) {
        do {
            let perDay = UserDefaults.standard.object(forKey: SettingsKey.newCardsPerDay) as? Int ?? SettingsKey.defaultNewCardsPerDay
            let added = try DiscoverStore(context: context).add(cards, named: "AnoAI", perDay: perDay)
            chat.markSaved(entry, as: "\(added) \(added == 1 ? "card" : "cards") added to the subject AnoAI")
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

private struct AssistantEntryView: View {
    let entry: AssistantModel.Entry
    let saveNote: () -> Void
    let addCards: ([DeckImport.Card]) -> Void

    var body: some View {
        if entry.message.role == .user {
            HStack {
                Spacer(minLength: 40)
                Text(entry.message.content)
                    .padding(.horizontal, 14).padding(.vertical, 10)
                    .foregroundStyle(.white)
                    .background(Theme.navy, in: RoundedRectangle(cornerRadius: 18))
            }
            .listRowBackground(Color.clear)
        } else {
            let cards = entry.task == .flashcards ? DeckImport.cards(fromText: entry.message.content) : []
            VStack(alignment: .leading, spacing: Theme.Spacing.small) {
                if cards.isEmpty {
                    Text(LocalizedStringKey(entry.message.content)).textSelection(.enabled)
                } else {
                    ForEach(Array(cards.enumerated()), id: \.offset) { _, card in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(card.front).bold()
                            Text(card.back).foregroundStyle(Color.secondary)
                        }
                    }
                }
                if entry.isCut { Text("The answer was cut because it became too long.").font(.footnote).foregroundStyle(Color.red) }
                Text(entry.byline).font(.caption2).foregroundStyle(Color.secondary)
                if let saved = entry.savedAs {
                    Label(saved, systemImage: "checkmark").font(.footnote).foregroundStyle(Color.secondary)
                } else {
                    HStack {
                        if cards.isEmpty {
                            Button("Save as note", systemImage: "note.text.badge.plus", action: saveNote)
                        } else {
                            Button("Add \(cards.count) flashcards", systemImage: "plus") { addCards(cards) }
                        }
                        Button("Copy", systemImage: "doc.on.doc") { UIPasteboard.general.string = entry.message.content }
                    }
                    .buttonStyle(.bordered)
                    .font(.footnote)
                }
            }
        }
    }
}

private struct AttachmentPreview: View {
    let attachment: [String: String]
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            BrandList(attachment.sorted { $0.key < $1.key }, id: \.key) { key, value in
                Section(key.capitalized) { Text(value.prefix(AIGateway.maximumAttachment)).font(.footnote).textSelection(.enabled) }
            }
            .overlay { if attachment.isEmpty { ContentUnavailableView("Nothing to attach", systemImage: "tray") } }
            .navigationTitle("What is sent along")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }
}

private struct AssistantButton: ViewModifier {
    let section: AnoSection
    @AppStorage(SettingsKey.assistantEnabled) private var isEnabled = true
    @State private var isPresented = false

    func body(content: Content) -> some View {
        content
            .toolbar {
                if isEnabled {
                    BarItem(placement: .topBarTrailing) {
                        Button { isPresented = true } label: { BarIcon("AnoAI", "sparkles", section) }
                    }
                }
            }
            .sheet(isPresented: $isPresented) {
                NavigationStack {
                    AssistantView()
                        .toolbar {
                            ToolbarItem(placement: .confirmationAction) {
                                Button("Done") { isPresented = false }
                            }
                        }
                }
            }
    }
}

extension View {
    func assistantButton(_ section: AnoSection) -> some View { modifier(AssistantButton(section: section)) }
}
