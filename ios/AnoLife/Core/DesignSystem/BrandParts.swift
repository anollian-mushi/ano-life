import SwiftUI
import UIKit

/// The lower edge of the logo's panel: it rises towards the middle, like the pinched domino.
struct HingeShape: Shape {
    static let rise: CGFloat = 34

    func path(in rect: CGRect) -> Path {
        let (w, h) = (rect.width, rect.height), radius = min(30, h / 2), top = h - Self.rise, middle = w / 2
        var path = Path()
        path.move(to: .zero)
        path.addLine(to: CGPoint(x: w, y: 0))
        path.addLine(to: CGPoint(x: w, y: h - radius))
        path.addQuadCurve(to: CGPoint(x: w - radius - 4, y: h - 5), control: CGPoint(x: w, y: h + 2))
        path.addLine(to: CGPoint(x: middle + 34, y: top + 3))
        path.addQuadCurve(to: CGPoint(x: middle - 34, y: top + 3), control: CGPoint(x: middle, y: top - 5))
        path.addLine(to: CGPoint(x: radius + 4, y: h - 5))
        path.addQuadCurve(to: CGPoint(x: 0, y: h - radius), control: CGPoint(x: 0, y: h + 2))
        path.closeSubpath()
        return path.offsetBy(dx: rect.minX, dy: rect.minY)
    }
}

/// What is painted behind the top of a section.
struct SectionArt: View {
    let section: AnoSection
    @Environment(\.palette) private var palette
    @Environment(\.barRoom) private var room
    @AppStorage(SettingsKey.displayName) private var name = ""

    var body: some View {
        ZStack {
            switch section {
            case .home, .faith: window
            case .funds: funds
            case .day: DaySky(room: room)
            case .cinema: LinearGradient(colors: palette.cinema.map { Color(rgb: $0) }, startPoint: .top, endPoint: .bottom)
            case .diary: diary
            case .mind: mind
            }
        }
        .accessibilityHidden(true)
    }

    /// The colour at the very top, which goes on above it when the page is pulled down.
    static func top(_ section: AnoSection, _ palette: Palette) -> Color {
        switch section {
        case .home, .faith: Color(rgb: Palette.night)
        case .funds: Color(rgb: palette.funds[0])
        case .day: Color(rgb: palette.day[0])
        case .cinema: Color(rgb: palette.cinema[0])
        case .diary: Color(rgb: palette.diary[0])
        case .mind: Color(rgb: palette.mind[0])
        }
    }

    private var window: some View {
        let isFaith = section == .faith, night = Color(rgb: Palette.night)
        return GeometryReader { area in
            let height = max(area.size.height, 1), below = max(height - room, 1)
            let center = UnitPoint(x: 0.5, y: (room + (isFaith ? 185 : 96)) / height)
            // Places below the bar, whatever its height.
            let place = { (part: CGFloat) in (room + below * part) / height }
            ZStack {
                RoseWindow(glass: palette.glass, center: center, name: name).modifier(Dawn())
                RadialGradient(colors: [Color(rgb: 0xFFF2C8).opacity(0.5), .clear], center: center, startRadius: 0, endRadius: 170)
                LinearGradient(stops: [.init(color: night.opacity(0.1), location: 0), .init(color: night.opacity(0.1), location: place(isFaith ? 0.5 : 0.22)),
                                       .init(color: night.opacity(0.88), location: place(isFaith ? 0.68 : 0.5)), .init(color: night.opacity(0.97), location: 1)],
                               startPoint: .top, endPoint: .bottom)
            }
        }
    }

    private var funds: some View {
        Color(rgb: palette.funds[0]).overlay {
            GeometryReader { area in
                let (w, h) = (area.size.width, area.size.height)
                Path { $0.addLines([CGPoint(x: w * 0.6, y: 0), CGPoint(x: w * 0.81, y: 0), CGPoint(x: w * 0.08, y: h * 0.96), CGPoint(x: -w * 0.05, y: h * 0.8)]) }
                    .fill(Color(rgb: palette.funds[1]).opacity(0.6))
                Path { $0.addLines([CGPoint(x: w, y: h * 0.3), CGPoint(x: w, y: h * 0.55), CGPoint(x: w * 0.72, y: h), CGPoint(x: w * 0.52, y: h)]) }
                    .fill(Color(rgb: palette.funds[2]).opacity(0.55))
            }
        }
    }

