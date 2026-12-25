import AnoCore
import SwiftUI

/// What the user thinks of one episode. Saved when the sheet closes, however it closes.
struct EpisodeSheet: View {
    struct Opinion: Equatable {
        var stars: Int?
        var note = ""
        var date = Date()
    }

    let episode: Episode
    let hasAired: Bool
    let save: (Opinion) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(SettingsKey.hidesPlots) private var hidesPlots = false
    @State private var opinion: Opinion
    @State private var saved: Opinion
    @State private var showsPlot = false

    init(episode: Episode, hasAired: Bool, opinion: Opinion?, save: @escaping (Opinion) -> Void) {
        (self.episode, self.hasAired, self.save) = (episode, hasAired, save)
        let start = opinion ?? Opinion()
        _opinion = State(initialValue: start)
        _saved = State(initialValue: start)
    }

    private static let words = ["Not for me", "So-so", "Good", "Really good", "Loved it"]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(episode.key.title).font(.footnote).foregroundStyle(Color.secondary)
                    Text(episode.title.isEmpty ? "Episode \(episode.key.number)" : episode.title).font(.brand(27, relativeTo: .title)).accessibilityAddTraits(.isHeader)
                    let parts = [MovieFormat.date(episode.airDate), episode.runtime.map(MovieFormat.minutes)].compactMap { $0 }
                    if !parts.isEmpty { Text(parts.joined(separator: ", ")).font(.subheadline).foregroundStyle(Color.secondary) }
                }
                if hasAired {
                    VStack(spacing: 6) {
                        StarsPicker(stars: opinion.stars ?? 0, size: 38) { opinion.stars = $0 }
                        Text(opinion.stars.map { Self.words[$0 - 1] } ?? "Tap a star").font(.subheadline).foregroundStyle(Color.secondary)
                    }
                    .padding(.vertical, 12)
                    Text("Your words").font(.subheadline.weight(.semibold)).foregroundStyle(Color.secondary).padding(.leading, 4)
                    TextField("What did you think?", text: $opinion.note, axis: .vertical).lineLimit(3...)
                        .accessibilityIdentifier("episodeNote").card()
                    DatePicker("Watched on", selection: $opinion.date, in: ...max(Date(), saved.date), displayedComponents: .date).card()
                } else {
                    Text("Not shown yet").foregroundStyle(Color.secondary)
                }
                if !episode.overview.isEmpty {
                    DisclosureGroup(isExpanded: $showsPlot) {
                        Text(episode.overview).font(.subheadline).frame(maxWidth: .infinity, alignment: .leading).padding(.top, 8)
                    } label: {
                        Text("What happens").foregroundStyle(Color.primary)
                    }
                    .card()
                }
                Button { dismiss() } label: { Text("Done").frame(maxWidth: .infinity, minHeight: 30) }.buttonStyle(.brand).tint(Theme.highlight).padding(.top, 6)
            }
            .padding(20)
            .padding(.top, 10)
        }
        .scrollDismissesKeyboard(.interactively)
        .presentationDragIndicator(.visible)
        .onChange(of: scenePhase) { if scenePhase != .active { keep() } }
        .onDisappear(perform: keep)
    }

    private func keep() {
        guard opinion != saved else { return }
        save(opinion)
        saved = opinion
    }
}

private extension View {
    func card() -> some View {
        padding(16).frame(maxWidth: .infinity).background(.white.opacity(0.1), in: RoundedRectangle(cornerRadius: Theme.cornerRadius))
    }
}
