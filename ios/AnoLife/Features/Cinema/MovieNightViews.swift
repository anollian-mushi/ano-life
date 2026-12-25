import AnoCore
import SwiftUI

struct NightListView: View {
    @Environment(\.managedObjectContext) private var context
    @FetchRequest(sortDescriptors: [SortDescriptor(\.date, order: .reverse)], animation: .snappy) private var nights: FetchedResults<NightRecord>
    @State private var isAdding = false
    @State private var errorMessage: String?

    var body: some View {
        BrandList(nights) { night in
            NavigationLink { NightView(night: night).inCinema() } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text(night.title)
                    Text(night.date ?? .now, format: .dateTime.weekday().day().month().hour().minute()).font(.footnote).foregroundStyle(Color.secondary)
                    if let title = night.winner?.movie?.title { Label(title, systemImage: "trophy").font(.footnote).foregroundStyle(.tint) }
                }
            }
            .swipeActions {
                Button("Delete", systemImage: "trash", role: .destructive) {
                    do { try CinemaStore(context: context).delete(night) } catch { errorMessage = error.cinemaMessage }
                }
            }
        }
        .overlay {
            if nights.isEmpty {
                ContentUnavailableView("No movie nights yet", systemImage: "popcorn", description: Text("Tap + to plan one, add movies and vote together."))
            }
        }
        .navigationTitle("Movie nights")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { BarItem(placement: .topBarTrailing) { Button { isAdding = true } label: { BarIcon("Add movie night", "plus", .cinema) } } }
        .sheet(isPresented: $isAdding) { NightEditorView(night: nil).cinemaSheet() }
        .errorAlert($errorMessage)
    }
}

private struct NightView: View {
    @ObservedObject var night: NightRecord

    @Environment(\.managedObjectContext) private var context
    @FetchRequest(sortDescriptors: [SortDescriptor(\.title)]) private var movies: FetchedResults<MovieRecord>
    @State private var isAdding = false
    @State private var isEditing = false
    @State private var result: String?
    @State private var errorMessage: String?

    var body: some View {
        if night.isDeleted || night.managedObjectContext == nil {
            ContentUnavailableView("This movie night was deleted", systemImage: "popcorn")
        } else {
            content
        }
    }

    private var content: some View {
        BrandList {
            Section {
                LabeledContent("When") { Text(night.date ?? .now, format: .dateTime.weekday().day().month().hour().minute()) }
                if let winner = night.winner?.movie {
                    NavigationLink { MovieDetailView(movie: winner.movie).inCinema() } label: {
                        HStack(spacing: 14) {
                            PosterView(movie: winner.movie, width: 80)
                            VStack(alignment: .leading, spacing: 4) {
                                Label("You're watching", systemImage: "trophy.fill").font(.footnote).foregroundStyle(.tint)
                                Text(winner.title).font(.title3.bold())
                            }
                        }
                        .accessibilityElement(children: .combine)
                    }
                    Button("Choose again", systemImage: "arrow.uturn.backward") { perform { try $0.setWinner(nil, of: night) } }
                }
            }
            Section {
                ForEach(night.ordered) { candidate in
                    CandidateRow(candidate: candidate) { change in
                        // A vote changes the candidate, not the night, so this screen would not
                        // notice it and "Choose the winner" would stay switched off.
                        night.objectWillChange.send()
                        perform { try $0.vote(candidate, change) }
                    }
                }
                    .onDelete { offsets in
                        let chosen = offsets.map { night.ordered[$0] }
                        perform { store in for candidate in chosen { try store.delete(candidate) } }
                    }
                Button("Add movies", systemImage: "plus") { isAdding = true }
            } header: {
                Text("Vote")
            } footer: {
                Text("Pass the iPhone around: everyone taps + on the movies they want. Swipe left to remove a movie.")
            }
            if night.winner == nil && !(night.candidates ?? []).isEmpty {
                Section {
                    Button("Choose the winner", systemImage: "trophy", action: decide)
                        .bold()
                        .disabled(!(night.candidates ?? []).contains { $0.votes > 0 })
                } footer: {
                    Text("The movie with the most votes wins. A tie is decided by a random draw.")
                }
            }
        }
        .navigationTitle(night.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            BarItem(placement: .topBarTrailing) { ShareLink(item: shareText) { BarIcon("Share", "square.and.arrow.up", .cinema) } }
            BarItem(placement: .topBarTrailing) { Button { isEditing = true } label: { BarIcon("Edit", "pencil", .cinema) } }
        }
        .sheet(isPresented: $isAdding) { CandidatePicker(night: night).cinemaSheet() }
        .sheet(isPresented: $isEditing) { NightEditorView(night: night).cinemaSheet() }
        .alert("We have a winner", isPresented: $result.isPresent()) { Button("OK") {} } message: { Text(result ?? "") }
        .errorAlert($errorMessage)
    }

    private var shareText: String {
        let when = night.date?.formatted(.dateTime.weekday(.wide).day().month(.wide).hour().minute()) ?? ""
        let list = night.ordered.compactMap { item in item.movie.map { "• \($0.title)\($0.year > 0 ? " (\($0.year))" : "") – \(item.votes) \(item.votes == 1 ? "vote" : "votes")" } }
        let winner = night.winner?.movie.map { ["", "Winner: \($0.title)"] } ?? []
        return (["\(night.title), \(when)", ""] + list + winner).joined(separator: "\n")
    }

