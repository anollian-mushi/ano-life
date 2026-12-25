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

    enum StoreError: Error { case seasonsUnknown }

    /// A watched movie no longer waits on the watchlist. For a series, everything shown so far is ticked.
    func addViewing(_ movie: Movie, on date: Date, details: MovieDetails? = nil) throws {
        if movie.isSeries {
            guard let info = try (details ?? record(for: movie.id)?.details)?.series else { throw StoreError.seasonsUnknown }
            return try setEpisodes(movie, info.aired, true, on: date, details: details)
        }
        try change(movie, details) { record in
            let viewing = ViewingRecord(context: context)
            viewing.id = UUID()
            viewing.date = date
            viewing.movie = record
            record.isWatchlisted = false
        }
    }

    // MARK: Series

    /// Ticks or unticks episodes. Starting a series takes it off the watchlist, and takes a paused one up again.
    func setEpisodes(_ movie: Movie, _ keys: [EpisodeKey], _ value: Bool, on date: Date = Date(), details: MovieDetails? = nil) throws {
        try change(movie, details) { record in
            var all = record.episodes ?? []
            if value {
                let known = Set(all.map(\.key))
                for key in Set(keys).subtracting(known) { all.insert(makeEpisode(key, on: date)) }
                (record.isWatchlisted, record.isPaused) = (false, false)
            } else {
                let removed = all.filter { Set(keys).contains($0.key) }
                all.subtract(removed)
                record.episodes = all
                removed.forEach(context.delete)
            }
            record.episodes = all
            updateFinished(record)
        }
    }

    private func makeEpisode(_ key: EpisodeKey, on date: Date) -> EpisodeRecord {
        let episode = EpisodeRecord(context: context)
        episode.id = UUID()
        episode.season = Int32(clamping: key.season)
        episode.number = Int32(clamping: key.number)
        episode.date = date
        return episode
    }

    /// What the user thinks of one episode. Whoever has an opinion has seen it, so it is ticked too.
    func setOpinion(_ movie: Movie, _ key: EpisodeKey, stars: Int?, note: String, on date: Date, details: MovieDetails? = nil) throws {
        if try record(for: movie.id)?.watchedEpisodes.contains(key) != true { try setEpisodes(movie, [key], true, on: date, details: details) }
        try change(movie, details) { record in
            guard let episode = (record.episodes ?? []).first(where: { $0.key == key }) else { return }
            episode.stars = Int16(min(5, max(0, stars ?? 0)))
            episode.note = note.trimmingCharacters(in: .whitespacesAndNewlines)
            episode.date = date
        }
    }

    func setPaused(_ movie: Movie, _ value: Bool) throws { try change(movie, nil) { $0.isPaused = value } }

    /// Without TMDB's list of seasons nothing can be said, so the last answer stays.
    private func updateFinished(_ record: MovieRecord) {
        if !record.isStarted { record.isFinished = false } else if let progress = record.progress { record.isFinished = progress.isFinished }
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
        // A new episode brings a finished series back.
        if record.isSeries { updateFinished(record) }
        try context.saveOrRollback()
    }

    /// Removes copies that TMDB no longer allows keeping. The user's own data stays.
    func purge(now: Date = Date()) throws {
        for record in try context.fetch(MovieRecord.fetchRequest()) where record.detailsData != nil && TMDB.isExpired(record.detailsAt, now: now) {
            record.details = nil
        }
        if context.hasChanges { try context.saveOrRollback() }
    }

    /// Movies whose information is missing or a month old, oldest first. Series that may get new episodes are asked for
    /// every other day.
    func needingDetails(now: Date = Date()) throws -> [Int] {
        try context.fetch(MovieRecord.fetchRequest())
            .filter { record in
                let age = now.timeIntervalSince(record.detailsAt ?? .distantPast)
                guard record.isSeries, age > 2 * 86_400, age < 30 * 86_400 else { return age > 30 * 86_400 }
                return record.isStarted && !record.isPaused && record.details?.series?.hasEnded == false
            }
            .sorted { ($0.detailsAt ?? .distantPast) < ($1.detailsAt ?? .distantPast) }
            .map { Int($0.tmdbID) }
    }

    // MARK: Suggestions

    /// Works without internet: `online` holds what earlier searches found.
    func suggestions(online: [MovieTaste.Candidate], genreNames: [Int: String], limit: Int = 20) throws -> [MovieTaste.Suggestion] {
        let records = try context.fetch(MovieRecord.fetchRequest())
        let seen = records.filter(\.tellsTaste)
        let taste = MovieTaste(seen.compactMap(\.seen))
        let waiting = records.filter { $0.isWatchlisted && !$0.isWatched && !$0.isStarted }.compactMap { $0.details.map(MovieTaste.Candidate.init) }
        return taste.suggestions(from: waiting + online, excluding: Set(seen.map { Int($0.tmdbID) }), genreNames: genreNames, limit: limit)
    }

    func taste() throws -> MovieTaste {
        MovieTaste(try context.fetch(MovieRecord.fetchRequest()).filter(\.tellsTaste).compactMap(\.seen))
    }

    /// One movie for Home and the widget. It changes daily among the best five, and falls back to
    /// the watchlist while there are too few ratings.
    func featured(on date: Date = Date()) throws -> (title: String, reason: String)? {
        let names = CinemaCache.genreNames, online = CinemaCache.candidates.load() ?? []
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
