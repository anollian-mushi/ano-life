import XCTest
@testable import AnoCore

final class SeriesTests: XCTestCase {
    private func series(_ counts: [Int], specials: Int = 0, last: EpisodeKey?, ended: Bool = false) -> SeriesInfo {
        SeriesInfo(seasons: (specials > 0 ? [.init(number: 0, name: "Specials", episodeCount: specials)] : [])
                   + counts.enumerated().map { .init(number: $0.offset + 1, name: "Season \($0.offset + 1)", episodeCount: $0.element) },
                   hasEnded: ended, lastAired: last)
    }

    private func keys(_ season: Int, _ numbers: ClosedRange<Int>) -> [EpisodeKey] { numbers.map { EpisodeKey(season, $0) } }

    func testWhereYouStopped() {
        let info = series([3, 4], specials: 2, last: EpisodeKey(2, 2))
        func next(_ watched: [EpisodeKey]) -> EpisodeKey? { SeriesProgress(info, watched: watched).next }
        XCTAssertEqual(next([]), EpisodeKey(1, 1))
        XCTAssertEqual(next(keys(1, 1...2)), EpisodeKey(1, 3))
        XCTAssertEqual(next(keys(1, 1...3)), EpisodeKey(2, 1), "The next season")
        XCTAssertEqual(next([EpisodeKey(2, 1)]), EpisodeKey(2, 2), "After the furthest one, not the first gap")
        XCTAssertEqual(next(keys(1, 1...2) + keys(2, 1...2)), EpisodeKey(1, 3), "Then what was skipped")
        XCTAssertNil(next(keys(1, 1...3) + keys(2, 1...2)))
        XCTAssertEqual(next([EpisodeKey(0, 1)]), EpisodeKey(1, 1), "A special is not a start")
    }

    func testFinishedUntilANewEpisodeIsShown() {
        let watched = keys(1, 1...3) + keys(2, 1...2)
        let now = SeriesProgress(series([3, 4], specials: 2, last: EpisodeKey(2, 2)), watched: watched)
        XCTAssertTrue(now.isFinished, "Episodes that were not shown yet do not count, and neither do specials")
        XCTAssertEqual([now.watchedTotal, now.info.airedTotal], [5, 5])
        let later = SeriesProgress(series([3, 4], last: EpisodeKey(2, 3)), watched: watched)
        XCTAssertFalse(later.isFinished)
        XCTAssertEqual(later.next, EpisodeKey(2, 3))
        XCTAssertEqual(later.share, 5.0 / 6, accuracy: 0.001)
        let unborn = SeriesProgress(series([8], last: nil), watched: [])
        XCTAssertFalse(unborn.isFinished)
        XCTAssertNil(unborn.next)
        XCTAssertEqual(unborn.share, 0)
    }

    /// Some series count on: season 2 starts with episode 4.
    func testSeasonsThatNumberTheirEpisodesOn() {
        let info = series([3, 3], last: EpisodeKey(2, 6), ended: true)
        let half = SeriesProgress(info, watched: keys(1, 1...3) + keys(2, 4...5))
        XCTAssertFalse(half.isFinished)
        XCTAssertEqual(half.next, EpisodeKey(2, 6))
        XCTAssertTrue(SeriesProgress(info, watched: keys(1, 1...3) + keys(2, 4...6)).isFinished)
    }

    func testSkippedEpisodes() {
        let progress = SeriesProgress(series([3, 4], specials: 1, last: EpisodeKey(2, 4)), watched: [EpisodeKey(1, 1)])
        XCTAssertEqual(progress.skipped(before: EpisodeKey(2, 2)), keys(1, 2...3) + keys(2, 1...1))
        XCTAssertEqual(progress.skipped(before: EpisodeKey(1, 2)), [])
        XCTAssertEqual(progress.skipped(before: EpisodeKey(0, 1)), [])
    }

    func testAddressesOfSeries() throws {
        let key = try XCTUnwrap(TMDBCredential(String(repeating: "a", count: 32)))
        func path(_ endpoint: TMDB.Endpoint) -> String? { TMDB.url(endpoint, credential: key)?.path }
        XCTAssertEqual(path(.details(-7)), "/3/tv/7")
        XCTAssertEqual(path(.details(7)), "/3/movie/7")
        XCTAssertEqual(path(.season(-7, 2)), "/3/tv/7/season/2")
        XCTAssertEqual(path(.search("x", page: 1)), "/3/search/multi")
        XCTAssertEqual(path(.discoverSeries(.init(genres: [99]), page: 1)), "/3/discover/tv")
        XCTAssertEqual(TMDB.webPage(-7)?.absoluteString, "https://www.themoviedb.org/tv/7")
    }

