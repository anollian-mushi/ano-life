import AnoCore
import SwiftUI

struct WikipediaView: View {
    private struct Saved: Codable {
        let date: Date
        let day: WikipediaDay
    }

    private static let offline = OfflineCopy<Saved>(name: "wikipedia-day")

    @Environment(\.managedObjectContext) private var context
    @State private var saved: Saved?
    @State private var isLoading = false
    @State private var isNoted = false
    @State private var errorMessage: String?

    var body: some View {
        BrandList {
            if let saved {
                if !Calendar.current.isDateInToday(saved.date) {
                    Label("From \(saved.date.formatted(date: .abbreviated, time: .omitted)). Today's page needs internet.", systemImage: "wifi.slash")
                        .font(.footnote)
                }
                if let article = saved.day.article { section(article) }
                if !saved.day.events.isEmpty {
                    Section("On this day") {
                        ForEach(saved.day.events) { event in
                            VStack(alignment: .leading, spacing: 4) {
                                Text(verbatim: "\(event.year)").font(.headline).foregroundStyle(Theme.accent)
                                Text(event.text)
                                if let url = event.url { Link("Read more", destination: url).font(.footnote) }
                            }
                        }
                    }
                }
                Section {
                } footer: {
                    Text("From Wikipedia, written by volunteers. Text available under CC BY-SA 4.0.")
                }
            }
        }
        .overlay {
            if saved == nil {
                if isLoading {
                    ProgressView()
                } else {
                    ContentUnavailableView("Nothing loaded yet", systemImage: "newspaper", description: Text(errorMessage ?? "Pull down to load today's article."))
                }
            }
        }
        .navigationTitle("Article of the day")
        .navigationBarTitleDisplayMode(.inline)
        .refreshable { await load() }
        .task {
            saved = Self.offline.load()
            if saved.map({ !Calendar.current.isDateInToday($0.date) }) ?? true { await load() }
        }
    }

    private func section(_ article: WikipediaDay.Article) -> some View {
        Section {
            VStack(alignment: .leading, spacing: 6) {
                Text(article.title).font(.title2.bold())
                if !article.description.isEmpty { Text(article.description).foregroundStyle(Color.secondary) }
            }
            Text(article.extract).textSelection(.enabled)
            Link(destination: article.url) { Label("Read the full article", systemImage: "safari") }
            if isNoted {
                Label("Saved in Notes", systemImage: "checkmark")
            } else {
                Button("Save as a note", systemImage: "note.text.badge.plus") { note(article) }
            }
        }
    }

    private func load() async {
        isLoading = true
        defer { isLoading = false }
        do {
            let now = Date()
            guard let day = WikipediaDay(data: try await WebService().get(WikipediaDay.url(for: now))) else {
                errorMessage = "Today's page isn't available yet. Try again later."
                return
            }
            let fresh = Saved(date: now, day: day)
            Self.offline.save(fresh)
            saved = fresh
            isNoted = false
            errorMessage = nil
        } catch is CancellationError {
        } catch {
            errorMessage = error.discoverMessage
        }
    }

    private func note(_ article: WikipediaDay.Article) {
        do {
            try MindStore(context: context).save(
                nil, title: String(article.title.prefix(TaskDraft.maximumTitleLength)),
                body: "\(article.extract)\n\nFrom Wikipedia, CC BY-SA 4.0: \(article.url.absoluteString)",
                category: "", tags: "wikipedia", subject: nil, related: [])
            isNoted = true
        } catch {
            errorMessage = error.mindMessage
        }
    }
}
