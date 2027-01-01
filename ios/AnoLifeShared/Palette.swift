import SwiftUI
import UIKit

/// The parts of AnoLife that have a colour of their own.
enum AnoSection: String, CaseIterable, Sendable {
    case home, day, funds, mind, cinema, faith, diary
}

/// One set of colours. Every set gives each section a different colour.
struct Palette: Identifiable, Equatable, Sendable {
    let id: String
    let name: String
    let about: String
    /// Text on the AnoFunds header.
    var ink: UInt32
    let glass: [UInt32]
    let home: UInt32
    let faith: UInt32
    /// Ground, light band, dark band.
    var funds: [UInt32]
    /// Gradient top and bottom, page.
    var cinema: [UInt32]
    var day: [UInt32]
    var diary: [UInt32]
    /// Ground, light shape.
    var mind: [UInt32]
    let gold: UInt32
    var isAlwaysDark = false
    /// The version for dark mode.
    var isDeep = false

    static let night: UInt32 = 0x0D0930
    static let navy: UInt32 = 0x130E43

    static let all: [Palette] = [
        Palette(id: "domino", name: "Domino", about: "Your logo, calm and warm", ink: navy,
                glass: [0x23309A, 0x3A4FC4, 0x43329E, 0x8A2B52, 0xB4506F, 0xE5941F, 0xF0C066, 0x23706F, 0x4A9A93, 0x221A66, 0xC4672C],
                home: 0x2E2590, faith: 0x5A3AA8, funds: [0xE8992A, 0xF0B053, 0xD78717], cinema: [0xC4524A, 0x97233F, 0x210B1E],
                day: [0x2B4AA0, 0x5478C6, 0xEDB47C], diary: [0xCC6552, 0xB2436A, 0x6C3C9C], mind: [0x1E665F, 0x3F968C], gold: 0xE8A030),
        Palette(id: "cathedral", name: "Cathedral", about: "Full and bright", ink: navy,
                glass: [0x1B3FD6, 0x2F6BFF, 0x7A1FD1, 0xC4123F, 0xF0356B, 0xF7A51C, 0xFFD24A, 0x0C9A6B, 0x12C2A0, 0x3B1FA8, 0xE8491D],
                home: 0x2E2590, faith: 0x7A1FD1, funds: [0xF59B1B, 0xFFB545, 0xE07F0A], cinema: [0xF2523A, 0xD8113C, 0x3A0517],
                day: [0x1E50E6, 0x3F83EE, 0xFFC987], diary: [0xEE5F40, 0xDB2F68, 0x9324BD], mind: [0x067A68, 0x12C2A0], gold: 0xF7A51C),
        Palette(id: "zanzibar", name: "Zanzibar", about: "Sea, sand and coral", ink: 0x12324A,
                glass: [0x0F6FA8, 0x2BA3C9, 0x3C5FB8, 0xE0605E, 0xF58E7C, 0xF3B24C, 0xFBDD93, 0x0D8C84, 0x4CC7B8, 0x17458A, 0xEE7D4F],
                home: 0x0C6C9C, faith: 0x3C5FB8, funds: [0xF4BC5A, 0xF9D187, 0xE6A53A], cinema: [0xE36B4C, 0xBE4260, 0x26132F],
                day: [0x0A6C9A, 0x1F87AC, 0xF6C88E], diary: [0xD66B57, 0xBC4976, 0x5263BC], mind: [0x0B7A78, 0x46C2B2], gold: 0xF3B24C),
        Palette(id: "kilimanjaro", name: "Kilimanjaro", about: "Soft morning colours", ink: 0x232A4D,
                glass: [0x4A66A8, 0x7F9BD1, 0x6B5CA5, 0xA8577C, 0xCF8AA3, 0xE9A06B, 0xF6D3AE, 0x4E857F, 0x8DBDB3, 0x3B4377, 0xC97B62],
                home: 0x4A5A9C, faith: 0x6B5CA5, funds: [0xF0B48A, 0xF6CBAC, 0xE39E70], cinema: [0xBE6B80, 0x7F4A7E, 0x1A1730],
                day: [0x4562A4, 0x6A86C0, 0xEDBBA0], diary: [0xBC7466, 0x935C8A, 0x545390], mind: [0x477871, 0x8DBDB3], gold: 0xEBA873),
        Palette(id: "midnight", name: "Midnight", about: "Always dark, with gold", ink: 0xFFB02E,
                glass: [0x1C2F8F, 0x2C4DC4, 0x4B22A0, 0x7D1642, 0xB02A5B, 0xC97E16, 0xE8B04A, 0x0B5C50, 0x15897A, 0x1D1465, 0x9C3E19],
                home: 0x3A2FB5, faith: 0x4B22A0, funds: [0x17114A, 0x221A66, 0x0F0B36], cinema: [0x8E2536, 0x4F0E2C, 0x0E0510],
                day: [0x0C1650, 0x2F3492, 0xD07A48], diary: [0x6B2352, 0x42164F, 0x1A1147], mind: [0x07332F, 0x0F5A50], gold: 0xF5A524,
                isAlwaysDark: true),
    ]

