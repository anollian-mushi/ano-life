import AnoCore
import SwiftUI
import UIKit

enum SettingsKey {
    static let appearance = "appearance"
    static let displayName = "displayName"
    static let dashboard = "dashboard"
    static let currency = "currency"
    static let defaultCurrency = "TZS"
    static let showsMoneyInWidgets = "showsMoneyInWidgets"
    static let remindersEnabled = "remindersEnabled"
    static let remindersShowTitles = "remindersShowTitles"
}

/// Sets the style on the windows rather than using `preferredColorScheme`,
/// which does not reliably return to the system setting, or reach sheets.
private struct AppearanceModifier: ViewModifier {
    @AppStorage(SettingsKey.appearance) private var stored: String = AppearancePreference.system.rawValue

    func body(content: Content) -> some View {
        content
            .onAppear(perform: apply)
            .onChange(of: stored) { apply() }
    }

    private func apply() {
        let style: UIUserInterfaceStyle = switch AppearancePreference(storedValue: stored) {
        case .system: .unspecified
        case .light: .light
        case .dark: .dark
        }
        for case let scene as UIWindowScene in UIApplication.shared.connectedScenes {
            for window in scene.windows { window.overrideUserInterfaceStyle = style }
        }
    }
}

extension View {
    func appliesAppearance() -> some View { modifier(AppearanceModifier()) }
}
