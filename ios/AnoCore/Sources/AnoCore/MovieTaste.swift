import Foundation

/// What the user likes, worked out on the phone from their own ratings, favourites and history.
///
/// Plain arithmetic: every rating counts for or against the movie's genres, directors, leading
/// actors and decade. Nothing here is sent anywhere.
public struct MovieTaste: Equatable, Sendable {
    public struct Seen: Sendable {
        public var details: MovieDetails
        /// One to five stars.
        public var stars: Int?
        public var isFavourite: Bool

        public init(details: MovieDetails, stars: Int?, isFavourite: Bool) {
            (self.details, self.stars, self.isFavourite) = (details, stars, isFavourite)
        }

        var weight: Double {
            // Watching a movie without rating it says a little; a favourite says a lot.
            let base = stars.map { (Double($0) - 3) / 2 } ?? 0.2
            return isFavourite ? max(base, 0.5) + 0.3 : base
        }
    }

    public struct Candidate: Codable, Equatable, Sendable {
        public var movie: Movie
        /// People known to be in it. Lists do not name them, so this can be incomplete.
        public var directors: [MoviePerson]
        public var actors: [MoviePerson]

        public init(movie: Movie, directors: [MoviePerson] = [], actors: [MoviePerson] = []) {
            (self.movie, self.directors, self.actors) = (movie, directors, actors)
        }

        public init(_ details: MovieDetails) {
            self.init(movie: details.movie, directors: details.directors, actors: details.cast)
        }
    }

    public struct Suggestion: Codable, Equatable, Identifiable, Sendable {
        public var movie: Movie
        public var reason: String
        public var id: Int { movie.id }

        public init(movie: Movie, reason: String) {
            (self.movie, self.reason) = (movie, reason)
        }
    }

    /// Fewer than this and suggestions would be guesses.
    public static let minimumMovies = 3

    private var genres: [Int: Double] = [:]
    private var directors: [Int: Double] = [:]
    private var actors: [Int: Double] = [:]
    private var decades: [Int: Double] = [:]
    private var people: [Int: MoviePerson] = [:]
    /// How many movies this is based on.
    public private(set) var count = 0

    public init(_ movies: [Seen]) {
        var totals = [[Int: (sum: Double, count: Double)]](repeating: [:], count: 4)
        func add(_ kind: Int, _ key: Int, _ weight: Double) {
            let old = totals[kind][key] ?? (0, 0)
            totals[kind][key] = (old.sum + weight, old.count + 1)
        }
        for movie in movies {
            count += 1
            let weight = movie.weight
            for genre in Set(movie.details.movie.tasteGenres) { add(0, genre, weight) }
            for person in movie.details.directors { add(1, person.id, weight); people[person.id] = person }
            // Leading roles count more than small ones.
            for (index, person) in movie.details.cast.prefix(5).enumerated() {
                add(2, person.id, weight * (1 - 0.15 * Double(index)))
                people[person.id] = person
            }
            if let year = movie.details.movie.year { add(3, year / 10 * 10, weight) }
        }
        // The extra two keep one single rating from deciding everything.
        let means = totals.map { $0.mapValues { $0.sum / ($0.count + 2) } }
        (genres, directors, actors, decades) = (means[0], means[1], means[2], means[3])
    }

    public var isReady: Bool { count >= Self.minimumMovies }

    private static func best(_ values: [Int: Double], _ limit: Int) -> [Int] {
        values.filter { $0.value > 0 }.sorted { ($0.value, $1.key) > ($1.value, $0.key) }.prefix(limit).map(\.key)
    }

    public enum Search: Equatable, Sendable {
        case genre(MovieFilter)
        case series(MovieFilter)
        /// Needs the person's page: TMDB's crew filter also returns movies they only produced.
        case director(MoviePerson)
        case actor(MoviePerson, MovieFilter)
    }

    /// Where to look for suggestions: well-liked genres, directors and actors.
    public var searches: [Search] {
        let liked = Self.best(genres, 2)
        return liked.map { .genre(.init(genres: [$0], minimumScore: 6.5, minimumScoreCount: 300)) }
            + liked.prefix(1).map { .series(.init(genres: [Movie.seriesGenre($0)], minimumScore: 7, minimumScoreCount: 200)) }
            + Self.best(directors, 2).compactMap { people[$0].map(Search.director) }
            + Self.best(actors, 2).compactMap { id in
                people[id].map { .actor($0, .init(minimumScore: 6, actor: id, minimumScoreCount: 100)) }
            }
    }

