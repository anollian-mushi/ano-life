import AnoCore
import SwiftUI

/// The AnoCinema tab.
struct CinemaView: View {
    @EnvironmentObject private var services: AppServices
    @Environment(\.managedObjectContext) private var context
    @StateObject private var feed = CinemaFeed()
    @State private var query = ""
    @Environment(\.palette) private var palette
    @FetchRequest(sortDescriptors: [SortDescriptor(\.date)]) private var nights: FetchedResults<NightRecord>
    @FetchRequest(sortDescriptors: [SortDescriptor(\.title)], predicate: NSPredicate(format: "isWatchlisted == YES"))
    private var waiting: FetchedResults<MovieRecord>
    @FetchRequest(sortDescriptors: [], predicate: NSPredicate(format: "tmdbID < 0 AND isFinished == NO"), animation: .snappy)
    private var series: FetchedResults<MovieRecord>
    @State private var errorMessage: String?

    var body: some View {
        ScrollView {
            if query.trimmingCharacters(in: .whitespaces).isEmpty {
                home
            } else {
                MovieSearchResults(query: query)
            }
        }
        // The whole screen, also around the keyboard and while the page has little on it.
        .frame(maxWidth: .infinity)
        .background { Color(rgb: palette.cinema[2]).ignoresSafeArea() }
        // A cinema is dark, in every set and in light mode too.
        .environment(\.colorScheme, .dark)
        .searchable(text: $query, prompt: "Movies, series and people")
        .errorAlert($errorMessage)
        .sectionBar(.cinema, "AnoCinema")
        .toolbar {
            BarItem(placement: .topBarTrailing) {
                NavigationLink { CinemaSettingsView().inCinema() } label: { BarIcon("AnoCinema settings", "slider.horizontal.3", .cinema) }
            }
        }
        .refreshable { await load(force: true) }
        // Also runs when coming back from a movie, so suggestions follow a new rating.
        .task { await load() }
    }

    private func load(force: Bool = false) async {
        await feed.load(CinemaStore(context: context), force: force)
        services.refresh()
    }

    private var home: some View {
        VStack(alignment: .leading, spacing: 24) {
            hero
            if !feed.hasKey { setup }
            if let message = feed.message {
                Label(message, systemImage: "wifi.exclamationmark").font(.footnote).foregroundStyle(Color.secondary).padding(.horizontal)
            }
            if let night = nights.first(where: { ($0.date ?? .distantPast) > Date() }) {
                NavigationLink { NightListView().inCinema() } label: { NightTicket(night: night) }.buttonStyle(.plain).padding(.horizontal)
            }
            let going = series.filter(\.isGoingOn).sorted { ($0.lastWatched ?? .distantPast) > ($1.lastWatched ?? .distantPast) }
            if !going.isEmpty {
                row("Continue watching") {
                    ForEach(going) { record in
                        ContinueTile(record: record) { key in
                            do { try CinemaStore(context: context).setEpisodes(record.movie, [key], true) } catch { errorMessage = error.cinemaMessage }
                        }
                    }
                }
            }
            if !waiting.isEmpty { row("Your watchlist") { ForEach(waiting) { MovieTile(movie: $0.movie) } } }
            CinemaShortcuts()
            if feed.suggestions.count > 1 {
                row("For you") { ForEach(feed.suggestions.dropFirst()) { MovieTile(movie: $0.movie, note: $0.reason) } }
            } else if feed.hasKey && feed.suggestions.isEmpty {
                Text("Rate at least \(MovieTaste.minimumMovies) movies or series you have seen, and your suggestions appear here. Your ratings stay on this iPhone.")
                    .font(.footnote).foregroundStyle(Color.secondary).padding(.horizontal)
            }
            movies("Trending this week", feed.trending)
            movies("Series this week", feed.trendingSeries)
            movies("Popular movies", feed.popular)
            movies("Coming soon", feed.upcoming, showsDate: true)
            if !feed.genres.isEmpty { genres("Movie genres", feed.genres, areSeries: false) }
            if !feed.seriesGenres.isEmpty { genres("Series genres", feed.seriesGenres, areSeries: true) }
            TMDBNotice().padding()
        }
        .padding(.bottom)
    }

