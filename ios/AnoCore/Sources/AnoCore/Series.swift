import Foundation

/// One episode: its season and its number there.
public struct EpisodeKey: Codable, Hashable, Comparable, Sendable {
    public var season: Int
    public var number: Int

    public init(_ season: Int, _ number: Int) { (self.season, self.number) = (season, number) }

    public static func < (a: EpisodeKey, b: EpisodeKey) -> Bool { (a.season, a.number) < (b.season, b.number) }
}

/// What a TV series has beyond a movie.
public struct SeriesInfo: Codable, Equatable, Sendable {
    public struct Season: Codable, Equatable, Identifiable, Sendable {
        /// Zero holds the specials, which never count towards finishing a series.
        public var number: Int
        public var name: String
        public var episodeCount: Int
        /// Year-month-day, or empty when unknown.
        public var airDate: String
        public var id: Int { number }

        public init(number: Int, name: String, episodeCount: Int, airDate: String = "") {
            (self.number, self.name, self.episodeCount, self.airDate) = (number, name, episodeCount, airDate)
        }
    }

    public var creators: [MoviePerson]
    public var seasons: [Season]
    /// No more episodes will come.
    public var hasEnded: Bool
    /// The newest episode that was shown. Nil before the first one.
    public var lastAired: EpisodeKey?
    public var next: EpisodeKey?
    /// Year-month-day of `next`, or empty.
    public var nextDate: String

    public init(creators: [MoviePerson] = [], seasons: [Season], hasEnded: Bool = false, lastAired: EpisodeKey? = nil,
                next: EpisodeKey? = nil, nextDate: String = "") {
        (self.creators, self.seasons, self.hasEnded) = (creators, seasons, hasEnded)
        (self.lastAired, self.next, self.nextDate) = (lastAired, next, nextDate)
    }

    public var regularSeasons: [Season] { seasons.filter { $0.number > 0 }.sorted { $0.number < $1.number } }

    /// How many episodes of a season were already shown.
    public func airedCount(_ season: Season) -> Int {
        guard season.number > 0 else { return season.episodeCount }
        guard let lastAired, season.number <= lastAired.season else { return 0 }
        // Some series number their episodes on from the season before, so the number can be higher than the count.
        return season.number < lastAired.season ? season.episodeCount : min(season.episodeCount, lastAired.number)
    }

    public var airedTotal: Int { regularSeasons.reduce(0) { $0 + airedCount($1) } }

    /// The episodes shown so far, without specials.
    public var aired: [EpisodeKey] {
        regularSeasons.flatMap { season in (0..<airedCount(season)).map { EpisodeKey(season.number, $0 + 1) } }
    }
}

public struct Episode: Codable, Equatable, Identifiable, Sendable {
    public var key: EpisodeKey
    public var title: String
    public var overview: String
    public var airDate: String
    /// In minutes.
    public var runtime: Int?
    public var id: EpisodeKey { key }

    public init(key: EpisodeKey, title: String, overview: String = "", airDate: String = "", runtime: Int? = nil) {
        (self.key, self.title, self.overview, self.airDate, self.runtime) = (key, title, overview, airDate, runtime)
    }

    /// Episodes without a date count as shown, because old series often have none.
    public func hasAired(on today: String) -> Bool { airDate.isEmpty || airDate <= today }
}

/// Where someone is in a series.
public struct SeriesProgress: Equatable, Sendable {
    public let info: SeriesInfo
    public let watched: Set<EpisodeKey>

    public init(_ info: SeriesInfo, watched: some Sequence<EpisodeKey>) {
        self.info = info
        self.watched = Set(watched)
    }

    public func watchedCount(_ season: Int) -> Int { watched.filter { $0.season == season }.count }

    /// Never more than were shown, so a wrong count on TMDB gives no 11 of 10.
    public var watchedTotal: Int { info.regularSeasons.reduce(0) { $0 + min(info.airedCount($1), watchedCount($1.number)) } }

    private func isComplete(_ season: SeriesInfo.Season) -> Bool { watchedCount(season.number) >= info.airedCount(season) }

    /// Everything shown so far was watched. A new episode makes this false again.
    public var isFinished: Bool { info.airedTotal > 0 && info.regularSeasons.allSatisfy(isComplete) }

    public var share: Double { info.airedTotal == 0 ? 0 : Double(watchedTotal) / Double(info.airedTotal) }

    /// The episode to watch next: the one after the furthest that was watched, and then anything that was skipped.
    public var next: EpisodeKey? {
        let shown = info.regularSeasons.filter { info.airedCount($0) > 0 }
        guard let first = shown.first, !isFinished else { return nil }
        guard let furthest = watched.filter({ $0.season > 0 }).max() else { return EpisodeKey(first.number, 1) }
        if let season = shown.first(where: { $0.number == furthest.season }), !isComplete(season) {
            let count = info.airedCount(season)
            // Numbered on from the season before: there is no telling where it ends, only that something is left.
            if furthest.number < count || furthest.number > season.episodeCount { return EpisodeKey(season.number, furthest.number + 1) }
        }
        let rest = shown.filter { $0.number > furthest.season } + shown.filter { $0.number <= furthest.season }
        for season in rest where !isComplete(season) {
            let missing = (0..<info.airedCount(season)).map { EpisodeKey(season.number, $0 + 1) }.first { !watched.contains($0) }
            if let missing { return missing }
        }
        return nil
    }

    /// Shown episodes before `key` that were not watched, to ask whether they were seen too.
    public func skipped(before key: EpisodeKey) -> [EpisodeKey] {
        guard key.season > 0 else { return [] }
        return info.aired.filter { $0 < key && !watched.contains($0) }
    }
}
