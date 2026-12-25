import AnoCore
import CoreData
import SwiftUI
import XCTest
@testable import AnoLife

@MainActor
final class CinemaTests: XCTestCase {
    private var controller: PersistenceController!
    private var store: CinemaStore!
    private var context: NSManagedObjectContext { controller.container.viewContext }

    override func setUp() async throws {
        controller = try PersistenceController(location: .inMemory)
        store = CinemaStore(context: controller.container.viewContext)
    }

    private func film(_ id: Int, genre: Int = 1, director: Int = 100, year: Int = 2001) -> MovieDetails {
        MovieDetails(movie: Movie(id: id, title: "Film \(id)", releaseDate: "\(year)-01-01", genreIDs: [genre], score: 7, scoreCount: 100),
                     runtime: 90, directors: [MoviePerson(id: director, name: "Director \(director)")])
    }

    private func movies() throws -> [MovieRecord] { try context.fetch(MovieRecord.fetchRequest()) }

    func testWatchlistRatingAndReview() throws {
        let details = film(1), movie = details.movie
        try store.setWatchlisted(movie, true, details: details)
        try store.setStars(movie, 4)
        try store.setReview(movie, "  Good \n")
        let record = try XCTUnwrap(store.record(for: 1))
        XCTAssertTrue(record.isWatchlisted)
        XCTAssertEqual(record.stars, 4)
        XCTAssertEqual(record.review, "Good")
        XCTAssertEqual(record.details, details)

        try store.addViewing(movie, on: Date())
        XCTAssertTrue(record.isWatched)
        XCTAssertFalse(record.isWatchlisted, "A watched movie leaves the watchlist")
        XCTAssertEqual(try movies().count, 1)
    }

    func testAMovieIsForgottenOnceNothingIsLeft() throws {
        let movie = film(1).movie
        try store.setWatchlisted(movie, true)
        try store.setWatchlisted(movie, false)
        XCTAssertEqual(try movies().count, 0)

        try store.addViewing(movie, on: Date())
        try store.delete(XCTUnwrap(store.record(for: 1)?.history.first))
        XCTAssertEqual(try movies().count, 0)

        let collection = try store.save(nil, title: "Family")
        try store.set(movie, in: collection, true)
        try store.setFavourite(film(2).movie, true)
        try store.set(film(2).movie, in: collection, true)
        try store.delete(collection)
        XCTAssertEqual(try movies().map(\.tmdbID), [2], "The favourite stays")
    }

    func testMovieNight() throws {
        let night = try store.save(nil, title: "Friday", date: Date(timeIntervalSinceNow: 7200), reminds: true)
        for id in 1...3 { try store.add(film(id).movie, to: night) }
        try store.add(film(1).movie, to: night)
        XCTAssertEqual(night.ordered.count, 3)
        XCTAssertEqual(try store.decide(night), 0, "No votes, no winner")
        XCTAssertNil(night.winner)

        let second = try XCTUnwrap(night.ordered.first { $0.movie?.tmdbID == 2 }), third = try XCTUnwrap(night.ordered.first { $0.movie?.tmdbID == 3 })
        try store.vote(second, 1)
        try store.vote(third, -1)
        XCTAssertEqual(third.votes, 0)
        XCTAssertEqual(try store.decide(night), 1)
        XCTAssertEqual(night.winner, second)
        try store.vote(third, 1)
        XCTAssertEqual(try store.decide(night), 2, "A tie")
        XCTAssertEqual(try store.widgetFigures().nights.map(\.title), ["Friday"])

        try store.setWinner(second, of: night)
        try store.delete(second)
        XCTAssertNil(night.winnerID)
        try store.delete(night)
        XCTAssertEqual(try movies().count, 0)
        XCTAssertEqual(try context.count(for: NSFetchRequest<NSManagedObject>(entityName: "CandidateRecord")), 0)
    }

    func testSuggestionsWorkOffline() throws {
        for id in 1...3 { try store.setStars(film(id).movie, 5, details: film(id)) }
        try store.setWatchlisted(film(4).movie, true, details: film(4))
        try store.setWatchlisted(film(5).movie, true, details: film(5, genre: 9, director: 9, year: 1980))
        let found = try store.suggestions(online: [.init(film(1)), .init(film(6))], genreNames: [1: "Drama"])
        XCTAssertEqual(Set(found.map(\.id)), [4, 6], "Neither rated movies nor ones with nothing in common")
        XCTAssertEqual(found.first?.reason, "Directed by Director 100, whose work you liked")
    }

