import AnoCore
import SwiftUI

struct CinemaSettingsView: View {
    @Environment(\.managedObjectContext) private var context
    @AppStorage(SettingsKey.hidesPlots) private var hidesPlots = false
    @State private var text = ""
    @State private var hasKey = TMDBKey.current != nil
    @State private var isChecking = false
    @State private var isRemoving = false
    @State private var message: String?

    var body: some View {
        BrandForm {
            Section {
                if hasKey {
                    Label("Your TMDB key is saved", systemImage: "checkmark.seal.fill").foregroundStyle(.green)
                    Button("Remove key", role: .destructive) { isRemoving = true }
                } else {
                    SecureField("API key or read access token", text: $text)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .accessibilityIdentifier("tmdbKey")
                    Button { Task { await save() } } label: {
                        HStack {
                            Text("Check and save")
                            if isChecking { Spacer(); ProgressView() }
                        }
                    }
                    .disabled(text.isEmpty || isChecking)
                    if let url = URL(string: "https://www.themoviedb.org/settings/api") {
                        Link(destination: url) { Label("Find your key on TMDB", systemImage: "safari") }
                    }
                }
                if let message { Text(message).foregroundStyle(Color.red) }
            } header: {
                Text("TMDB key")
            } footer: {
                Text("Kept in this iPhone's keychain, sent only to TMDB, and never put in backups.")
            }
            Section {
                Toggle("Hide plots until I tap", isOn: $hidesPlots)
            } header: {
                Text("Spoilers")
            }
            Section("Privacy") {
                Text("Your watchlist, ratings and reviews never leave this iPhone, except in backups you make. Suggestions are worked out here. To find them, AnoLife searches TMDB for genres, directors and actors you like, so TMDB sees those searches, as it does any search.")
                    .font(.footnote)
            }
            Section { TMDBNotice() }
        }
        .onAppear { hasKey = TMDBKey.current != nil }
        .navigationTitle("AnoCinema settings")
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("Remove the key?", isPresented: $isRemoving, titleVisibility: .visible) {
            Button("Remove", role: .destructive, action: remove)
        } message: {
            Text("Movie information saved from TMDB is removed too. Your lists, ratings and reviews stay.")
        }
    }

    private func save() async {
        guard let credential = TMDBCredential(text) else {
            message = "This doesn't look like a TMDB key. Copy the whole “API Key” or “API Read Access Token”."
            return
        }
        isChecking = true
        defer { isChecking = false }
        do {
            try await CinemaService(credential: credential).check()
            try TMDBKey.set(credential)
            text = ""
            message = nil
            hasKey = true
        } catch CinemaService.ServiceError.badKey {
            message = "TMDB did not accept this key. Check that you copied all of it."
        } catch where error.isCancelled {
        } catch {
            message = error.cinemaMessage
        }
    }

    private func remove() {
        do {
            try TMDBKey.set(nil)
            CinemaCache.clear()
            try CinemaStore(context: context).purge(now: .distantFuture)
            hasKey = false
        } catch {
            message = error.cinemaMessage
        }
    }
}
