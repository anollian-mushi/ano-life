import SwiftUI

/// The icon of a button at the top of a section: white, or navy on AnoFunds, on a soft circle.
/// Drawn here because the system tints its own bar buttons differently from screen to screen.
struct BarIcon: View {
    let title: String
    let symbol: String
    let section: AnoSection
    @Environment(\.palette) private var palette

    init(_ title: String, _ symbol: String, _ section: AnoSection) { (self.title, self.symbol, self.section) = (title, symbol, section) }

    var body: some View {
        let color = section == .funds ? Color(rgb: palette.ink) : .white
        Label(title, systemImage: symbol)
            .labelStyle(.iconOnly)
            .font(.system(size: 17, weight: .semibold))
            .foregroundStyle(color)
            .frame(width: 38, height: 38)
            .background(color.opacity(0.15), in: Circle())
            .contentShape(Circle())
    }
}

/// A button at the top of a section, without the system's glass behind it.
struct BarItem<Content: View>: ToolbarContent {
    var placement: ToolbarItemPlacement = .topBarLeading
    @ViewBuilder var content: Content

    var body: some ToolbarContent {
        if #available(iOS 26, *) {
            item.sharedBackgroundVisibility(.hidden)
        } else {
            item
        }
    }

    private var item: some ToolbarContent {
        ToolbarItem(placement: placement) { content.buttonStyle(.plain) }
    }
}