    private var diary: some View {
        LinearGradient(colors: palette.diary.map { Color(rgb: $0) }, startPoint: .top, endPoint: .bottomTrailing).overlay {
            GeometryReader { area in
                Circle().fill(Color(rgb: palette.gold).opacity(0.14)).frame(width: 300, height: 300).position(x: area.size.width * 0.86, y: area.size.height * 0.34)
                Circle().fill(Color(rgb: palette.diary[2]).opacity(0.3)).frame(width: 260, height: 260).position(x: area.size.width * 0.08, y: area.size.height * 0.95)
            }
        }
    }

    private var mind: some View {
        Color(rgb: palette.mind[0]).overlay {
            GeometryReader { area in
                Circle().fill(Color(rgb: palette.mind[1]).opacity(0.3)).frame(width: 330, height: 330).position(x: 0, y: 185)
                Circle().fill(Color(rgb: palette.gold).opacity(0.16)).frame(width: 340, height: 340).position(x: area.size.width, y: area.size.height * 0.98)
            }
        }
    }
}

/// The first light through the window, once each time the page is made.
private struct Dawn: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isLit = false

    func body(content: Content) -> some View {
        content
            .scaleEffect(isLit || reduceMotion ? 1 : 1.12)
            .overlay { Color(rgb: Palette.night).opacity(isLit || reduceMotion ? 0 : 0.85) }
            .onAppear { withAnimation(.easeOut(duration: 1.4)) { isLit = true } }
    }
}

/// Things that can be tapped give way a little under the finger.
struct PressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.spring(duration: 0.25, bounce: 0.4), value: configuration.isPressed)
    }
}

extension ButtonStyle where Self == PressStyle {
    static var press: PressStyle { PressStyle() }
}

/// The coloured top of a section, ending in the logo's edge.
private struct SectionHeader: ViewModifier {
    let section: AnoSection
    @Environment(\.palette) private var palette

    func body(content: Content) -> some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 20)
            .padding(.top, 10)
            .padding(.bottom, HingeShape.rise + 16)
            .foregroundStyle(section == .funds ? Color(rgb: palette.ink) : .white)
            .tint(section == .funds ? Color(rgb: palette.ink) : .white)
            .background { SectionArt(section: section).clipShape(HingeShape()).reachingTheTop(SectionArt.top(section, palette)) }
            .modifier(BarShadeSource())
    }
}

private struct BarRoomKey: EnvironmentKey { static let defaultValue: CGFloat = 0 }

extension EnvironmentValues {
    /// The height of the status bar and the navigation bar, under which a section's art goes on.
    var barRoom: CGFloat {
        get { self[BarRoomKey.self] }
        set { self[BarRoomKey.self] = newValue }
    }
}

/// How far the page has moved up under the bar: 0 at rest, 1 when the bar needs a ground of its own.
private struct BarShadeKey: PreferenceKey {
    // A page without art at its top needs the ground at once.
    static let defaultValue: CGFloat = 1
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = min(value, nextValue()) }
}

private struct BarShadeSource: ViewModifier {
    static let space = "section"

    func body(content: Content) -> some View {
        content.background {
            GeometryReader { area in
                let moved = -area.frame(in: .named(Self.space)).minY
                // In steps, so that scrolling does not redraw for every point.
                Color.clear.preference(key: BarShadeKey.self, value: (min(max(moved / 70, 0), 1) * 10).rounded() / 10)
            }
        }
    }
}

private struct ReachingTheTop: ViewModifier {
    let color: Color
    @Environment(\.barRoom) private var room

