import AnoCore
import PDFKit
import SwiftUI
import UniformTypeIdentifiers

/// The user's own PDFs.
struct ShelfView: View {
    @Environment(\.managedObjectContext) private var context
    @Environment(\.palette) private var palette
    @FetchRequest(sortDescriptors: [SortDescriptor(\.addedAt, order: .reverse)], animation: .snappy) private var books: FetchedResults<BookRecord>
    @State private var isAdding = false
    @State private var isCopying = false
    @State private var reading: BookRecord?
    @State private var renaming: BookRecord?
    @State private var newTitle = ""
    @State private var deleting: BookRecord?
    @State private var errorMessage: String?

    var body: some View {
        let current = books.filter { $0.openedAt != nil }.max { ($0.openedAt ?? .distantPast) < ($1.openedAt ?? .distantPast) }
        SectionPage(section: .mind, title: "Books") {
            header(current)
        } content: {
            HStack {
                SectionTitle("All books")
                Spacer()
                if isCopying { ProgressView() } else { Button("Add a PDF", systemImage: "plus") { isAdding = true }.fontWeight(.semibold) }
            }
            if books.isEmpty {
                Text("Add a PDF from Files or iCloud Drive. AnoLife keeps its own copy, and your original stays as it is.").foregroundStyle(Color.secondary)
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 16, alignment: .top)], spacing: 22) {
                ForEach(books) { book in
                    Button { reading = book } label: {
                        VStack(spacing: 10) {
                            BookCover(book: book)
                            ProgressLine(share: book.progress)
                            Text(book.title).font(.footnote.weight(.semibold)).foregroundStyle(Color.primary).lineLimit(2, reservesSpace: true)
                                .multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .topLeading)
                        }
                    }
                    .buttonStyle(.press)
                    .accessibilityElement(children: .ignore)
                    .accessibilityAddTraits(.isButton)
                    .accessibilityLabel("\(book.title), \(Int((book.progress * 100).rounded())) percent read")
                    .contextMenu {
                        Button("Rename", systemImage: "pencil") {
                            newTitle = book.title
                            renaming = book
                        }
                        Button("Delete", systemImage: "trash", role: .destructive) { deleting = book }
                    }
                }
            }
        }
        .fileImporter(isPresented: $isAdding, allowedContentTypes: [.pdf], allowsMultipleSelection: true, onCompletion: add)
        .fullScreenCover(item: $reading) { BookReaderView(book: $0) }
        .alert("New name", isPresented: $renaming.isPresent(), presenting: renaming) { book in
            TextField("Name", text: $newTitle)
            Button("Save") { perform { try $0.rename(book, to: newTitle) } }
            Button("Cancel", role: .cancel) {}
        }
        .confirmationDialog("Delete this book?", isPresented: $deleting.isPresent(), titleVisibility: .visible, presenting: deleting) { book in
            Button("Delete the book and its marks", role: .destructive) { perform { try $0.delete(book) } }
        } message: { book in
            Text("“\(book.title)” and everything you marked in it are deleted from AnoLife. The file you added it from stays.")
        }
        .errorAlert($errorMessage)
        #if DEBUG
        .task { LaunchOptions.addTestBook(to: context) }
        #endif
    }

    @ViewBuilder
    private func header(_ current: BookRecord?) -> some View {
        if let current {
            Button { reading = current } label: {
                HStack(spacing: 18) {
                    BookCover(book: current).frame(width: 104)
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Continue reading").font(.footnote.weight(.semibold)).opacity(0.85)
                        Text(current.title).font(.brand(18, relativeTo: .title3)).lineLimit(3).minimumScaleFactor(0.75)
                        ProgressLine(share: current.progress)
                        Text("Page \(current.page + 1) of \(current.pageCount)").font(.footnote.weight(.semibold)).opacity(0.85)
                    }
                    .multilineTextAlignment(.leading)
                    Spacer(minLength: 0)
                }
                .foregroundStyle(.white)
                .padding(18)
                .background(.white.opacity(0.13), in: RoundedRectangle(cornerRadius: 26))
                .contentShape(RoundedRectangle(cornerRadius: 26))
            }
            .buttonStyle(.press)
            .accessibilityElement(children: .combine)
            .padding(.vertical, 22)
        } else {
            Text("Read, highlight and draw in your own PDFs.").font(.brand(20, relativeTo: .title2)).foregroundStyle(.white)
                .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 34)
        }
    }

    private func add(_ result: Result<[URL], Error>) {
        isCopying = true
        Task {
            defer { isCopying = false }
            do {
                for url in try result.get() {
                    let copy = try await Task.detached { try BookStore.copy(url, to: .books) }.value
                    try BookStore(context: context).add(copy.id, title: Books.title(fromFile: url.lastPathComponent), pages: copy.pages)
                }
            } catch {
                errorMessage = error.bookMessage
            }
        }
    }

    private func perform(_ action: (BookStore) throws -> Void) {
        do { try action(BookStore(context: context)) } catch { errorMessage = error.bookMessage }
    }
}

