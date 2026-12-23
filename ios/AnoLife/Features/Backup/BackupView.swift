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

    private struct Notice {
        let title: String
        let message: String
    }

    private var service: BackupService { BackupService(context: context) }

    var body: some View {
        Form {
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
                Text("Choose a folder in iCloud Drive to keep backups off this iPhone. Every backup is a new file. The files are not encrypted, so keep them somewhere private.")
            }

            Section("Last backup") {
                if let lastBackup {
                    LabeledContent("Saved") { Text(lastBackup.date, format: .dateTime) }
                    LabeledContent("Size") { Text(Int64(lastBackup.size), format: .byteCount(style: .file)) }
                    LabeledContent("Format version", value: "\(lastBackup.version)")
                    Text(lastBackup.fileName).font(.footnote).foregroundStyle(.secondary)
                } else {
                    Text("None yet").foregroundStyle(.secondary)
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
        .onAppear(perform: prepareExport)
        .alert("Replace your data?", isPresented: isPresent($pending), presenting: pending) { document in
            Button("Replace", role: .destructive) { restore(document) }
            Button("Cancel", role: .cancel) {}
        } message: { document in
            Text("This backup is from \(document.createdAt.formatted(date: .long, time: .shortened)) and has \(document.tasks.count) tasks, \(document.activities.count) activities and \(document.goals.count) goals.")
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
        let directory = URL.temporaryDirectory.appending(path: "Export", directoryHint: .isDirectory)
        try? FileManager.default.removeItem(at: directory)
        exportURL = try? {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            return try BackupFile.write(service.makeDocument(), to: directory)
        }()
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
            lastBackup = try await Task.detached { try BackupFolder().save(document) }.value
            notice = Notice(title: "Backup saved",
                            message: "Saved to “\(folderName ?? "")”. If the folder is in iCloud Drive, iOS uploads it when it can.")
        }
    }

    private func read(_ url: URL) {
        run { pending = try await Task.detached { try BackupFile.read(url) }.value }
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
        case BackupFolder.FolderError.notChosen, BackupFolder.FolderError.unavailable:
            "The backup folder can't be opened. Choose it again."
        default: error.localizedDescription
        }
        notice = Notice(title: "That didn't work", message: message)
    }
}
