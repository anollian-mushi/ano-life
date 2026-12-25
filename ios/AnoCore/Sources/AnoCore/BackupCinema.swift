import Foundation

extension BackupDocument {
    /// Everything the user recorded in AnoCinema. Descriptions, credits and pictures from TMDB are
    /// left out: they are fetched again, because TMDB does not allow keeping them for long.
    public struct Cinema: Codable, Equatable, Sendable {
        public struct Viewing: Codable, Equatable, Sendable {
            public var id: UUID
            public var date: Date
            public init(id: UUID, date: Date) { (self.id, self.date) = (id, date) }
        }

        /// Added in version 10.
        public struct Episode: Codable, Equatable, Sendable {
            public var season: Int
            public var number: Int
            public var date: Date?
            /// Added in version 11, as is the note.
            public var stars: Int?
            public var note: String?
            public init(season: Int, number: Int, date: Date?, stars: Int? = nil, note: String? = nil) {
                (self.season, self.number, self.date, self.stars, self.note) = (season, number, date, stars, note)
            }
        }

        public struct Movie: Codable, Equatable, Sendable {
            public var id: UUID
            /// Below zero for a TV series, see `AnoCore.Movie.id`.
            public var tmdbID: Int
            public var title: String
            public var year: Int?
            public var addedAt: Date?
            public var isWatchlisted: Bool
            public var isFavourite: Bool
            public var stars: Int?
            public var review: String
            public var viewings: [Viewing]
            // Only for a series. Nil in files from before version 10.
            public var episodes: [Episode]?
            public var isFinished: Bool?
            public var isPaused: Bool?
            public init(id: UUID, tmdbID: Int, title: String, year: Int?, addedAt: Date?, isWatchlisted: Bool, isFavourite: Bool,
                        stars: Int?, review: String, viewings: [Viewing], episodes: [Episode]? = nil, isFinished: Bool? = nil, isPaused: Bool? = nil) {
                (self.id, self.tmdbID, self.title, self.year, self.addedAt) = (id, tmdbID, title, year, addedAt)
                (self.isWatchlisted, self.isFavourite) = (isWatchlisted, isFavourite)
                (self.stars, self.review, self.viewings) = (stars, review, viewings)
                (self.episodes, self.isFinished, self.isPaused) = (episodes, isFinished, isPaused)
            }
        }

        public struct Collection: Codable, Equatable, Sendable {
            public var id: UUID
            public var title: String
            public var createdAt: Date?
            public var movies: [UUID]
            public init(id: UUID, title: String, createdAt: Date?, movies: [UUID]) {
                (self.id, self.title, self.createdAt, self.movies) = (id, title, createdAt, movies)
            }
        }

        public struct Candidate: Codable, Equatable, Sendable {
            public var id: UUID
            public var movie: UUID
            public var votes: Int
            public init(id: UUID, movie: UUID, votes: Int) { (self.id, self.movie, self.votes) = (id, movie, votes) }
        }

        public struct Night: Codable, Equatable, Sendable {
            public var id: UUID
            public var title: String
            public var date: Date
            public var reminds: Bool
            public var createdAt: Date?
            /// The chosen candidate.
            public var winner: UUID?
            public var candidates: [Candidate]
            public init(id: UUID, title: String, date: Date, reminds: Bool, createdAt: Date?, winner: UUID?, candidates: [Candidate]) {
                (self.id, self.title, self.date, self.reminds, self.createdAt) = (id, title, date, reminds, createdAt)
                (self.winner, self.candidates) = (winner, candidates)
            }
        }

        public var movies: [Movie] = []
        public var collections: [Collection] = []
        public var nights: [Night] = []

        public init() {}

        var isConsistent: Bool {
            func unique<Value: Hashable>(_ values: [Value]) -> Bool { Set(values).count == values.count }
            let known = Set(movies.map(\.id))
            return unique(movies.map(\.id)) && unique(movies.map(\.tmdbID)) && unique(collections.map(\.id)) && unique(nights.map(\.id))
                && (collections.flatMap(\.movies) + nights.flatMap(\.candidates).map(\.movie)).allSatisfy(known.contains)
                && movies.allSatisfy { movie in unique((movie.episodes ?? []).map { EpisodeKey($0.season, $0.number) }) }
                && (movies.compactMap(\.stars) + movies.flatMap { $0.episodes ?? [] }.compactMap(\.stars)).allSatisfy((1...5).contains)
                && nights.flatMap(\.candidates).allSatisfy { $0.votes >= 0 }
                && nights.allSatisfy { night in night.winner.map { id in night.candidates.contains { $0.id == id } } ?? true }
        }
    }
}
