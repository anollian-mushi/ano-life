import SwiftUI

enum AppTab: Hashable {
    case home, day, money, mind, entertainment

    var section: AnoSection {
        switch self {
        case .home: .home
        case .day: .day
        case .money: .funds
        case .mind: .mind
        case .entertainment: .cinema
        }
    }
}

/// Five tabs fit every iPhone without a "More" screen. The assistant and
/// settings are reached from the navigation bar. See docs/decisions/0003.
struct RootView: View {
    @EnvironmentObject private var services: AppServices
    @Environment(\.scenePhase) private var scenePhase
    @State private var selection: AppTab = .home
    @Environment(\.palette) private var palette

    var body: some View {
        TabView(selection: $selection) {
            tab(.home, "Home", "house") { DashboardView(selection: $selection) }
            tab(.day, "AnoDay", "sun.max") { MyDayView() }
            tab(.money, "AnoFunds", "banknote") { MoneyView() }
            tab(.mind, "AnoMind", "rectangle.on.rectangle.angled") { MindView() }
            tab(.entertainment, "AnoCinema", "movieclapper") { CinemaView() }
        }
        .tint(palette.accent(selection.section))
        .onChange(of: scenePhase, initial: true) {
            if scenePhase == .active { services.becameActive() }
        }
        .onOpenURL { url in
            if url.host() == "day" { selection = .day }
            if url.host() == "money" { selection = .money }
            if url.host() == "mind" { selection = .mind }
            if url.host() == "weather" { selection = .home }
            if url.host() == "diary" { services.wantsDiary = true }
            if url.host() == "cinema" { selection = .entertainment }
        }
        .sheet(isPresented: $services.wantsDiary) {
            NavigationStack {
                DiaryView().toolbar { ToolbarItem(placement: .cancellationAction) { Button("Done") { services.wantsDiary = false } } }
            }
        }
        .onChange(of: services.wantsMyDay, initial: true) {
            guard services.wantsMyDay else { return }
            selection = .day
            services.wantsMyDay = false
        }
    }

    private func tab(_ tag: AppTab, _ title: String, _ icon: String,
                     @ViewBuilder content: () -> some View) -> some View {
        NavigationStack {
            content().assistantButton(tag.section)
        }
        .tint(palette.accent(tag.section))
        .tabItem { Label(title, systemImage: icon) }
        .tag(tag)
    }
}
