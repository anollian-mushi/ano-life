import AnoCore
import SwiftUI

struct FaithListView: View {
    let kind: FaithEntryKind

    @Environment(\.managedObjectContext) private var context
    @FetchRequest private var entries: FetchedResults<FaithEntryRecord>
    @State private var query = ""
    @State private var editing: FaithEntryRecord?
    @State private var isAdding = false
    @State private var errorMessage: String?

    init(kind: FaithEntryKind) {
        self.kind = kind
        _entries = FetchRequest(sortDescriptors: [SortDescriptor(\.date, order: .reverse)],
                                predicate: NSPredicate(format: "kind == %@", kind.rawValue), animation: .snappy)
    }

    var body: some View {
        let shown = entries.filter { entry in
            query.isEmpty || [entry.title, entry.text, entry.source].contains { $0.localizedStandardContains(query) }
        }
        let finished = shown.filter { $0.completedAt != nil }
        BrandList {
            Section { rows(shown.filter { $0.completedAt == nil }) }
            if !finished.isEmpty {
                Section(kind == .intention ? "Answered" : "Finished") { rows(finished) }
            }
        }
        .searchable(text: $query)
        .overlay {
            if entries.isEmpty {
                ContentUnavailableView("Nothing here yet", systemImage: kind.symbol, description: Text("Tap + to add something."))
            } else if shown.isEmpty {
                ContentUnavailableView.search(text: query)
            }
        }
        .navigationTitle(kind.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { Button(kind.newTitle, systemImage: "plus") { isAdding = true } }
        .sheet(isPresented: $isAdding) { FaithEntryEditor(kind: kind, entry: nil) }
        .sheet(item: $editing) { FaithEntryEditor(kind: kind, entry: $0) }
        .errorAlert($errorMessage)
    }

    private func rows(_ list: [FaithEntryRecord]) -> some View {
        ForEach(list) { entry in
            HStack(spacing: 0) {
                if kind.canBeCompleted {
                    TickButton(title: entry.heading, isCompleted: entry.completedAt != nil) { perform { try $0.toggle(entry) } }
                }
                Button { editing = entry } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(entry.heading).lineLimit(2)
                        if !entry.source.isEmpty { Text(entry.source).font(.footnote).foregroundStyle(Color.secondary) }
                        if let date = entry.date { Text(date, format: .dateTime.day().month().year()).font(.footnote).foregroundStyle(Color.secondary) }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .listRowInsets(kind.canBeCompleted ? EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 16) : nil)
            .swipeActions {
                Button("Delete", systemImage: "trash", role: .destructive) { perform { try $0.delete(entry) } }
            }
        }
    }

    private func perform(_ action: (FaithStore) throws -> Void) {
        do { try action(FaithStore(context: context)) } catch { errorMessage = error.userMessage }
    }
}

struct FaithEntryEditor: View {
    let kind: FaithEntryKind
    let entry: FaithEntryRecord?

    @Environment(\.managedObjectContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var title: String
    @State private var text: String
    @State private var source: String
    @State private var date: Date
    @State private var errorMessage: String?

    init(kind: FaithEntryKind, entry: FaithEntryRecord?) {
        self.kind = kind
        self.entry = entry
        _title = State(initialValue: entry?.title ?? "")
        _text = State(initialValue: entry?.text ?? "")
        _source = State(initialValue: entry?.source ?? "")
        _date = State(initialValue: entry?.date ?? Date())
    }

    var body: some View {
        NavigationStack {
            BrandForm {
                Section {
                    TextField(titlePrompt, text: $title).accessibilityIdentifier("faithTitle")
                    if kind == .reading { TextField("Author or passage", text: $source) }
                    TextField(kind == .reading ? "What stayed with you" : "Write here", text: $text, axis: .vertical).lineLimit(6...)
                }
                DatePicker("Date", selection: $date, displayedComponents: .date)
            }
            .navigationTitle(entry == nil ? kind.newTitle : "Edit")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        do {
                            try FaithStore(context: context).save(entry, kind: kind, title: title, text: text, source: source, date: date)
                            dismiss()
                        } catch {
                            errorMessage = error.userMessage
                        }
                    }
                    .disabled((title + text).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .errorAlert($errorMessage)
        }
    }

    private var titlePrompt: String {
        switch kind {
        case .intention: "Who or what to pray for"
        case .journal, .reflection: "Title (optional)"
        case .reading: "Book or text"
        }
    }
}