    func body(content: Content) -> some View {
        content
            // Pulling the page down stretches the art instead of showing a gap.
            .visualEffect { art, area in
                let pulled = max(0, -(area.bounds(of: .scrollView)?.minY ?? 0)), height = max(area.size.height, 1)
                return art.scaleEffect((height + pulled) / height, anchor: .bottom)
            }
            .background(alignment: .top) { color.frame(height: 900).offset(y: -899) }
            .padding(.top, -room)
    }
}

private struct SectionBar: ViewModifier {
    let section: AnoSection
    let title: String
    let detail: String?
    @Environment(\.palette) private var palette
    @State private var room: CGFloat = 97
    @State private var shade: CGFloat = 1

    /// Keeps the name readable without a bar: a dim shadow over the art, which becomes the section's own colour
    /// when the page moves up under it, and always ends softly.
    private var ground: some View {
        let atRest: Color = switch section {
        case .home, .faith: Color(rgb: Palette.night).opacity(0.88)
        case .cinema: Color(rgb: palette.cinema[2]).opacity(0.65)
        default: .clear
        }
        let moved = section == .cinema ? Color(rgb: palette.cinema[2]) : SectionArt.top(section, palette)
        return ZStack {
            LinearGradient(stops: [.init(color: atRest, location: 0), .init(color: atRest.opacity(0.8), location: 0.6), .init(color: atRest.opacity(0), location: 1)],
                           startPoint: .top, endPoint: .bottom)
            LinearGradient(stops: [.init(color: moved, location: 0), .init(color: moved.opacity(0.96), location: 0.72), .init(color: moved.opacity(0), location: 1)],
                           startPoint: .top, endPoint: .bottom)
                .opacity(shade)
        }
        .frame(height: room + 26)
        .offset(y: -room)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var width: CGFloat {
        let font = UIFont(name: "Unbounded-Bold", size: 20) ?? .boldSystemFont(ofSize: 20)
        let size = UIFontMetrics(forTextStyle: .headline).scaledFont(for: font, maximumPointSize: 25)
        return min(240, ceil((title as NSString).size(withAttributes: [.font: size]).width) + 4)
    }

    private var heading: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(title).font(.brand(detail == nil ? 20 : 18, relativeTo: .headline)).lineLimit(1).minimumScaleFactor(0.6)
            if let detail { Text(detail).font(.footnote.weight(.semibold)).lineLimit(1) }
        }
        .foregroundStyle(section == .funds ? Color(rgb: palette.ink) : .white)
        // Bars give their items too little room, so the width is measured.
        .frame(width: detail == nil ? width : 220, alignment: .leading)
        .padding(.leading, 4)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    func body(content: Content) -> some View {
        content
            .modifier(NoEdgeEffect())
            .environment(\.barRoom, room)
            .coordinateSpace(.named(BarShadeSource.space))
            .onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.top } action: { room = $0 }
            .onPreferenceChange(BarShadeKey.self) { shade = $0 }
            .overlay(alignment: .top) { ground }
            .navigationTitle(section == .home ? "AnoLife" : title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                // The name stands on the left; the system's place for it in the middle stays empty.
                ToolbarItem(placement: .principal) { Color.clear.frame(width: 1, height: 1).accessibilityHidden(true) }
                BarItem(placement: .topBarLeading) { heading }
            }
            // Clear but not hidden: only then does the colour scheme below reach the clock and the battery.
            .toolbarBackground(Color.clear, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbarColorScheme(section == .funds && !palette.hasDarkFunds ? .light : .dark, for: .navigationBar)
            .tint(palette.accent(section))
    }
}

/// iOS 26 blurs what lies under a bar. Here that is the art itself.
private struct NoEdgeEffect: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26, *) { content.scrollEdgeEffectHidden(true, for: .top) } else { content }
    }
}

private struct OptionalSectionBar: ViewModifier {
    let section: AnoSection
    let title: String?
    let detail: String?

    func body(content: Content) -> some View {
        if let title { content.sectionBar(section, title, detail: detail) } else { content }
    }
}

