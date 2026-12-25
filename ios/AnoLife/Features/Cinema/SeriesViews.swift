import AnoCore
import SwiftUI

extension EpisodeKey {
    var title: String { season == 0 ? "Special \(number)" : "Season \(season), episode \(number)" }
}

/// Where the user is in a series, and its seasons. Two sections of the series' page.
struct SeriesSections: View {
    let movie: Movie
    let details: MovieDetails
    let info: SeriesInfo
    let record: MovieRecord?
    let perform: ((CinemaStore) throws -> Void) -> Void

    var body: some View {
        let progress = SeriesProgress(info, watched: record?.watchedEpisodes ?? [])
        Section {
            VStack(alignment: .leading, spacing: 10) {
                if let next = progress.next {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(progress.watched.isEmpty ? "Start with" : "Up next").font(.footnote).foregroundStyle(Color.secondary)
                            Text(next.title).font(.headline)
                        }
                        .accessibilityElement(children: .combine)
                        Spacer(minLength: 8)
                        Button { perform { try $0.setEpisodes(movie, [next], true, details: details) } } label: {
                            Label("Watched", systemImage: "checkmark")
                        }
                        .buttonStyle(.brand)
                        .accessibilityLabel("Mark \(next.title) as watched")
                    }
                } else if progress.isFinished {
                    Label(info.hasEnded ? "You've seen all of it" : "You're up to date", systemImage: "checkmark.seal.fill").font(.headline)
                } else {
                    Text("No episode has been shown yet.").foregroundStyle(Color.secondary)
                }
                if info.airedTotal > 0 {
                    SeriesBar(share: progress.share).frame(height: 7)
                    Text("\(progress.watchedTotal) of \(info.airedTotal) episodes").font(.footnote).foregroundStyle(Color.secondary)
                }
                if !info.hasEnded, let next = info.next, let date = MovieFormat.date(info.nextDate) {
                    Label("\(next.title) comes on \(date)", systemImage: "calendar").font(.footnote).foregroundStyle(Color.secondary)
                }
            }
            .padding(.vertical, 6)
            .sensoryFeedback(.success, trigger: progress.watchedTotal)
        } header: {
            Text("Where you are")
        }
        Section("Seasons") {
            ForEach(info.regularSeasons + info.seasons.filter { $0.number == 0 }) { season in
                NavigationLink { SeasonView(movie: movie, details: details, season: season).inCinema() } label: {
                    SeasonRow(season: season, watched: progress.watchedCount(season.number), aired: info.airedCount(season))
                }
            }
        }
    }
}

