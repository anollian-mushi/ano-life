import AnoCore
import CoreData

/// A movie or series the user did something with. There is one record for each on TMDB.
@objc(MovieRecord)
final class MovieRecord: NSManagedObject, Identifiable {
    @NSManaged var id: UUID?
    /// Below zero for a series, see `Movie.id`.
    @NSManaged var tmdbID: Int64
    @NSManaged var title: String
    /// Zero when unknown.
    @NSManaged var year: Int16
    @NSManaged var addedAt: Date?
    @NSManaged var isWatchlisted: Bool
    @NSManaged var isFavourite: Bool
    /// One to five; zero without a rating. Never mixed with TMDB's score.
    @NSManaged var stars: Int16
    @NSManaged var review: String
    /// A temporary copy of TMDB's information for use without internet. See `CinemaStore.purge`.
    @NSManaged var detailsData: Data?
    @NSManaged var detailsAt: Date?
    /// A series of which everything shown so far was watched. Worked out in `CinemaStore`, and kept because
    /// TMDB's list of seasons may be gone.
    @NSManaged var isFinished: Bool
    /// A series that was left, so it is not offered to go on with.
    @NSManaged var isPaused: Bool
    @NSManaged var episodes: Set<EpisodeRecord>?
    @NSManaged var viewings: Set<ViewingRecord>?
    @NSManaged var collections: Set<CollectionRecord>?
    @NSManaged var candidacies: Set<CandidateRecord>?

    @nonobjc class func fetchRequest() -> NSFetchRequest<MovieRecord> { NSFetchRequest(entityName: "MovieRecord") }

    var history: [ViewingRecord] { (viewings ?? []).sorted { ($0.date ?? .distantPast) > ($1.date ?? .distantPast) } }
    var isSeries: Bool { tmdbID < 0 }
    var isWatched: Bool { isSeries ? isFinished : !(viewings ?? []).isEmpty }
    var watchedEpisodes: Set<EpisodeKey> { Set((episodes ?? []).map(\.key)) }
    var isStarted: Bool { !(episodes ?? []).isEmpty }
    /// In the middle of it.
    var isGoingOn: Bool { isStarted && !isFinished && !isPaused }
    var lastWatched: Date? { isSeries ? (episodes ?? []).compactMap(\.date).max() : history.first?.date }
    /// Nil without a copy of TMDB's list of seasons.
    var progress: SeriesProgress? { details?.series.map { SeriesProgress($0, watched: watchedEpisodes) } }

    /// Nothing the user would miss is left.
    var isUnused: Bool {
        !isWatchlisted && !isFavourite && stars == 0 && review.isEmpty && !isWatched && !isStarted
            && (collections ?? []).isEmpty && (candidacies ?? []).isEmpty
    }

    /// Says something about what the user likes.
    var tellsTaste: Bool { isWatched || isStarted || stars > 0 || isFavourite }
    var seen: MovieTaste.Seen? {
        details.map { .init(details: $0, stars: stars > 0 ? Int(stars) : nil, isFavourite: isFavourite) }
    }

    var details: MovieDetails? {
        get { detailsData.flatMap { try? JSONDecoder().decode(MovieDetails.self, from: $0) } }
        set {
            detailsData = newValue.flatMap { try? JSONEncoder().encode($0) }
            detailsAt = newValue == nil ? nil : Date()
        }
    }

    /// Enough to show it in a list, even without its details.
    var movie: Movie { details?.movie ?? Movie(id: Int(tmdbID), title: title, releaseDate: year > 0 ? "\(year)" : "") }
}

/// An episode that was watched.
@objc(EpisodeRecord)
final class EpisodeRecord: NSManagedObject, Identifiable {
    @NSManaged var id: UUID?
    @NSManaged var season: Int32
    @NSManaged var number: Int32
    @NSManaged var date: Date?
    /// One to five; zero without a rating.
    @NSManaged var stars: Int16
    @NSManaged var note: String
    @NSManaged var movie: MovieRecord?

    @nonobjc class func fetchRequest() -> NSFetchRequest<EpisodeRecord> { NSFetchRequest(entityName: "EpisodeRecord") }

    var key: EpisodeKey { EpisodeKey(Int(season), Int(number)) }
    /// Would be lost by unticking it.
    var hasOpinion: Bool { stars > 0 || !note.isEmpty }
}

@objc(ViewingRecord)
final class ViewingRecord: NSManagedObject, Identifiable {
    @NSManaged var id: UUID?
    @NSManaged var date: Date?
    @NSManaged var movie: MovieRecord?
}

@objc(CollectionRecord)
final class CollectionRecord: NSManagedObject, Identifiable {
    @NSManaged var id: UUID?
    @NSManaged var title: String
    @NSManaged var createdAt: Date?
    @NSManaged var movies: Set<MovieRecord>?

    @nonobjc class func fetchRequest() -> NSFetchRequest<CollectionRecord> { NSFetchRequest(entityName: "CollectionRecord") }
}

@objc(NightRecord)
final class NightRecord: NSManagedObject, Identifiable {
    @NSManaged var id: UUID?
    @NSManaged var title: String
    @NSManaged var date: Date?
    @NSManaged var reminds: Bool
    @NSManaged var createdAt: Date?
    /// The chosen candidate.
    @NSManaged var winnerID: UUID?
    @NSManaged var candidates: Set<CandidateRecord>?

    @nonobjc class func fetchRequest() -> NSFetchRequest<NightRecord> { NSFetchRequest(entityName: "NightRecord") }

    /// Most votes first.
    var ordered: [CandidateRecord] {
        (candidates ?? []).sorted { ($1.votes, $0.movie?.title ?? "") < ($0.votes, $1.movie?.title ?? "") }
    }
    var winner: CandidateRecord? { winnerID.flatMap { id in candidates?.first { $0.id == id } } }
    /// One hour before.
    var reminderAt: Date? { reminds ? date?.addingTimeInterval(-3600) : nil }
}

@objc(CandidateRecord)
final class CandidateRecord: NSManagedObject, Identifiable {
    @NSManaged var id: UUID?
    @NSManaged var votes: Int16
    @NSManaged var movie: MovieRecord?
    @NSManaged var night: NightRecord?
}
