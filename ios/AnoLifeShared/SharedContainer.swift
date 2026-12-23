import AnoCore
import Foundation

enum SharedContainer {
    /// Nil when the app was signed without an App Group. The app then works without widgets.
    static let exchange: WidgetExchange? = {
        let profile = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision")
            .flatMap { try? Data(contentsOf: $0) }
        return AppGroup.container(
            profile: profile,
            fallback: Bundle.main.object(forInfoDictionaryKey: "AppGroupIdentifier") as? String,
            lookup: { FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: $0) }
        ).map(WidgetExchange.init(directory:))
    }()
}
