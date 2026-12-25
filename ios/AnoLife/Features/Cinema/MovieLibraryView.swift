import AnoCore
import SwiftUI

/// The user's own movies. Works without internet.
struct MovieLibraryView: View {
    enum Shelf {
        case watchlist, watched, favourites

        var title: String {
            switch self {
            case .watchlist: "Watchlist"
            case .watched: "Watched"
            case .favourites: "Favourites"
            }
        }

        var hint: String {
            switch self {
            case .watchlist: "Open a movie or series and tap Watchlist."
            case .watched: "Open a movie and tap Watched. A series appears here once you have seen every episode."
            case .favourites: "Open a movie or series and tap Favourite."
            }
        }

        func contains(_ movie: MovieRecord) -> Bool {
            switch self {
            case .watchlist: movie.isWatchlisted
            case .watched: movie.isWatched
            case .favourites: movie.isFavourite
            }
        }
    }

    private enum Order: String, CaseIterable {
        case recent = "Newest first", title = "Title", stars = "Your rating"
    }

    let shelf: Shelf

    @Environment(\.managedObjectContext) private var context
    @FetchRequest(sortDescriptors: [SortDescriptor(\.title)]) private var movies: FetchedResults<MovieRecord>
    @State private var search = ""
    @State private var order = Order.recent
    @State private var errorMessage: String?

    var body: some View {
        let all = movies.filter(shelf.contains)
        let shown = sorted(all.filter { TextSearch.matches(search, in: [$0.title, $0.review]) })
        BrandList(shown) { record in
            NavigationLink { MovieDetailView(movie: record.movie).inCinema() } label: { MovieRow(record: record) }
                .swipeActions(edge: .leading) {
                    if shelf == .watchlist {
                        Button("Watched", systemImage: "eye") { perform { try $0.addViewing(record.movie, on: Date()) } }.tint(.green)
                    }
                }
                .swipeActions {
                    if shelf == .watchlist {
                        Button("Remove", systemImage: "bookmark.slash", role: .destructive) { perform { try $0.setWatchlisted(record.movie, false) } }
                    } else if shelf == .favourites {
                        Button("Remove", systemImage: "heart.slash", role: .destructive) { perform { try $0.setFavourite(record.movie, false) } }
                    }
                }
        }
        .overlay {
            if all.isEmpty {
                ContentUnavailableView("Nothing here yet", systemImage: "film", description: Text(shelf.hint))
            } else if shown.isEmpty {
                ContentUnavailableView.search(text: search)
            }
        }
        .searchable(text: $search, prompt: "Search your list")
        .navigationTitle(shelf.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            BarItem(placement: .topBarTrailing) {
                Menu {
                    Picker("Sort", selection: $order) { ForEach(Order.allCases, id: \.self) { Text($0.rawValue).tag($0) } }
                } label: { BarIcon("Sort", "arrow.up.arrow.down", .cinema) }
            }
        }
        .errorAlert($errorMessage)
    }

    private func sorted(_ list: [MovieRecord]) -> [MovieRecord] {
        switch order {
        case .title: list
        case .stars: list.sorted { $0.stars > $1.stars }
        case .recent:
            list.sorted { a, b in
                shelf == .watched ? (a.lastWatched ?? .distantPast) > (b.lastWatched ?? .distantPast)
                    : (a.addedAt ?? .distantPast) > (b.addedAt ?? .distantPast)
            }
        }
    }

    private func perform(_ action: (CinemaStore) throws -> Void) {
        do { try action(CinemaStore(context: context)) } catch { errorMessage = error.cinemaMessage }
    }
}

struct CollectionListView: View {
    @Environment(\.managedObjectContext) private var context
    @FetchRequest(sortDescriptors: [SortDescriptor(\.title)], animation: .snappy) private var collections: FetchedResults<CollectionRecord>
    @State private var name: String?
    @State private var errorMessage: String?

    var body: some View {
        BrandList(collections) { collection in
            NavigationLink { CollectionView(collection: collection).inCinema() } label: {
                LabeledContent(collection.title, value: "\(collection.movies?.count ?? 0)")
            }
            .swipeActions {
                Button("Delete", systemImage: "trash", role: .destructive) { perform { try $0.delete(collection) } }
            }
        }
        .overlay {
            if collections.isEmpty {
                ContentUnavailableView("No collections yet", systemImage: "square.stack", description: Text("Tap + to make one, such as “Family favourites”."))
            }
        }
        .navigationTitle("Collections")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { BarItem(placement: .topBarTrailing) { Button { name = "" } label: { BarIcon("Add collection", "plus", .cinema) } } }
        .alert("New collection", isPresented: $name.isPresent()) {
            TextField("Name", text: Binding(get: { name ?? "" }, set: { name = $0 }))
            Button("Cancel", role: .cancel) {}
            Button("Create") {
                let title = name ?? ""
                perform { try $0.save(nil, title: title) }
            }
        }
        .errorAlert($errorMessage)
    }

    private func perform(_ action: (CinemaStore) throws -> Void) {
        do { try action(CinemaStore(context: context)) } catch { errorMessage = error.cinemaMessage }
    }
}

private struct CollectionView: View {
    @ObservedObject var collection: CollectionRecord

    @Environment(\.managedObjectContext) private var context
    @State private var errorMessage: String?

