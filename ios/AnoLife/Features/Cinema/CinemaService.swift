import AnoCore
import SwiftUI
import UIKit

/// The user's own TMDB key, kept in the keychain. It is never in the app itself or in backups.
enum TMDBKey {
    private static let storage = KeychainStorage(group: nil, service: "com.anodomino.anolife.tmdb")
    private static let name = "tmdb-key"

    static var current: TMDBCredential? {
        storage.read(name).flatMap { String(data: $0, encoding: .utf8) }.flatMap { TMDBCredential($0) }
    }

    static func set(_ credential: TMDBCredential?) throws {
        if let credential {
            try storage.write(Data(credential.text.utf8), for: name)
        } else {
            storage.remove(name)
        }
    }
}

struct CinemaService {
    enum ServiceError: Error {
        case noKey, badKey
    }

    var web: WebService
    var credential: TMDBCredential?

    init(web: WebService? = nil, credential: TMDBCredential? = nil) {
        #if DEBUG
        if web == nil, let test = LaunchOptions.testCinema {
            (self.web, self.credential) = test
            return
        }
        #endif
        self.web = web ?? WebService()
        self.credential = credential ?? TMDBKey.current
    }

    private func get(_ endpoint: TMDB.Endpoint) async throws -> Data {
        guard let credential else { throw ServiceError.noKey }
        guard let url = TMDB.url(endpoint, credential: credential) else { throw WebService.WebError.status(0) }
        do {
            return try await web.get(url, headers: TMDB.headers(credential))
        } catch WebService.WebError.status(401) {
            throw ServiceError.badKey
        }
    }

    func check() async throws { _ = try await get(.check) }
    func page(_ endpoint: TMDB.Endpoint) async throws -> MoviePage { try TMDB.page(await get(endpoint)) }
    func genres() async throws -> [Int: String] { try TMDB.genres(await get(.genres)) }
    func seriesGenres() async throws -> [Int: String] { try TMDB.genres(await get(.seriesGenres)) }
    func season(_ number: Int, of series: Int) async throws -> [Episode] { try TMDB.season(await get(.season(series, number))) }
    func details(_ id: Int) async throws -> MovieDetails { try TMDB.details(await get(.details(id))) }
    func person(_ id: Int) async throws -> PersonDetails { try TMDB.person(await get(.person(id))) }

    /// Draws one movie from everything on TMDB that fits.
    func roulette(_ filter: MovieFilter, excluding: Set<Int>) async throws -> Movie? {
        let first = try await page(.discover(filter, page: 1))
        // A few tries, because a page can hold only movies that were already watched.
        for _ in 0..<4 {
            let number = Int.random(in: 1...max(1, first.totalPages))
            let page = number == 1 ? first : try await page(.discover(filter, page: number))
            if let pick = page.movies.filter({ !excluding.contains($0.id) }).randomElement() { return pick }
        }
        return first.movies.filter { !excluding.contains($0.id) }.randomElement()
    }
}

extension Error {
    var isCancelled: Bool { self is CancellationError || (self as? URLError)?.code == .cancelled }

    var cinemaMessage: String {
        switch self {
        case let error as CinemaService.ServiceError:
            switch error {
            case .noKey: "Add your TMDB key first, in AnoCinema's settings."
            case .badKey: "TMDB did not accept the key. Check it in AnoCinema's settings."
            }
        case is DecodingError: "TMDB didn't answer as expected. Try again later."
        case is DraftError: userMessage
        case is CinemaStore.StoreError: "AnoLife doesn't know the seasons yet. Open the series once with internet."
        default: discoverMessage
        }
    }
}

/// Lists kept for use without internet, never longer than TMDB allows.
enum CinemaCache {
    struct Dated<Value: Codable>: Codable {
        var date: Date
        var value: Value
    }

    struct Entry<Value: Codable> {
        let name: String
        private var file: OfflineCopy<Dated<Value>> { OfflineCopy(name: "cinema-\(name)") }

        init(_ name: String) { self.name = name }

        func save(_ value: Value) { file.save(Dated(date: Date(), value: value)) }
        func load() -> Value? { file.load().flatMap { TMDB.isExpired($0.date) ? nil : $0.value } }
        func isFresh(hours: Double) -> Bool { file.load().map { abs($0.date.timeIntervalSinceNow) < hours * 3600 } ?? false }
    }

    static let genres = Entry<[Int: String]>("genres")
    static let trending = Entry<[Movie]>("trending")
    static let popular = Entry<[Movie]>("popular")
    static let upcoming = Entry<[Movie]>("upcoming")
    static let candidates = Entry<[MovieTaste.Candidate]>("candidates")
    static let seriesGenres = Entry<[Int: String]>("series-genres")
    static let trendingSeries = Entry<[Movie]>("trending-series")
    static func season(_ number: Int, of series: Int) -> Entry<[Episode]> { Entry("season\(series)-\(number)") }

    /// Of movies and series together. The same number never means two things.
    static var genreNames: [Int: String] { (seriesGenres.load() ?? [:]).merging(genres.load() ?? [:]) { _, movie in movie } }

    /// Deletes every copy, for example when the key is removed.
    static func clear() {
        remove { _ in true }
    }

    static func purge(now: Date = Date()) {
        remove { TMDB.isExpired($0, now: now) }
    }

    private static func remove(where condition: (Date?) -> Bool) {
        let files = FileManager.default
        func clean(_ folder: URL, _ accept: (URL) -> Bool) {
            for url in (try? files.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.contentModificationDateKey])) ?? [] where accept(url) {
                if condition(try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) { try? files.removeItem(at: url) }
            }
        }
        clean(.cachesDirectory) { $0.lastPathComponent.hasPrefix("cinema-") && $0.pathExtension == "json" }
        clean(PosterLoader.folder) { _ in true }
    }
}

