import AnoCore
import SwiftUI

/// Needs nothing from the app, so it works at once and without internet.
struct QuoteWidgetView: View {
    let quote: Quote
    var isOnLockScreen = false
    var isLarge = false

    var body: some View {
        VStack(alignment: .leading, spacing: isOnLockScreen ? 0 : 6) {
            Text(quote.text)
                .font(isOnLockScreen ? .system(.caption, design: .serif) : .motto(isLarge ? 25 : 21, relativeTo: .headline))
                .minimumScaleFactor(isOnLockScreen ? 0.7 : 0.5)
                .foregroundStyle(isOnLockScreen ? AnyShapeStyle(.primary) : AnyShapeStyle(.white))
                .shadow(color: isOnLockScreen ? .clear : Color(rgb: Palette.night).opacity(0.9), radius: 3)
            if !isOnLockScreen { Spacer(minLength: 0) }
            Text(quote.source)
                .font(.caption2)
                .foregroundStyle(isOnLockScreen ? AnyShapeStyle(.secondary) : AnyShapeStyle(Color(rgb: 0xFFD98A)))
                .lineLimit(isOnLockScreen ? 1 : 2)
                .minimumScaleFactor(0.8)
                .shadow(color: isOnLockScreen ? .clear : Color(rgb: Palette.night).opacity(0.9), radius: 3)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .accessibilityElement(children: .combine)
    }
}

/// Stained glass, dark enough to read on.
struct QuoteWidgetBackground: View {
    let palette: Palette
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        // More light comes through by day.
        let shade = colorScheme == .dark ? (0.55, 0.9) : (0.12, 0.5)
        ZStack {
            RoseWindow(glass: palette.glass, center: UnitPoint(x: 0.82, y: 0.1), scale: 0.6)
            LinearGradient(colors: [Color(rgb: Palette.night).opacity(shade.0), Color(rgb: Palette.night).opacity(shade.1)], startPoint: .topTrailing, endPoint: .bottomLeading)
        }
    }
}