    /// Unknown names, such as one from a newer version, become the first set.
    static func named(_ id: String?) -> Palette { all.first { $0.id == id } ?? all[0] }

    /// The set as it looks in light or dark mode. In the dark the coloured tops become deep, and the
    /// balance shines in the colour that was behind it.
    func adapted(toDark isDark: Bool) -> Palette {
        guard isDark && !isAlwaysDark && !isDeep else { return self }
        var deep = self
        deep.isDeep = true
        deep.ink = funds[0]
        // Navy in every set. The warm colours mixed with the night turned brown.
        deep.funds = [0x1C1558, 0x2A2078, 0x130E43]
        deep.day = zip(day, [0.55, 0.5, 0.3]).map { Self.mix($0, Self.night, $1) }
        deep.mind = mind.map { Self.mix($0, Self.night, 0.5) }
        deep.diary = diary.map { Self.mix($0, Self.night, 0.45) }
        deep.cinema = zip(cinema, [0.4, 0.45, 0.35]).map { Self.mix($0, Self.night, $1) }
        return deep
    }

    /// The balance is written in a light colour on a dark ground.
    var hasDarkFunds: Bool { isAlwaysDark || isDeep }

    /// Behind the section's content. A breath of its colour on AnoDiary and AnoMind.
    func page(_ section: AnoSection) -> Color {
        let set = Self.named(id)
        let light = switch section {
        case .diary: Self.lighter(set.diary[1], by: 0.94)
        case .mind: Self.lighter(set.mind[1], by: 0.91)
        default: UInt32(0xF6F5FC)
        }
        return Color(uiColor: UIColor { UIColor(rgb: $0.userInterfaceStyle == .dark ? Self.night : light) })
    }

    /// The section's colour for text, icons and buttons. Easy to read on a card in both modes.
    func accent(_ section: AnoSection) -> Color {
        Color(uiColor: UIColor { UIColor(rgb: accentValue(section, isDark: $0.userInterfaceStyle == .dark)) })
    }

    func accentValue(_ section: AnoSection, isDark: Bool) -> UInt32 {
        // Always from the original colours, which the dark version darkens.
        let set = Self.named(id)
        let base = switch section {
        case .home: set.home
        case .day: set.day[0]
        case .funds: set.ink
        case .mind: set.mind[0]
        case .cinema: set.cinema[1]
        case .faith: set.faith
        case .diary: set.diary[1]
        }
        guard isDark || isAlwaysDark else { return base }
        return section == .funds ? gold : Self.lighter(base, by: 0.55)
    }

    /// Mixed with white; 0 changes nothing and 1 is white.
    static func lighter(_ value: UInt32, by amount: Double) -> UInt32 { mix(value, 0xFFFFFF, amount) }

    static func mix(_ value: UInt32, _ other: UInt32, _ amount: Double) -> UInt32 {
        [16, 8, 0].reduce(0) { result, shift in
            let (a, b) = (Double((value >> UInt32(shift)) & 0xFF), Double((other >> UInt32(shift)) & 0xFF))
            return result | UInt32((a * (1 - amount) + b * amount).rounded()) << UInt32(shift)
        }
    }
}

extension UIColor {
    convenience init(rgb: UInt32) {
        self.init(red: CGFloat((rgb >> 16) & 0xFF) / 255, green: CGFloat((rgb >> 8) & 0xFF) / 255, blue: CGFloat(rgb & 0xFF) / 255, alpha: 1)
    }
}

extension Color {
    init(rgb: UInt32) { self.init(uiColor: UIColor(rgb: rgb)) }
}

private struct PaletteKey: EnvironmentKey { static let defaultValue = Palette.all[0] }

extension EnvironmentValues {
    var palette: Palette {
        get { self[PaletteKey.self] }
        set { self[PaletteKey.self] = newValue }
    }
}

extension Font {
    /// Headings and figures, close to the lettering of the AnoDomino logo. Grows with the text size.
    static func brand(_ size: CGFloat, relativeTo style: TextStyle = .body) -> Font {
        .custom(size >= 30 ? "Unbounded-ExtraBold" : "Unbounded-Bold", size: size, relativeTo: style)
    }

    /// Quotations: the system's serif, which stays clear in long sentences. Grows with the text size.
    static func quote(_ size: CGFloat, relativeTo style: UIFont.TextStyle = .title1) -> Font {
        let system = UIFont.systemFont(ofSize: size, weight: .medium)
        let serif = system.fontDescriptor.withDesign(.serif).map { UIFont(descriptor: $0, size: size) } ?? system
        return Font(UIFontMetrics(forTextStyle: style).scaledFont(for: serif))
    }

    /// Prayers and the diary's questions, after the logo's motto.
    static func motto(_ size: CGFloat, relativeTo style: TextStyle = .title) -> Font {
        .custom("GrenzeGotisch-Medium", size: size, relativeTo: style)
    }
}

