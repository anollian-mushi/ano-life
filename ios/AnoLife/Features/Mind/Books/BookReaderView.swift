import AnoCore
import PDFKit
import SwiftUI

struct BookReaderView: View {
    @ObservedObject var book: BookRecord

    @Environment(\.managedObjectContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.palette) private var palette
    @StateObject private var controller: BookController
    @State private var tool = BookTool.read
    @State private var markerColor = 0
    @State private var penColor = 0
    /// Drawn since the book was opened, for "Undo".
    @State private var drawn: [UUID] = []
    @State private var editing: BookMark?
    @State private var isSearching = false
    @State private var isListing = false
    @State private var errorMessage: String?

    init(book: BookRecord) {
        self.book = book
        _controller = StateObject(wrappedValue: BookController(file: book.fileName.map(DiaryFiles.books.url), page: Int(book.page)))
    }

    var body: some View {
        let marks = book.allMarks, isMarked = marks.contains { $0.kind == .bookmark && $0.page == controller.page }
        NavigationStack {
            Group {
                if controller.document == nil { missing } else { pages(marks) }
            }
            .background(palette.page(.mind).ignoresSafeArea())
            .navigationTitle(book.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text(book.title).font(.subheadline.weight(.bold)).multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.75)
                }
                ToolbarItem(placement: .cancellationAction) { Button("Close the book", systemImage: "chevron.left") { dismiss() } }
                if controller.document != nil {
                    ToolbarItemGroup(placement: .topBarTrailing) {
                        Button("Search", systemImage: "magnifyingglass") { isSearching = true }
                        Button("My marks", systemImage: "list.bullet") { isListing = true }
                        Button(isMarked ? "Remove the bookmark" : "Bookmark this page", systemImage: isMarked ? "bookmark.fill" : "bookmark") {
                            perform { try $0.toggleBookmark(controller.page, in: book) }
                        }
                        .sensoryFeedback(.selection, trigger: isMarked)
                    }
                }
            }
        }
        .tint(palette.accent(.mind))
        .sheet(item: $editing) { mark in
            MarkEditor(mark: mark) { color, note in
                perform { try $0.update(mark.id, in: book, color: color, note: note) }
            } delete: {
                perform { try $0.remove([mark.id], from: book) }
            }
        }
        .sheet(isPresented: $isSearching) {
            BookSearchView(file: controller.document?.documentURL) { page, range in controller.go(to: page, highlighting: range) }
        }
        .sheet(isPresented: $isListing) { MarkListView(book: book) { controller.go(to: $0) } }
        .errorAlert($errorMessage)
        .onChange(of: scenePhase) { if scenePhase != .active { keepPage() } }
        .onDisappear(perform: keepPage)
    }

    private var missing: some View {
        ContentUnavailableView("This PDF is not on this iPhone", systemImage: "book.closed",
                               description: Text("Your marks are here. Get the file back with Settings → Backup and restore → Photos, voice notes and PDFs."))
    }

    private func pages(_ marks: [BookMark]) -> some View {
        BookPages(controller: controller, startPage: Int(book.page), marks: marks, tool: tool, color: tool == .pen ? penColor : markerColor) { mark in
            perform { try $0.add([mark], to: book) }
            drawn.append(mark.id)
        } erase: { ids in
            perform { try $0.remove(ids, from: book) }
        } open: { id in
            editing = marks.first { $0.id == id }
        }
        .overlay { if let selection = controller.selection, tool == .read { menu(selection) } }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 10) {
                if tool == .marker || tool == .pen { colors } else {
                    Text(tool == .eraser ? "Touch a mark to delete it" : "\(controller.page + 1) of \(controller.document?.pageCount ?? 0)")
                        .font(.footnote.weight(.semibold)).monospacedDigit().foregroundStyle(Color.secondary)
                }
                tools
            }
            .padding(.horizontal, 18).padding(.top, 8).padding(.bottom, 4)
        }
    }

    /// Above the selected words, or below them when there is no room.
    private func menu(_ selection: BookController.Selection) -> some View {
        GeometryReader { space in
            let above = selection.frame.minY - 38, y = above > 30 ? above : min(selection.frame.maxY + 62, space.size.height - 30)
            HStack(spacing: 4) {
                ForEach(BookColors.marker.indices, id: \.self) { index in
                    Button { highlight(index) } label: { Circle().fill(Color(rgb: BookColors.marker[index].rgb)).frame(width: 26, height: 26).frame(width: 40, height: 48).contentShape(Rectangle()) }
                        .accessibilityLabel("Highlight in \(BookColors.marker[index].name.lowercased())")
                }
                Button("Note") { if let mark = highlight(markerColor).first { editing = mark } }.padding(.horizontal, 8).frame(minHeight: 48)
                Button("Copy") {
                    UIPasteboard.general.string = selection.text
                    controller.clearSelection()
                }
                .padding(.horizontal, 8).frame(minHeight: 48)
            }
            .buttonStyle(.plain)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, 10)
            .background(Color(rgb: Palette.navy), in: Capsule())
            .shadow(color: .black.opacity(0.3), radius: 12, y: 6)
            .fixedSize()
            .position(x: space.size.width / 2, y: y)
        }
    }

    @discardableResult
    private func highlight(_ color: Int) -> [BookMark] {
        let marks = controller.marksFromSelection(color: color)
        perform { try $0.add(marks, to: book) }
        controller.clearSelection()
        return marks
    }

    private var tools: some View {
        HStack(spacing: 0) {
            ForEach(BookTool.allCases) { item in
                Button {
                    controller.clearSelection()
                    tool = item
                } label: {
                    VStack(spacing: 3) {
                        Image(systemName: item.symbol).font(.system(size: 20, weight: .medium)).frame(height: 24)
                        Text(item.title).font(.caption2.weight(.semibold))
                    }
                    .foregroundStyle(tool == item ? .white : Color.primary.opacity(0.75))
                    .frame(maxWidth: .infinity, minHeight: 54)
                    .background { if tool == item { Capsule().fill(Color(rgb: 0x1D6A5C)) } }
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(tool == item ? .isSelected : [])
            }
        }
        .padding(6)
        .background(Theme.card, in: Capsule())
        .shadow(color: Color(rgb: Palette.navy).opacity(0.2), radius: 12, y: 5)
        .sensoryFeedback(.selection, trigger: tool)
    }

    private var colors: some View {
        let list = tool == .pen ? BookColors.pen : BookColors.marker, chosen = tool == .pen ? penColor : markerColor
        let there = Set(book.allMarks.map(\.id)), canUndo = drawn.contains(where: there.contains)
        return HStack(spacing: 2) {
            ForEach(list.indices, id: \.self) { index in
                Button { if tool == .pen { penColor = index } else { markerColor = index } } label: {
                    Circle().fill(Color(rgb: list[index].rgb)).frame(width: 26, height: 26)
                        .padding(4)
                        .overlay { if index == chosen { Circle().strokeBorder(Color.primary, lineWidth: 2.5) } }
                        .frame(width: 46, height: 46).contentShape(Rectangle())
                }
                .accessibilityLabel(list[index].name)
                .accessibilityAddTraits(index == chosen ? .isSelected : [])
            }
            Divider().frame(height: 24).padding(.horizontal, 6)
            Button("Undo") { undo() }.fontWeight(.bold).foregroundStyle(.tint).frame(minWidth: 60, minHeight: 46).disabled(!canUndo).opacity(canUndo ? 1 : 0.4)
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 12)
        .background(Theme.card, in: Capsule())
        .shadow(color: Color(rgb: Palette.navy).opacity(0.18), radius: 9, y: 4)
    }

    private func undo() {
        // Strokes that were erased meanwhile are skipped.
        let there = Set(book.allMarks.map(\.id))
        while let last = drawn.popLast() { if there.contains(last) { return perform { try $0.remove([last], from: book) } } }
    }

    private func keepPage() {
        guard controller.document != nil, book.managedObjectContext != nil else { return }
        perform { try $0.setPage(controller.page, of: book) }
    }

    private func perform(_ action: (BookStore) throws -> Void) {
        do { try action(BookStore(context: context)) } catch { errorMessage = error.bookMessage }
    }
}

