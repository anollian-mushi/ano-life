import AnoCore
import SwiftUI

/// Needs nothing from the app, so it works at once and without internet.
struct QuoteWidgetView: View {
    let quote: Quote
    var isOnLockScreen = false

    var body: some View {
        VStack(alignment: .leading, spacing: isOnLockScreen ? 0 : 6) {
            Text(quote.text)
                .font(isOnLockScreen ? .caption : .subheadline)
                .fontDesign(.serif)
                .minimumScaleFactor(isOnLockScreen ? 0.7 : 0.6)
            if !isOnLockScreen { Spacer(minLength: 0) }
            Text(quote.source)
                .font(.caption2)
                .foregroundStyle(isOnLockScreen ? AnyShapeStyle(.secondary) : AnyShapeStyle(WidgetStyle.accent))
                .lineLimit(isOnLockScreen ? 1 : 2)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .accessibilityElement(children: .combine)
    }
}