    func testOldCopiesAreRemovedButTheUsersDataStays() throws {
        try store.setStars(film(1).movie, 5, details: film(1))
        let record = try XCTUnwrap(store.record(for: 1))
        XCTAssertEqual(try store.needingDetails(), [])
        try store.purge()
        XCTAssertNotNil(record.details)
        try store.purge(now: Date(timeIntervalSinceNow: 171 * 86_400))
        XCTAssertNil(record.details)
        XCTAssertEqual(record.stars, 5)
        XCTAssertEqual(record.movie.title, "Film 1")
        XCTAssertEqual(try store.needingDetails(), [1])
    }

    private func show(_ aired: EpisodeKey, ended: Bool = false) -> MovieDetails {
        MovieDetails(movie: Movie(id: -1, title: "Show", genreIDs: [35]), series: SeriesInfo(
            seasons: [.init(number: 1, name: "Season 1", episodeCount: 2), .init(number: 2, name: "Season 2", episodeCount: 3)], hasEnded: ended, lastAired: aired))
    }

    func testRatingAnEpisode() throws {
        let details = show(EpisodeKey(2, 1)), movie = details.movie, day = Date(timeIntervalSinceNow: -86_400)
        try store.setOpinion(movie, EpisodeKey(1, 2), stars: 5, note: "  Loved the ending ", on: day, details: details)
        let record = try XCTUnwrap(store.record(for: -1)), episode = try XCTUnwrap(record.episodes?.first)
        XCTAssertEqual(record.watchedEpisodes, [EpisodeKey(1, 2)], "Rating it ticks it")
        XCTAssertEqual([episode.note, "\(episode.stars)"], ["Loved the ending", "5"])
        XCTAssertEqual(episode.date, day)

        try store.setEpisodes(movie, [EpisodeKey(1, 1), EpisodeKey(1, 2)], true)
        XCTAssertEqual(episode.stars, 5, "Ticking the season keeps ratings and days")
        XCTAssertEqual(episode.date, day)
        XCTAssertEqual(record.episodes?.count, 2)

        let ticket = Ticket(movie: movie, record: record)
        XCTAssertEqual(ticket.stars, 5, "Without a rating of the series, the average of its episodes")
        XCTAssertEqual(ticket.average?.hasSuffix("from 1 episode"), true)
        try store.setStars(movie, 3)
        XCTAssertEqual(Ticket(movie: movie, record: record).stars, 3)
        XCTAssertNil(Ticket(movie: movie, record: record).average)

        try store.setOpinion(movie, EpisodeKey(1, 2), stars: nil, note: "", on: day)
        XCTAssertFalse(episode.hasOpinion)
        XCTAssertTrue(record.watchedEpisodes.contains(EpisodeKey(1, 2)), "Taking the stars away does not untick it")
    }

    @MainActor
    func testTheTicketBecomesAPicture() throws {
        var ticket = Ticket(movie: Movie(id: 1, title: "A Very Long Title That Goes On and On Without an End", releaseDate: "2001-01-01"), record: nil)
        (ticket.stars, ticket.words) = (4, String(repeating: "Many words. ", count: 80))
        let renderer = ImageRenderer(content: TicketView(ticket: ticket, poster: nil))
        renderer.scale = 2
        let image = try XCTUnwrap(renderer.uiImage?.cgImage)
        XCTAssertEqual([image.width, image.height], [1080, 1350])
        let picture = XCTAttachment(image: UIImage(cgImage: image))
        picture.name = "ticket-long"
        picture.lifetime = .keepAlways
        add(picture)
    }