    private var setup: some View {
        Card(title: "Connect to TMDB", systemImage: "key", section: .cinema) {
            Text("Movie information comes from The Movie Database. Add your own free key once to search and discover movies.")
            NavigationLink("Add key") { CinemaSettingsView().inCinema() }.buttonStyle(.brand)
        }
        .padding(.horizontal)
    }

    @ViewBuilder
    private var hero: some View {
        if let top = feed.suggestions.first {
            CinemaHero(movie: top.movie, reason: top.reason) { await load() }
        } else if let first = feed.trending.first {
            CinemaHero(movie: first, reason: "Trending this week") { await load() }
        } else if let first = feed.trendingSeries.first {
            CinemaHero(movie: first, reason: "Series of the week") { await load() }
        } else {
            VStack(spacing: 8) {
                Text("What shall we watch?").font(.brand(24, relativeTo: .title))
                Text("Search above, or let the roulette choose a movie.").font(.subheadline).opacity(0.9)
            }
            .foregroundStyle(.white)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.top, 320).padding(.bottom, 12).padding(.horizontal, 20)
            .background {
                ZStack {
                    SectionArt(section: .cinema)
                    LighthouseArt()
                    LinearGradient(colors: [.clear, Color(rgb: palette.cinema[2])], startPoint: .center, endPoint: .bottom)
                }
                .clipped()
                .reachingTheTop(Color(rgb: palette.cinema[2]))
                .accessibilityHidden(true)
            }
            .shadingTheBar()
        }
    }

    private func row(_ title: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(title).padding(.horizontal, 12)
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: 12) { content() }.padding(.horizontal)
            }
        }
    }

    @ViewBuilder
    private func movies(_ title: String, _ list: [Movie], showsDate: Bool = false) -> some View {
        if !list.isEmpty {
            row(title) { ForEach(list) { MovieTile(movie: $0, note: showsDate ? MovieFormat.date($0.releaseDate) : nil) } }
        }
    }

    private func genres(_ title: String, _ names: [Int: String], areSeries: Bool) -> some View {
        row(title) {
            ForEach(names.sorted { $0.value < $1.value }, id: \.key) { id, name in
                NavigationLink(name) { MovieBrowseView(title: name, filter: MovieFilter(genres: [id]), areSeries: areSeries).inCinema() }
                    .buttonStyle(.bordered)
                    .buttonBorderShape(.capsule)
            }
        }
    }
}

enum MovieFormat {
    /// TMDB's dates are days without a time zone.
    static func date(_ text: String) -> String? {
        guard let date = try? Date(text, strategy: Date.ISO8601FormatStyle(timeZone: .gmt).year().month().day()) else { return nil }
        var style = Date.FormatStyle(date: .abbreviated, time: .omitted)
        style.timeZone = .gmt
        return date.formatted(style)
    }

    static func minutes(_ minutes: Int) -> String { minutes < 60 ? "\(minutes) min" : "\(minutes / 60) h \(minutes % 60) min" }
}

/// Ways into the user's own movies.
private struct CinemaShortcuts: View {
    @FetchRequest(sortDescriptors: []) private var movies: FetchedResults<MovieRecord>
    @FetchRequest(sortDescriptors: []) private var collections: FetchedResults<CollectionRecord>
    @FetchRequest(sortDescriptors: []) private var nights: FetchedResults<NightRecord>

