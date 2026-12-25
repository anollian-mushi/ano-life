import Foundation
import XCTest
@testable import AnoCore

final class MovieTests: XCTestCase {
    private let token = TMDBCredential(String(repeating: "a", count: 40) + "." + String(repeating: "b", count: 40) + ".c")!
    private let key = TMDBCredential(String(repeating: "0f", count: 16))!

    private func query(_ endpoint: TMDB.Endpoint, _ credential: TMDBCredential) throws -> [String: String] {
        let url = try XCTUnwrap(TMDB.url(endpoint, credential: credential))
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        return Dictionary(uniqueKeysWithValues: items.map { ($0.name, $0.value ?? "") })
    }

    private func film(_ id: Int, genres: [Int] = [], year: Int = 2000, director: Int? = nil, actor: Int? = nil, minutes: Int? = 100, score: Double = 7) -> MovieDetails {
        MovieDetails(movie: Movie(id: id, title: "Film \(id)", releaseDate: "\(year)-05-01", genreIDs: genres, score: score, scoreCount: 500), runtime: minutes,
                     directors: director.map { [MoviePerson(id: $0, name: "Director \($0)")] } ?? [],
                     cast: actor.map { [MoviePerson(id: $0, name: "Actor \($0)")] } ?? [])
    }

    func testCredentials() {
        XCTAssertFalse(key.isToken)
        XCTAssertTrue(token.isToken)
        for wrong in ["", "hello", "0f", String(repeating: "z", count: 32), "a b.c.d" + String(repeating: "x", count: 80)] {
            XCTAssertNil(TMDBCredential(wrong), wrong)
        }
        XCTAssertEqual(TMDBCredential("  \(key.text)\n"), key)
        XCTAssertEqual(TMDB.headers(token)["Authorization"], "Bearer \(token.text)")
        XCTAssertEqual(TMDB.headers(key), [:])
    }

    func testAddresses() throws {
        XCTAssertNil(try query(.trending, token)["api_key"])
        XCTAssertFalse(try XCTUnwrap(TMDB.url(.trending, credential: token)).absoluteString.contains(token.text))
        XCTAssertEqual(try query(.trending, key)["api_key"], key.text)
        XCTAssertEqual(try query(.search("Tom & Jerry + friends=1", page: 2), token)["query"], "Tom & Jerry + friends=1")
        XCTAssertTrue(try XCTUnwrap(TMDB.url(.search("a+b", page: 1), credential: token)).absoluteString.contains("a%2Bb"))
        let filter = MovieFilter(genres: [35, 28], fromYear: 1990, toYear: 1999, maximumMinutes: 120, minimumScore: 7)
        let found = try query(.discover(filter, page: 3), token)
        XCTAssertEqual(found["with_genres"], "28|35")
        XCTAssertEqual(found["primary_release_date.gte"], "1990-01-01")
        XCTAssertEqual(found["primary_release_date.lte"], "1999-12-31")
        XCTAssertEqual(found["with_runtime.gte"], "1")
        XCTAssertEqual(found["include_adult"], "false")
        let soon = try query(.upcoming(after: Date(timeIntervalSince1970: 1_798_070_400)), token)
        XCTAssertEqual(soon["primary_release_date.gte"], "2026-12-25")
    }

    func testImageAddressesAcceptOnlyPlainNames() {
        XCTAssertEqual(TMDB.imageURL("/a.jpg", .poster)?.absoluteString, "https://image.tmdb.org/t/p/w342/a.jpg")
        for path in [nil, "a.jpg", "/../a", "/x/y.jpg"] { XCTAssertNil(TMDB.imageURL(path, .small)) }
    }

