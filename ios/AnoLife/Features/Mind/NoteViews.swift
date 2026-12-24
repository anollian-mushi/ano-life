import AnoCore
import QuickLook
import SwiftUI
import UniformTypeIdentifiers

struct NoteListView: View {
    @Environment(\.managedObjectContext) private var context
    @FetchRequest(sortDescriptors: [SortDescriptor(\.updatedAt, order: .reverse)], animation: .snappy) private var notes: FetchedResults<NoteRecord>
    @State private var search = ""
    @State private var onlyFavourites = false
    @State private var tag: String?
    @State private var category: String?
    @State private var isAdding = false
    @State private var errorMessage: String?

    var body: some View {
        let shown = notes.filter { note in
            (!onlyFavourites || note.isFavourite) && (category == nil || note.category == category)
                && (tag == nil || Tags.parse(note.tags).contains(tag ?? ""))
                && TextSearch.matches(search, in: [note.title, note.body, note.tags, note.category, note.subject?.title ?? ""])
        }
        BrandList {
            ForEach(shown) { note in
                NavigationLink { NoteDetailView(note: note) } label: { NoteRow(note: note) }
                    .swipeActions(edge: .leading) {
                        Button(note.isFavourite ? "Not favourite" : "Favourite", systemImage: note.isFavourite ? "star.slash" : "star") {
                            perform { try $0.toggleFavourite(note) }
                        }
                        .tint(.yellow)
                    }
                    .swipeActions {
                        Button("Delete", systemImage: "trash", role: .destructive) { perform { try $0.delete(note) } }
                    }
            }
        }
        .overlay {
            if notes.isEmpty {
                ContentUnavailableView("No notes yet", systemImage: "note.text", description: Text("Tap + to write one."))
            } else if shown.isEmpty {
                ContentUnavailableView("Nothing found", systemImage: "magnifyingglass")
            }
        }
        .searchable(text: $search, prompt: "Search notes")
        .navigationTitle("Notes")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            Menu {
                Toggle("Favourites only", isOn: $onlyFavourites)
                Picker("Tag", selection: $tag) {
                    Text("Any tag").tag(String?.none)
                    ForEach(Set(notes.flatMap { Tags.parse($0.tags) }).sorted(), id: \.self) { Text($0).tag(Optional($0)) }
                }
                Picker("Category", selection: $category) {
                    Text("Any category").tag(String?.none)
                    ForEach(Set(notes.map(\.category)).filter { !$0.isEmpty }.sorted(), id: \.self) { Text($0).tag(Optional($0)) }
                }
            } label: {
                let isNarrowed = onlyFavourites || tag != nil || category != nil
                Label("Filter", systemImage: isNarrowed ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle")
            }
            Button("Add note", systemImage: "plus") { isAdding = true }
        }
        .sheet(isPresented: $isAdding) { NoteEditorView(note: nil) }
        .errorAlert($errorMessage)
    }

    private func perform(_ action: (MindStore) throws -> Void) {
        do { try action(MindStore(context: context)) } catch { errorMessage = error.mindMessage }
    }
}

private struct NoteRow: View {
    @ObservedObject var note: NoteRecord

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(note.title).lineLimit(1)
                if note.isFavourite { Image(systemName: "star.fill").foregroundStyle(.yellow).accessibilityLabel("Favourite") }
            }
            if !note.body.isEmpty { Text(note.body).font(.footnote).foregroundStyle(Color.secondary).lineLimit(2) }
            if !note.tags.isEmpty { Text(note.tags).font(.caption).foregroundStyle(Theme.accent) }
        }
    }
}

struct NoteDetailView: View {
    @ObservedObject var note: NoteRecord
    /// For the daily challenge: the text stays hidden until the user has tried.
    var startsHidden = false

    @Environment(\.managedObjectContext) private var context
    @State private var isRevealed = false
    @State private var isEditing = false
    @State private var isAttaching = false
    @State private var preview: URL?
    @State private var errorMessage: String?

    var body: some View {
        if note.isDeleted || note.managedObjectContext == nil {
            ContentUnavailableView("This note was deleted", systemImage: "note.text")
        } else {
            content
        }
    }