/// The colour and the user's words for one highlight.
private struct MarkEditor: View {
    let mark: BookMark
    let save: (Int, String) -> Void
    let delete: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var color: Int
    @State private var note: String

    init(mark: BookMark, save: @escaping (Int, String) -> Void, delete: @escaping () -> Void) {
        (self.mark, self.save, self.delete) = (mark, save, delete)
        _color = State(initialValue: mark.color)
        _note = State(initialValue: mark.note)
    }

    var body: some View {
        NavigationStack {
            BrandForm {
                Section { Text(mark.text).font(.system(.body, design: .serif)).lineLimit(8) }
                Section("Your note") {
                    TextField("What do you want to remember?", text: $note, axis: .vertical).lineLimit(3...).accessibilityIdentifier("markNote")
                }
                Section {
                    Picker("Colour", selection: $color) { ForEach(BookColors.marker.indices, id: \.self) { Text(BookColors.marker[$0].name).tag($0) } }
                    Button("Delete this highlight", systemImage: "trash", role: .destructive) {
                        delete()
                        dismiss()
                    }
                }
            }
            .navigationTitle("Highlight")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        save(color, note)
                        dismiss()
                    }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

private struct MarkListView: View {
    @ObservedObject var book: BookRecord
    let go: (Int) -> Void

    private enum Filter: String, CaseIterable, Identifiable {
        case all = "All", highlights = "Highlights", notes = "Notes", bookmarks = "Bookmarks"
        var id: String { rawValue }
    }

    @Environment(\.managedObjectContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var filter = Filter.all
    @State private var hasMadeNote = false
    @State private var errorMessage: String?

    var body: some View {
        let all = book.allMarks.filter { $0.kind == .highlight || $0.kind == .bookmark }
            .sorted { ($0.page, $1.shape.dropFirst().first ?? 1) < ($1.page, $0.shape.dropFirst().first ?? 1) }
        let shown = all.filter { mark in
            switch filter {
            case .all: true
            case .highlights: mark.kind == .highlight
            case .notes: !mark.note.isEmpty
            case .bookmarks: mark.kind == .bookmark
            }
        }
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    Picker("Show", selection: $filter) { ForEach(Filter.allCases) { Text($0.rawValue).tag($0) } }.pickerStyle(.segmented).padding(.bottom, 4)
                    if shown.isEmpty {
                        Text(filter == .bookmarks ? "Tap the bookmark at the top of a page to find it here." : "Hold your finger on a sentence in the book to highlight it.")
                            .foregroundStyle(Color.secondary).frame(maxWidth: .infinity, alignment: .leading).padding(.top, 8)
                    }
                    ForEach(shown) { mark in
                        Button {
                            dismiss()
                            go(mark.page)
                        } label: { row(mark) }.buttonStyle(.press)
                    }
                    if all.contains(where: { $0.kind == .highlight }) {
                        Button { makeNote() } label: {
                            Text(hasMadeNote ? "The note is in AnoMind" : "Make a note of all marks").frame(maxWidth: .infinity, minHeight: 34)
                        }
                        .buttonStyle(.brand).disabled(hasMadeNote).padding(.top, 8)
                    }
                }
                .padding(Theme.Spacing.medium)
            }
            .background(PageBackground())
            .navigationTitle("My marks")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .errorAlert($errorMessage)
        }
    }