    var body: some View {
        let movies = (collection.movies ?? []).sorted { $0.title < $1.title }
        BrandList(movies) { record in
            NavigationLink { MovieDetailView(movie: record.movie).inCinema() } label: { MovieRow(record: record) }
                .swipeActions {
                    Button("Remove", systemImage: "minus.circle", role: .destructive) {
                        do { try CinemaStore(context: context).set(record.movie, in: collection, false) } catch { errorMessage = error.cinemaMessage }
                    }
                }
        }
        .overlay {
            if movies.isEmpty {
                ContentUnavailableView("Empty for now", systemImage: "film", description: Text("Open a movie or series, tap ••• and choose this collection."))
            }
        }
        .navigationTitle(collection.title)
        .navigationBarTitleDisplayMode(.inline)
        .errorAlert($errorMessage)
    }
}

/// Draws a random movie that fits what the user is in the mood for.
struct RouletteView: View {
    @Environment(\.managedObjectContext) private var context
    @FetchRequest(sortDescriptors: []) private var movies: FetchedResults<MovieRecord>
    @State private var fromWatchlist = false
    @State private var genres: Set<Int> = []
    @State private var decade: Int?
    @State private var longest: Int?
    @State private var minimumScore = 6.0
    @State private var excludesWatched = true
    @State private var pick: Movie?
    @State private var isDrawing = false
    @State private var message: String?

    var body: some View {
        let names = CinemaCache.genres.load() ?? [:]
        BrandForm {
            if let pick {
                Section("Tonight's movie") {
                    NavigationLink { MovieDetailView(movie: pick).inCinema() } label: {
                        HStack(spacing: 14) {
                            PosterView(movie: pick, width: 90)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(pick.title).font(.title3.bold())
                                if let year = pick.year { Text(verbatim: "\(year)").foregroundStyle(Color.secondary) }
                            }
                        }
                        .accessibilityElement(children: .combine)
                    }
                    .id(pick.id)
                    .transition(.scale.combined(with: .opacity))
                }
            }
            Section {
                Button { Task { await draw() } } label: {
                    Label(pick == nil ? "Pick a movie" : "Pick another", systemImage: "dice.fill").frame(maxWidth: .infinity)
                }
                .bold()
                .disabled(isDrawing)
                .sensoryFeedback(.success, trigger: pick?.id)
            } footer: {
                if let message { Text(message) }
            }
            Section("Choose from") {
                Picker("Choose from", selection: $fromWatchlist) {
                    Text("All movies").tag(false)
                    Text("My watchlist").tag(true)
                }
                .pickerStyle(.segmented)
            }
            Section {
                if !names.isEmpty {
                    NavigationLink {
                        GenrePicker(names: names, chosen: $genres).inCinema()
                    } label: {
                        LabeledContent("Genres", value: genres.isEmpty ? "Any" : genres.compactMap { names[$0] }.sorted().joined(separator: ", "))
                    }
                }
                Picker("Released", selection: $decade) {
                    Text("Any time").tag(Int?.none)
                    ForEach(Array(stride(from: Calendar.current.component(.year, from: Date()) / 10 * 10, through: 1930, by: -10)), id: \.self) { year in
                        Text(verbatim: "\(year)s").tag(Optional(year))
                    }
                }
                Picker("Length", selection: $longest) {
                    Text("Any").tag(Int?.none)
                    ForEach([90, 120, 150], id: \.self) { Text("Up to \(MovieFormat.minutes($0))").tag(Optional($0)) }
                }
                Stepper("TMDB score from \(minimumScore.formatted())", value: $minimumScore, in: 0...9, step: 0.5)
                Toggle("Leave out what I've watched", isOn: $excludesWatched)
            }
        }
        .navigationTitle("Roulette")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func draw() async {
        isDrawing = true
        defer { isDrawing = false }
        var filter = MovieFilter(genres: genres, fromYear: decade, toYear: decade.map { $0 + 9 }, maximumMinutes: longest,
                                 minimumScore: minimumScore > 0 ? minimumScore : nil)
        filter.minimumScoreCount = 100
        let watched = Set(movies.filter(\.isWatched).map { Int($0.tmdbID) })
        var excluded = excludesWatched ? watched : []
        if let pick { excluded.insert(pick.id) }
        do {
            let found: Movie?
            if fromWatchlist {
                found = movies.filter { $0.isWatchlisted && !$0.isSeries && !excluded.contains(Int($0.tmdbID)) }
                    .compactMap(\.details).filter(filter.matches).randomElement()?.movie
            } else {
                found = try await CinemaService().roulette(filter, excluding: excluded)
            }
            if let found {
                withAnimation(.bouncy) { pick = found }
                message = nil
            } else {
                message = pick == nil ? "Nothing fits. Try fewer limits." : "Nothing else fits. Try fewer limits."
            }
        } catch where error.isCancelled {
        } catch {
            message = error.cinemaMessage
        }
    }
}

private struct GenrePicker: View {
    let names: [Int: String]
    @Binding var chosen: Set<Int>

    var body: some View {
        BrandList(names.sorted { $0.value < $1.value }, id: \.key) { id, name in
            Button {
                if chosen.remove(id) == nil { chosen.insert(id) }
            } label: {
                HStack {
                    Text(name).foregroundStyle(Color.primary)
                    Spacer()
                    if chosen.contains(id) { Image(systemName: "checkmark").foregroundStyle(.tint) }
                }
                .contentShape(Rectangle())
            }
            .accessibilityAddTraits(chosen.contains(id) ? .isSelected : [])
        }
        .navigationTitle("Genres")
        .toolbar {
            BarItem(placement: .topBarTrailing) {
                if !chosen.isEmpty { Button { chosen = [] } label: { BarIcon("Clear", "xmark", .cinema) } }
            }
        }
    }
}
