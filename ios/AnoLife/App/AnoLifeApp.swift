import AnoCore
import SwiftUI
import UserNotifications

@main
struct AnoLifeApp: App {
    private let persistence: Result<(PersistenceController, AppServices), Error>

    init() {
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
