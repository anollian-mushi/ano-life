import Foundation

public struct MoviePerson: Codable, Hashable, Identifiable, Sendable {
    public var id: Int
    public var name: String
    /// The character played, for actors.
    public var role: String?
    public var imagePath: String?

    public init(id: Int, name: String, role: String? = nil, imagePath: String? = nil) {
        (self.id, self.name, self.role, self.imagePath) = (id, name, role, imagePath)
    }
}

/// A movie as it appears in lists.
public struct Movie: Codable, Equatable, Identifiable, Sendable {
    public var id: Int
    public var title: String
    public var overview: String
    /// Year-month-day, or empty when unknown.
    public var releaseDate: String
    public var posterPath: String?
    public var genreIDs: [Int]
    /// The public score on TMDB, never the user's own rating.
    public var score: Double
    public var scoreCount: Int

    public init(id: Int, title: String, overview: String = "", releaseDate: String = "", posterPath: String? = nil,
                genreIDs: [Int] = [], score: Double = 0, scoreCount: Int = 0) {
        (self.id, self.title, self.overview, self.releaseDate) = (id, title, overview, releaseDate)
        (self.posterPath, self.genreIDs, self.score, self.scoreCount) = (posterPath, genreIDs, score, scoreCount)
    }

    public var year: Int? { Self.year(releaseDate) }

    static func year(_ date: String) -> Int? { date.count >= 4 ? Int(date.prefix(4)) : nil }
}

public struct MovieDetails: Codable, Equatable, Identifiable, Sendable {
    public var movie: Movie
    public var tagline: String
    /// In minutes. Nil when unknown.
    public var runtime: Int?
    public var backdropPath: String?
    public var directors: [MoviePerson]
    /// The first names in the credits.
    public var cast: [MoviePerson]

    public init(movie: Movie, tagline: String = "", runtime: Int? = nil, backdropPath: String? = nil,
                directors: [MoviePerson] = [], cast: [MoviePerson] = []) {
        (self.movie, self.tagline, self.runtime, self.backdropPath) = (movie, tagline, runtime, backdropPath)
        (self.directors, self.cast) = (directors, cast)
    }

    public var id: Int { movie.id }
}

public struct PersonDetails: Equatable, Sendable {
    public var person: MoviePerson
    public var biography: String
    public var directed: [Movie]
    public var actedIn: [Movie]
}

public struct MoviePage: Equatable, Sendable {
    public var movies: [Movie]
    public var totalPages: Int
}

/// What to look for. Used for browsing by genre, the roulette and suggestions.
public struct MovieFilter: Equatable, Sendable {
    /// Any of these.
    public var genres: Set<Int>
    public var fromYear: Int?
    public var toYear: Int?
    public var minimumMinutes: Int?
    public var maximumMinutes: Int?
    public var minimumScore: Double?
    public var director: Int?
    public var actor: Int?
    /// Scores from only a few people say little.
    public var minimumScoreCount: Int

    public init(genres: Set<Int> = [], fromYear: Int? = nil, toYear: Int? = nil, minimumMinutes: Int? = nil,
                maximumMinutes: Int? = nil, minimumScore: Double? = nil, director: Int? = nil, actor: Int? = nil,
                minimumScoreCount: Int = 50) {
        (self.genres, self.fromYear, self.toYear) = (genres, fromYear, toYear)
        (self.minimumMinutes, self.maximumMinutes, self.minimumScore) = (minimumMinutes, maximumMinutes, minimumScore)
        (self.director, self.actor, self.minimumScoreCount) = (director, actor, minimumScoreCount)
    }

    /// For movies saved on the phone. What is unknown does not count as a match.
    public func matches(_ details: MovieDetails) -> Bool {
        let movie = details.movie
        func inside(_ value: Int?, _ low: Int?, _ high: Int?) -> Bool {
            if low == nil && high == nil { return true }
            guard let value else { return false }
            return value >= low ?? .min && value <= high ?? .max
        }
        return (genres.isEmpty || !genres.isDisjoint(with: movie.genreIDs))
            && inside(movie.year, fromYear, toYear) && inside(details.runtime, minimumMinutes, maximumMinutes)
            && (minimumScore.map { movie.score >= $0 } ?? true)
            && (director.map { id in details.directors.contains { $0.id == id } } ?? true)
            && (actor.map { id in details.cast.contains { $0.id == id } } ?? true)
    }
}