    var body: some View {
        TileLayout(minimum: 100, spacing: 12) {
            tile("Watchlist", "bookmark", movies.filter(\.isWatchlisted).count) { MovieLibraryView(shelf: .watchlist) }
            tile("Watched", "eye", movies.filter(\.isWatched).count) { MovieLibraryView(shelf: .watched) }
            tile("Favourites", "heart", movies.filter(\.isFavourite).count) { MovieLibraryView(shelf: .favourites) }
            tile("Collections", "square.stack", collections.count) { CollectionListView() }
            tile("Roulette", "dice", nil) { RouletteView() }
            tile("Movie nights", "popcorn", nights.count) { NightListView() }
        }
        .padding(.horizontal)
    }

    private func tile(_ title: String, _ symbol: String, _ count: Int?, @ViewBuilder destination: () -> some View) -> some View {
        NavigationLink(destination: destination().inCinema()) {
            VStack(spacing: 6) {
                Image(systemName: symbol).font(.title2).foregroundStyle(.tint).frame(height: 26)
                Text(title).font(.footnote.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.7)
                Text(count.map { "\($0)" } ?? "Surprise me").font(.caption2).foregroundStyle(Color.secondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(.white.opacity(0.1), in: RoundedRectangle(cornerRadius: Theme.cornerRadius))
            .accessibilityElement(children: .combine)
        }
        .buttonStyle(.plain)
    }
}

private struct MovieSearchResults: View {
    let query: String
    @State private var movies: [Movie] = []
    @State private var people: [MoviePerson] = []
    @State private var searched = ""
    @State private var message: String?

    var body: some View {
        VStack {
            if let message {
                ContentUnavailableView("Search isn't available", systemImage: "magnifyingglass", description: Text(message))
            } else if !movies.isEmpty || !people.isEmpty {
                if !people.isEmpty { PeopleRow(people: people) }
                MovieGrid(movies: movies).padding()
            } else if searched == query {
                ContentUnavailableView("Nothing called “\(query)”", systemImage: "magnifyingglass",
                                       description: Text("Check the spelling, or try the original title. TMDB has most movies and series, but not everything."))
            } else {
                ProgressView("Searching").controlSize(.large).padding(.top, 120)
            }
        }
        .frame(maxWidth: .infinity)
        .task(id: query) {
            // Waits for a pause in typing.
            try? await Task.sleep(for: .milliseconds(400))
            guard !Task.isCancelled else { return }
            do {
                let page = try await CinemaService().page(.search(query, page: 1))
                (movies, people) = (page.movies, page.people)
                message = nil
            } catch where error.isCancelled {
                return
            } catch {
                message = error.cinemaMessage
            }
            searched = query
        }
    }
}

private struct PeopleRow: View {
    let people: [MoviePerson]

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(people) { person in
                    NavigationLink { PersonView(person: person).inCinema() } label: {
                        Label(person.name, systemImage: "person.fill").font(.subheadline.weight(.semibold))
                            .padding(.horizontal, 14).frame(minHeight: 40).background(.white.opacity(0.12), in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal).padding(.top, 12)
        }
    }
}

/// Every movie or series that fits a filter, loaded page by page.
struct MovieBrowseView: View {
    let title: String
    let filter: MovieFilter
    var areSeries = false

    @State private var movies: [Movie] = []
    @State private var page = 0
    @State private var lastPage = 1
    @State private var message: String?

    var body: some View {
        ScrollView {
            MovieGrid(movies: movies).padding()
            if let message {
                Text(message).foregroundStyle(Color.secondary)
                Button("Try again") { Task { await loadMore() } }.padding()
            } else if page < lastPage {
                ProgressView().padding().frame(maxWidth: .infinity).id(page).task { await loadMore() }
            }
        }
        .background(PageBackground())
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func loadMore() async {
        do {
            let next = try await CinemaService().page(areSeries ? .discoverSeries(filter, page: page + 1) : .discover(filter, page: page + 1))
            let known = Set(movies.map(\.id))
            movies += next.movies.filter { !known.contains($0.id) }
            lastPage = next.totalPages
            page += 1
            message = nil
        } catch where error.isCancelled {
        } catch {
            message = error.cinemaMessage
        }
    }
}
