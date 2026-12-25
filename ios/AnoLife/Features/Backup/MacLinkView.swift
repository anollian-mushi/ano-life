import SwiftUI

/// Switches on writing from the Mac, and says what came from there.
struct MacLinkView: View {
    @EnvironmentObject private var services: AppServices
    @AppStorage(SettingsKey.macLink) private var isOn = false
    private let folderName = BackupFolder().name

    var body: some View {
        BrandForm {
            Section {
                Toggle("Write from my Mac", isOn: $isOn).disabled(folderName == nil)
            } footer: {
                Text(folderName == nil ? "Choose a backup folder in iCloud Drive first, on the page before this one."
                    : "What you write on the Mac waits in “\(folderName ?? "")”, and AnoLife takes it over when you open it. For the Mac, AnoLife keeps one file there up to date with everything you have.")
            }
            if isOn {
                Section {
                    LabeledContent("Last time", value: services.macLinkDate?.formatted(date: .abbreviated, time: .shortened) ?? "Not yet")
                    if let message = services.macLinkMessage { Text(message) }
                    Button("Look now", systemImage: "arrow.triangle.2.circlepath") { Task { await services.syncWithMac() } }.disabled(services.isTalkingToMac)
                } footer: {
                    if BackupPassword.current == nil {
                        Text("You have no backup password. Anyone who can open the folder can read everything, also your diary. Set a password on the page before this one.")
                    } else {
                        Text("Everything in the folder is locked with your backup password. The Mac asks for the same one.")
                    }
                }
            }
        }
        .navigationTitle("Your Mac")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: isOn) { Task { if isOn { await services.syncWithMac() } else { await services.stopSharingWithMac() } } }
    }
}
