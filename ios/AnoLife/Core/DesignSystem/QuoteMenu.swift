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
                    Text(quote.text).font(.motto(27)).fixedSize(horizontal: false, vertical: true)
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
