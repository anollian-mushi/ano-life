import SwiftUI
import UIKit
import XCTest
@testable import AnoLife

final class PaletteTests: XCTestCase {
    private func contrast(_ a: UInt32, _ b: UInt32) -> Double {
        func light(_ value: UInt32) -> Double {
            let parts = [16, 8, 0].map { shift -> Double in
                let part = Double((value >> UInt32(shift)) & 0xFF) / 255
                return part <= 0.04045 ? part / 12.92 : pow((part + 0.055) / 1.055, 2.4)
            }
            return 0.2126 * parts[0] + 0.7152 * parts[1] + 0.0722 * parts[2]
        }
        let (high, low) = (max(light(a), light(b)), min(light(a), light(b)))
        return (high + 0.05) / (low + 0.05)
    }

    func testEveryPaletteIsReadable() {
        XCTAssertEqual(Set(Palette.all.map(\.id)).count, Palette.all.count)
        for palette in Palette.all {
            XCTAssertEqual(palette.glass.count, 11, palette.name)
            for section in AnoSection.allCases {
                if !palette.isAlwaysDark {
                    XCTAssertGreaterThanOrEqual(contrast(palette.accentValue(section, isDark: false), 0xFFFFFF), 4.5, "\(palette.name) \(section), light")
                }
                XCTAssertGreaterThanOrEqual(contrast(palette.accentValue(section, isDark: true), 0x1B1552), 4.5, "\(palette.name) \(section), dark")
            }
            XCTAssertGreaterThanOrEqual(contrast(palette.ink, palette.funds[0]), 4.5, "\(palette.name), balance")
            // Large white lettering on the coloured tops.
            for color in palette.day.prefix(2) + palette.diary + palette.mind.prefix(1) + palette.cinema {
                XCTAssertGreaterThanOrEqual(contrast(color, 0xFFFFFF), 3, "\(palette.name), \(String(color, radix: 16))")
            }
        }
    }

    func testEveryPaletteHasAReadableDarkVersion() {
        for light in Palette.all {
            let dark = light.adapted(toDark: true)
            XCTAssertEqual(light.adapted(toDark: false), light)
            XCTAssertTrue(dark.hasDarkFunds, light.name)
            for color in dark.funds { XCTAssertGreaterThanOrEqual(contrast(dark.ink, color), 4.5, "\(light.name), balance in the dark") }
            for color in dark.day.prefix(2) + dark.diary + dark.mind.prefix(1) + dark.cinema {
                XCTAssertGreaterThanOrEqual(contrast(color, 0xFFFFFF), 4.5, "\(light.name) dark, \(String(color, radix: 16))")
            }
            for section in AnoSection.allCases {
                XCTAssertEqual(dark.accentValue(section, isDark: true), light.accentValue(section, isDark: true), "\(light.name) \(section)")
            }
        }
    }

    func testSectionsHaveDifferentColours() {
        for palette in Palette.all {
            XCTAssertEqual(Set(AnoSection.allCases.map { palette.accentValue($0, isDark: false) }).count, AnoSection.allCases.count, palette.name)
        }
    }

    func testEveryNameHasAWindowOfItsOwn() {
        XCTAssertEqual(RoseWindow.seed(""), 7)
        XCTAssertEqual(RoseWindow.seed("Neema"), RoseWindow.seed(" NEEMA "))
        XCTAssertNotEqual(RoseWindow.seed("Neema"), RoseWindow.seed("Juma"))
        XCTAssertNotEqual(RoseWindow.seed("Amos"), RoseWindow.seed("Soma"), "The order counts")
        XCTAssertGreaterThan(RoseWindow.seed(String(repeating: "Ż", count: 500)), 0)
    }

    func testUnknownPaletteFallsBack() {
        XCTAssertEqual(Palette.named(nil).id, "domino")
        XCTAssertEqual(Palette.named("from the future").id, "domino")
        XCTAssertEqual(Palette.lighter(0x000000, by: 1), 0xFFFFFF)
    }

    func testFontsAreInTheApp() {
        for name in ["Unbounded-Bold", "Unbounded-ExtraBold", "GrenzeGotisch-Medium"] {
            XCTAssertNotNil(UIFont(name: name, size: 20), name)
        }
    }
}
