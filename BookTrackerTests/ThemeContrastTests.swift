import SwiftUI
import XCTest
@testable import BookTracker_iOS

/// Renk çiftlerinin WCAG karşıtlığını her iki görünümde hesaplar.
/// Xcode'un ekran denetimi yarı saydam çubukların altında kalan metinlerde yanıldığı için değerler doğrudan ölçülür.
final class ThemeContrastTests: XCTestCase {
    private func luminance(_ color: Color, _ style: UIUserInterfaceStyle) -> Double {
        var red: CGFloat = 0, green: CGFloat = 0, blue: CGFloat = 0, alpha: CGFloat = 0
        UIColor(color).resolvedColor(with: UITraitCollection(userInterfaceStyle: style))
            .getRed(&red, green: &green, blue: &blue, alpha: &alpha)
        let linear = [red, green, blue].map { value -> Double in
            let value = Double(value)
            return value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear[0] + 0.7152 * linear[1] + 0.0722 * linear[2]
    }

    private func contrast(_ first: Color, _ second: Color, _ style: UIUserInterfaceStyle) -> Double {
        let values = [luminance(first, style), luminance(second, style)].sorted()
        return (values[1] + 0.05) / (values[0] + 0.05)
    }

    private func assertContrast(_ pairs: [(String, Color, Color)], atLeast minimum: Double, line: UInt = #line) {
        for style in [UIUserInterfaceStyle.light, .dark] {
            for (name, foreground, background) in pairs {
                let value = contrast(foreground, background, style)
                XCTAssertGreaterThanOrEqual(value, minimum, "\(name), \(style == .dark ? "koyu" : "açık")", line: line)
            }
        }
    }

    func testTextIsReadableOnEverySurface() {
        var pairs: [(String, Color, Color)] = []
        let texts: [(String, Color)] = [
            ("birincil metin", Theme.textPrimary), ("ikincil metin", Theme.textSecondary), ("marka", Theme.primary),
            ("okunuyor", Theme.reading), ("okunacak", Theme.wantToRead), ("silme", Theme.destructive)
        ]
        for (name, color) in texts {
            pairs.append(("\(name) / kart", color, Theme.card))
            pairs.append(("\(name) / zemin", color, Theme.background))
        }
        pairs.append(("ikincil düğme", Theme.primary, Theme.fill))
        pairs.append(("birincil düğme", Theme.onPrimary, Theme.primary))
        pairs.append(("takvimde seçili gün", .white, Theme.calendarSelection))
        pairs.append(("nane düğme", Theme.onMint, Theme.mint))
        for (index, palette) in Theme.covers.enumerated() {
            pairs.append(("kapak \(index)", .white, palette.base))
        }
        for (index, hero) in Theme.heroColors.enumerated() {
            pairs.append(("öne çıkan kart \(index)", Theme.onHero, hero))
            pairs.append(("öne çıkan kart ikincil \(index)", Theme.onHeroSecondary, hero))
            pairs.append(("öne çıkan karttaki düğme \(index)", Theme.mint, hero))
        }
        assertContrast(pairs, atLeast: 4.5)
    }

    func testIconsAreDistinguishable() {
        assertContrast([("yıldız / kart", Theme.star, Theme.card), ("yıldız / zemin", Theme.star, Theme.background), ("takvim okları / kart", Theme.calendarSelection, Theme.card)], atLeast: 3)
    }
}
