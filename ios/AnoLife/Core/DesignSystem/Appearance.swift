import AnoCore
import SwiftUI
import UIKit

enum SettingsKey {
    static let appearance = "appearance"
    static let palette = "palette"
    static let displayName = "displayName"
    static let dashboard = "dashboard"
    static let currency = "currency"
    static let defaultCurrency = "TZS"
    static let maximumInterval = "maximumInterval"
    static let defaultMaximumInterval = 365
    static let dailyReviewLimit = "dailyReviewLimit"
    static let defaultDailyReviewLimit = 50
    static let newCardsPerDay = "newCardsPerDay"
    static let defaultNewCardsPerDay = 10
    static let reviewReminder = "reviewReminder"
    /// Minutes after midnight.
    static let reviewReminderTime = "reviewReminderTime"
    static let defaultReviewReminderTime = 19 * 60
    /// AnoFaith is optional. On unless switched off.
    static let faithEnabled = "faithEnabled"
    static let faithMovedToTop = "faithMovedToTop"
    static let diaryLocked = "diaryLocked"
    static let diaryReminder = "diaryReminder"
    static let diaryReminderTime = "diaryReminderTime"
    static let defaultDiaryReminderTime = 21 * 60
    static let diaryReminderOffered = "diaryReminderOffered"
    static let lastMediaBackup = "lastMediaBackup"
    static let macLink = "macLink"
    static let macChangesTaken = "macChangesTaken"
    static let macSnapshotMark = "macSnapshotMark"
    static let assistantEnabled = "assistantEnabled"
    static let assistantProvider = "assistantProvider"
    static let assistantModel = "assistantModel"
    static let assistantFallback = "assistantFallback"
    static let weatherPlace = "weatherPlace"
    static let hidesPlots = "hidesPlots"
    static let hiddenQuotes = "hiddenQuotes"
    static let hourlyQuotes = "hourlyQuotes"
    static let hourlyQuotesFrom = "hourlyQuotesFrom"
    static let hourlyQuotesTo = "hourlyQuotesTo"
    static let hourlyQuoteCategories = "hourlyQuoteCategories"
    static let defaultHourlyQuotesFrom = 8
    static let defaultHourlyQuotesTo = 21
    static let sessionSubject = "sessionSubject"
    static let sessionStart = "sessionStart"
    static let showsMoneyInWidgets = "showsMoneyInWidgets"
    static let remindersEnabled = "remindersEnabled"
    static let remindersShowTitles = "remindersShowTitles"
}

/// Sets the style on the windows rather than using `preferredColorScheme`,
/// which does not reliably return to the system setting, or reach sheets.
private struct AppearanceModifier: ViewModifier {
    @AppStorage(SettingsKey.appearance) private var stored: String = AppearancePreference.system.rawValue
    @AppStorage(SettingsKey.palette) private var palette = ""
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        content
            .environment(\.palette, .named(palette).adapted(toDark: colorScheme == .dark))
            .onAppear(perform: apply)
            .onChange(of: stored) { apply() }
            .onChange(of: palette) { apply() }
    }

    private func apply() {
        let style: UIUserInterfaceStyle = if Palette.named(palette).isAlwaysDark { .dark } else { switch AppearancePreference(storedValue: stored) {
        case .system: .unspecified
        case .light: .light
        case .dark: .dark
        } }
        for case let scene as UIWindowScene in UIApplication.shared.connectedScenes {
            for window in scene.windows { window.overrideUserInterfaceStyle = style }
        }
    }
}

extension View {
    func appliesAppearance() -> some View { modifier(AppearanceModifier()) }
}
