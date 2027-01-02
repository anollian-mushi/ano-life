import AnoCore
import SwiftUI

/// Hold a quotation to share, copy or hide it.
private struct QuoteMenu: ViewModifier {
    let quote: Quote
    @EnvironmentObject private var services: AppServices
    @AppStorage(SettingsKey.hiddenQuotes) private var stored = ""

    private var text: String { "“\(quote.text)”\n\(quote.source)" }

    func body(content: Content) -> some View {
        content
            .contentShape(Rectangle())
            .accessibilityIdentifier("quote")
            .contextMenu {
                Group {
                    ShareLink(item: text) { Label("Share this quote", systemImage: "square.and.arrow.up") }
                    Button("Copy", systemImage: "doc.on.doc") { UIPasteboard.general.string = text }
                }
                // On the art everything is white, also what a menu would inherit.
                .tint(Color.primary)
                Button("Never show it again", systemImage: "eye.slash", role: .destructive) {
                    var hidden = HiddenQuotes(stored)
                    hidden.hide(quote.text)
                    withAnimation { stored = hidden.storedValue }
                    services.refresh()
                }
                .tint(.red)
            } preview: {
                VStack(alignment: .leading, spacing: 12) {
                    Text(quote.text).font(.quote(22)).fixedSize(horizontal: false, vertical: true)
                    Text(quote.source).font(.footnote.weight(.semibold)).foregroundStyle(Color(rgb: 0xFFD98A))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 20)
                .padding(.vertical, 24)
                .frame(width: 350, alignment: .leading)
                .background(Color(rgb: Palette.navy))
            }
    }
}

extension View {
    func quoteMenu(_ quote: Quote) -> some View { modifier(QuoteMenu(quote: quote)) }
}

/// A quotation on the rose window background, the way it looks shared: centred, with the source centred below it.
struct QuoteCard: View {
    let quote: Quote
    let glass: [UInt32]
    let name: String

    var body: some View {
        ZStack {
            RoseWindow(glass: glass, scale: 1.3, name: name)
            RadialGradient(colors: [Color(rgb: 0xFFF2C8).opacity(0.5), .clear], center: .center, startRadius: 0, endRadius: 170)
            LinearGradient(colors: [Color(rgb: Palette.night).opacity(0.4), Color(rgb: Palette.night).opacity(0.93)],
                           startPoint: .top, endPoint: .bottom)
            VStack(spacing: 16) {
                Text(quote.text).font(.quote(quote.text.count > 150 ? 22 : 30)).multilineTextAlignment(.center)
                Text(quote.source).font(.footnote.weight(.semibold)).foregroundStyle(Color(rgb: 0xFFD98A))
            }
            .foregroundStyle(.white)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 36)
        }
        .frame(width: 400, height: 500)
    }
}

/// A quotation on its own, reached from its list or from tapping its notification. Shares as a picture of the
/// rose window, not just as text, and can be hidden from here too.
struct QuoteDetailView: View {
    let quote: Quote
    @EnvironmentObject private var services: AppServices
    @Environment(\.palette) private var palette
    @AppStorage(SettingsKey.displayName) private var name = ""
    @AppStorage(SettingsKey.hiddenQuotes) private var hiddenStored = ""
    @State private var shareImage: Image?

    var body: some View {
        ZStack {
            QuoteCard(quote: quote, glass: palette.glass, name: name)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(rgb: Palette.night))
        .ignoresSafeArea()
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                if let shareImage {
                    ShareLink(item: shareImage, preview: SharePreview("Quote", image: shareImage)) {
                        Label("Share this quote", systemImage: "square.and.arrow.up")
                    }
                } else {
                    ProgressView()
                }
                Button("Never show it again", systemImage: "eye.slash", role: .destructive) {
                    var hidden = HiddenQuotes(hiddenStored)
                    hidden.hide(quote.text)
                    hiddenStored = hidden.storedValue
                    services.refresh()
                }
            }
        }
        .task { await renderShareImage() }
    }

    @MainActor
    private func renderShareImage() {
        let renderer = ImageRenderer(content: QuoteCard(quote: quote, glass: palette.glass, name: name))
        renderer.scale = 3
        if let uiImage = renderer.uiImage { shareImage = Image(uiImage: uiImage) }
    }
}

struct HiddenQuotesView: View {
    @EnvironmentObject private var services: AppServices
    @AppStorage(SettingsKey.hiddenQuotes) private var stored = ""

    var body: some View {
        let hidden = HiddenQuotes(stored)
        BrandForm {
            if hidden.texts.isEmpty {
                Text("No hidden quotes. To hide one, hold your finger on it on Home.").foregroundStyle(Color.secondary)
            } else {
                Section {
                    ForEach(hidden.texts, id: \.self) { text in
                        VStack(alignment: .leading, spacing: 8) {
                            Text(text)
                            Button("Show it again") {
                                var changed = hidden
                                changed.show(text)
                                withAnimation { stored = changed.storedValue }
                                services.refresh()
                            }
                            .buttonStyle(.borderless).fontWeight(.semibold)
                        }
                        .padding(.vertical, 4)
                    }
                } footer: {
                    Text("These do not appear on Home, in AnoFaith or in the widget.")
                }
            }
        }
        .navigationTitle("Hidden quotes")
        .navigationBarTitleDisplayMode(.inline)
    }
}
