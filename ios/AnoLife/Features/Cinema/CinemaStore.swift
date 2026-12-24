import AnoCore
import CoreData

/// All changes to the user's own movie data.
struct CinemaStore {
    let context: NSManagedObjectContext

    func record(for id: Int) throws -> MovieRecord? {
        let request = MovieRecord.fetchRequest()
        request.predicate = NSPredicate(format: "tmdbID == %lld", Int64(id))
        request.fetchLimit = 1
        return try context.fetch(request).first
    }

    private func findOrMake(_ movie: Movie, _ details: MovieDetails?) throws -> MovieRecord {
        let record = try record(for: movie.id) ?? {
            let new = MovieRecord(context: context)
            new.id = UUID()
            new.tmdbID = Int64(movie.id)
            new.addedAt = Date()
            return new
        }()
        record.title = movie.title
        if let year = movie.year { record.year = Int16(clamping: year) }
        if let details { record.details = details }
        return record
    }

    /// Changes a movie and forgets it once nothing about it is left.
    private func change(_ movie: Movie, _ details: MovieDetails?, _ edit: (MovieRecord) -> Void) throws {
        let record = try findOrMake(movie, details)
        edit(record)
        if record.isUnused { context.delete(record) }
        try context.saveOrRollback()
    }

    func setWatchlisted(_ movie: Movie, _ value: Bool, details: MovieDetails? = nil) throws {
        try change(movie, details) { record in
            if value && !record.isWatchlisted { record.addedAt = Date() }
            record.isWatchlisted = value
        }
    }

    func setFavourite(_ movie: Movie, _ value: Bool, details: MovieDetails? = nil) throws {
        try change(movie, details) { $0.isFavourite = value }
    }

    /// Nil removes the rating.
    func setStars(_ movie: Movie, _ stars: Int?, details: MovieDetails? = nil) throws {
        try change(movie, details) { $0.stars = Int16(min(5, max(0, stars ?? 0))) }
    }

    func setReview(_ movie: Movie, _ text: String, details: MovieDetails? = nil) throws {
        try change(movie, details) { $0.review = text.trimmingCharacters(in: .whitespacesAndNewlines) }
    }

    /// A watched movie no longer waits on the watchlist.
    func addViewing(_ movie: Movie, on date: Date, details: MovieDetails? = nil) throws {
        try change(movie, details) { record in
            let viewing = ViewingRecord(context: context)
            viewing.id = UUID()
            viewing.date = date
            viewing.movie = record
            record.isWatchlisted = false
        }
    }

    func delete(_ viewing: ViewingRecord) throws {
        let record = viewing.movie
        viewing.movie = nil
        context.delete(viewing)
        try save(tidying: [record])
    }

    // MARK: Collections

    @discardableResult
    func save(_ collection: CollectionRecord?, title: String) throws -> CollectionRecord {
        let title = try GoalDraft(title: title).validated().title
        let item = collection ?? {
            let new = CollectionRecord(context: context)
            new.id = UUID()
            new.createdAt = Date()
            return new
        }()
        item.title = title
        try context.saveOrRollback()
        return item
    }

    func set(_ movie: Movie, in collection: CollectionRecord, _ value: Bool, details: MovieDetails? = nil) throws {
        try change(movie, details) { record in
            var all = record.collections ?? []
            if value { all.insert(collection) } else { all.remove(collection) }
            record.collections = all
        }
    }

    func delete(_ collection: CollectionRecord) throws {
        let movies = Array(collection.movies ?? [])
        collection.movies = []
        context.delete(collection)
        try save(tidying: movies)
    }

    // MARK: Movie nights

    @discardableResult
    func save(_ night: NightRecord?, title: String, date: Date, reminds: Bool) throws -> NightRecord {
        let title = try GoalDraft(title: title).validated().title
        let item = night ?? {
            let new = NightRecord(context: context)
            new.id = UUID()
            new.createdAt = Date()
            return new
        }()
        item.title = title
        item.date = date
        item.reminds = reminds
        try context.saveOrRollback()
        return item
    }

    /// Adding a movie twice changes nothing.
    func add(_ movie: Movie, to night: NightRecord, details: MovieDetails? = nil) throws {
        guard !(night.candidates ?? []).contains(where: { $0.movie?.tmdbID == Int64(movie.id) }) else { return }
        try change(movie, details) { record in
            let candidate = CandidateRecord(context: context)
            candidate.id = UUID()
            candidate.movie = record
            candidate.night = night
        }
    }

    func vote(_ candidate: CandidateRecord, _ change: Int) throws {
        candidate.votes = max(0, candidate.votes + Int16(change))
        try context.saveOrRollback()
    }