/// The key a person gets from their own TMDB account.
public struct TMDBCredential: Equatable, Sendable {
    public let text: String
    /// The long "read access token" goes in a header; the short "API key" in the address.
    public let isToken: Bool

    public init?(_ text: String) {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let hex = CharacterSet(charactersIn: "0123456789abcdefABCDEF")
        let token = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-_.")
        if text.count == 32, text.unicodeScalars.allSatisfy(hex.contains) {
            isToken = false
        } else if text.count > 60, text.split(separator: ".").count == 3, text.unicodeScalars.allSatisfy(token.contains) {
            isToken = true
        } else {
            return nil
        }
        self.text = text
    }
}

/// Addresses and answers of The Movie Database.
public enum TMDB {
    public enum Endpoint: Equatable, Sendable {
        case check
        case genres
        case trending
        case popular
        case upcoming(after: Date)
        case search(String, page: Int)
        case discover(MovieFilter, page: Int)
        case details(Int)
        case person(Int)
    }

    /// TMDB allows nothing to be kept longer than six months; this stays well inside.
    public static let longestCache: TimeInterval = 170 * 86_400
    public static let lastPage = 500

    public static func isExpired(_ date: Date?, now: Date = Date()) -> Bool {
        guard let date else { return true }
        return abs(now.timeIntervalSince(date)) > longestCache
    }

    public static func url(_ endpoint: Endpoint, credential: TMDBCredential) -> URL? {
        var query: [(String, String)] = []
        let path: String
        switch endpoint {
        case .check: path = "configuration"
        case .genres: path = "genre/movie/list"
        case .trending: path = "trending/movie/week"
        case .popular: path = "movie/popular"
        case .upcoming(let date):
            path = "discover/movie"
            query = [("include_adult", "false"), ("primary_release_date.gte", day(date.addingTimeInterval(86_400))),
                     ("primary_release_date.lte", day(date.addingTimeInterval(180 * 86_400))), ("sort_by", "popularity.desc")]
        case .search(let text, let page):
            path = "search/movie"
            query = [("include_adult", "false"), ("page", "\(page)"), ("query", text)]
        case .discover(let filter, let page):
            path = "discover/movie"
            query = [("include_adult", "false"), ("page", "\(page)"), ("sort_by", "popularity.desc"),
                     ("vote_count.gte", "\(filter.minimumScoreCount)")]
            if !filter.genres.isEmpty { query.append(("with_genres", filter.genres.sorted().map(String.init).joined(separator: "|"))) }
            if let year = filter.fromYear { query.append(("primary_release_date.gte", "\(year)-01-01")) }
            if let year = filter.toYear { query.append(("primary_release_date.lte", "\(year)-12-31")) }
            // Movies of unknown length are stored with zero minutes.
            if filter.minimumMinutes != nil || filter.maximumMinutes != nil {
                query.append(("with_runtime.gte", "\(max(1, filter.minimumMinutes ?? 1))"))
            }
            if let minutes = filter.maximumMinutes { query.append(("with_runtime.lte", "\(minutes)")) }
            if let score = filter.minimumScore { query.append(("vote_average.gte", "\(score)")) }
            if let id = filter.director { query.append(("with_crew", "\(id)")) }
            if let id = filter.actor { query.append(("with_cast", "\(id)")) }
        case .details(let id):
            path = "movie/\(id)"
            query = [("append_to_response", "credits")]
        case .person(let id):
            path = "person/\(id)"
            query = [("append_to_response", "movie_credits")]
        }
        if !credential.isToken { query.append(("api_key", credential.text)) }
        guard var components = URLComponents(string: "https://api.themoviedb.org/3/\(path)") else { return nil }
        if !query.isEmpty { components.queryItems = query.map { URLQueryItem(name: $0.0, value: $0.1) } }
        // A plus sign would be read as a space.
        let encoded = components.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        components.percentEncodedQuery = encoded
        return components.url
    }

    public static func headers(_ credential: TMDBCredential) -> [String: String] {
        credential.isToken ? ["Authorization": "Bearer \(credential.text)"] : [:]
    }

    public enum ImageSize: String, Sendable {
        case small = "w185", poster = "w342", wide = "w780"
    }

    public static func imageURL(_ path: String?, _ size: ImageSize) -> URL? {
        guard let path, path.hasPrefix("/"), !path.dropFirst().contains("/"), !path.contains("..") else { return nil }
        return URL(string: "https://image.tmdb.org/t/p/\(size.rawValue)\(path)")
    }