extension View {
    /// Lets the art behind a section's top go on under the bar, to the edge of the screen.
    func reachingTheTop(_ color: Color) -> some View { modifier(ReachingTheTop(color: color)) }
    /// For a header that paints its own art.
    func shadingTheBar() -> some View { modifier(BarShadeSource()) }
    func sectionHeader(_ section: AnoSection) -> some View { modifier(SectionHeader(section: section)) }
    /// The navigation bar in the section's colour, and its tint.
    func sectionBar(_ section: AnoSection, _ title: String, detail: String? = nil) -> some View {
        modifier(SectionBar(section: section, title: title, detail: detail))
    }
}

/// A section's first screen: the coloured top scrolls away with the content.
struct SectionPage<Header: View, Content: View>: View {
    let section: AnoSection
    /// Nil when the screen around it sets the bar.
    let title: String?
    var detail: String?
    @ViewBuilder var header: Header
    @ViewBuilder var content: Content
    @Environment(\.palette) private var palette

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                header.sectionHeader(section)
                VStack(alignment: .leading, spacing: 18) { content }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, Theme.Spacing.medium)
                    .padding(.top, 6)
                    .padding(.bottom, Theme.Spacing.large)
            }
        }
        .background(palette.page(section))
        .modifier(OptionalSectionBar(section: section, title: title, detail: detail))
    }
}

/// A heading with a card below it, for pages that scroll freely.
struct Panel<Content: View>: View {
    var title: String?
    var footer: String?
    @ViewBuilder var content: Content

    init(_ title: String? = nil, footer: String? = nil, @ViewBuilder content: () -> Content) {
        (self.title, self.footer) = (title, footer)
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let title { SectionTitle(title) }
            VStack(alignment: .leading, spacing: 14) { content }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(Theme.Spacing.medium)
                .background(Theme.card, in: RoundedRectangle(cornerRadius: Theme.cornerRadius))
            if let footer { Text(footer).font(.footnote).foregroundStyle(Color.secondary).padding(.horizontal, 4) }
        }
    }
}

struct SectionTitle: View {
    let text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text).font(.brand(17, relativeTo: .headline)).padding(.horizontal, 4).accessibilityAddTraits(.isHeader)
    }
}

/// A way into another screen, with an icon in the section's colour.
struct LinkTile<Destination: View>: View {
    let title: String
    let symbol: String
    var detail: String?
    @ViewBuilder var destination: Destination

    var body: some View {
        NavigationLink {
            destination
        } label: {
            HStack(spacing: 10) {
                Image(systemName: symbol).font(.title3).foregroundStyle(.tint).frame(width: 28).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text(title).font(.subheadline.weight(.semibold)).lineLimit(2).minimumScaleFactor(0.85).multilineTextAlignment(.leading)
                    if let detail { Text(detail).font(.caption).foregroundStyle(Color.secondary).lineLimit(1) }
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, minHeight: 56)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 16))
            .contentShape(Rectangle())
        }
        .buttonStyle(.press)
    }
}

struct TileGrid<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        // Not lazy: these are few, and VoiceOver should find them without scrolling.
        TileLayout { content }
    }
}

/// The most important button of a screen, in the section's colour.
struct BrandButtonStyle: ButtonStyle {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.bold))
            .foregroundStyle(colorScheme == .dark ? Color(rgb: Palette.navy) : .white)
            .padding(.horizontal, 20)
            .frame(minHeight: 44)
            .background(.tint, in: Capsule())
            .opacity(!isEnabled ? 0.4 : configuration.isPressed ? 0.7 : 1)
            .contentShape(Capsule())
    }
}

extension ButtonStyle where Self == BrandButtonStyle {
    static var brand: BrandButtonStyle { BrandButtonStyle() }
}

/// Lists and forms on the app's own page and card colours.
struct BrandList<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        List { Group { content }.listRowBackground(CardBackground()) }
            .scrollContentBackground(.hidden)
            .background(PageBackground())
    }
}

struct BrandForm<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        Form { Group { content }.listRowBackground(CardBackground()) }
            .scrollContentBackground(.hidden)
            .background(PageBackground())
    }
}

