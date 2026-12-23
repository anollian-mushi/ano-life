import AnoCore
import SwiftUI

@main
struct AnoLifeApp: App {
    private let persistence: Result<PersistenceController, Error>

    init() {
        persistence = Result { try PersistenceController(location: LaunchOptions.storeLocation()) }
    }

    var body: some Scene {
        WindowGroup {
            Group {
                switch persistence {
                case .success(let controller):
                    RootView()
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
