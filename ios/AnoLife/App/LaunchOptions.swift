import Foundation

/// UI tests point the app at a throwaway store so they never touch real data.
/// Release builds ignore these arguments entirely.
enum LaunchOptions {
    static func storeLocation() -> PersistenceController.Location {
        #if DEBUG
        let defaults = UserDefaults.standard
        if let name = defaults.string(forKey: "uiTestStore") {
            let url = URL.temporaryDirectory.appending(path: "\(name).sqlite")
            return .file(url)
        }
        #endif
        return .standard
    }
}
