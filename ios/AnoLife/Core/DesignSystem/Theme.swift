import SwiftUI
import UIKit

enum Theme {
    /// Text and buttons outside the sections. The sections set their own tint.
    static let accent = Color("AccentColor")
    /// The brand's orange, for icons, bars and charts. Too light for text on white.
    static let highlight = Color("BrandOrange")
    /// The brand's navy, behind the logo.
    static let navy = Color("LaunchBackground")
    /// Behind everything, and the cards on it. Dark mode is navy rather than black.
    static let page = dynamic(0xF6F5FC, Palette.night)
    static let card = dynamic(0xFFFFFF, 0x1B1552)

    enum Spacing {
        static let small: CGFloat = 8
        static let medium: CGFloat = 16
        static let large: CGFloat = 24
    }

    static let cornerRadius: CGFloat = 20

    private static func dynamic(_ light: UInt32, _ dark: UInt32) -> Color {
        Color(uiColor: UIColor { UIColor(rgb: $0.userInterfaceStyle == .dark ? dark : light) })
    }

    /// The titles of all screens in the brand's lettering.
    static func styleNavigationBars() {
        let bar = UINavigationBar.appearance()
        if let title = UIFont(name: "Unbounded-Bold", size: 16) { bar.titleTextAttributes = [.font: title] }
        if let large = UIFont(name: "Unbounded-Bold", size: 27) { bar.largeTitleTextAttributes = [.font: large] }
    }
}