    /// - Returns: how many candidates shared the most votes; one of them was drawn at random.
    @discardableResult
    func decide(_ night: NightRecord) throws -> Int {
        let leaders = MovieVote.leaders((night.candidates ?? []).compactMap { item in item.id.map { (id: $0, votes: Int(item.votes)) } })
        guard let winner = leaders.randomElement() else { return 0 }
        night.winnerID = winner
        try context.saveOrRollback()
        return leaders.count
    }

    func setWinner(_ candidate: CandidateRecord?, of night: NightRecord) throws {
        night.winnerID = candidate?.id
        try context.saveOrRollback()
    }

    func delete(_ candidate: CandidateRecord) throws {
        let record = candidate.movie, night = candidate.night
        if night?.winnerID == candidate.id { night?.winnerID = nil }
        candidate.movie = nil
        candidate.night = nil
        context.delete(candidate)
        try save(tidying: [record])
    }

    func delete(_ night: NightRecord) throws {
        let candidates = Array(night.candidates ?? []), movies = candidates.map(\.movie)
        for candidate in candidates {
            candidate.movie = nil
            context.delete(candidate)
        }
        context.delete(night)
        try save(tidying: movies)
    }

    private func save(tidying records: [MovieRecord?]) throws {
        for case let record? in records where record.isUnused { context.delete(record) }
        try context.saveOrRollback()
    }

    // MARK: Copies of TMDB's information

    func keep(_ details: MovieDetails) throws {
        guard let record = try record(for: details.id) else { return }
        record.details = details
        record.title = details.movie.title
        if let year = details.movie.year { record.year = Int16(clamping: year) }
        try context.saveOrRollback()
    }

    /// Removes copies that TMDB no longer allows keeping. The user's own data stays.
    func purge(now: Date = Date()) throws {
        for record in try context.fetch(MovieRecord.fetchRequest()) where record.detailsData != nil && TMDB.isExpired(record.detailsAt, now: now) {
            record.details = nil
        }
        if context.hasChanges { try context.saveOrRollback() }
    }

    /// Movies whose information is missing or a month old, oldest first.
    func needingDetails(now: Date = Date()) throws -> [Int] {
        try context.fetch(MovieRecord.fetchRequest())
            .filter { now.timeIntervalSince($0.detailsAt ?? .distantPast) > 30 * 86_400 }
            .sorted { ($0.detailsAt ?? .distantPast) < ($1.detailsAt ?? .distantPast) }
            .map { Int($0.tmdbID) }
    }

    // MARK: Suggestions

    /// Works without internet: `online` holds what earlier searches found.
    func suggestions(online: [MovieTaste.Candidate], genreNames: [Int: String], limit: Int = 20) throws -> [MovieTaste.Suggestion] {
        let records = try context.fetch(MovieRecord.fetchRequest())
        let seen = records.filter(\.tellsTaste)
        let taste = MovieTaste(seen.compactMap(\.seen))
        let waiting = records.filter { $0.isWatchlisted && !$0.isWatched }.compactMap { $0.details.map(MovieTaste.Candidate.init) }
        return taste.suggestions(from: waiting + online, excluding: Set(seen.map { Int($0.tmdbID) }), genreNames: genreNames, limit: limit)
    }

    func taste() throws -> MovieTaste {
        MovieTaste(try context.fetch(MovieRecord.fetchRequest()).filter(\.tellsTaste).compactMap(\.seen))
    }

    /// One movie for Home and the widget. It changes daily among the best five, and falls back to
    /// the watchlist while there are too few ratings.
    func featured(on date: Date = Date()) throws -> (title: String, reason: String)? {
        let names = CinemaCache.genres.load() ?? [:], online = CinemaCache.candidates.load() ?? []
        let day = Calendar.current.ordinality(of: .day, in: .era, for: date) ?? 0
        let best = try suggestions(online: online, genreNames: names, limit: 5)
        if !best.isEmpty {
            let pick = best[day % best.count]
            return (pick.movie.title, pick.reason)
        }
        let waiting = try context.fetch(MovieRecord.fetchRequest()).filter { $0.isWatchlisted }.sorted { ($0.title, $0.tmdbID) < ($1.title, $1.tmdbID) }
        return waiting.isEmpty ? nil : (waiting[day % waiting.count].title, "On your watchlist")
    }

    func widgetFigures(now: Date = Date()) throws -> WidgetSnapshot.Cinema {
        let request = MovieRecord.fetchRequest()
        request.predicate = NSPredicate(format: "isWatchlisted == YES")
        let featured = try featured(on: now)
        let nights = try context.fetch(NightRecord.fetchRequest()).compactMap { night in
            // Shown until the evening is over.
            night.date.flatMap { $0.addingTimeInterval(4 * 3600) > now ? WidgetSnapshot.Cinema.Night(title: night.title, date: $0, movie: night.winner?.movie?.title) : nil }
        }
        return .init(watchlistCount: try context.count(for: request), featured: featured?.title, reason: featured?.reason,
                     nights: Array(nights.sorted { $0.date < $1.date }.prefix(3)))
    }
}
