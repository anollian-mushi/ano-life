import AnoCore
import CoreTransferable
import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

extension DiaryMood {
    var emoji: String { ["😞", "😕", "😐", "🙂", "😄"][Int(rawValue) - 1] }
    var title: String { ["Hard", "Low", "Okay", "Good", "Great"][Int(rawValue) - 1] }
}

/// A video copied out of the photo library, because the original disappears after the import.
private struct PickedVideo: Transferable {
    let url: URL

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(importedContentType: .movie) { received in
            let copy = URL.temporaryDirectory.appending(path: "\(UUID().uuidString).\(received.file.pathExtension)")
            try FileManager.default.copyItem(at: received.file, to: copy)
            return PickedVideo(url: copy)
        }
    }
}

struct DiaryEditorView: View {
    let entry: DiaryEntryRecord?

    @Environment(\.managedObjectContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var draft: DiaryStore.Draft
    @State private var questions: [String] = []
    @State private var questionIndex = 0
    @State private var picked: [PhotosPickerItem] = []
    @State private var isImporting = false
    @State private var isDiscarding = false
    @State private var errorMessage: String?
    /// Files saved while editing. They are removed again if the entry is not kept.
    @State private var added: [DiaryAttachment] = []
    @Environment(\.palette) private var palette
    @StateObject private var recorder = VoiceRecorder()
    @StateObject private var places = PlaceFinder()
    @StateObject private var player = VoicePlayer()
    @FocusState private var isWriting: Bool

    private let files = DiaryFiles()
    private let original: DiaryStore.Draft

    init(entry: DiaryEntryRecord?, text: String = "", prompt: String = "") {
        self.entry = entry
        let draft = entry.map(DiaryStore.draft) ?? DiaryStore.Draft(text: text, prompt: prompt)
        original = draft
        _draft = State(initialValue: draft)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if !draft.prompt.isEmpty { question }
                    TextField("One line is enough", text: $draft.text, axis: .vertical)
                        .font(.title3)
                        .lineLimit(5...)
                        .focused($isWriting)
                        .accessibilityIdentifier("diaryText")
                    moods
                    if !draft.media.isEmpty { media }
                    if isImporting { ProgressView("Adding…") }
                    if let place = draft.place { placeRow(place) }
                    DatePicker("When", selection: $draft.date)
                    if let problem = recorder.problem ?? places.problem { Text(problem).font(.footnote).foregroundStyle(Color.red) }
                }
                .padding()
            }
            .background(Theme.page)
            .tint(palette.accent(.diary))
            .scrollDismissesKeyboard(.interactively)
            .safeAreaInset(edge: .bottom) { tools }
            .navigationTitle(entry == nil ? "Today" : "Edit entry")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { if draft == original { discard() } else { isDiscarding = true } }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save).disabled(draft.isEmpty || isImporting || recorder.isRecording)
                }
            }
            .confirmationDialog("Discard your changes?", isPresented: $isDiscarding, titleVisibility: .visible) {
                Button("Discard", role: .destructive, action: discard)
            }
            .errorAlert($errorMessage)
        }
        // A swipe would lose what was written.
        .interactiveDismissDisabled(draft != original)
        .onAppear(perform: prepare)
        .onDisappear { player.stop() }
        .onChange(of: picked) { importPicked() }
    }

    private var question: some View {
        HStack(alignment: .top) {
            Text(draft.prompt).font(.motto(27, relativeTo: .title2)).foregroundStyle(.white).frame(maxWidth: .infinity, alignment: .leading)
            if questions.count > 1 {
                Button("Another question", systemImage: "arrow.triangle.2.circlepath") {
                    questionIndex += 1
                    draft.prompt = questions[questionIndex % questions.count]
                }
                .labelStyle(.iconOnly).foregroundStyle(.white)
            }
        }
        .padding()
        .background(LinearGradient(colors: palette.diary.map { Color(rgb: $0) }, startPoint: .topLeading, endPoint: .bottomTrailing),
                    in: RoundedRectangle(cornerRadius: Theme.cornerRadius))
    }

    private var moods: some View {
        HStack {
            ForEach(DiaryMood.allCases) { mood in
                Button { draft.mood = draft.mood == mood ? nil : mood } label: {
                    Text(mood.emoji).font(.title)
                        .frame(maxWidth: .infinity, minHeight: 48)
                        .background(draft.mood == mood ? palette.accent(.diary).opacity(0.22) : .clear, in: RoundedRectangle(cornerRadius: 12))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(mood.title)
                .accessibilityAddTraits(draft.mood == mood ? .isSelected : [])
            }
        }
    }

    private var media: some View {
        VStack(alignment: .leading, spacing: 10) {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 96), spacing: 8)], spacing: 8) {
                ForEach(draft.media.filter { $0.kind != .audio }) { item in
                    DiaryThumbnail(name: item.fileName, kind: item.kind).overlay(alignment: .topTrailing) { removeButton(item) }
                }
            }
            ForEach(draft.media.filter { $0.kind == .audio }) { item in
                HStack {
                    VoiceNoteRow(name: item.fileName, duration: item.duration, player: player, files: files)
                    removeButton(item)
                }
            }
        }
    }

    private func removeButton(_ item: DiaryAttachment) -> some View {
        Button { draft.media.removeAll { $0.id == item.id } } label: {
            Image(systemName: "xmark.circle.fill").symbolRenderingMode(.palette).foregroundStyle(.white, .black.opacity(0.6)).font(.title3).padding(6)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Remove")
    }

    private func placeRow(_ place: DiaryPlace) -> some View {
        HStack {
            Image(systemName: "mappin.circle.fill").foregroundStyle(Theme.highlight)
            TextField("Place", text: Binding(get: { place.name }, set: { draft.place?.name = $0 }))
            Button("Remove place", systemImage: "xmark.circle") { draft.place = nil }.labelStyle(.iconOnly).foregroundStyle(Color.secondary)
        }
    }

    private var tools: some View {
        HStack(spacing: 28) {
            if recorder.isRecording {
                Button { Task { await finishRecording() } } label: {
                    Label("Stop, \(DiaryFormat.time(recorder.seconds))", systemImage: "stop.circle.fill").font(.headline).foregroundStyle(Color.red)
                }
            } else {
                PhotosPicker(selection: $picked, maxSelectionCount: 10, matching: .any(of: [.images, .videos])) {
                    Label("Add photos or videos", systemImage: "photo.on.rectangle").labelStyle(.iconOnly)
                }
                Button("Record a voice note", systemImage: "mic") {
                    isWriting = false
                    player.stop()
                    Task { await recorder.start(in: files) }
                }
                .labelStyle(.iconOnly)
                if places.isLooking {
                    ProgressView()
                } else {
                    Button("Add this place", systemImage: "location") { Task { if let found = await places.find() { draft.place = found } } }
                        .labelStyle(.iconOnly)
                }
                Spacer()
                if isWriting { Button("Hide keyboard", systemImage: "keyboard.chevron.compact.down") { isWriting = false }.labelStyle(.iconOnly) }
            }
        }
        .font(.title2)
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 24).padding(.vertical, 12)
        .background(.bar)
    }

    private func prepare() {
        guard entry == nil, questions.isEmpty else { return }
        let own = (try? DiaryStore(context: context).today()).map(DiaryPrompt.questions) ?? []
        questions = own + (0..<12).map { DiaryPrompt.ofTheDay(Date(), skipping: $0) }
        if draft.prompt.isEmpty { draft.prompt = questions[0] }
        isWriting = true
    }

    private func finishRecording() async {
        if let note = await recorder.stop(in: files) {
            added.append(note)
            draft.media.append(note)
        }
    }

    private func importPicked() {
        guard !picked.isEmpty else { return }
        let items = picked
        picked = []
        isImporting = true
        Task {
            defer { isImporting = false }
            for item in items {
                do {
                    let new = try await attach(item)
                    added.append(new)
                    draft.media.append(new)
                } catch {
                    errorMessage = "One of the photos or videos could not be added."
                }
            }
        }
    }

    private func attach(_ item: PhotosPickerItem) async throws -> DiaryAttachment {
        let files = files
        if item.supportedContentTypes.contains(where: { $0.conforms(to: .movie) }) {
            guard let video = try await item.loadTransferable(type: PickedVideo.self) else { throw DiaryFiles.FileError.unreadable }
            let type = video.url.pathExtension.lowercased()
            let duration = (try? await AVURLAssetDuration.seconds(video.url)) ?? 0
            let new = DiaryAttachment(id: UUID(), kind: .video, fileExtension: DiaryFile.isSafe(type) ? type : "mov", duration: duration)
            try files.move(video.url, as: new.fileName)
            return new
        }
        guard let data = try await item.loadTransferable(type: Data.self) else { throw DiaryFiles.FileError.unreadable }
        let new = DiaryAttachment(id: UUID(), kind: .photo, fileExtension: "jpg")
        try await Task.detached { try files.savePhoto(data, as: new.fileName) }.value
        return new
    }

    private func save() {
        do {
            try DiaryStore(context: context, files: files).save(entry, draft)
            let kept = Set(draft.media.map(\.id))
            files.remove(added.filter { !kept.contains($0.id) }.map(\.fileName))
            dismiss()
        } catch {
            errorMessage = error.userMessage
        }
    }

    private func discard() {
        Task {
            if recorder.isRecording, let note = await recorder.stop(in: files) { files.remove([note.fileName]) }
            files.remove(added.map(\.fileName))
            dismiss()
        }
    }
}