/// A round church window: rings of coloured glass held by dark lead. The letters of the user's name decide which
/// panes change colour and where the jewels are, so everyone has a window of their own.
struct RoseWindow: View {
    let glass: [UInt32]
    var center = UnitPoint.center
    /// 1 gives the size of the drawing it was designed on, 390 points wide.
    var scale: CGFloat = 1
    var name = ""

    var body: some View {
        Canvas { context, size in
            let lead = GraphicsContext.Shading.color(Color(rgb: 0x0B0833))
            context.fill(Path(CGRect(origin: .zero, size: size)), with: lead)
            let middle = CGPoint(x: size.width * center.x, y: size.height * center.y)
            let reach = hypot(max(middle.x, size.width - middle.x), max(middle.y, size.height - middle.y))
            for piece in Self.pieces(for: name) where piece.inner * scale < reach {
                func point(_ radius: CGFloat, _ angle: CGFloat) -> CGPoint {
                    CGPoint(x: middle.x + radius * scale * cos(angle), y: middle.y + radius * scale * sin(angle))
                }
                let (a, b) = (piece.start, piece.end), m = (a + b) / 2, outer = piece.outer
                var path = Path()
                path.move(to: point(piece.inner, a))
                path.addLine(to: point(piece.inner, b))
                path.addLine(to: point(outer * 0.93, b))
                path.addQuadCurve(to: point(outer * 1.03, m), control: point(outer, (m + b) / 2))
                path.addQuadCurve(to: point(outer * 0.93, a), control: point(outer, (m + a) / 2))
                path.closeSubpath()
                context.fill(path, with: .color(Color(rgb: glass[piece.color % glass.count]).opacity(piece.opacity)))
                context.stroke(path, with: lead, lineWidth: max(0.8, 3 * scale))
                if let jewel = piece.jewel {
                    let spot = point((piece.inner + outer) / 2, m), radius = jewel * scale
                    let circle = Path(ellipseIn: CGRect(x: spot.x - radius, y: spot.y - radius, width: radius * 2, height: radius * 2))
                    context.fill(circle, with: .color(Color(rgb: 0xFFE9A8).opacity(0.75)))
                    context.stroke(circle, with: lead, lineWidth: 2 * scale)
                }
            }
            let sun = 12 * scale
            context.fill(Path(ellipseIn: CGRect(x: middle.x - sun, y: middle.y - sun, width: sun * 2, height: sun * 2)), with: .color(Color(rgb: 0xFFF3C4)))
        }
        .accessibilityHidden(true)
    }

    private struct Piece {
        var inner, outer, start, end: CGFloat
        var color: Int
        var opacity: Double
        var jewel: CGFloat?
    }

    /// The same letters always give the same number, whatever their case. No name gives 7.
    static func seed(_ name: String) -> Int {
        let letters = name.lowercased().filter(\.isLetter).unicodeScalars
        guard !letters.isEmpty else { return 7 }
        return letters.reduce(7) { ($0 * 31 + Int($1.value)) % 2_147_483_646 } + 1
    }

    private static let cache = NSCache<NSNumber, Pieces>()

    private final class Pieces {
        let list: [Piece]
        init(_ list: [Piece]) { self.list = list }
    }

    private static func pieces(for name: String) -> [Piece] {
        let seed = seed(name)
        if let known = cache.object(forKey: seed as NSNumber) { return known.list }
        let new = makePieces(seed)
        cache.setObject(Pieces(new), forKey: seed as NSNumber)
        return new
    }

    private static func makePieces(_ start: Int) -> [Piece] {
        var seed = start
        func random() -> Double {
            seed = seed * 16_807 % 2_147_483_647
            return Double(seed) / 2_147_483_647
        }
        let rings: [CGFloat] = [0, 34, 78, 128, 186, 252, 330, 420, 540, 680]
        // The colours each ring repeats, from the middle outwards.
        let patterns = [[6, 5], [3, 4], [1, 0], [5, 2, 3], [7, 8], [6, 0, 9], [2, 3, 0, 1], [3, 0, 1, 2], [0, 1, 2, 3]]
        var pieces: [Piece] = []
        for ring in patterns.indices.reversed() {
            let count = ring == 0 ? 8 : ring < 3 ? 16 : ring < 5 ? 24 : 32, step = 2 * CGFloat.pi / CGFloat(count)
            for index in 0..<count {
                let start = CGFloat(index) * step + (ring.isMultiple(of: 2) ? 0 : step / 2)
                let isOdd = random() < 0.2, other = Int(random() * 11)
                pieces.append(Piece(inner: rings[ring], outer: rings[ring + 1], start: start, end: start + step,
                                    color: isOdd ? other : patterns[ring][index % patterns[ring].count],
                                    opacity: 0.78 + random() * 0.22, jewel: ring > 2 && random() > 0.45 ? 3 + random() * 5 : nil))
            }
        }
        return pieces
    }
}
