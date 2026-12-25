import AnoCore
import CoreData

extension BackupService {
    func makeCinema(now: Date) throws -> BackupDocument.Cinema {
        var cinema = BackupDocument.Cinema()
        var known = Set<Int64>()
        cinema.movies = try context.fetch(MovieRecord.fetchRequest()).compactMap { movie in
            guard let id = movie.id, known.insert(movie.tmdbID).inserted else { return nil }
            return .init(id: id, tmdbID: Int(movie.tmdbID), title: movie.title, year: movie.year > 0 ? Int(movie.year) : nil, addedAt: movie.addedAt,
                         isWatchlisted: movie.isWatchlisted, isFavourite: movie.isFavourite, stars: movie.stars > 0 ? Int(movie.stars) : nil,
                         review: movie.review, viewings: movie.history.map { .init(id: $0.id ?? UUID(), date: $0.date ?? now) },
                         episodes: movie.isSeries ? episodes(of: movie) : nil, isFinished: movie.isSeries ? movie.isFinished : nil,
                         isPaused: movie.isSeries ? movie.isPaused : nil)
        }.sorted { $0.tmdbID < $1.tmdbID }
        let saved = Set(cinema.movies.map(\.id))
        cinema.collections = try context.fetch(CollectionRecord.fetchRequest()).map { item in
            .init(id: item.id ?? UUID(), title: item.title, createdAt: item.createdAt,
                  movies: (item.movies ?? []).compactMap(\.id).filter(saved.contains).sorted { $0.uuidString < $1.uuidString })
        }
        cinema.nights = try context.fetch(NightRecord.fetchRequest()).map { night in
            let candidates: [BackupDocument.Cinema.Candidate] = night.ordered.compactMap { item in
                guard let id = item.id, let movie = item.movie?.id, saved.contains(movie) else { return nil }
                return .init(id: id, movie: movie, votes: Int(item.votes))
            }
            return .init(id: night.id ?? UUID(), title: night.title, date: night.date ?? now, reminds: night.reminds, createdAt: night.createdAt,
                         winner: candidates.first { $0.id == night.winnerID }?.id, candidates: candidates)
        }
        return cinema
    }

    private func episodes(of series: MovieRecord) -> [BackupDocument.Cinema.Episode] {
        Dictionary((series.episodes ?? []).map { ($0.key, $0) }, uniquingKeysWith: { first, _ in first })
            .sorted { $0.key < $1.key }.map { key, episode in
                .init(season: key.season, number: key.number, date: episode.date, stars: episode.stars > 0 ? Int(episode.stars) : nil,
                      note: episode.note.isEmpty ? nil : episode.note)
            }
    }

    /// Deletes and inserts without saving; the caller saves everything at once.
    func replaceCinema(with cinema: BackupDocument.Cinema) throws {
        for item in try context.fetch(NightRecord.fetchRequest()) { context.delete(item) }
        for item in try context.fetch(CollectionRecord.fetchRequest()) { context.delete(item) }
        for item in try context.fetch(MovieRecord.fetchRequest()) { context.delete(item) }

        var movies: [UUID: MovieRecord] = [:]
        for saved in cinema.movies {
            let movie = MovieRecord(context: context)
            movie.id = saved.id
            movie.tmdbID = Int64(saved.tmdbID)
            movie.title = saved.title
            movie.year = Int16(clamping: saved.year ?? 0)
            movie.addedAt = saved.addedAt
            movie.isWatchlisted = saved.isWatchlisted
            movie.isFavourite = saved.isFavourite
            movie.stars = Int16(clamping: saved.stars ?? 0)
            movie.review = saved.review
            movies[saved.id] = movie
            movie.isFinished = saved.isFinished ?? false
            movie.isPaused = saved.isPaused ?? false
            for part in saved.episodes ?? [] {
                let episode = EpisodeRecord(context: context)
                episode.id = UUID()
                episode.season = Int32(clamping: part.season)
                episode.number = Int32(clamping: part.number)
                episode.date = part.date
                episode.stars = Int16(clamping: part.stars ?? 0)
                episode.note = part.note ?? ""
                episode.movie = movie
            }
            for part in saved.viewings {
                let viewing = ViewingRecord(context: context)
                viewing.id = part.id
                viewing.date = part.date
                viewing.movie = movie
            }
        }
        for saved in cinema.collections {
            let collection = CollectionRecord(context: context)
            collection.id = saved.id
            collection.title = saved.title
            collection.createdAt = saved.createdAt
            collection.movies = Set(saved.movies.compactMap { movies[$0] })
        }
        for saved in cinema.nights {
            let night = NightRecord(context: context)
            night.id = saved.id
            night.title = saved.title
            night.date = saved.date
            night.reminds = saved.reminds
            night.createdAt = saved.createdAt
            night.winnerID = saved.winner
            for part in saved.candidates {
                let candidate = CandidateRecord(context: context)
                candidate.id = part.id
                candidate.votes = Int16(clamping: part.votes)
                candidate.movie = movies[part.movie]
                candidate.night = night
            }
        }
    }
}