    func testSearchForEverything() throws {
        let page = try TMDB.page(Data("""
        {"results":[{"id":7,"media_type":"tv","name":"A Series","first_air_date":"2018-01-03","genre_ids":[35]},
         {"id":7,"media_type":"movie","title":"A Movie","release_date":"2010-01-01"},
         {"id":7,"media_type":"person","name":"A Person","profile_path":"/p.jpg"}],"total_pages":1}
        """.utf8))
        XCTAssertEqual(page.movies.map(\.id), [-7, 7], "The same number twice, once for each kind")
        XCTAssertEqual(page.movies.map(\.isSeries), [true, false])
        XCTAssertEqual(page.movies[0].year, 2018)
        XCTAssertEqual(page.people, [MoviePerson(id: 7, name: "A Person", imagePath: "/p.jpg")])
    }

    func testSeriesDetailsAndSeason() throws {
        let details = try TMDB.details(Data("""
        {"id":7,"name":"A Series","first_air_date":"2018-01-03","status":"Returning Series","created_by":[{"id":1,"name":"Maker"}],
         "seasons":[{"season_number":1,"name":"Season 1","episode_count":13,"air_date":null},{"season_number":"bad"}],
         "last_episode_to_air":{"season_number":1,"episode_number":4,"air_date":"2018-01-24"},
         "next_episode_to_air":{"season_number":1,"episode_number":5,"air_date":"2018-01-31"},
         "credits":{"cast":[{"id":2,"name":"Star","character":"Zoe"}],"crew":[]}}
        """.utf8))
        let info = try XCTUnwrap(details.series)
        XCTAssertEqual(details.id, -7)
        XCTAssertEqual(info.creators.map(\.name), ["Maker"])
        XCTAssertEqual(info.seasons.map(\.episodeCount), [13])
        XCTAssertEqual([info.lastAired, info.next], [EpisodeKey(1, 4), EpisodeKey(1, 5)])
        XCTAssertEqual(info.nextDate, "2018-01-31")
        XCTAssertFalse(info.hasEnded)
        XCTAssertEqual(info.airedTotal, 4)
        XCTAssertEqual(try JSONDecoder().decode(MovieDetails.self, from: JSONEncoder().encode(details)), details)

        let episodes = try TMDB.season(Data("""
        {"episodes":[{"season_number":1,"episode_number":2,"name":"Two","air_date":"2018-01-10","runtime":22},
         {"season_number":1,"episode_number":1,"name":"One","air_date":null,"runtime":0},{"episode_number":3}]}
        """.utf8))
        XCTAssertEqual(episodes.map(\.title), ["One", "Two"])
        XCTAssertNil(episodes[0].runtime)
        XCTAssertTrue(episodes[0].hasAired(on: "2000-01-01"))
        XCTAssertFalse(episodes[1].hasAired(on: "2018-01-09"))
    }

    func testCopiesFromBeforeSeriesCanBeRead() throws {
        let old = #"{"movie":{"id":1,"title":"Old","overview":"","releaseDate":"","genreIDs":[],"score":0,"scoreCount":0},"tagline":"","directors":[],"cast":[]}"#
        XCTAssertNil(try JSONDecoder().decode(MovieDetails.self, from: Data(old.utf8)).series)
    }

    func testAPersonsMoviesAndSeries() throws {
        let person = try TMDB.person(Data("""
        {"id":2,"name":"B","combined_credits":{"cast":[{"id":5,"media_type":"tv","name":"Series","genre_ids":[35],"vote_count":9},
         {"id":5,"media_type":"movie","title":"Movie","vote_count":3},{"id":8,"media_type":"tv","name":"Talk","genre_ids":[10767],"vote_count":99},{"id":"bad"}],"crew":[]}}
        """.utf8))
        XCTAssertEqual(person.actedIn.map(\.id), [-5, 5], "Without the talk show")
    }

    func testTasteCrossesFromMoviesToSeries() {
        let seen = (1...3).map { MovieTaste.Seen(details: .init(movie: Movie(id: $0, title: "\($0)", genreIDs: [878])), stars: 5, isFavourite: false) }
        let taste = MovieTaste(seen)
        XCTAssertTrue(taste.searches.contains { if case .series(let filter) = $0 { filter.genres == [10_765] } else { false } })
        let found = taste.suggestions(from: [.init(movie: Movie(id: -9, title: "Space", genreIDs: [10_765], score: 8, scoreCount: 900))], excluding: [], genreNames: [878: "Science Fiction"])
        XCTAssertEqual(found.map(\.id), [-9])
        XCTAssertEqual(found.first?.reason, "Because you like Science Fiction")
    }

    func testEpisodesInABackup() throws {
        var cinema = BackupDocument.Cinema()
        cinema.movies = [.init(id: UUID(), tmdbID: -7, title: "A Series", year: 2018, addedAt: nil, isWatchlisted: false, isFavourite: false, stars: nil, review: "",
                               viewings: [], episodes: [.init(season: 1, number: 1, date: nil)], isFinished: false, isPaused: true)]
        XCTAssertTrue(cinema.isConsistent)
        XCTAssertEqual(try JSONDecoder().decode(BackupDocument.Cinema.self, from: JSONEncoder().encode(cinema)), cinema)
        cinema.movies[0].episodes?.append(.init(season: 1, number: 1, date: Date()))
        XCTAssertFalse(cinema.isConsistent, "The same episode twice")
    }
}
