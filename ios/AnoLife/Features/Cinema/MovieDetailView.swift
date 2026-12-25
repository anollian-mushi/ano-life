import AnoCore
import SwiftUI

struct MovieDetailView: View {
    let movie: Movie

    @Environment(\.managedObjectContext) private var context
    @AppStorage(SettingsKey.hidesPlots) private var hidesPlots = false
    @FetchRequest private var records: FetchedResults<MovieRecord>
    @FetchRequest(sortDescriptors: [SortDescriptor(\.title)]) private var collections: FetchedResults<CollectionRecord>
    @FetchRequest(sortDescriptors: [SortDescriptor(\.date, order: .reverse)]) private var nights: FetchedResults<NightRecord>
    @State private var details: MovieDetails?
    @State private var message: String?
    @State private var showsPlot = false
    @State private var isReviewing = false
    @State private var isDating = false
    @State private var isSharing = false
    @State private var isTickingAll = false
    @State private var isForgetting = false
    @State private var newCollection: String?
    @State private var errorMessage: String?

    init(movie: Movie) {
        self.movie = movie
        _records = FetchRequest(sortDescriptors: [], predicate: NSPredicate(format: "tmdbID == %lld", Int64(movie.id)))
    }

    private var record: MovieRecord? { records.first }
    /// The most complete information at hand.
    private var known: MovieDetails? { details ?? record?.details }
    private var shown: Movie { known?.movie ?? movie }

    var body: some View {
        BrandList {
            header.listRowInsets(EdgeInsets()).listRowBackground(Color.clear)
            Section { actions }
            if let known, let info = known.series {
                SeriesSections(movie: shown, details: known, info: info, record: record) { action in perform(action) }
            }
            Section {
                StarsPicker(stars: Int(record?.stars ?? 0)) { stars in perform { try $0.setStars(shown, stars, details: known) } }
            } header: {
                Text("Your rating")
            } footer: {
                Text("Only yours. It stays on this iPhone and in your backups.")
            }
            if !shown.overview.isEmpty {
                Section("Plot") {
                    if hidesPlots && !showsPlot {
                        Button("Show the plot", systemImage: "eye") { showsPlot = true }
                    } else {
                        Text(shown.overview).textSelection(.enabled)
                    }
                }
            }
            Section("Your review") {
                if let review = record?.review, !review.isEmpty { Text(review) }
                Button(record?.review.isEmpty ?? true ? "Write a review" : "Edit review", systemImage: "square.and.pencil") { isReviewing = true }
            }
            if let history = record?.history, !history.isEmpty {
                Section("Watched on") {
                    ForEach(history) { viewing in
                        Text(viewing.date ?? .now, format: .dateTime.weekday().day().month().year())
                            .swipeActions {
                                Button("Delete", systemImage: "trash", role: .destructive) { perform { try $0.delete(viewing) } }
                            }
                    }
                    Button("Add a date", systemImage: "calendar.badge.plus") { isDating = true }
                }
            }
            if let known { credits(known) }
            Section {
                if let url = TMDB.webPage(movie.id) { Link(destination: url) { Label("Open on TMDB", systemImage: "safari") } }
            } footer: {
                if let message { Text(message) } else { Text("Information and pictures from TMDB.") }
            }
        }
        .navigationTitle(shown.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { BarItem(placement: .topBarTrailing) { menu } }
        .task { await load() }
        .sheet(isPresented: $isReviewing) {
            ReviewEditor(title: shown.title, text: record?.review ?? "") { text in try CinemaStore(context: context).setReview(shown, text, details: known) }
                .cinemaSheet()
        }
        .sheet(isPresented: $isDating) {
            DateSheet { date in perform { try $0.addViewing(shown, on: date, details: known) } }
                .cinemaSheet()
        }
        .sheet(isPresented: $isSharing) { ShareTicketView(movie: shown, ticket: Ticket(movie: shown, record: record)).darkCinemaSheet() }
        .alert("New collection", isPresented: $newCollection.isPresent()) {
            TextField("Name", text: Binding(get: { newCollection ?? "" }, set: { newCollection = $0 }))
            Button("Cancel", role: .cancel) {}
            Button("Create") {
                let name = newCollection ?? ""
                perform { try $0.set(shown, in: $0.save(nil, title: name), true, details: known) }
            }
        }
        .confirmationDialog("Have you seen every episode so far?", isPresented: $isTickingAll, titleVisibility: .visible) {
            Button("Yes, tick them all") { perform { try $0.addViewing(shown, on: Date(), details: known) } }
        }
        .confirmationDialog("Untick every episode?", isPresented: $isForgetting, titleVisibility: .visible) {
            Button("Untick all", role: .destructive) { perform { try $0.setEpisodes(shown, Array(record?.watchedEpisodes ?? []), false, details: known) } }
        } message: {
            Text((record?.episodes ?? []).contains { $0.hasOpinion } ? "The stars and words you gave to episodes are deleted. Your rating and review of the series stay." : "Your rating and review stay.")
        }
        .errorAlert($errorMessage)
    }

    private var length: String? {
        guard shown.isSeries else { return nil }
        guard let info = known?.series else { return "TV series" }
        let seasons = info.regularSeasons.count
        return seasons == 1 ? "1 season" : "\(seasons) seasons"
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let path = known?.backdropPath { BackdropView(path: path) }
            HStack(alignment: .top, spacing: 16) {
                PosterView(movie: shown, width: 110)
                VStack(alignment: .leading, spacing: 6) {
                    Text(shown.title).font(.title2.bold())
                    Text([MovieFormat.date(shown.releaseDate) ?? shown.year.map { "\($0)" }, known?.runtime.map(MovieFormat.minutes), length]
                        .compactMap { $0 }.joined(separator: " · "))
                        .foregroundStyle(Color.secondary)
                    let names = CinemaCache.genreNames
                    Text(shown.genreIDs.compactMap { names[$0] }.joined(separator: ", ")).font(.footnote).foregroundStyle(Color.secondary)
                    if shown.scoreCount > 0 {
                        Label("\(shown.score.formatted(.number.precision(.fractionLength(1)))) on TMDB", systemImage: "chart.bar.fill")
                            .font(.footnote.weight(.semibold))
                            .accessibilityLabel("TMDB score \(shown.score.formatted(.number.precision(.fractionLength(1)))) of 10")
                    }
                    if let tagline = known?.tagline, !tagline.isEmpty { Text(tagline).font(.footnote).italic() }
                }
            }
        }
        .padding(.vertical, 8)
    }