/// Puts views side by side and goes on below when a line is full.
struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(subviews, width: proposal.width ?? .infinity)
        return CGSize(width: proposal.width ?? rows.map(\.width).max() ?? 0, height: rows.last.map { $0.y + $0.height } ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for row in arrange(subviews, width: bounds.width) {
            var x = bounds.minX
            for (index, size) in row.items {
                subviews[index].place(at: CGPoint(x: x, y: bounds.minY + row.y), proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
        }
    }

    private struct Row {
        var y: CGFloat = 0, width: CGFloat = 0, height: CGFloat = 0
        var items: [(Int, CGSize)] = []
    }

    private func arrange(_ subviews: Subviews, width: CGFloat) -> [Row] {
        var rows = [Row()]
        for index in subviews.indices {
            var size = subviews[index].sizeThatFits(.unspecified)
            size.width = min(size.width, width)
            if !rows[rows.count - 1].items.isEmpty && rows[rows.count - 1].width + spacing + size.width > width {
                rows.append(Row(y: rows[rows.count - 1].y + rows[rows.count - 1].height + spacing))
            }
            let last = rows.count - 1
            rows[last].width += (rows[last].items.isEmpty ? 0 : spacing) + size.width
            rows[last].height = max(rows[last].height, size.height)
            rows[last].items.append((index, size))
        }
        return rows
    }
}

extension BrandList {
    init<Data: RandomAccessCollection, Row: View>(_ data: Data, @ViewBuilder row: @escaping (Data.Element) -> Row)
    where Data.Element: Identifiable, Content == ForEach<Data, Data.Element.ID, Row> {
        self.init { ForEach(data, content: row) }
    }

    init<Data: RandomAccessCollection, ID: Hashable, Row: View>(_ data: Data, id: KeyPath<Data.Element, ID>, @ViewBuilder row: @escaping (Data.Element) -> Row)
    where Content == ForEach<Data, ID, Row> {
        self.init { ForEach(data, id: id, content: row) }
    }
}

/// The sky of AnoDay: the sun on its path by day and the moon by night.
private struct DaySky: View {
    let room: CGFloat
    @Environment(\.palette) private var palette

    var body: some View {
        TimelineView(.everyMinute) { timeline in
            let parts = Calendar.current.dateComponents([.hour, .minute], from: timeline.date)
            let hour = Double(parts.hour ?? 12) + Double(parts.minute ?? 0) / 60, isNight = hour < 6 || hour >= 18
            let progress = isNight ? (hour >= 18 ? hour - 18 : hour + 6) / 12 : (hour - 6) / 12
            LinearGradient(stops: [.init(color: Color(rgb: palette.day[0]), location: 0.24), .init(color: Color(rgb: palette.day[1]), location: 0.78),
                                   .init(color: Color(rgb: palette.day[2]), location: 1)], startPoint: UnitPoint(x: 0.4, y: 0), endPoint: UnitPoint(x: 0.62, y: 1))
                .overlay {
                    GeometryReader { area in
                        let (w, h) = (area.size.width, area.size.height)
                        let (start, bend, end) = (CGPoint(x: -10, y: h * 0.6), CGPoint(x: w * 0.6, y: -h * 0.62), CGPoint(x: w + 10, y: h * 0.5))
                        Path { $0.move(to: start); $0.addQuadCurve(to: end, control: bend) }
                            .stroke(.white.opacity(0.45), style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [2, 8]))
                        // Only over the last part of the path, where it never covers the weekday.
                        let t = 0.79 + 0.08 * progress
                        let x = (1 - t) * (1 - t) * start.x + 2 * t * (1 - t) * bend.x + t * t * end.x
                        let y = (1 - t) * (1 - t) * start.y + 2 * t * (1 - t) * bend.y + t * t * end.y
                        Circle().fill(Color(rgb: 0xFFE9A8).opacity(0.28)).frame(width: 78, height: 78)
                            .overlay { Circle().fill(Color(rgb: 0xFFF3C4)).frame(width: isNight ? 40 : 50) }
                            .overlay { if isNight { Circle().fill(Color(rgb: 0xE3D9AE)).frame(width: 10).offset(x: 7, y: -6) } }
                            .position(x: x, y: max(y, 42))
                    }
                    .padding(.top, room)
                }
        }
    }
}

