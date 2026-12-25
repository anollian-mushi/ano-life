import AnoCore
import SwiftUI

struct SettingsView: View {
    @AppStorage(SettingsKey.appearance) private var appearance: String = AppearancePreference.system.rawValue
    @Environment(\.palette) private var palette
    @AppStorage(SettingsKey.displayName) private var displayName = ""
    @AppStorage(SettingsKey.currency) private var currency = SettingsKey.defaultCurrency

    var body: some View {
        BrandForm {
            Section {
                TextField("Your name", text: $displayName)
                    .textContentType(.givenName)
            } header: {
                Text("You")
            } footer: {
                Text("The window on Home and in AnoFaith is made from the letters of your name.")
            }
            Section {
                Picker("Theme", selection: $appearance) {
                    ForEach(AppearancePreference.allCases) { Text($0.title).tag($0.rawValue) }
                }
                .pickerStyle(.segmented)
                .disabled(palette.isAlwaysDark)
                NavigationLink { PaletteView() } label: { LabeledContent("Colours", value: palette.name) }
            } header: {
                Text("Appearance")
            } footer: {
                if palette.isAlwaysDark { Text("\(palette.name) is always dark. Choose other colours to use Light.") }
            }
            Section {
                CurrencyPicker(title: "Main currency", code: $currency)
            } footer: {
                Text("AnoFunds starts with this currency. Amounts you already recorded keep theirs.")
            }
            Section {
                NavigationLink("Home screen") { DashboardSettingsView() }
                NavigationLink("Reminders") { ReminderSettingsView() }
                NavigationLink("Widgets") { WidgetStatusView() }
                NavigationLink("Categories") { CategoriesView() }
                NavigationLink("Hidden quotes") { HiddenQuotesView() }
                NavigationLink("Weather") { WeatherView() }
                NavigationLink("AnoCinema") { CinemaSettingsView() }
                NavigationLink("AnoFaith") { FaithSettingsView() }
                NavigationLink("AnoDiary") { DiarySettingsView() }
                NavigationLink("AnoAI") { AssistantSettingsView() }
            }
            Section("Your data") {
                NavigationLink("Backup and restore") { BackupView() }
                Text("Your data is stored on this iPhone. Deleting AnoLife deletes it, so keep a backup.")
                    .font(.footnote)
                    .foregroundStyle(Color.secondary)
            }
            Section("About") {
                // The name and motto are lettering from the owner's logo file, never typed text.
                Image("BrandLockup").resizable().scaledToFit().frame(maxWidth: 230)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, Theme.Spacing.medium)
                    .accessibilityLabel("AnoDomino, beyond the limits")
                    .background(Theme.navy)
                    .listRowInsets(EdgeInsets())
                LabeledContent("Version", value: info("CFBundleShortVersionString"))
                LabeledContent("Build", value: info("CFBundleVersion"))
            }
        }
        .navigationTitle("Settings")
    }

    private func info(_ key: String) -> String {
        Bundle.main.object(forInfoDictionaryKey: key) as? String ?? "—"
    }
}