    @ViewBuilder
    private var actions: some View {
        let isListed = record?.isWatchlisted ?? false, isFavourite = record?.isFavourite ?? false, isWatched = record?.isWatched ?? false
        HStack(spacing: 0) {
            action(isListed ? "On watchlist" : "Watchlist", isListed ? "bookmark.fill" : "bookmark", isOn: isListed) {
                perform { try $0.setWatchlisted(shown, !isListed, details: known) }
            }
            if shown.isSeries {
                action(isWatched ? "Watched" : "Watched all", isWatched ? "eye.fill" : "eye", isOn: isWatched) {
                    if !isWatched { isTickingAll = true }
                }
            } else {
                action(isWatched ? "Watched again" : "Watched", isWatched ? "eye.fill" : "eye", isOn: isWatched) {
                    perform { try $0.addViewing(shown, on: Date(), details: known) }
                }
            }
            action("Favourite", isFavourite ? "heart.fill" : "heart", isOn: isFavourite) {
                perform { try $0.setFavourite(shown, !isFavourite, details: known) }
            }
        }
    }

    private func action(_ title: String, _ symbol: String, isOn: Bool, _ run: @escaping () -> Void) -> some View {
        Button(action: run) {
            VStack(spacing: 4) {
                Image(systemName: symbol).font(.title2).foregroundStyle(isOn ? Theme.highlight : Color.white).frame(height: 28)
                Text(title).font(.caption)
            }
            .frame(maxWidth: .infinity, minHeight: 56)
            .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .sensoryFeedback(.impact(weight: .light), trigger: isOn)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private var menu: some View {
        Menu {
            Menu("Collections", systemImage: "square.stack") {
                ForEach(collections) { collection in
                    let isIn = collection.movies?.contains { $0.tmdbID == Int64(movie.id) } ?? false
                    Toggle(collection.title, isOn: Binding(get: { isIn }, set: { value in perform { try $0.set(shown, in: collection, value, details: known) } }))
                }
                Button("New collection", systemImage: "plus") { newCollection = "" }
            }
            if !nights.isEmpty {
                Menu("Add to movie night", systemImage: "popcorn") {
                    ForEach(nights) { night in
                        Button(night.title) { perform { try $0.add(shown, to: night, details: known) } }
                    }
                }
            }
            if let record, record.isSeries, record.isStarted {
                if !record.isFinished {
                    Button(record.isPaused ? "Go on with it" : "Stop watching for now", systemImage: record.isPaused ? "play" : "pause") {
                        perform { try $0.setPaused(shown, !record.isPaused) }
                    }
                }
                Button("Untick every episode", systemImage: "arrow.uturn.backward", role: .destructive) { isForgetting = true }
            }
            Button("Share a ticket", systemImage: "ticket") { isSharing = true }
            if let url = TMDB.webPage(movie.id) { ShareLink("Share the link", item: url, subject: Text(shown.title), message: Text(shown.title)) }
        } label: {
            BarIcon("More", "ellipsis", .cinema)
        }
    }

    @ViewBuilder
    private func credits(_ details: MovieDetails) -> some View {
        if let creators = details.series?.creators, !creators.isEmpty {
            Section("Created by") {
                ForEach(creators) { person in NavigationLink(person.name) { PersonView(person: person).inCinema() } }
            }
        }
        if !details.directors.isEmpty {
            Section(details.directors.count == 1 ? "Director" : "Directors") {
                ForEach(details.directors) { person in NavigationLink(person.name) { PersonView(person: person).inCinema() } }
            }
        }
        if !details.cast.isEmpty {
            Section("Cast") {
                ForEach(details.cast) { person in
                    NavigationLink { PersonView(person: person).inCinema() } label: {
                        VStack(alignment: .leading) {
                            Text(person.name)
                            if let role = person.role, !role.isEmpty { Text(role).font(.footnote).foregroundStyle(Color.secondary) }
                        }
                    }
                }
            }
        }
    }

    private func load() async {
        // The saved copy is good enough for a week, or a day when new episodes can come.
        let days = movie.isSeries ? 1.0 : 7
        if details == nil, let record, let at = record.detailsAt, let saved = record.details, abs(at.timeIntervalSinceNow) < days * 86_400 {
            details = saved
            return
        }
        guard details == nil else { return }
        do {
            let fresh = try await CinemaService().details(movie.id)
            details = fresh
            try CinemaStore(context: context).keep(fresh)
            message = nil
        } catch where error.isCancelled {
        } catch {
            message = record?.details == nil ? error.cinemaMessage : "Shown from the copy on this iPhone. \(error.cinemaMessage)"
        }
    }

    private func perform(_ action: (CinemaStore) throws -> Void) {
        do { try action(CinemaStore(context: context)) } catch { errorMessage = error.cinemaMessage }
    }
}

private struct BackdropView: View {
    let path: String
    @State private var image: UIImage?

    var body: some View {
        Theme.navy
            .aspectRatio(16 / 9, contentMode: .fit)
            .overlay { if let image { Image(uiImage: image).resizable().scaledToFill() } }
            .clipShape(RoundedRectangle(cornerRadius: Theme.cornerRadius))
            .accessibilityHidden(true)
            .task { image = await PosterLoader.image(path, .wide) }
    }
}

private struct ReviewEditor: View {
    let title: String
    @State var text: String
    let save: (String) throws -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            BrandForm {
                Section(title) {
                    TextField("What did you think?", text: $text, axis: .vertical).lineLimit(8...).accessibilityIdentifier("reviewText")
                }
            }
            .navigationTitle("Your review")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        do {
                            try save(text)
                            dismiss()
                        } catch {
                            errorMessage = error.cinemaMessage
                        }
                    }
                }
            }
            .errorAlert($errorMessage)
        }
        .interactiveDismissDisabled()
    }
}

