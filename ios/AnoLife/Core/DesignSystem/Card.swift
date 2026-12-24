import SwiftUI

/// A card on Home. Its icon and buttons have the colour of the section it belongs to.
struct Card<Content: View>: View {
    let title: String
    let systemImage: String
    var section: AnoSection = .home
    @ViewBuilder var content: Content
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.medium) {
            Label {
                Text(title).font(.brand(16, relativeTo: .headline))
            } icon: {
                Image(systemName: systemImage).foregroundStyle(palette.accent(section))
            }
            .accessibilityAddTraits(.isHeader)
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Theme.Spacing.medium)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: Theme.cornerRadius))
        .tint(palette.accent(section))
    }
}
