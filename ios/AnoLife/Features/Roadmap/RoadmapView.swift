import SwiftUI

/// Modules that have not been built yet say so. They show no sample data.
enum PlannedModule {
    case money, mind, cinema, assistant

    var title: String {
        switch self {
        case .money: "My Money"
        case .mind: "My Mind"
        case .cinema: "AnoCinema"
        case .assistant: "My AI"
        }
    }

    var systemImage: String {
        switch self {
        case .money: "banknote"
        case .mind: "brain"
        case .cinema: "film"
        case .assistant: "sparkles"
        }
    }

    var summary: String {
        switch self {
        case .money: "Income, expenses, savings and investments, kept on your iPhone."
        case .mind: "Notes, learning sessions and spaced repetition."
        case .cinema: "Movie discovery, watchlists and movie nights."
        case .assistant: "An optional assistant. Everything else works without it."
        }
    }
}

struct RoadmapView: View {
    let module: PlannedModule

    var body: some View {
        ContentUnavailableView {
            Label("Not built yet", systemImage: module.systemImage)
        } description: {
            Text(module.summary)
        }
        .navigationTitle(module.title)
    }
}

private struct AssistantButton: ViewModifier {
    @State private var isPresented = false

    func body(content: Content) -> some View {
        content
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("My AI", systemImage: "sparkles") { isPresented = true }
                }
            }
            .sheet(isPresented: $isPresented) {
                NavigationStack {
                    RoadmapView(module: .assistant)
                        .toolbar {
                            ToolbarItem(placement: .confirmationAction) {
                                Button("Done") { isPresented = false }
                            }
                        }
                }
            }
    }
}

extension View {
    func assistantButton() -> some View { modifier(AssistantButton()) }
}
