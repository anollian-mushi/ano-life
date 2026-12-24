import SwiftUI

struct BackupPasswordView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var password = ""
    @State private var again = ""
    @State private var isSet = BackupPassword.current != nil
    @State private var errorMessage: String?

    var body: some View {
        BrandForm {
            Section {
                SecureField("New password", text: $password).textContentType(.newPassword)
                SecureField("Repeat it", text: $again).textContentType(.newPassword)
                Button("Save password", action: save)
                    .disabled(password.count < BackupLock.minimumLength || password != again)
            } footer: {
                Text("At least \(BackupLock.minimumLength) characters. Write it down somewhere safe: without it, nobody can open your locked backups, not even AnoLife. Older backups stay as they were.")
            }
            if isSet {
                Section {
                    Button("Turn off the password", role: .destructive) {
                        try? BackupPassword.set(nil)
                        isSet = false
                    }
                } footer: {
                    Text("Backups already locked still need the password they were made with.")
                }
            }
        }
        .navigationTitle("Backup password")
        .errorAlert($errorMessage)
    }

    private func save() {
        do {
            try BackupPassword.set(password)
            dismiss()
        } catch {
            errorMessage = "The password could not be stored on this iPhone."
        }
    }
}
