import AnoCore
import SwiftUI
import UniformTypeIdentifiers

struct BackupView: View {
    @Environment(\.managedObjectContext) private var context
    @State private var folderName = BackupFolder().name
    @State private var lastBackup = BackupFolder().lastBackup
    @State private var exportURL: URL?
    @State private var isChoosingFolder = false
    @State private var isChoosingBackup = false
    @State private var backUpAfterChoosing = false
    @State private var isWorking = false
    @State private var pending: BackupDocument?
    @State private var notice: Notice?
    @State private var lockedFile: URL?
    @State private var typedPassword = ""
    @State private var hasPassword = false

    private struct Notice {
        let title: String
        let message: String
    }

    private var service: BackupService { BackupService(context: context) }

    var body: some View {
        BrandForm {
            Section {
                Button("Back up now", systemImage: "arrow.up.doc") {
                    if folderName == nil {
                        backUpAfterChoosing = true
                        isChoosingFolder = true
                    } else {
                        backUp()
                    }
                }
                Button {
                    backUpAfterChoosing = false
                    isChoosingFolder = true
                } label: {
                    LabeledContent("Folder", value: folderName ?? "Not chosen")
                }
                .fileImporter(isPresented: $isChoosingFolder, allowedContentTypes: [.folder], onCompletion: choseFolder)
            } footer: {
                Text("Choose a folder in iCloud Drive to keep backups off this iPhone. Every backup is a new file. \(hasPassword ? "New backups are locked with your password." : "Backups are not locked: anyone who can open the folder can read them.")")
            }

            Section {
                NavigationLink { BackupPasswordView() } label: {
                    LabeledContent("Password", value: hasPassword ? "On" : "Off")
                }
                NavigationLink("Photos, voice notes and PDFs") { MediaBackupView() }
                NavigationLink("Your Mac") { MacLinkView() }
            } footer: {
                Text("The backup above holds all your words and figures. The diary's photos, videos and voice notes and your PDFs are backed up separately, so it stays small.")
            }

            Section("Last backup") {
                if let lastBackup {
                    LabeledContent("Saved") { Text(lastBackup.date, format: .dateTime) }
                    LabeledContent("Size") { Text(Int64(lastBackup.size), format: .byteCount(style: .file)) }
                    LabeledContent("Format version", value: "\(lastBackup.version)")
                    Text(lastBackup.fileName).font(.footnote).foregroundStyle(Color.secondary)
                } else {
                    Text("None yet").foregroundStyle(Color.secondary)
                }
            }

            Section {
                if let exportURL {
                    ShareLink("Share a backup", item: exportURL)
                }
                Button("Restore from a backup", systemImage: "arrow.down.doc") { isChoosingBackup = true }
                    .fileImporter(isPresented: $isChoosingBackup, allowedContentTypes: [.json], onCompletion: choseBackup)
                if let copy = service.latestSafetyCopy() {
                    Button("Undo last restore", systemImage: "arrow.uturn.backward") { read(copy) }
                }
            } footer: {
                Text("Restoring replaces everything in AnoLife. Your current data is copied first, so you can undo it.")
            }
        }
        .navigationTitle("Backup")
        .disabled(isWorking)
        .overlay { if isWorking { ProgressView() } }
        .onAppear {
            hasPassword = BackupPassword.current != nil
            prepareExport()
        }
        .alert("This backup is locked", isPresented: isPresent($lockedFile), presenting: lockedFile) { url in
            SecureField("Password", text: $typedPassword)
            Button("Open") {
                let password = typedPassword
                typedPassword = ""
                read(url, password: password)
            }
            Button("Cancel", role: .cancel) { typedPassword = "" }
        } message: { _ in
            Text("Enter the password it was made with.")
        }
        .alert("Replace your data?", isPresented: isPresent($pending), presenting: pending) { document in
            Button("Replace", role: .destructive) { restore(document) }
            Button("Cancel", role: .cancel) {}
        } message: { document in
            Text("This backup is from \(document.createdAt.formatted(date: .long, time: .shortened)) and has \(document.tasks.count) tasks, \(document.activities.count) activities, \(document.goals.count) goals, \(document.money.transactions.count) transactions, \(document.mind.notes.count) notes, \(document.mind.cards.count) flashcards and \(document.diary.entries.count) diary entries.")
        }
        .alert(notice?.title ?? "", isPresented: isPresent($notice)) {
            Button("OK") {}
        } message: {
            Text(notice?.message ?? "")
        }
    }

    private func isPresent<Value>(_ value: Binding<Value?>) -> Binding<Bool> {
        Binding(get: { value.wrappedValue != nil }, set: { if !$0 { value.wrappedValue = nil } })
    }

    /// The share sheet needs a finished file, so one is written to the temporary folder.
    private func prepareExport() {
        exportURL = nil
        guard let document = try? service.makeDocument() else { return }
        let password = BackupPassword.current
        Task {
            // Locking takes a moment on purpose, so it stays off the main thread.
            exportURL = await Task.detached { () -> URL? in
                let directory = URL.temporaryDirectory.appending(path: "Export", directoryHint: .isDirectory)
                try? FileManager.default.removeItem(at: directory)
                try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
                return try? BackupFile.write(document, to: directory, password: password)
            }.value
        }
    }

    private func choseFolder(_ result: Result<URL, Error>) {
        do {
            let folder = BackupFolder()
            try folder.choose(result.get())
            folderName = folder.name
            if backUpAfterChoosing { backUp() }
        } catch {
            show(error)
        }
    }

    private func choseBackup(_ result: Result<URL, Error>) {
        switch result {
        case .success(let url): read(url)
        case .failure(let error): show(error)
        }
    }

    private func backUp() {
        run {
            let document = try service.makeDocument()
            let password = BackupPassword.current
            lastBackup = try await Task.detached { try BackupFolder().save(document, password: password) }.value
            notice = Notice(title: "Backup saved",
                            message: "Saved to “\(folderName ?? "")”. If the folder is in iCloud Drive, iOS uploads it when it can.")
        }
    }

    private func read(_ url: URL, password: String? = nil) {
        run {
            do {
                let password = password ?? BackupPassword.current
                pending = try await Task.detached { try BackupFile.read(url, password: password) }.value
            } catch BackupLock.LockError.wrongPassword where password == nil {
                lockedFile = url
            }
        }
    }

    private func restore(_ document: BackupDocument) {
        run {
            try service.restore(document)
            prepareExport()
            notice = Notice(title: "Backup restored", message: "Everything from the backup is back.")
        }
    }

    private func run(_ work: @escaping @MainActor () async throws -> Void) {
        isWorking = true
        Task { @MainActor in
            defer { isWorking = false }
            do { try await work() } catch { show(error) }
        }
    }

    private func show(_ error: Error) {
        let message = switch error {
        case BackupDocument.ReadError.notABackup: "This file is not an AnoLife backup, or it is incomplete. Nothing was changed."
        case BackupDocument.ReadError.newerVersion: "This backup was made by a newer version of AnoLife. Update the app first. Nothing was changed."
        case BackupDocument.ReadError.damaged: "This backup is damaged. Nothing was changed."
        case BackupDocument.ReadError.tooLarge: "This file is too large to be an AnoLife backup. Nothing was changed."
        case BackupLock.LockError.wrongPassword: "That password doesn't open this backup, or the file was changed. Nothing was changed."
        case BackupFolder.FolderError.notChosen, BackupFolder.FolderError.unavailable:
            "The backup folder can't be opened. Choose it again."
        default: error.localizedDescription
        }
        notice = Notice(title: "That didn't work", message: message)
    }
}