    func testListsSkipUnreadableEntriesAndRepeats() throws {
        let page = try TMDB.page(Data("""
        {"results":[{"id":1,"title":"One","release_date":"2001-02-03","genre_ids":[18],"vote_average":7.5,"vote_count":10},
         {"id":"bad"},{"id":2,"title":"Two","release_date":"","poster_path":null},{"id":1,"title":"One"},{"id":3,"title":"Three","adult":true}],"total_pages":9000}
        """.utf8))
        XCTAssertEqual(page.movies.map(\.id), [1, 2])
        XCTAssertEqual(page.movies[0].year, 2001)
        XCTAssertNil(page.movies[1].year)
        XCTAssertEqual(page.totalPages, 500)
        XCTAssertThrowsError(try TMDB.page(Data("<html>".utf8)))
        XCTAssertThrowsError(try TMDB.details(Data("{\"success\":false}".utf8)))
    }

    func testDetailsAndPerson() throws {
        let details = try TMDB.details(Data("""
        {"id":5,"title":"Five","runtime":0,"genres":[{"id":35,"name":"Comedy"}],"credits":{
         "cast":[{"id":1,"name":"A","character":"Hero"}],"crew":[{"id":2,"name":"B","job":"Director"},{"id":3,"name":"C","job":"Editor"}]}}
        """.utf8))
        XCTAssertNil(details.runtime)
        XCTAssertEqual(details.movie.genreIDs, [35])
        XCTAssertEqual(details.directors.map(\.name), ["B"])
        XCTAssertEqual(details.cast.first?.role, "Hero")
        let person = try TMDB.person(Data("""
        {"id":2,"name":"B","combined_credits":{"cast":[],"crew":[{"id":5,"title":"Five","job":"Editor","vote_count":9},
         {"id":6,"title":"Six","job":"Director","vote_count":1},{"id":7,"title":"Seven","job":"Director","vote_count":5}]}}
        """.utf8))
        XCTAssertEqual(person.directed.map(\.id), [7, 6])
        XCTAssertEqual(person.actedIn, [])
    }

    func testFilterOnSavedMovies() {
        let filter = MovieFilter(genres: [35], fromYear: 1990, maximumMinutes: 110, minimumScore: 6)
        XCTAssertTrue(filter.matches(film(1, genres: [35, 18])))
        XCTAssertFalse(filter.matches(film(1, genres: [18])))
        XCTAssertFalse(filter.matches(film(1, genres: [35], year: 1989)))
        XCTAssertFalse(filter.matches(film(1, genres: [35], minutes: 111)))
        XCTAssertFalse(filter.matches(film(1, genres: [35], minutes: nil)))
        XCTAssertFalse(filter.matches(film(1, genres: [35], score: 5)))
        XCTAssertTrue(MovieFilter().matches(film(1, minutes: nil)))
    }

    func testTasteFollowsRatings() {
        let seen: [MovieTaste.Seen] = [
            .init(details: film(1, genres: [878], director: 10, actor: 20), stars: 5, isFavourite: true),
            .init(details: film(2, genres: [878], actor: 21), stars: 4, isFavourite: false),
            .init(details: film(3, genres: [27], year: 1980, actor: 22), stars: 1, isFavourite: false),
        ]
        let taste = MovieTaste(seen), names = [878: "Science Fiction", 27: "Horror", 99: "Documentary"]
        let candidates: [MovieTaste.Candidate] = [
            .init(film(4, genres: [27], year: 1981)), .init(film(5, genres: [878])),
            .init(film(6, genres: [99], director: 10)), .init(film(1, genres: [878])),
            .init(movie: film(5).movie, actors: [MoviePerson(id: 20, name: "Actor 20")]),
        ]
        let found = taste.suggestions(from: candidates, excluding: [1, 2, 3], genreNames: names)
        XCTAssertEqual(Set(found.map(\.id)), [5, 6])
        XCTAssertEqual(found.first { $0.id == 6 }?.reason, "Directed by Director 10, whose work you liked")
        XCTAssertEqual(found.first { $0.id == 5 }?.reason, "With Actor 20, who you liked before")
        guard case .genre(let filter)? = taste.searches.first else { return XCTFail("No genre search") }
        XCTAssertEqual(filter.genres, [878])
        XCTAssertEqual(taste.searches.compactMap { if case .director(let person) = $0 { person.id } else { nil } }, [10])
        XCTAssertEqual(taste.searches.compactMap { if case .actor(let person, _) = $0 { person.id } else { nil } }, [20, 21])
        XCTAssertGreaterThan(taste.score(candidates[1]), taste.score(candidates[0]))

        let genreOnly = taste.suggestions(from: [.init(film(5, genres: [878]))], excluding: [], genreNames: names)
        XCTAssertEqual(genreOnly.first?.reason, "Because you like Science Fiction")
        XCTAssertEqual(MovieTaste(Array(seen.prefix(2))).suggestions(from: candidates, excluding: [], genreNames: names), [])
    }