private struct SeasonRow: View {
    let season: SeriesInfo.Season
    let watched: Int
    let aired: Int

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(season.name.isEmpty ? "Season \(season.number)" : season.name)
                if let year = season.airDate.split(separator: "-").first { Text(year).font(.footnote).foregroundStyle(Color.secondary) }
            }
            Spacer()
            if aired > 0 && watched >= aired {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.highlight).accessibilityLabel("Watched")
            } else {
                Text(aired == 0 ? "Not shown yet" : "\(watched) of \(aired)").font(.subheadline).monospacedDigit().foregroundStyle(Color.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

struct SeriesBar: View {
    let share: Double

    var body: some View {
        Capsule().fill(.white.opacity(0.2))
            .overlay(alignment: .leading) { GeometryReader { Capsule().fill(Theme.highlight).frame(width: $0.size.width * min(1, max(0, share))) } }
            .clipShape(Capsule())
            .animation(.snappy, value: share)
            .accessibilityHidden(true)
    }
}

/// The episodes of one season, to tick one by one or all at once.
struct SeasonView: View {
    let movie: Movie
    let details: MovieDetails
    let season: SeriesInfo.Season

    @Environment(\.managedObjectContext) private var context
    @FetchRequest private var records: FetchedResults<MovieRecord>
    @AppStorage(SettingsKey.hidesPlots) private var hidesPlots = false
    @State private var episodes: [Episode] = []
    @State private var opened: EpisodeKey?
    @State private var message: String?
    @State private var asking: (key: EpisodeKey, skipped: [EpisodeKey])?
    @State private var errorMessage: String?

    init(movie: Movie, details: MovieDetails, season: SeriesInfo.Season) {
        (self.movie, self.details, self.season) = (movie, details, season)
        _records = FetchRequest(sortDescriptors: [], predicate: NSPredicate(format: "tmdbID == %lld", Int64(movie.id)))
    }

    /// Without internet the numbers are enough to tick.
    private var shown: [Episode] {
        episodes.isEmpty ? (0..<season.episodeCount).map { Episode(key: EpisodeKey(season.number, $0 + 1), title: "") } : episodes
    }

    var body: some View {
        let watched = records.first?.watchedEpisodes ?? [], today = TMDB.day(Date(), in: .current)
        let limit = episodes.isEmpty ? details.series?.airedCount(season) ?? 0 : .max
        let aired = shown.prefix(limit).filter { $0.hasAired(on: today) }.map(\.key), hasAll = !aired.isEmpty && aired.allSatisfy(watched.contains)
        BrandList {
            if !aired.isEmpty {
                Section {
                    Button(hasAll ? "Untick the whole season" : "I've watched the whole season", systemImage: hasAll ? "arrow.uturn.backward" : "checkmark.circle") {
                        perform { try $0.setEpisodes(movie, aired, !hasAll, details: details) }
                    }
                }
            }
            Section {
                ForEach(shown) { episode in
                    row(episode, isWatched: watched.contains(episode.key), hasAired: aired.contains(episode.key))
                }
            } footer: {
                if let message { Text(message) }
            }
        }
        .navigationTitle(season.name.isEmpty ? "Season \(season.number)" : season.name)
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog(askingTitle, isPresented: Binding(get: { asking != nil }, set: { if !$0 { asking = nil } }), titleVisibility: .visible, presenting: asking) { question in
            Button("Yes, all of them") { perform { try $0.setEpisodes(movie, question.skipped + [question.key], true, details: details) } }
            Button("No, only this one") { perform { try $0.setEpisodes(movie, [question.key], true, details: details) } }
        }
        .errorAlert($errorMessage)
        .task { await load() }
    }

    private var askingTitle: String {
        let count = asking?.skipped.count ?? 0
        return count == 1 ? "Did you see the episode before it too?" : "Did you see the \(count) episodes before it too?"
    }

    private func row(_ episode: Episode, isWatched: Bool, hasAired: Bool) -> some View {
        HStack(alignment: .top, spacing: 0) {
            Button { opened = opened == episode.key ? nil : episode.key } label: {
                VStack(alignment: .leading, spacing: 3) {
                    Text("\(episode.key.number). \(episode.title.isEmpty ? "Episode \(episode.key.number)" : episode.title)").foregroundStyle(Color.primary)
                    let parts = [MovieFormat.date(episode.airDate), episode.runtime.map(MovieFormat.minutes)].compactMap { $0 }
                    if !parts.isEmpty { Text(parts.joined(separator: ", ")).font(.footnote).foregroundStyle(Color.secondary) }
                    if opened == episode.key && !episode.overview.isEmpty { Text(episode.overview).font(.footnote).padding(.top, 4) }
                    // What happens in an episode that was not seen is a spoiler.
                    if opened != episode.key && !episode.overview.isEmpty && !hidesPlots { Text("What happens").font(.footnote).foregroundStyle(.tint) }
                }
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .disabled(episode.overview.isEmpty)
            if hasAired {
                TickButton(title: episode.key.title, isCompleted: isWatched) { toggle(episode.key, isWatched) }.padding(.trailing, -12)
            } else {
                Text("Coming").font(.footnote).foregroundStyle(Color.secondary).padding(.top, 4)
            }
        }
        .opacity(hasAired ? 1 : 0.6)
    }

    private func toggle(_ key: EpisodeKey, _ isWatched: Bool) {
        if !isWatched, let info = details.series {
            let skipped = SeriesProgress(info, watched: records.first?.watchedEpisodes ?? []).skipped(before: key)
            if !skipped.isEmpty { return asking = (key, skipped) }
        }
        perform { try $0.setEpisodes(movie, [key], !isWatched, details: details) }
    }

    private func load() async {
        let copy = CinemaCache.season(season.number, of: abs(movie.id))
        episodes = copy.load() ?? []
        guard episodes.isEmpty || !copy.isFresh(hours: 24) else { return }
        do {
            episodes = try await CinemaService().season(season.number, of: movie.id)
            copy.save(episodes)
            message = nil
        } catch where error.isCancelled {
        } catch {
            message = episodes.isEmpty ? "Without the names of the episodes. \(error.cinemaMessage)" : nil
        }
    }

    private func perform(_ action: (CinemaStore) throws -> Void) {
        do { try action(CinemaStore(context: context)) } catch { errorMessage = error.cinemaMessage }
    }
}

/// A series the user is in the middle of, with one tap for the next episode.
struct ContinueTile: View {
    @ObservedObject var record: MovieRecord
    let watched: (EpisodeKey) -> Void

    var body: some View {
        let progress = record.progress, next = progress?.next
        VStack(alignment: .leading, spacing: 6) {
            NavigationLink { MovieDetailView(movie: record.movie).inCinema() } label: {
                VStack(alignment: .leading, spacing: 6) {
                    PosterView(movie: record.movie, width: 130)
                    SeriesBar(share: progress?.share ?? 0).frame(height: 5)
                    Text(record.title).font(.footnote.weight(.semibold)).lineLimit(1)
                    Text(next.map { $0.season == 0 ? $0.title : "Season \($0.season), episode \($0.number)" } ?? "Open to see what's next")
                        .font(.caption).foregroundStyle(Color.secondary).lineLimit(1)
                }
                .accessibilityElement(children: .combine)
            }
            .buttonStyle(.plain)
            if let next {
                Button { watched(next) } label: {
                    Label("Watched", systemImage: "checkmark").font(.footnote.weight(.bold)).frame(maxWidth: .infinity, minHeight: 36)
                        .background(.white.opacity(0.14), in: Capsule()).contentShape(Capsule())
                }
                .buttonStyle(.press)
                .accessibilityLabel("Mark \(next.title) of \(record.title) as watched")
                .sensoryFeedback(.success, trigger: next)
            }
        }
        .frame(width: 130, alignment: .leading)
    }
}