private struct DateSheet: View {
    let add: (Date) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var date = Date()

    var body: some View {
        NavigationStack {
            BrandForm { DatePicker("Watched on", selection: $date, in: ...Date(), displayedComponents: .date).datePickerStyle(.graphical) }
                .navigationTitle("Add a date")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Add") {
                            add(date)
                            dismiss()
                        }
                    }
                }
        }
        .presentationDetents([.medium, .large])
    }
}

struct PersonView: View {
    let person: MoviePerson
    @State private var details: PersonDetails?
    @State private var message: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                if let details {
                    if !details.biography.isEmpty {
                        DisclosureGroup("About") { Text(details.biography).font(.footnote).frame(maxWidth: .infinity, alignment: .leading).padding(.top, 6) }
                    }
                    section("Directed", details.directed)
                    section("Acted in", details.actedIn)
                } else if let message {
                    ContentUnavailableView("Not available", systemImage: "person.crop.circle", description: Text(message))
                } else {
                    ProgressView().frame(maxWidth: .infinity).padding(40)
                }
            }
            .padding()
        }
        .background(PageBackground())
        .navigationTitle(person.name)
        .navigationBarTitleDisplayMode(.inline)
        .task {
            guard details == nil else { return }
            do {
                details = try await CinemaService().person(person.id)
            } catch where error.isCancelled {
            } catch {
                message = error.cinemaMessage
            }
        }
    }

    @ViewBuilder
    private func section(_ title: String, _ movies: [Movie]) -> some View {
        if !movies.isEmpty {
            Text(title).font(.title3.bold()).accessibilityAddTraits(.isHeader)
            MovieGrid(movies: Array(movies.prefix(60)))
        }
    }
}