    func testAGoodPublicScoreAloneIsNoReason() {
        let taste = MovieTaste((1...3).map { .init(details: film($0, genres: [18]), stars: 5, isFavourite: false) })
        var stranger = film(10, genres: [99], year: 1950)
        (stranger.movie.score, stranger.movie.scoreCount) = (9, 5000)
        XCTAssertEqual(taste.suggestions(from: [.init(stranger)], excluding: [], genreNames: [:]), [])
        XCTAssertEqual(taste.suggestions(from: [.init(film(11, genres: [18]))], excluding: [], genreNames: [:]).map(\.id), [11])
    }

    func testOneDirectorCannotFillTheList() {
        let taste = MovieTaste((1...3).map { .init(details: film($0, genres: [18], director: 10), stars: 5, isFavourite: false) })
        let candidates = (10..<20).map { MovieTaste.Candidate(film($0, genres: [18], director: 10)) } + [.init(film(30, genres: [18]))]
        let found = taste.suggestions(from: candidates, excluding: [], genreNames: [18: "Drama"], limit: 5)
        XCTAssertEqual(found.count, 5)
        XCTAssertTrue(found.contains { $0.id == 30 })
    }

    func testVotes() {
        XCTAssertEqual(MovieVote.leaders([(id: "a", votes: 0), (id: "b", votes: 0)]), [])
        XCTAssertEqual(MovieVote.leaders([(id: "a", votes: 1), (id: "b", votes: 3)]), ["b"])
        XCTAssertEqual(MovieVote.leaders([(id: "a", votes: 3), (id: "b", votes: 3)]), ["a", "b"])
    }

    func testNothingIsKeptLongerThanAllowed() {
        let now = Date()
        XCTAssertTrue(TMDB.isExpired(nil))
        XCTAssertFalse(TMDB.isExpired(now.addingTimeInterval(-169 * 86_400), now: now))
        XCTAssertTrue(TMDB.isExpired(now.addingTimeInterval(-171 * 86_400), now: now))
    }

    /// Reads real answers saved outside the repository, when a folder is given.
    func testRealAnswers() throws {
        guard let folder = ProcessInfo.processInfo.environment["TMDB_ANSWERS"] else { throw XCTSkip("No saved answers") }
        func file(_ name: String) throws -> Data { try Data(contentsOf: URL(fileURLWithPath: "\(folder)/\(name).json")) }
        let details = try TMDB.details(file("movie"))
        print(details.movie.title, details.runtime ?? 0, details.directors.map(\.name), details.cast.prefix(3).map(\.name))
        XCTAssertEqual(details.directors.map(\.name), ["Christopher Nolan"])
        XCTAssertEqual(try TMDB.genres(file("genres")).count, 19)
        for name in ["trending", "upcoming", "search", "d"] {
            let page = try TMDB.page(file(name))
            print(name, page.totalPages, page.movies.prefix(4).map { "\($0.title) \($0.year ?? 0)" })
            XCTAssertGreaterThan(page.movies.count, 10)
        }
        let person = try TMDB.person(file("person"))
        print(person.person.name, person.directed.prefix(5).map(\.title))
        XCTAssertGreaterThan(person.directed.count, 10)
    }
}
