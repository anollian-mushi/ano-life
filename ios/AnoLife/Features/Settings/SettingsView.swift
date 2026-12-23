import AnoCore
import SwiftUI

struct SettingsView: View {
    @AppStorage(SettingsKey.appearance) private var appearance: String = AppearancePreference.system.rawValue
    @AppStorage(SettingsKey.displayName) private var displayName = ""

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
            Section("Your data") {
                Text("Your tasks are stored on this iPhone. iCloud sync and AnoLife backups are not built yet.")
                    .foregroundStyle(.secondary)
            }
            Section("About") {
                LabeledContent("Version", value: info("CFBundleShortVersionString"))
                LabeledContent("Build", value: info("CFBundleVersion"))
                LabeledContent("Made by", value: "AnoDomino")
            }
        }
        .navigationTitle("Settings")
    }

    private func info(_ key: String) -> String {
        Bundle.main.object(forInfoDictionaryKey: key) as? String ?? "—"
    }
}