    private var content: some View {
        BrandList {
            Section {
                Text(note.title).font(.title3.bold())
                if startsHidden && !isRevealed {
                    Text("Say or write what you remember first.").foregroundStyle(Color.secondary)
                    Button("Show my note") { isRevealed = true }
                } else {
                    Text(note.body.isEmpty ? "No text" : note.body).textSelection(.enabled)
                }
            } footer: {
                Text([note.category, note.tags, note.subject?.title ?? ""].filter { !$0.isEmpty }.joined(separator: " · "))
            }
            if !note.related.isEmpty {
                Section("Related") {
                    ForEach(note.related) { other in NavigationLink(other.title) { NoteDetailView(note: other) } }
                }
            }
            Section("Attachments") {
                ForEach(note.files) { file in
                    Button { open(file) } label: {
                        LabeledContent(file.name) { Text(Int64(file.data?.count ?? 0), format: .byteCount(style: .file)) }
                    }
                    .swipeActions {
                        Button("Delete", systemImage: "trash", role: .destructive) { perform { try $0.delete(file) } }
                    }
                }
                Button("Attach a file", systemImage: "paperclip") { isAttaching = true }
            }
        }
        .navigationTitle("Note")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            Button(note.isFavourite ? "Remove from favourites" : "Add to favourites", systemImage: note.isFavourite ? "star.fill" : "star") {
                perform { try $0.toggleFavourite(note) }
            }
            Button("Edit") { isEditing = true }
        }
        .sheet(isPresented: $isEditing) { NoteEditorView(note: note) }
        .fileImporter(isPresented: $isAttaching, allowedContentTypes: [.item]) { result in
            perform { store in
                let url = try result.get()
                let scoped = url.startAccessingSecurityScopedResource()
                defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                // Checked before reading, so a huge file is never loaded.
                if let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize, size > MindStore.maximumAttachment {
                    throw MindStore.MindError.attachmentTooLarge
                }
                try store.attach(Data(contentsOf: url), name: url.lastPathComponent, to: note)
            }
        }
        .quickLookPreview($preview)
        .errorAlert($errorMessage)
    }

    private func open(_ file: AttachmentRecord) {
        perform { _ in
            let folder = URL.temporaryDirectory.appending(path: "Preview-\(UUID().uuidString)", directoryHint: .isDirectory)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            // The name may come from a restored backup, so it must not point anywhere else.
            let name = (file.name as NSString).lastPathComponent
            let url = folder.appending(path: name.isEmpty || name == ".." ? "Attachment" : name)
            try (file.data ?? Data()).write(to: url)
            preview = url
        }
    }

    private func perform(_ action: (MindStore) throws -> Void) {
        do { try action(MindStore(context: context)) } catch { errorMessage = error.mindMessage }
    }
}

struct NoteEditorView: View {
    let note: NoteRecord?

    @Environment(\.managedObjectContext) private var context
    @Environment(\.dismiss) private var dismiss
    @FetchRequest(sortDescriptors: [SortDescriptor(\.title)]) private var all: FetchedResults<NoteRecord>
    @State private var title: String
    @State private var text: String
    @State private var category: String
    @State private var tags: String
    @State private var subject: SubjectRecord?
    @State private var related: Set<NoteRecord>
    @State private var errorMessage: String?

    init(note: NoteRecord?, subject: SubjectRecord? = nil) {
        self.note = note
        _title = State(initialValue: note?.title ?? "")
        _text = State(initialValue: note?.body ?? "")
        _category = State(initialValue: note?.category ?? "")
        _tags = State(initialValue: note?.tags ?? "")
        _subject = State(initialValue: note?.subject ?? subject)
        _related = State(initialValue: Set(note?.related ?? []))
    }

    var body: some View {
        NavigationStack {
            BrandForm {
                Section {
                    TextField("Title", text: $title).accessibilityIdentifier("noteTitle")
                    TextField("Write here", text: $text, axis: .vertical).lineLimit(8...).accessibilityIdentifier("noteText")
                }
                Section {
                    TextField("Tags, separated by commas", text: $tags)
                    CategoryField(category: $category, used: all.map(\.category))
                    SubjectPicker(subject: $subject)
                    NavigationLink {
                        BrandList(all.filter { $0 != note }) { other in
                            Button {
                                if related.remove(other) == nil { related.insert(other) }
                            } label: {
                                LabeledContent(other.title) {
                                    if related.contains(other) { Image(systemName: "checkmark").accessibilityLabel("Linked") }
                                }
                                .contentShape(Rectangle())
                            }
                            .foregroundStyle(Color.primary)
                        }
                        .navigationTitle("Related notes")
                    } label: {
                        LabeledContent("Related notes", value: "\(related.count)")
                    }
                }
            }
            .navigationTitle(note == nil ? "New note" : "Edit note")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        do {
                            try MindStore(context: context).save(note, title: title, body: text, category: category, tags: tags,
                                                                 subject: subject, related: related)
                            dismiss()
                        } catch {
                            errorMessage = error.mindMessage
                        }
                    }
                    .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .errorAlert($errorMessage)
        }
        // A swipe would silently throw away what was written.
        .interactiveDismissDisabled(!text.isEmpty && text != note?.body)
    }
}
