import SwiftUI

enum AppTab: Hashable, CaseIterable {
    case home, day, money, mind, entertainment

    var title: String {
        switch self {
        case .home: "Home"
        case .day: "AnoDay"
        case .money: "AnoFunds"
        case .mind: "AnoMind"
        case .entertainment: "AnoCinema"
        }
    }

    var symbol: String {
        switch self {
        case .home: "house"
        case .day: "sun.max"
        case .money: "creditcard"
        case .mind: "rectangle.on.rectangle"
        case .entertainment: "movieclapper"
        }
    }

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
    @StateObject private var keyboard = KeyboardWatcher()
    @Environment(\.palette) private var palette

    var body: some View {
        TabView(selection: $selection) {
            tab(.home) { DashboardView(selection: $selection) }
            tab(.day) { MyDayView() }
            tab(.money) { MoneyView() }
            tab(.mind) { MindView() }
            tab(.entertainment) { CinemaView() }
        }
        .overlay(alignment: .bottom) {
            if !keyboard.isShown { BrandTabBar(selection: $selection).padding(.bottom, -10) }
        }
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

    private func tab(_ tag: AppTab, @ViewBuilder content: () -> some View) -> some View {
        NavigationStack {
            content().assistantButton(tag.section)
        }
        .tint(palette.accent(tag.section))
        // Room for the bar, so that the end of every screen can be scrolled above it.
        .safeAreaInset(edge: .bottom, spacing: 0) { Color.clear.frame(height: keyboard.isShown ? 0 : 58) }
        .toolbar(.hidden, for: .tabBar)
        .tabItem { Label(tag.title, systemImage: tag.symbol) }
        .tag(tag)
    }
}
