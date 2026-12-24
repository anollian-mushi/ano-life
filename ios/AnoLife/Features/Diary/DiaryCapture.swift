import AnoCore
import AVFoundation
import CoreLocation
import LocalAuthentication
import SwiftUI

/// Opens the diary with Face ID, Touch ID or the iPhone's passcode, and closes it when the app is left.
@MainActor
final class DiaryLock: ObservableObject {
    static let shared = DiaryLock()

    @Published private(set) var isOpen = false
    @Published private(set) var problem: String?
    private var isAsking = false

    static var isEnabled: Bool { UserDefaults.standard.object(forKey: SettingsKey.diaryLocked) == nil || UserDefaults.standard.bool(forKey: SettingsKey.diaryLocked) }

    func open() async {
        guard !isOpen, !isAsking else { return }
        guard Self.isEnabled else { isOpen = true; return }
        let context = LAContext()
        // Without a passcode on the iPhone there is nothing to check against.
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: nil) else { isOpen = true; return }
        isAsking = true
        defer { isAsking = false }
        do {
            isOpen = try await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "Open your diary")
            problem = nil
        } catch LAError.passcodeNotSet {
            // Some systems only say so now.
            isOpen = true
        } catch {
            problem = "The diary is still locked."
        }
    }

    func close() {
        // The question itself makes the app inactive for a moment.
        if Self.isEnabled && !isAsking { isOpen = false }
    }
}

/// Shows its content only while the diary is open.
struct DiaryGate<Content: View>: View {
    @ViewBuilder var content: Content
    @ObservedObject private var lock = DiaryLock.shared
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        Group {
            if lock.isOpen {
                // Covered while leaving the app, so the app switcher shows nothing.
                content.overlay { if scenePhase != .active && DiaryLock.isEnabled { Rectangle().fill(.regularMaterial).ignoresSafeArea() } }
            } else {
                ContentUnavailableView {
                    Label("Your diary is locked", systemImage: "lock.fill")
                } description: {
                    Text(lock.problem ?? "Only you can open it.")
                } actions: {
                    Button("Open") { Task { await lock.open() } }.buttonStyle(.brand)
                }
            }
        }
        .task { await lock.open() }
        .onChange(of: scenePhase) { if scenePhase == .background { lock.close() } }
    }
}

@MainActor
final class VoiceRecorder: NSObject, ObservableObject {
    static let maximumSeconds: TimeInterval = 600

    @Published private(set) var isRecording = false
    @Published private(set) var seconds: TimeInterval = 0
    @Published var problem: String?
    private var recorder: AVAudioRecorder?
    private var timer: Timer?
    private var id = UUID()

    func start(in files: DiaryFiles) async {
        guard !isRecording else { return }
        guard await AVAudioApplication.requestRecordPermission() else {
            problem = "AnoLife may not use the microphone. Allow it in iPhone Settings → AnoLife."
            return
        }
        do {
            try AVAudioSession.sharedInstance().setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker])
            try AVAudioSession.sharedInstance().setActive(true)
            id = UUID()
            let url = URL.temporaryDirectory.appending(path: DiaryFile.name(id, "m4a"))
            // Speech needs no more than this: about 15 MB an hour.
            let recorder = try AVAudioRecorder(url: url, settings: [AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 24_000,
                                                                   AVNumberOfChannelsKey: 1, AVEncoderBitRateKey: 32_000])
            guard recorder.record(forDuration: Self.maximumSeconds) else { throw DiaryFiles.FileError.unreadable }
            self.recorder = recorder
            seconds = 0
            isRecording = true
            timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
                Task { @MainActor in if let self, self.isRecording { self.seconds += 0.5 } }
            }
        } catch {
            problem = "The recording could not start."
        }
    }

    /// The finished voice note, or nil if there is nothing worth keeping.
    func stop(in files: DiaryFiles) async -> DiaryAttachment? {
        guard let recorder else { return nil }
        recorder.stop()
        timer?.invalidate()
        (self.recorder, isRecording) = (nil, false)
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        let duration = (try? await AVURLAsset(url: recorder.url).load(.duration).seconds) ?? 0
        let note = DiaryAttachment(id: id, kind: .audio, fileExtension: "m4a", duration: duration)
        guard duration >= 1 else { return nil }
        do {
            try files.move(recorder.url, as: note.fileName)
            return note
        } catch {
            problem = "The recording could not be saved."
            return nil
        }
    }
}

@MainActor
final class VoicePlayer: NSObject, ObservableObject, AVAudioPlayerDelegate {
    @Published private(set) var playing: String?
    private var player: AVAudioPlayer?

    func toggle(_ name: String, in files: DiaryFiles) {
        if playing == name { return stop() }
        stop()
        try? AVAudioSession.sharedInstance().setCategory(.playback)
        try? AVAudioSession.sharedInstance().setActive(true)
        player = try? AVAudioPlayer(contentsOf: files.url(name))
        player?.delegate = self
        if player?.play() == true { playing = name }
    }

    func stop() {
        player?.stop()
        (player, playing) = (nil, nil)
    }

    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor in self.playing = nil }
    }
}

/// Finds the place once, when asked. Nothing is followed.
@MainActor
final class PlaceFinder: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published private(set) var isLooking = false
    @Published var problem: String?
    private let manager = CLLocationManager()
    private var waiting: CheckedContinuation<CLLocation?, Never>?

    func find() async -> DiaryPlace? {
        guard !isLooking else { return nil }
        isLooking = true
        defer { isLooking = false }
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
        let location = await withCheckedContinuation { continuation in
            waiting = continuation
            if manager.authorizationStatus == .notDetermined {
                manager.requestWhenInUseAuthorization()
            } else {
                proceed(manager.authorizationStatus)
            }
        }
        guard let location else {
            problem = manager.authorizationStatus == .denied ? "AnoLife may not use your location. Allow it in iPhone Settings → AnoLife." : "Your place could not be found."
            return nil
        }
        // Apple turns the position into a name. Without internet the position alone is kept.
        let mark = try? await CLGeocoder().reverseGeocodeLocation(location).first
        let name = [mark?.name, mark?.locality].compactMap { $0 }.reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }.joined(separator: ", ")
        return DiaryPlace(name: name.isEmpty ? "My location" : name, latitude: location.coordinate.latitude, longitude: location.coordinate.longitude)
    }

    private func proceed(_ status: CLAuthorizationStatus) {
        switch status {
        case .notDetermined: break
        case .authorizedWhenInUse, .authorizedAlways: manager.requestLocation()
        default: answer(nil)
        }
    }

    private func answer(_ location: CLLocation?) {
        waiting?.resume(returning: location)
        waiting = nil
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor in if self.waiting != nil { self.proceed(status) } }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        let last = locations.last
        Task { @MainActor in self.answer(last) }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in self.answer(nil) }
    }
}