    private func decide() {
        perform { store in
            let tied = try store.decide(night)
            guard let title = night.winner?.movie?.title else { return }
            result = tied > 1 ? "\(tied) movies were tied, so one was drawn at random: \(title)." : "\(title) got the most votes."
        }
    }

    private func perform(_ action: (CinemaStore) throws -> Void) {
        do { try action(CinemaStore(context: context)) } catch { errorMessage = error.cinemaMessage }
    }
}

private struct CandidateRow: View {
    @ObservedObject var candidate: CandidateRecord
    let vote: (Int) -> Void

    var body: some View {
        let title = candidate.movie?.title ?? ""
        HStack(spacing: 12) {
            if let movie = candidate.movie?.movie { PosterView(movie: movie, width: 44, size: .small) }
            Text(title).lineLimit(2)
            Spacer(minLength: 0)
            Button { vote(-1) } label: { Image(systemName: "minus.circle").font(.title2).frame(width: 40, height: 44).contentShape(Rectangle()) }
                .disabled(candidate.votes == 0)
                .accessibilityLabel("Take a vote from \(title)")
            Text("\(candidate.votes)").font(.title3.bold()).monospacedDigit().contentTransition(.numericText()).accessibilityLabel("\(candidate.votes) votes")
            Button { vote(1) } label: { Image(systemName: "plus.circle.fill").font(.title2).frame(width: 40, height: 44).contentShape(Rectangle()) }
                .accessibilityLabel("Vote for \(title)")
        }
        .buttonStyle(.borderless)
        .sensoryFeedback(.selection, trigger: candidate.votes)
    }
}

/// Adds movies from the watchlist or from a search.
private struct CandidatePicker: View {
    @ObservedObject var night: NightRecord

    @Environment(\.managedObjectContext) private var context
    @Environment(\.dismiss) private var dismiss
    @FetchRequest(sortDescriptors: [SortDescriptor(\.title)], predicate: NSPredicate(format: "isWatchlisted == YES")) private var watchlist: FetchedResults<MovieRecord>
    @State private var query = ""
    @State private var found: [Movie] = []
    @State private var message: String?
    @State private var errorMessage: String?

    var body: some View {
        let isSearching = !query.trimmingCharacters(in: .whitespaces).isEmpty
        let added = Set((night.candidates ?? []).compactMap { $0.movie?.tmdbID })
        NavigationStack {
            BrandList {
                Section(isSearching ? "Results" : "From your watchlist") {
                    ForEach(isSearching ? found : watchlist.map(\.movie)) { movie in
                        Button {
                            do { try CinemaStore(context: context).add(movie, to: night) } catch { errorMessage = error.cinemaMessage }
                        } label: {
                            HStack(spacing: 12) {
                                PosterView(movie: movie, width: 44, size: .small)
                                Text(movie.title).foregroundStyle(Color.primary)
                                Text(verbatim: [movie.isSeries ? "Series" : nil, movie.year.map { "\($0)" }].compactMap { $0 }.joined(separator: ", ")).foregroundStyle(Color.secondary)
                                Spacer(minLength: 0)
                                Image(systemName: added.contains(Int64(movie.id)) ? "checkmark.circle.fill" : "plus.circle")
                                    .accessibilityLabel(added.contains(Int64(movie.id)) ? "Added" : "Add")
                            }
                            .contentShape(Rectangle())
                        }
                        .disabled(added.contains(Int64(movie.id)))
                    }
                    if let message, isSearching { Text(message).foregroundStyle(Color.secondary) }
                    if !isSearching && watchlist.isEmpty { Text("Your watchlist is empty. Search above.").foregroundStyle(Color.secondary) }
                }
            }
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Movies and series")
            .task(id: query) {
                guard isSearching else { return }
                try? await Task.sleep(for: .milliseconds(400))
                guard !Task.isCancelled else { return }
                do {
                    found = try await CinemaService().page(.search(query, page: 1)).movies
                    message = found.isEmpty ? "Nothing found." : nil
                } catch where error.isCancelled {
                } catch {
                    message = error.cinemaMessage
                }
            }
            .navigationTitle("Add movies")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .errorAlert($errorMessage)
        }
    }
}

private struct NightEditorView: View {
    let night: NightRecord?

    @Environment(\.managedObjectContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var title: String
    @State private var date: Date
    @State private var reminds: Bool
    @State private var prompt: ReminderPrompt?
    @State private var errorMessage: String?

    init(night: NightRecord?) {
        self.night = night
        _title = State(initialValue: night?.title ?? "Movie night")
        let evening = Calendar.current.date(bySettingHour: 20, minute: 0, second: 0, of: Date()) ?? Date()
        _date = State(initialValue: night?.date ?? (evening > Date() ? evening : Planner.move(evening, byDays: 1)))
        _reminds = State(initialValue: night?.reminds ?? true)
    }

    var body: some View {
        NavigationStack {
            BrandForm {
                TextField("Name", text: $title)
                DatePicker("When", selection: $date)
                Toggle("Remind me one hour before", isOn: $reminds)
            }
            .navigationTitle(night == nil ? "New movie night" : "Edit movie night")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save).disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .reminderPrompt($prompt) { dismiss() }
            .errorAlert($errorMessage)
        }
    }

    private func save() {
        do {
            try CinemaStore(context: context).save(night, title: title, date: date, reminds: reminds)
        } catch {
            errorMessage = error.cinemaMessage
            return
        }
        guard reminds else { return dismiss() }
        Task {
            prompt = await ReminderPrompt.needed()
            if prompt == nil { dismiss() }
        }
    }
}
