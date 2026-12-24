import SwiftUI
import UIKit

/// The bar at the bottom. Drawn here, because the system's own cannot fill the chosen tab with the section's colour.
struct BrandTabBar: View {
    @Binding var selection: AppTab
    @Environment(\.palette) private var palette
    @Environment(\.colorScheme) private var colorScheme
    @Namespace private var space

    var body: some View {
        let isDark = colorScheme == .dark || selection == .entertainment
        HStack(spacing: 0) {
            ForEach(AppTab.allCases, id: \.self) { tab in
                let isOn = tab == selection
                Button { selection = tab } label: {
                    VStack(spacing: 3) {
                        Image(systemName: tab.symbol).font(.system(size: 19, weight: .medium)).frame(height: 23)
                        Text(tab.title).font(.system(size: 10, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.8)
                    }
                    .foregroundStyle(isOn ? Color(rgb: pill.text) : isDark ? Color(rgb: 0xCFCBEF) : Color(rgb: 0x4B4770))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background { if isOn { Capsule().fill(Color(rgb: pill.ground)).matchedGeometryEffect(id: "pill", in: space) } }
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("tab-\(tab.title)")
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
        .padding(5)
        .frame(height: 62)
        .background {
            Capsule().fill(.ultraThinMaterial).environment(\.colorScheme, isDark ? .dark : .light)
                .overlay { Capsule().fill(ground(isDark).opacity(0.78)) }
                .shadow(color: Color(rgb: Palette.navy).opacity(0.22), radius: 12, y: 5)
        }
        .frame(maxWidth: 520)
        .padding(.horizontal, 16)
        .animation(.snappy(duration: 0.25), value: selection)
        .sensoryFeedback(.selection, trigger: selection)
    }

    private func ground(_ isDark: Bool) -> Color {
        if selection == .entertainment { return Color(rgb: Palette.mix(palette.cinema[1], 0x000000, 0.45)) }
        return isDark ? Color(rgb: 0x1E1760) : .white
    }

    private var pill: (ground: UInt32, text: UInt32) {
        if selection == .money && palette.hasDarkFunds { return (palette.gold, Palette.navy) }
        if palette.isAlwaysDark { return (0x5145D6, 0xFFFFFF) }
        return (palette.accentValue(selection.section, isDark: false), 0xFFFFFF)
    }
}

/// True while the keyboard is on screen, when the bar makes room for it.
@MainActor
final class KeyboardWatcher: ObservableObject {
    @Published private(set) var isShown = false
    private var tokens: [NSObjectProtocol] = []

    init() {
        for (name, value) in [(UIResponder.keyboardWillShowNotification, true), (UIResponder.keyboardWillHideNotification, false)] {
            tokens.append(NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.isShown = value }
            })
        }
    }
}

/// Room for the bar on every screen of a tab, also on those opened later. SwiftUI's own `safeAreaInset`
/// around a NavigationStack does not reach the screens inside it.
struct TabBarRoom: UIViewControllerRepresentable {
    let height: CGFloat
    /// A cinema is dark, on all of its screens.
    let isAlwaysDark: Bool

    func makeUIViewController(context: Context) -> Finder { Finder() }

    func updateUIViewController(_ finder: Finder, context: Context) {
        finder.height = height
        finder.isAlwaysDark = isAlwaysDark
        finder.apply()
    }

    final class Finder: UIViewController {
        var height: CGFloat = 0
        var isAlwaysDark = false

        override func viewDidLoad() {
            super.viewDidLoad()
            view.isUserInteractionEnabled = false
            view.backgroundColor = .clear
        }

        override func didMove(toParent parent: UIViewController?) {
            super.didMove(toParent: parent)
            apply()
        }

        override func viewIsAppearing(_ animated: Bool) {
            super.viewIsAppearing(animated)
            apply()
        }

        func apply() {
            guard let navigation = navigationController else { return }
            if navigation.additionalSafeAreaInsets.bottom != height { navigation.additionalSafeAreaInsets.bottom = height }
            let style: UIUserInterfaceStyle = isAlwaysDark ? .dark : .unspecified
            if navigation.overrideUserInterfaceStyle != style { navigation.overrideUserInterfaceStyle = style }
        }
    }
}