    /// How well it fits the user's own taste. Zero when it has nothing in common with it.
    private func match(_ candidate: Candidate) -> Double {
        let movie = candidate.movie
        let ids = Set(movie.tasteGenres)
        let genre = ids.isEmpty ? 0 : ids.reduce(0) { $0 + (genres[$1] ?? 0) } / Double(ids.count)
        let director = candidate.directors.compactMap { directors[$0.id] }.max { abs($0) < abs($1) } ?? 0
        let actor = candidate.actors.prefix(5).compactMap { actors[$0.id] }.max { abs($0) < abs($1) } ?? 0
        let decade = movie.year.flatMap { decades[$0 / 10 * 10] } ?? 0
        return genre + director + 0.6 * actor + 0.4 * decade
    }

    func score(_ candidate: Candidate) -> Double {
        let movie = candidate.movie
        // The public score only settles near ties.
        let quality = movie.scoreCount >= 50 ? min(0.15, max(-0.15, (movie.score - 6.5) / 15)) : -0.05
        return match(candidate) + quality
    }

    private func reason(_ candidate: Candidate, _ names: [Int: String]) -> String {
        func top(_ people: [MoviePerson], _ values: [Int: Double]) -> MoviePerson? {
            people.filter { (values[$0.id] ?? 0) > 0 }.max { (values[$0.id] ?? 0) < (values[$1.id] ?? 0) }
        }
        if let person = top(candidate.directors, directors) { return "Directed by \(person.name), whose work you liked" }
        if let person = top(Array(candidate.actors.prefix(5)), actors) { return "With \(person.name), who you liked before" }
        let liked = candidate.movie.tasteGenres.filter { (genres[$0] ?? 0) > 0 && names[$0] != nil }.max { (genres[$0] ?? 0) < (genres[$1] ?? 0) }
        if let liked, let name = names[liked] { return "Because you like \(name)" }
        if let year = candidate.movie.year, (decades[year / 10 * 10] ?? 0) > 0 { return "Because you like the \(year / 10 * 10)s" }
        return "Well rated on TMDB"
    }

    /// The best matches first, each movie once, without those in `excluding`.
    public func suggestions(from candidates: [Candidate], excluding: Set<Int>, genreNames: [Int: String], limit: Int = 20) -> [Suggestion] {
        guard isReady else { return [] }
        var merged: [Int: Candidate] = [:]
        for item in candidates where !excluding.contains(item.movie.id) {
            if var known = merged[item.movie.id] {
                known.directors += item.directors.filter { !known.directors.contains($0) }
                known.actors += item.actors.filter { !known.actors.contains($0) }
                merged[item.movie.id] = known
            } else {
                merged[item.movie.id] = item
            }
        }
        // A good public score alone is no reason to suggest a movie.
        var rest = merged.values.filter { match($0) > 0 }.map { (item: Suggestion(movie: $0.movie, reason: reason($0, genreNames)), score: score($0)) }
            .filter { $0.score > 0 }.sorted { ($0.score, $1.item.id) > ($1.score, $0.item.id) }
        // Every repeat of a reason weighs less, so one director or genre cannot fill the list.
        var result: [Suggestion] = [], used: [String: Int] = [:]
        while result.count < limit {
            func value(_ index: Int) -> Double { rest[index].score * pow(0.7, Double(used[rest[index].item.reason] ?? 0)) }
            guard let best = rest.indices.max(by: { (value($0), $1) < (value($1), $0) }) else { break }
            let pick = rest.remove(at: best).item
            used[pick.reason, default: 0] += 1
            result.append(pick)
        }
        return result
    }
}

/// Counting votes for a movie night.
public enum MovieVote {
    /// The candidates with the most votes. Several when tied, none without votes.
    public static func leaders<ID: Hashable>(_ votes: [(id: ID, votes: Int)]) -> [ID] {
        guard let most = votes.map(\.votes).max(), most > 0 else { return [] }
        return votes.filter { $0.votes == most }.map(\.id)
    }
}
