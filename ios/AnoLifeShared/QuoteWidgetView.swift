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
            if !isOnLockScreen { Spacer(minLength: 0) }
            Text(quote.source)
                .font(.caption2)
                .foregroundStyle(isOnLockScreen ? AnyShapeStyle(.secondary) : AnyShapeStyle(Color(rgb: 0xFFD98A)))
                .lineLimit(isOnLockScreen ? 1 : 2)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .accessibilityElement(children: .combine)
    }
}

/// Stained glass, dark enough to read on.
struct QuoteWidgetBackground: View {
    let palette: Palette

    var body: some View {
        ZStack {
            RoseWindow(glass: palette.glass, center: UnitPoint(x: 0.82, y: 0.1), scale: 0.6)
            LinearGradient(colors: [Color(rgb: Palette.night).opacity(0.55), Color(rgb: Palette.night).opacity(0.9)], startPoint: .topTrailing, endPoint: .bottomLeading)
        }
    }
}
