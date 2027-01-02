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
            if scenePhase == .background { services.wentToBackground() }
        }
        .overlay(alignment: .top) {
            if let news = services.macNews {
                Label(news, systemImage: "laptopcomputer").font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white).padding(.horizontal, 20).frame(minHeight: 46)
                    .background(Color(rgb: Palette.navy), in: Capsule()).shadow(color: .black.opacity(0.3), radius: 12, y: 5)
                    .padding(.top, 6)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .task {
                        AccessibilityNotification.Announcement(news).post()
                        try? await Task.sleep(for: .seconds(4))
                        services.macNews = nil
                    }
            }
        }
        .animation(.snappy, value: services.macNews)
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
                DiaryView(isPushed: false).toolbar { ToolbarItem(placement: .cancellationAction) { Button("Done") { services.wantsDiary = false } } }
            }
        }
        .sheet(item: $services.wantsQuote) { quote in
            NavigationStack {
                QuoteDetailView(quote: quote)
                    .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Done") { services.wantsQuote = nil } } }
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
            content().assistantButton(tag.section).background(TabBarRoom(height: keyboard.isShown ? 0 : 58))
        }
        .tint(palette.accent(tag.section))
        .toolbar(.hidden, for: .tabBar)
        .tabItem { Label(tag.title, systemImage: tag.symbol) }
        .tag(tag)
    }
}
