import SwiftUI

enum Theme {
    /// Text and buttons: navy in light mode, orange in dark mode. Both are easy to read.
    static let accent = Color("AccentColor")
    /// The brand's orange, for icons, bars and charts. Too light for text on white.
    static let highlight = Color("BrandOrange")
    /// The brand's navy, behind the logo.
    static let navy = Color("LaunchBackground")

    enum Spacing {
        static let small: CGFloat = 8
        static let medium: CGFloat = 16
        static let large: CGFloat = 24
    }

    static let cornerRadius: CGFloat = 16
}
