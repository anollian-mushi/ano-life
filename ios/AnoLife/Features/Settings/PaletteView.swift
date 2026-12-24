import SwiftUI

/// Choosing the app's colours. Every set shows its seven sections.
struct PaletteView: View {
    @AppStorage(SettingsKey.palette) private var stored = ""
    @Environment(\.colorScheme) private var colorScheme
    @EnvironmentObject private var services: AppServices

    var body: some View {
        let chosen = Palette.named(stored)
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("Every set gives each section its own colour, and has a light and a dark version.").font(.subheadline).foregroundStyle(Color.secondary).padding(.horizontal, 4)
                ForEach(Palette.all.map { $0.adapted(toDark: colorScheme == .dark) }) { palette in
                    let isChosen = palette.id == chosen.id
                    Button {
                        withAnimation(.snappy) { stored = palette.id }
                        services.refresh()
                    } label: {
                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(palette.name).font(.brand(16, relativeTo: .headline))
                                    Text(palette.about).font(.footnote).foregroundStyle(Color.secondary)
                                }
                                Spacer()
                                Image(systemName: isChosen ? "checkmark.circle.fill" : "circle").font(.title2)
                                    .foregroundStyle(isChosen ? AnyShapeStyle(chosen.accent(.home)) : AnyShapeStyle(Color.secondary.opacity(0.5)))
                            }
                            HStack(spacing: 7) {
                                RoseWindow(glass: palette.glass, scale: 0.3).swatch()
                                ForEach([AnoSection.day, .funds, .mind, .cinema, .diary], id: \.self) { section in
                                    swatch(section, palette).swatch()
                                }
                            }
                        }
                        .padding(14)
                        .background(Theme.card, in: RoundedRectangle(cornerRadius: 24))
                        .overlay { if isChosen { RoundedRectangle(cornerRadius: 24).strokeBorder(chosen.accent(.home), lineWidth: 3) } }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(palette.name). \(palette.about)")
                    .accessibilityAddTraits(isChosen ? [.isButton, .isSelected] : .isButton)
                }
            }
            .padding(Theme.Spacing.medium)
        }
        .background(Theme.page)
        .sensoryFeedback(.selection, trigger: stored)
        .navigationTitle("Colours")
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder
    private func swatch(_ section: AnoSection, _ palette: Palette) -> some View {
        switch section {
        case .funds: Color(rgb: palette.funds[0]).overlay { Text("123").font(.brand(14)).foregroundStyle(Color(rgb: palette.ink)) }
        case .day: gradient(palette.day)
        case .mind: gradient(palette.mind)
        case .cinema: gradient(Array(palette.cinema.prefix(2)))
        default: gradient(palette.diary)
        }
    }

    private func gradient(_ colors: [UInt32]) -> LinearGradient {
        LinearGradient(colors: colors.map { Color(rgb: $0) }, startPoint: .top, endPoint: .bottomTrailing)
    }
}

private extension View {
    func swatch() -> some View {
        frame(maxWidth: .infinity).frame(height: 58).clipShape(RoundedRectangle(cornerRadius: 13)).accessibilityHidden(true)
    }
}
