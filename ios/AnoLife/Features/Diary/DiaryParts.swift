import AnoCore
import AVFoundation
import AVKit
import SwiftUI

enum DiaryFormat {
    static func time(_ seconds: Double) -> String { "\(Int(seconds) / 60):\(String(format: "%02d", Int(seconds) % 60))" }
}

enum AVURLAssetDuration {
    static func seconds(_ url: URL) async throws -> Double { try await AVURLAsset(url: url).load(.duration).seconds }
}

struct DiaryThumbnail: View {
    let name: String
    let kind: DiaryMediaKind
    var side: CGFloat = 96

    @State private var image: UIImage?
    @State private var isMissing = false

    var body: some View {
        ZStack {
            Color(.tertiarySystemFill)
            if let image {
                Image(uiImage: image).resizable().scaledToFill()
            } else if isMissing {
                Image(systemName: "icloud.slash").foregroundStyle(Color.secondary)
            }
            if kind == .video && image != nil { Image(systemName: "play.circle.fill").font(.title).foregroundStyle(.white).shadow(radius: 3) }
        }
        .frame(minWidth: side, maxWidth: .infinity, minHeight: side, maxHeight: side)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .contentShape(RoundedRectangle(cornerRadius: 12))
        .accessibilityLabel(isMissing ? "Missing \(kind.rawValue)" : kind == .video ? "Video" : "Photo")
        .task(id: name) {
            let files = DiaryFiles()
            image = await files.thumbnail(name, kind: kind, side: Int(side) * 3)
            isMissing = image == nil
        }
    }
}

struct VoiceNoteRow: View {
    let name: String
    let duration: Double
    @ObservedObject var player: VoicePlayer
    let files: DiaryFiles

    var body: some View {
        Button { player.toggle(name, in: files) } label: {
            HStack {
                Image(systemName: player.playing == name ? "stop.circle.fill" : "play.circle.fill").font(.title2).foregroundStyle(Theme.highlight)
                Text("Voice note").foregroundStyle(Color.primary)
                Spacer()
                Text(files.has(name) ? DiaryFormat.time(duration) : "Missing").monospacedDigit().foregroundStyle(Color.secondary)
            }
            .padding(12)
            .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
        .disabled(!files.has(name))
    }
}

/// One photo or video on the whole screen.
struct DiaryMediaViewer: View {
    let item: DiaryAttachment
    @Environment(\.dismiss) private var dismiss
    @State private var image: UIImage?
    @State private var player: AVPlayer?
    private let files = DiaryFiles()

    var body: some View {
        NavigationStack {
            Group {
                if let player {
                    VideoPlayer(player: player)
                } else if let image {
                    Image(uiImage: image).resizable().scaledToFit()
                } else {
                    ProgressView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(.black)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
                ToolbarItem(placement: .topBarLeading) { ShareLink(item: files.url(item.fileName)) }
            }
        }
        .task {
            if item.kind == .video {
                player = AVPlayer(url: files.url(item.fileName))
            } else {
                image = await files.thumbnail(item.fileName, kind: .photo, side: DiaryFiles.maximumPhotoSide)
            }
        }
        .onDisappear { player?.pause() }
    }
}
