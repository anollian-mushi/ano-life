import SwiftUI
import WidgetKit

/// The colours a widget writes in, on the ground of its section.
struct WidgetSkin: Equatable {
    var main = Color.primary
    var warning = Color.red
    /// For the white card beside the coloured part.
    var cardText = Color.primary
    var cardAccent = Color.accentColor
    var cardWarning = Color.red
    var soft: Color { main.opacity(0.78) }

    init() {}

    init(_ section: AnoSection, _ palette: Palette, isDark: Bool) {
        let set = palette.adapted(toDark: isDark), isOnDark = isDark || palette.isAlwaysDark
        let isOnGold = section == .funds && !set.hasDarkFunds
        main = section == .funds ? Color(rgb: set.ink) : .white
        warning = Color(rgb: isOnGold ? 0x8A0F2E : section == .funds ? 0xFFB3A3 : 0xFFD98A)
        cardText = Color(rgb: isOnDark ? 0xFFFFFF : Palette.navy)
        cardAccent = Color(rgb: palette.accentValue(section, isDark: isOnDark))
        cardWarning = Color(rgb: isOnDark ? 0xFFA596 : 0xC4123F)
    }
}

private struct WidgetSkinKey: EnvironmentKey { static let defaultValue = WidgetSkin() }

extension EnvironmentValues {
    var widgetSkin: WidgetSkin {
        get { self[WidgetSkinKey.self] }
        set { self[WidgetSkinKey.self] = newValue }
    }
}

private struct WidgetSkinModifier: ViewModifier {
    let section: AnoSection
    let palette: Palette
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.showsWidgetContainerBackground) private var hasGround

    func body(content: Content) -> some View {
        // StandBy leaves the ground away and is black, which navy text would not survive.
        let skin = WidgetSkin(section, palette, isDark: colorScheme == .dark || !hasGround)
        content.environment(\.widgetSkin, skin).foregroundStyle(skin.main)
    }
}

extension View {
    func widgetSkin(_ section: AnoSection, _ palette: Palette) -> some View {
        modifier(WidgetSkinModifier(section: section, palette: palette))
    }
}

/// One quiet colour for each section, with a little of its art.
struct WidgetGround: View {
    let section: AnoSection
    let palette: Palette
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let set = palette.adapted(toDark: colorScheme == .dark)
        GeometryReader { area in
            let (w, h) = (area.size.width, area.size.height)
            switch section {
            case .funds:
                Color(rgb: set.funds[0])
                Path { $0.addLines([CGPoint(x: w * 0.62, y: 0), CGPoint(x: w * 0.86, y: 0), CGPoint(x: w * 0.3, y: h), CGPoint(x: w * 0.06, y: h)]) }
                    .fill(Color(rgb: set.funds[1]).opacity(0.5))
                Path { $0.addLines([CGPoint(x: w, y: h * 0.35), CGPoint(x: w, y: h * 0.8), CGPoint(x: w * 0.88, y: h), CGPoint(x: w * 0.62, y: h)]) }
                    .fill(Color(rgb: set.funds[2]).opacity(0.5))
            case .mind:
                Color(rgb: set.mind[0])
                Circle().fill(Color(rgb: set.mind[1]).opacity(0.28)).frame(width: h, height: h).position(x: w, y: h * 0.12)
                Circle().fill(Color(rgb: set.gold).opacity(0.16)).frame(width: h * 0.9, height: h * 0.9).position(x: w * 0.9, y: h * 1.05)
            case .cinema:
                LinearGradient(colors: set.cinema.map { Color(rgb: $0) }, startPoint: .top, endPoint: .bottom)
                // The light of a projector.
                Path { $0.addLines([CGPoint(x: w, y: h * 0.2), CGPoint(x: 0, y: h * 0.42), CGPoint(x: 0, y: h * 1.05)]); $0.closeSubpath() }
                    .fill(LinearGradient(colors: [Color(rgb: 0xFFF3C4).opacity(0.02), Color(rgb: 0xFFF3C4).opacity(0.2)], startPoint: .leading, endPoint: .trailing))
            default:
                DayWidgetSky(palette: set)
                Path { $0.move(to: CGPoint(x: w * 0.42, y: -4)); $0.addQuadCurve(to: CGPoint(x: w + 4, y: h * 0.62), control: CGPoint(x: w * 0.9, y: h * 0.02)) }
                    .stroke(.white.opacity(0.4), style: StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [1.5, 6]))
                let sun = CGPoint(x: w - h * 0.18, y: h * 0.21)
                Circle().fill(Color(rgb: 0xFFE9A8).opacity(0.28)).frame(width: h * 0.27, height: h * 0.27).position(sun)
                Circle().fill(Color(rgb: 0xFFF3C4)).frame(width: h * 0.17, height: h * 0.17).position(sun)
            }
        }
    }
}

private struct DayWidgetSky: View {
    let palette: Palette

    var body: some View {
        // Only a breath of the horizon, so that white text stays readable down to the corner.
        LinearGradient(colors: [palette.day[0], palette.day[1], Palette.mix(palette.day[1], palette.day[2], 0.4)].map { Color(rgb: $0) },
                       startPoint: UnitPoint(x: 0.3, y: 0), endPoint: UnitPoint(x: 0.8, y: 1.1))
    }
}

/// The list on a plain card, beside a panel with the pinched edge of the logo.
struct TasksWidgetGround: View {
    static let panel: CGFloat = 90
    let palette: Palette
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let isDark = colorScheme == .dark, set = palette.adapted(toDark: isDark)
        Color(rgb: isDark || palette.isAlwaysDark ? 0x181142 : 0xFFFFFF)
            .overlay(alignment: .leading) { DayWidgetSky(palette: set).frame(width: Self.panel).clipShape(PinchedEdge()) }
    }
}

private struct PinchedEdge: Shape {
    func path(in rect: CGRect) -> Path {
        let (w, h) = (rect.width, rect.height), dent: CGFloat = 11, middle = h / 2
        return Path { path in
            path.move(to: .zero)
            path.addLine(to: CGPoint(x: w, y: 0))
            path.addLine(to: CGPoint(x: w - dent + 1, y: middle - 14))
            path.addQuadCurve(to: CGPoint(x: w - dent + 1, y: middle + 14), control: CGPoint(x: w - dent - 2, y: middle))
            path.addLine(to: CGPoint(x: w, y: h))
            path.addLine(to: CGPoint(x: 0, y: h))
            path.closeSubpath()
        }
    }
}
