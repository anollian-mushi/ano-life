import AnoCore
import SwiftUI

struct SettingsView: View {
    @AppStorage(SettingsKey.appearance) private var appearance: String = AppearancePreference.system.rawValue
    @AppStorage(SettingsKey.displayName) private var displayName = ""
    @AppStorage(SettingsKey.currency) private var currency = SettingsKey.defaultCurrency

    var body: some View {
        Form {
            Section("You") {
                TextField("Your name", text: $displayName)
                    .textContentType(.givenName)
            }
            Section("Appearance") {
                Picker("Theme", selection: $appearance) {
                    ForEach(AppearancePreference.allCases) { Text($0.title).tag($0.rawValue) }
                }
                .pickerStyle(.segmented)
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
                NavigationLink("Weather") { WeatherView() }
                NavigationLink("AnoCinema") { CinemaSettingsView() }
                NavigationLink("AnoFaith") { FaithSettingsView() }
            }
            Section("Your data") {
                NavigationLink("Backup and restore") { BackupView() }
                Text("Your data is stored on this iPhone. Deleting AnoLife deletes it, so keep a backup.")
                    .font(.footnote)
                    .foregroundStyle(Color.secondary)
            }
            Section("About") {
                VStack(spacing: Theme.Spacing.small) {
                    Image("BrandMark").resizable().scaledToFit().frame(width: 150).accessibilityHidden(true)
                    Text("AnoDomino").font(.headline).foregroundStyle(.white)
                    Text("Beyond the limits").font(.footnote).foregroundStyle(Theme.highlight)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, Theme.Spacing.medium)
                .accessibilityElement(children: .combine)
                .listRowBackground(Theme.navy)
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
