import SwiftUI

struct Theme {
    // Renkler (light/dark uyumlu)
    static let primaryColor = Color(red: 0.48, green: 0.56, blue: 0.42) // #7A8F6B
    static let secondaryColor = Color(red: 0.64, green: 0.69, blue: 0.55) // #A3B18A
    static let accentColor = Color(red: 0.64, green: 0.69, blue: 0.55)

    // Dolgu (background) üzerinde beyaz metin için koyu accent — açık sage accentColor
    // beyaz metinle WCAG AA'yı sağlamaz; rozet/dolu buton zeminlerinde bunu kullan.
    static let accentStrong = Color(red: 0.36, green: 0.43, blue: 0.31) // #5C6E4E
    static let onAccent = Color.white

    // Durum renkleri (okuma durumu rozet/butonları)
    static let readingColor = Color(red: 0.90, green: 0.49, blue: 0.13) // turuncu — okunuyor
    static let wantToReadColor = Color(red: 0.58, green: 0.44, blue: 0.86) // mor — okunacak
    static let destructiveColor = Color(red: 0.86, green: 0.24, blue: 0.24) // kırmızı — çıkış/silme
    
    static var backgroundColor: Color {
        .dynamic(
            light: Color(red: 0.953, green: 0.937, blue: 0.909), // #F3EFE8
            dark: Color(red: 0.11, green: 0.11, blue: 0.118) // #1C1C1E
        )
    }
    
    static var cardBackground: Color {
        .dynamic(
            light: .white,
            dark: Color(red: 0.173, green: 0.173, blue: 0.18) // #2C2C2E
        )
    }
    
    static var buttonBackground: Color {
        .dynamic(
            light: .white,
            dark: Color(red: 0.173, green: 0.173, blue: 0.18)
        )
    }
    
    static var buttonText: Color {
        .dynamic(
            light: Color(red: 0.18, green: 0.18, blue: 0.17), // #2E2E2C
            dark: Color(red: 0.902, green: 0.902, blue: 0.902) // #E6E6E6
        )
    }
    
    static var buttonBorder: Color {
        .dynamic(
            light: Color(red: 0.48, green: 0.56, blue: 0.42).opacity(0.22),
            dark: Color.white.opacity(0.08)
        )
    }
    
    // Metin Renkleri
    static var textPrimary: Color {
        .dynamic(
            light: Color(red: 0.18, green: 0.18, blue: 0.17),
            dark: Color(red: 0.902, green: 0.902, blue: 0.902)
        )
    }
    
    static var textSecondary: Color {
        .dynamic(
            light: Color(red: 0.45, green: 0.45, blue: 0.39),
            dark: Color(red: 0.557, green: 0.557, blue: 0.576) // #8E8E93
        )
    }
    
    static var textTertiary: Color {
        .dynamic(
            light: Color(red: 0.60, green: 0.60, blue: 0.55),
            dark: Color(red: 0.42, green: 0.42, blue: 0.44)
        )
    }
    
    // MARK: - Tipografi ölçeği
    // iOS metin rollerine yakın, ağırlığı çağrı yerinde override edilebilen ortak ölçek.
    // Mevcut .system(size:) kullanımları en yakın role taşınmalı; sabit punto gömme.
    static func largeTitle(_ weight: Font.Weight = .bold) -> Font {
        return .system(size: 34, weight: weight)
    }

    static func title(_ weight: Font.Weight = .bold) -> Font {
        return .system(size: 28, weight: weight)
    }

    static func title2(_ weight: Font.Weight = .bold) -> Font {
        return .system(size: 22, weight: weight)
    }

    static func title3(_ weight: Font.Weight = .semibold) -> Font {
        return .system(size: 20, weight: weight)
    }

    static func headline(_ weight: Font.Weight = .semibold) -> Font {
        return .system(size: 17, weight: weight)
    }

    static func body(_ weight: Font.Weight = .regular) -> Font {
        return .system(size: 17, weight: weight)
    }

    static func callout(_ weight: Font.Weight = .regular) -> Font {
        return .system(size: 16, weight: weight)
    }

    static func subheadline(_ weight: Font.Weight = .regular) -> Font {
        return .system(size: 15, weight: weight)
    }

    static func footnote(_ weight: Font.Weight = .regular) -> Font {
        return .system(size: 13, weight: weight)
    }

    static func caption(_ weight: Font.Weight = .regular) -> Font {
        return .system(size: 12, weight: weight)
    }

    static func caption2(_ weight: Font.Weight = .medium) -> Font {
        return .system(size: 11, weight: weight)
    }
}

private extension Color {
    static func dynamic(light: Color, dark: Color) -> Color {
        Color(UIColor { traitCollection in
            traitCollection.userInterfaceStyle == .dark ? UIColor(dark) : UIColor(light)
        })
    }
}
