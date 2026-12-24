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

        public struct Movie: Codable, Equatable, Sendable {
            public var id: UUID
            public var tmdbID: Int
            public var title: String
            public var year: Int?
            public var addedAt: Date?
            public var isWatchlisted: Bool
            public var isFavourite: Bool
            public var stars: Int?
            public var review: String
            public var viewings: [Viewing]
            public init(id: UUID, tmdbID: Int, title: String, year: Int?, addedAt: Date?, isWatchlisted: Bool, isFavourite: Bool,
                        stars: Int?, review: String, viewings: [Viewing]) {
                (self.id, self.tmdbID, self.title, self.year, self.addedAt) = (id, tmdbID, title, year, addedAt)
                (self.isWatchlisted, self.isFavourite) = (isWatchlisted, isFavourite)
                (self.stars, self.review, self.viewings) = (stars, review, viewings)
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
                && movies.compactMap(\.stars).allSatisfy((1...5).contains)
                && nights.flatMap(\.candidates).allSatisfy { $0.votes >= 0 }
                && nights.allSatisfy { night in night.winner.map { id in night.candidates.contains { $0.id == id } } ?? true }
        }
    }
}
