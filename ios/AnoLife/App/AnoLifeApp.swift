import AnoCore
import SwiftUI
import UserNotifications

@main
struct AnoLifeApp: App {
    private let persistence: Result<(PersistenceController, AppServices), Error>

    init() {
        Theme.styleNavigationBars()
        // Prayer moved to the top of Home in 0.9. Whoever changes the order afterwards keeps their own.
        let defaults = UserDefaults.standard
        if !defaults.bool(forKey: SettingsKey.faithMovedToTop) {
            if let stored = defaults.string(forKey: SettingsKey.dashboard), !stored.isEmpty {
                var layout = DashboardLayout(storedValue: stored)
                layout.moveFaithToTop()
                defaults.set(layout.storedValue, forKey: SettingsKey.dashboard)
            }
            defaults.set(true, forKey: SettingsKey.faithMovedToTop)
        }
        persistence = Result {
            let controller = try PersistenceController(location: LaunchOptions.storeLocation())
            let services = AppServices(context: controller.container.viewContext)
            UNUserNotificationCenter.current().delegate = services
            return (controller, services)
        }
    }

    var body: some Scene {
        WindowGroup {
            Group {
                switch persistence {
                case .success((let controller, let services)):
                    RootView()
                        .environmentObject(services)
                        .environment(\.managedObjectContext, controller.container.viewContext)
                case .failure(let error):
                    StoreUnavailableView(error: error)
                }
            }
            .appliesAppearance()
            .tint(Theme.accent)
        }
    }
}