/// Fetches pictures once and keeps them on the phone.
enum PosterLoader {
    static let folder = URL.cachesDirectory.appending(path: "Posters", directoryHint: .isDirectory)
    private static let memory: NSCache<NSURL, UIImage> = {
        let cache = NSCache<NSURL, UIImage>()
        cache.countLimit = 200
        return cache
    }()

    static func inMemory(_ path: String?, _ size: TMDB.ImageSize) -> UIImage? {
        TMDB.imageURL(path, size).flatMap { memory.object(forKey: $0 as NSURL) }
    }

    static func image(_ path: String?, _ size: TMDB.ImageSize) async -> UIImage? {
        guard let url = TMDB.imageURL(path, size) else { return nil }
        if let known = memory.object(forKey: url as NSURL) { return known }
        let file = folder.appending(path: "\(size.rawValue)-\(url.lastPathComponent)")
        let image = await Task.detached(priority: .userInitiated) { () -> UIImage? in
            if let data = try? Data(contentsOf: file), let image = UIImage(data: data) { return await image.byPreparingForDisplay() }
            guard let data = try? await CinemaService().web.get(url, headers: ["Accept": "image/*"]), let image = UIImage(data: data) else { return nil }
            try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try? data.write(to: file, options: .atomic)
            return await image.byPreparingForDisplay()
        }.value
        if let image { memory.setObject(image, forKey: url as NSURL) }
        return image
    }
}

/// What the AnoCinema tab shows. Starts with saved lists, then refreshes them.
@MainActor
final class CinemaFeed: ObservableObject {
    @Published private(set) var trending: [Movie] = []
    @Published private(set) var popular: [Movie] = []
    @Published private(set) var trendingSeries: [Movie] = []
    @Published private(set) var seriesGenres: [Int: String] = [:]
    @Published private(set) var upcoming: [Movie] = []
    @Published private(set) var suggestions: [MovieTaste.Suggestion] = []
    @Published private(set) var genres: [Int: String] = [:]
    @Published private(set) var hasKey = false
    @Published private(set) var message: String?
    private var isLoading = false

    func load(_ store: CinemaStore, force: Bool = false) async {
        guard !isLoading else { return }
        isLoading = true
        defer { isLoading = false }
        CinemaCache.purge()
        try? store.purge()
        let service = CinemaService()
        hasKey = service.credential != nil
        showSaved(store)
        guard hasKey else { return }
        do {
            if force || !CinemaCache.trending.isFresh(hours: 12) || CinemaCache.genres.load() == nil || CinemaCache.seriesGenres.load() == nil {
                async let genres = service.genres()
                async let trending = service.page(.trending)
                async let popular = service.page(.popular)
                async let upcoming = service.page(.upcoming(after: Date()))
                async let seriesGenres = service.seriesGenres()
                async let trendingSeries = service.page(.trendingSeries)
                CinemaCache.genres.save(try await genres)
                CinemaCache.seriesGenres.save(try await seriesGenres)
                CinemaCache.trendingSeries.save(try await trendingSeries.movies)
                CinemaCache.trending.save(try await trending.movies)
                CinemaCache.popular.save(try await popular.movies)
                CinemaCache.upcoming.save(try await upcoming.movies)
                showSaved(store)
            }
            for id in try store.needingDetails().prefix(20) {
                do {
                    try store.keep(await service.details(id))
                } catch WebService.WebError.status(404) {
                    // Removed from TMDB. The user's own record stays.
                }
            }
            try await findCandidates(store, service, force: force)
            message = nil
            showSaved(store)
        } catch where error.isCancelled {
        } catch {
            message = error.cinemaMessage
        }
    }

    /// Asks TMDB for movies by well-liked genres, directors and actors. TMDB sees those searches,
    /// but no ratings, reviews or lists.
    private func findCandidates(_ store: CinemaStore, _ service: CinemaService, force: Bool) async throws {
        let taste = try store.taste()
        guard taste.isReady, force || !CinemaCache.candidates.isFresh(hours: 24) else { return }
        var found: [MovieTaste.Candidate] = []
        for search in taste.searches {
            switch search {
            case .genre(let filter):
                found += try await service.page(.discover(filter, page: 1)).movies.map { .init(movie: $0) }
            case .series(let filter):
                found += try await service.page(.discoverSeries(filter, page: 1)).movies.map { .init(movie: $0) }
            case .director(let person):
                // Well-known movies only, not early shorts.
                found += try await service.person(person.id).directed.filter { $0.scoreCount >= 50 && !$0.isSeries }.prefix(30).map { .init(movie: $0, directors: [person]) }
            case .actor(let person, let filter):
                found += try await service.page(.discover(filter, page: 1)).movies.map { .init(movie: $0, actors: [person]) }
            }
        }
        CinemaCache.candidates.save(found)
    }

    /// Also run after the user rates or watches something, so suggestions follow at once.
    func showSaved(_ store: CinemaStore) {
        genres = CinemaCache.genres.load() ?? [:]
        trending = CinemaCache.trending.load() ?? []
        trendingSeries = CinemaCache.trendingSeries.load() ?? []
        seriesGenres = CinemaCache.seriesGenres.load() ?? [:]
        popular = CinemaCache.popular.load() ?? []
        upcoming = CinemaCache.upcoming.load() ?? []
        suggestions = (try? store.suggestions(online: CinemaCache.candidates.load() ?? [], genreNames: CinemaCache.genreNames)) ?? []
    }
}
