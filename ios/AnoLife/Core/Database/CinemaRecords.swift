import AnoCore
import CoreData

/// A movie the user did something with. There is one record per movie on TMDB.
@objc(MovieRecord)
final class MovieRecord: NSManagedObject, Identifiable {
    @NSManaged var id: UUID?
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
    @NSManaged var viewings: Set<ViewingRecord>?
    @NSManaged var collections: Set<CollectionRecord>?
    @NSManaged var candidacies: Set<CandidateRecord>?

    @nonobjc class func fetchRequest() -> NSFetchRequest<MovieRecord> { NSFetchRequest(entityName: "MovieRecord") }

    var history: [ViewingRecord] { (viewings ?? []).sorted { ($0.date ?? .distantPast) > ($1.date ?? .distantPast) } }
    var isWatched: Bool { !(viewings ?? []).isEmpty }

    /// Nothing the user would miss is left.
    var isUnused: Bool {
        !isWatchlisted && !isFavourite && stars == 0 && review.isEmpty && !isWatched
            && (collections ?? []).isEmpty && (candidacies ?? []).isEmpty
    }

    /// Says something about what the user likes.
    var tellsTaste: Bool { isWatched || stars > 0 || isFavourite }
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
