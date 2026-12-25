import SwiftUI
import UIKit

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
            // On glass and posters the circle is dark, or the icon would be lost.
            .background([.home, .faith, .cinema].contains(section) ? Color(rgb: Palette.night).opacity(0.45) : .clear, in: Circle())
            .background(color.opacity(0.15), in: Circle())
            .contentShape(Circle())
    }
}

/// The way back from a section that was opened from another one, in the same style as its other buttons.
private struct BrandBack: ViewModifier {
    let section: AnoSection
    @Environment(\.dismiss) private var dismiss

    func body(content: Content) -> some View {
        content
            .navigationBarBackButtonHidden()
            .toolbar {
                BarItem(placement: .topBarLeading) { Button { dismiss() } label: { BarIcon("Back", "chevron.left", section) } }
            }
            .background(SwipeBack())
    }
}

/// Hiding the system's button also stops the swipe from the edge. This brings the swipe back.
private struct SwipeBack: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> Finder { Finder() }
    func updateUIViewController(_ controller: Finder, context: Context) {}

    final class Finder: UIViewController, UIGestureRecognizerDelegate {
        private weak var previous: UIGestureRecognizerDelegate?
        private weak var gesture: UIGestureRecognizer?

        override func viewDidLoad() {
            super.viewDidLoad()
            view.isUserInteractionEnabled = false
            view.backgroundColor = .clear
        }

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            guard let gesture = navigationController?.interactivePopGestureRecognizer, gesture.delegate !== self else { return }
            (previous, self.gesture) = (gesture.delegate, gesture)
            gesture.delegate = self
            gesture.isEnabled = true
        }

        override func viewWillDisappear(_ animated: Bool) {
            super.viewWillDisappear(animated)
            if gesture?.delegate === self { gesture?.delegate = previous }
        }

        // Swiping on the first screen would freeze the navigation.
        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            (navigationController?.viewControllers.count ?? 0) > 1
        }
    }
}

extension View {
    @ViewBuilder
    func brandBack(_ section: AnoSection, isShown: Bool = true) -> some View {
        if isShown { modifier(BrandBack(section: section)) } else { self }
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
        // Without the button style, a menu loses the circle of its icon.
        ToolbarItem(placement: placement) { content.menuStyle(.button).buttonStyle(.plain) }
    }
}