    func testFollowingASeries() throws {
        let details = show(EpisodeKey(2, 1)), movie = details.movie
        try store.setStars(film(1).movie, 5)
        try store.setWatchlisted(movie, true, details: details)
        XCTAssertEqual(try movies().count, 2, "Movie 1 and series 1 are two things")
        let record = try XCTUnwrap(store.record(for: -1))

        try store.setEpisodes(movie, [EpisodeKey(1, 1), EpisodeKey(1, 1)], true)
        try store.setEpisodes(movie, [EpisodeKey(1, 1)], true)
        XCTAssertEqual(record.episodes?.count, 1, "Never twice")
        XCTAssertFalse(record.isWatchlisted)
        XCTAssertTrue(record.isGoingOn)
        XCTAssertEqual(record.progress?.next, EpisodeKey(1, 2))
        XCTAssertFalse(record.isWatched)

        try store.setPaused(movie, true)
        XCTAssertFalse(record.isGoingOn)
        try store.addViewing(movie, on: Date())
        XCTAssertTrue(record.isWatched)
        XCTAssertFalse(record.isPaused)
        XCTAssertEqual(record.episodes?.count, 3, "Only what was shown")

        try store.keep(show(EpisodeKey(2, 2)))
        XCTAssertFalse(record.isWatched, "A new episode brings it back")
        XCTAssertTrue(record.isGoingOn)
        XCTAssertEqual(record.progress?.next, EpisodeKey(2, 2))

        try store.setEpisodes(movie, Array(record.watchedEpisodes), false)
        XCTAssertNil(try store.record(for: -1), "Nothing is left of it")
        XCTAssertEqual(try context.count(for: NSFetchRequest<NSManagedObject>(entityName: "EpisodeRecord")), 0)
    }

    func testAFinishedSeriesStaysFinishedWithoutTheListOfSeasons() throws {
        let details = show(EpisodeKey(2, 3), ended: true)
        try store.addViewing(details.movie, on: Date(), details: details)
        try store.purge(now: Date(timeIntervalSinceNow: 171 * 86_400))
        let record = try XCTUnwrap(store.record(for: -1))
        XCTAssertNil(record.progress)
        XCTAssertTrue(record.isWatched)
        XCTAssertThrowsError(try store.addViewing(show(EpisodeKey(1, 1)).movie, on: Date()))
    }

    func testSeriesThatGoOnAreRefreshedSooner() throws {
        try store.setEpisodes(show(EpisodeKey(2, 1)).movie, [EpisodeKey(1, 1)], true, details: show(EpisodeKey(2, 1)))
        try store.setStars(film(1).movie, 5, details: film(1))
        let later = Date(timeIntervalSinceNow: 3 * 86_400)
        XCTAssertEqual(try store.needingDetails(now: later), [-1])
        try store.keep(show(EpisodeKey(2, 3), ended: true))
        XCTAssertEqual(try store.needingDetails(now: later), [])
    }

    private func service(_ status: Int = 200, seen: @escaping @Sendable (URLRequest) -> Void = { _ in }, _ answer: @escaping @Sendable (URL) -> String) -> CinemaService {
        CinemaService(web: WebService(load: { request in
            seen(request)
            let url = request.url!
            return (Data(answer(url).utf8), HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: nil)!)
        }), credential: TMDBCredential(String(repeating: "0", count: 32)))
    }

    func testRouletteNeverPicksWhatIsExcluded() async throws {
        let answers = service { _ in #"{"results":[{"id":1,"title":"A"},{"id":2,"title":"B"}],"total_pages":3}"# }
        for _ in 0..<20 {
            let pick = try await answers.roulette(MovieFilter(), excluding: [1])
            XCTAssertEqual(pick?.id, 2)
        }
        let none = try await answers.roulette(MovieFilter(), excluding: [1, 2])
        XCTAssertNil(none)
    }

    func testServiceProblemsBecomeMessages() async throws {
        do {
            _ = try await service(401) { _ in "{}" }.genres()
            XCTFail("No error")
        } catch { XCTAssertTrue(error.cinemaMessage.contains("did not accept the key"), error.cinemaMessage) }
        do {
            _ = try await service { _ in "<html>" }.genres()
            XCTFail("No error")
        } catch { XCTAssertTrue(error.cinemaMessage.contains("as expected"), error.cinemaMessage) }
        do {
            _ = try await CinemaService(web: WebService(load: { _ in throw URLError(.notConnectedToInternet) }), credential: TMDBCredential(String(repeating: "0", count: 32))).genres()
            XCTFail("No error")
        } catch { XCTAssertTrue(error.cinemaMessage.contains("internet"), error.cinemaMessage) }
    }

    func testKeyIsKeptInTheKeychain() throws {
        let before = TMDBKey.current
        defer { try? TMDBKey.set(before) }
        let key = TMDBCredential(String(repeating: "ab", count: 16))
        try TMDBKey.set(key)
        XCTAssertEqual(TMDBKey.current, key)
        let backup = try BackupService(context: context).makeDocument().encoded()
        XCTAssertFalse(String(decoding: backup, as: UTF8.self).contains(try XCTUnwrap(key).text))
        try TMDBKey.set(nil)
        XCTAssertNil(TMDBKey.current)
    }
}
