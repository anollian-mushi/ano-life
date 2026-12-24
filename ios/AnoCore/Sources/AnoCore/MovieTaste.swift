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
            for genre in Set(movie.details.movie.genreIDs) { add(0, genre, weight) }
            for person in movie.details.directors { add(1, person.id, weight); people[person.id] = person }
            for person in movie.details.cast.prefix(5) { add(2, person.id, weight); people[person.id] = person }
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

    public struct Search: Equatable, Sendable {
        public var filter: MovieFilter
        public var director: MoviePerson?
        public var actor: MoviePerson?
    }

    /// Where to look for suggestions: well-liked genres, directors and actors.
    public var searches: [Search] {
        Self.best(genres, 2).map { Search(filter: .init(genres: [$0], minimumScore: 6.5, minimumScoreCount: 300)) }
            + Self.best(directors, 2).map { Search(filter: .init(director: $0, minimumScoreCount: 50), director: people[$0]) }
            + Self.best(actors, 2).map { Search(filter: .init(minimumScore: 6, actor: $0, minimumScoreCount: 100), actor: people[$0]) }
    }

    func score(_ candidate: Candidate) -> Double {
        let movie = candidate.movie
        let ids = Set(movie.genreIDs)
        let genre = ids.isEmpty ? 0 : ids.reduce(0) { $0 + (genres[$1] ?? 0) } / Double(ids.count)
        let director = candidate.directors.compactMap { directors[$0.id] }.max { abs($0) < abs($1) } ?? 0
        let actor = candidate.actors.prefix(5).compactMap { actors[$0.id] }.max { abs($0) < abs($1) } ?? 0
        let decade = movie.year.flatMap { decades[$0 / 10 * 10] } ?? 0
        // The public score only settles near ties.
        let quality = movie.scoreCount >= 50 ? min(0.15, max(-0.15, (movie.score - 6.5) / 15)) : -0.05
        return genre + director + 0.6 * actor + 0.4 * decade + quality
    }

    private func reason(_ candidate: Candidate, _ names: [Int: String]) -> String {
        func top(_ people: [MoviePerson], _ values: [Int: Double]) -> MoviePerson? {
            people.filter { (values[$0.id] ?? 0) > 0 }.max { (values[$0.id] ?? 0) < (values[$1.id] ?? 0) }
        }
        if let person = top(candidate.directors, directors) { return "Directed by \(person.name), whose work you liked" }
        if let person = top(Array(candidate.actors.prefix(5)), actors) { return "With \(person.name), who you liked before" }
        let liked = candidate.movie.genreIDs.filter { (genres[$0] ?? 0) > 0 && names[$0] != nil }.max { (genres[$0] ?? 0) < (genres[$1] ?? 0) }
        if let liked, let name = names[liked] { return "Because you like \(name)" }
        if let year = candidate.movie.year, (decades[year / 10 * 10] ?? 0) > 0 { return "Because you like movies from the \(year / 10 * 10)s" }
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
        return merged.values.map { ($0, score($0)) }.filter { $0.1 > 0 }
            .sorted { ($0.1, $1.0.movie.id) > ($1.1, $0.0.movie.id) }.prefix(limit)
            .map { Suggestion(movie: $0.0.movie, reason: reason($0.0, genreNames)) }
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