/// Equal columns, as many as fit, where each row is as tall as its tallest tile.
struct TileLayout: Layout {
    var minimum: CGFloat = 150
    var spacing: CGFloat = 10

    private func columns(_ width: CGFloat) -> Int { max(1, Int((width + spacing) / (minimum + spacing))) }

    private func heights(_ subviews: Subviews, width: CGFloat) -> (tile: CGFloat, rows: [CGFloat]) {
        let count = columns(width), tile = (width - spacing * CGFloat(count - 1)) / CGFloat(count)
        let rows = stride(from: 0, to: subviews.count, by: count).map { start in
            subviews[start..<min(start + count, subviews.count)].map { $0.sizeThatFits(ProposedViewSize(width: tile, height: nil)).height }.max() ?? 0
        }
        return (tile, rows)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.replacingUnspecifiedDimensions(by: CGSize(width: 340, height: 0)).width
        let rows = heights(subviews, width: width).rows
        return CGSize(width: width, height: rows.reduce(0, +) + spacing * CGFloat(max(0, rows.count - 1)))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let count = columns(bounds.width), (tile, rows) = heights(subviews, width: bounds.width)
        var y = bounds.minY
        for (row, height) in rows.enumerated() {
            for column in 0..<count where row * count + column < subviews.count {
                subviews[row * count + column].place(at: CGPoint(x: bounds.minX + CGFloat(column) * (tile + spacing), y: y),
                                                     proposal: ProposedViewSize(width: tile, height: height))
            }
            y += height + spacing
        }
    }
}

private struct IsInCinemaKey: EnvironmentKey { static let defaultValue = false }

extension EnvironmentValues {
    /// True on the screens inside AnoCinema, which are dark in light mode too.
    var isInCinema: Bool {
        get { self[IsInCinemaKey.self] }
        set { self[IsInCinemaKey.self] = newValue }
    }
}

/// Behind lists and pages.
struct PageBackground: View {
    @Environment(\.isInCinema) private var isInCinema
    @Environment(\.palette) private var palette

    // Also behind the bar at the bottom, where a white strip would show.
    var body: some View { (isInCinema ? Color(rgb: palette.cinema[2]) : Theme.page).ignoresSafeArea() }
}

/// Behind the rows of a list.
private struct CardBackground: View {
    @Environment(\.isInCinema) private var isInCinema

    var body: some View { isInCinema ? Color.white.opacity(0.1) : Theme.card }
}

private struct InCinema: ViewModifier {
    @Environment(\.palette) private var palette

    func body(content: Content) -> some View {
        content
            .brandBack(.cinema)
            .environment(\.isInCinema, true)
            .environment(\.colorScheme, .dark)
            .toolbarBackground(Color(rgb: palette.cinema[2]), for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbarColorScheme(.dark, for: .navigationBar)
    }
}

/// A sheet has bars of its own, which follow the app. So does its content.
private struct CinemaSheet: ViewModifier {
    func body(content: Content) -> some View {
        let window = UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.keyWindow }.first
        content
            .environment(\.isInCinema, false)
            .environment(\.colorScheme, window?.traitCollection.userInterfaceStyle == .dark ? .dark : .light)
    }
}

/// A sheet without forms, dark like AnoCinema itself.
private struct DarkCinemaSheet: ViewModifier {
    @Environment(\.palette) private var palette

    func body(content: Content) -> some View {
        content
            .foregroundStyle(.white)
            .tint(Theme.highlight)
            .environment(\.isInCinema, true)
            .environment(\.colorScheme, .dark)
            .presentationBackground(Color(rgb: palette.cinema[2]))
    }
}

extension View {
    func inCinema() -> some View { modifier(InCinema()) }
    func cinemaSheet() -> some View { modifier(CinemaSheet()) }
    func darkCinemaSheet() -> some View { modifier(DarkCinemaSheet()) }
}