    public static func webPage(_ id: Int) -> URL? { URL(string: "https://www.themoviedb.org/movie/\(id)") }

    private static func day(_ date: Date) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        func two(_ value: Int?) -> String { (value ?? 1) < 10 ? "0\(value ?? 1)" : "\(value ?? 1)" }
        return "\(parts.year ?? 2000)-\(two(parts.month))-\(two(parts.day))"
    }

    // MARK: Answers

    public static func page(_ data: Data) throws -> MoviePage {
        let answer = try JSONDecoder().decode(RawPage.self, from: data)
        return MoviePage(movies: unique(answer.results.compactMap(\.value?.movie)), totalPages: min(answer.total_pages ?? 1, lastPage))
    }

    public static func genres(_ data: Data) throws -> [Int: String] {
        struct Answer: Decodable { let genres: [RawGenre] }
        let list = try JSONDecoder().decode(Answer.self, from: data).genres
        return Dictionary(list.map { ($0.id, $0.name) }, uniquingKeysWith: { first, _ in first })
    }

    public static func details(_ data: Data) throws -> MovieDetails {
        let raw = try JSONDecoder().decode(RawMovie.self, from: data)
        let crew = raw.credits?.crew ?? []
        return MovieDetails(
            movie: raw.movie, tagline: raw.tagline ?? "", runtime: (raw.runtime ?? 0) > 0 ? raw.runtime : nil, backdropPath: raw.backdrop_path,
            directors: crew.filter { $0.job == "Director" }.map { MoviePerson(id: $0.id, name: $0.name, imagePath: $0.profile_path) },
            cast: (raw.credits?.cast ?? []).prefix(15).map { MoviePerson(id: $0.id, name: $0.name, role: $0.character, imagePath: $0.profile_path) })
    }

    public static func person(_ data: Data) throws -> PersonDetails {
        let raw = try JSONDecoder().decode(RawPerson.self, from: data)
        /// The best known first.
        func order(_ list: [RawMovie]?) -> [Movie] {
            unique((list ?? []).map(\.movie)).sorted { ($0.scoreCount, $0.id) > ($1.scoreCount, $1.id) }
        }
        return PersonDetails(
            person: MoviePerson(id: raw.id, name: raw.name, imagePath: raw.profile_path), biography: raw.biography ?? "",
            directed: order(raw.movie_credits?.crew?.filter { $0.job == "Director" }), actedIn: order(raw.movie_credits?.cast))
    }

    private static func unique(_ movies: [Movie]) -> [Movie] {
        var seen = Set<Int>()
        return movies.filter { seen.insert($0.id).inserted }
    }

    // MARK: The shape of TMDB's answers

    private struct RawGenre: Decodable {
        let id: Int
        let name: String
    }

    /// One unreadable entry must not hide the others.
    private struct Lenient<Value: Decodable>: Decodable {
        let value: Value?
        init(from decoder: Decoder) throws { value = try? Value(from: decoder) }
    }

    private struct RawPage: Decodable {
        let results: [Lenient<RawMovie>]
        let total_pages: Int?
    }

    private struct RawCredit: Decodable {
        let id: Int
        let name: String
        let character: String?
        let job: String?
        let profile_path: String?
    }

    private struct RawCredits: Decodable {
        let cast: [RawCredit]?
        let crew: [RawCredit]?
    }

    private struct RawMovie: Decodable {
        let id: Int
        let title: String
        let overview: String?
        let release_date: String?
        let poster_path: String?
        let backdrop_path: String?
        let genre_ids: [Int]?
        let genres: [RawGenre]?
        let vote_average: Double?
        let vote_count: Int?
        let tagline: String?
        let runtime: Int?
        let job: String?
        let credits: RawCredits?

        var movie: Movie {
            Movie(id: id, title: title, overview: overview ?? "", releaseDate: release_date ?? "", posterPath: poster_path,
                  genreIDs: genre_ids ?? genres?.map(\.id) ?? [], score: vote_average ?? 0, scoreCount: vote_count ?? 0)
        }
    }

    private struct RawPerson: Decodable {
        struct Credits: Decodable {
            let cast: [RawMovie]?
            let crew: [RawMovie]?
        }
        let id: Int
        let name: String
        let biography: String?
        let profile_path: String?
        let movie_credits: Credits?
    }
}