struct ProgressLine: View {
    let share: Double

    var body: some View {
        Capsule().fill(.gray.opacity(0.35)).frame(height: 5)
            .overlay(alignment: .leading) { GeometryReader { Capsule().fill(Theme.highlight).frame(width: $0.size.width * share) } }
            .clipShape(Capsule())
            .accessibilityHidden(true)
    }
}

/// Small pictures of the first pages.
enum BookCovers {
    private static let memory: NSCache<NSURL, UIImage> = {
        let cache = NSCache<NSURL, UIImage>()
        cache.countLimit = 100
        return cache
    }()

    static func inMemory(_ file: URL) -> UIImage? { memory.object(forKey: file as NSURL) }

    /// Nil when the file is missing or cannot be read.
    static func image(_ file: URL) async -> UIImage? {
        if let known = inMemory(file) { return known }
        let image = await Task.detached(priority: .userInitiated) { () -> UIImage? in
            guard let page = PDFDocument(url: file)?.page(at: 0) else { return nil }
            let picture = page.thumbnail(of: CGSize(width: 420, height: 600), for: .cropBox)
            return picture.size.width > 1 && picture.size.height > 1 ? picture : nil
        }.value
        if let image { memory.setObject(image, forKey: file as NSURL) }
        return image
    }
}

/// A bound book with its first page in front. Without one, a cover with the title, whose colour comes from the book's
/// identity, so it stays the same.
struct BookCover: View {
    @ObservedObject var book: BookRecord
    @State private var picture: UIImage?
    private static let colors: [(UInt32, UInt32)] = [(0xD9812F, 0x8F3B1F), (0x2C3F9E, 0x141247), (0x8F2549, 0x4A0A28), (0x1F7A68, 0x0C3D35), (0x6A45A8, 0x2D1A5E), (0xB0750F, 0x5E3604)]

    var body: some View {
        let pair = Self.colors[Int(book.id?.uuid.0 ?? 0) % Self.colors.count]
        let file = book.fileName.map(DiaryFiles.books.url), shown = picture ?? file.flatMap(BookCovers.inMemory)
        let shape = UnevenRoundedRectangle(topLeadingRadius: 5, bottomLeadingRadius: 5, bottomTrailingRadius: 13, topTrailingRadius: 13)
        shape.fill(LinearGradient(colors: [Color(rgb: pair.0), Color(rgb: pair.1)], startPoint: .topLeading, endPoint: .bottomTrailing))
            .aspectRatio(0.7, contentMode: .fit)
            .overlay {
                // A wide page, such as a slide, is shown whole on the coloured cover.
                if let shown { Image(uiImage: shown).resizable().aspectRatio(contentMode: shown.size.width > shown.size.height ? .fit : .fill) }
            }
            .overlay(alignment: .leading) { Color.black.opacity(shown == nil ? 0.18 : 0.1).frame(width: 7) }
            .overlay(alignment: .topLeading) {
                if shown == nil { Text(book.title).font(.custom("Unbounded-Bold", fixedSize: 12)).foregroundStyle(.white).multilineTextAlignment(.leading)
                    .lineLimit(6).minimumScaleFactor(0.7).padding(.leading, 15).padding(.trailing, 7).padding(.top, 15) }
            }
            .clipShape(shape)
            .shadow(color: Color(rgb: Palette.navy).opacity(0.25), radius: 8, y: 6)
            .accessibilityHidden(true)
            .task(id: book.id) { if let file { picture = await BookCovers.image(file) } }
    }
}