    private func row(_ mark: BookMark) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            if mark.kind == .bookmark { Label("Bookmark", systemImage: "bookmark.fill").fontWeight(.semibold) }
            if !mark.text.isEmpty { Text(mark.text).font(.system(.body, design: .serif)).lineLimit(6) }
            if !mark.note.isEmpty { Text(mark.note).fontWeight(.semibold).foregroundStyle(.tint) }
            Text("Page \(mark.page + 1)").font(.footnote).foregroundStyle(Color.secondary)
        }
        .multilineTextAlignment(.leading)
        .foregroundStyle(Color.primary)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 15).padding(.leading, 22).padding(.trailing, 16)
        .background(Theme.card)
        .overlay(alignment: .leading) { (mark.kind == .bookmark ? Theme.highlight : Color(uiColor: BookColors.color(.highlight, mark.color))).frame(width: 7) }
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .accessibilityElement(children: .combine)
    }

    private func makeNote() {
        do {
            try BookStore(context: context).makeNote(of: book)
            hasMadeNote = true
        } catch {
            errorMessage = error.bookMessage
        }
    }
}

private struct BookSearchView: View {
    let file: URL?
    let go: (Int, NSRange) -> Void

    private struct Found: Identifiable {
        let page: Int
        let match: Books.Match
        var id: String { "\(page)/\(match.range.location)" }
    }

    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var found: [Found] = []
    @State private var isDone = false
    private static let limit = 200

    var body: some View {
        NavigationStack {
            BrandList {
                ForEach(found) { item in
                    Button {
                        dismiss()
                        go(item.page, item.match.range)
                    } label: {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(item.match.snippet).foregroundStyle(Color.primary)
                            Text("Page \(item.page + 1)").font(.footnote).foregroundStyle(Color.secondary)
                        }
                    }
                }
                if isDone && found.isEmpty {
                    Text("Nothing found. In a scanned PDF the pages are pictures, so there are no words to search.").foregroundStyle(Color.secondary)
                }
                if found.count >= Self.limit { Text("Only the first \(Self.limit) are shown.").foregroundStyle(Color.secondary) }
            }
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search in this book")
            .navigationTitle("Search")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
            .task(id: query) { await search() }
        }
    }

    private func search() async {
        (found, isDone) = ([], false)
        let query = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard query.count >= 2, let file, (try? await Task.sleep(for: .milliseconds(350))) != nil else { return }
        let work = Task.detached { () -> [(Int, Books.Match)] in
            // Its own copy: the one on the screen belongs to the main thread.
            guard let document = PDFDocument(url: file) else { return [] }
            var all: [(Int, Books.Match)] = []
            for index in 0..<document.pageCount {
                if Task.isCancelled || all.count >= Self.limit { break }
                autoreleasepool { all += Books.find(query, in: document.page(at: index)?.string ?? "").map { (index, $0) } }
            }
            return all
        }
        let result = await withTaskCancellationHandler { await work.value } onCancel: { work.cancel() }
        guard !Task.isCancelled else { return }
        (found, isDone) = (result.prefix(Self.limit).map { Found(page: $0.0, match: $0.1) }, true)
    }
}
