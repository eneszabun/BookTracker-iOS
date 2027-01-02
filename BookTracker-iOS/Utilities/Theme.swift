import SwiftUI

/// Uygulama simgesinden türetilen renkler: koyu çam yeşili ve nane
enum Theme {
    // MARK: - Yüzeyler
    static let background = Color.dynamic(light: 0xF1F5F3, dark: 0x0E1412)
    static let card = Color.dynamic(light: 0xFFFFFF, dark: 0x1B2522)
    /// Kart içindeki ikincil alanlar (ilerleme zemini, etiket)
    static let fill = Color.dynamic(light: 0xE3EBE7, dark: 0x2C3935)
    static let separator = Color.dynamic(light: 0xDCE5E1, dark: 0x33413C)

    // MARK: - Marka
    static let primary = Color.dynamic(light: 0x0A5C50, dark: 0x8AD9BF)
    /// Takvimde seçili günün zemini; sistem üstüne hep beyaz yazar
    static let calendarSelection = Color.dynamic(light: 0x0A5C50, dark: 0x2A8069)
    static let onPrimary = Color.dynamic(light: 0xFFFFFF, dark: 0x06251E)
    /// Her iki görünümde de koyu kalan öne çıkan kart zemini
    static let heroColors = [Color.dynamic(light: 0x0D5A4E, dark: 0x1F4A42), Color.dynamic(light: 0x03302C, dark: 0x143530)]
    static let hero = LinearGradient(
        colors: heroColors,
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
    /// Görünümden etkilenmeyen simge renkleri: giriş ekranı ve profil resimleri
    static let brand = LinearGradient(
        colors: [Color(hex: 0x0D5A4E), Color(hex: 0x03302C)],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
    static let onHero = Color.white
    static let onHeroSecondary = Color(hex: 0xC4DDD5)
    static let mint = Color.dynamic(light: 0x5BE0B5, dark: 0x8AD9BF)
    static let onMint = Color(hex: 0x04231E)

    // MARK: - Metin
    static let textPrimary = Color.dynamic(light: 0x10211E, dark: 0xEEF3F1)
    static let textSecondary = Color.dynamic(light: 0x52645F, dark: 0xAEBDB8)

    // MARK: - Durumlar
    static let reading = Color.dynamic(light: 0xA65305, dark: 0xF2B56B)
    static let wantToRead = Color.dynamic(light: 0x5148B8, dark: 0xB9B4FF)
    static let read = primary
    static let star = Color.dynamic(light: 0xB87400, dark: 0xF7C35F)
    static let destructive = Color.dynamic(light: 0xB3261E, dark: 0xFF9A91)

    /// Kapağı olmayan kitapların sırt renkleri (zemin, süs)
    static let covers: [(base: Color, accent: Color)] = [
        (Color(hex: 0x0E4F47), Color(hex: 0x5BE0B5)),
        (Color(hex: 0x7A2E2E), Color(hex: 0xF2B8A0)),
        (Color(hex: 0x23395B), Color(hex: 0x8FC1E3)),
        (Color(hex: 0x5B3A73), Color(hex: 0xD9B8F0)),
        (Color(hex: 0x8A5A12), Color(hex: 0xFFD98A)),
        (Color(hex: 0x2F5D3A), Color(hex: 0xBEE3A8)),
        (Color(hex: 0x8C3B5E), Color(hex: 0xF7B9CF)),
        (Color(hex: 0x37474F), Color(hex: 0xB0C8D2))
    ]
}

extension Color {
    init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }

    static func dynamic(light: UInt32, dark: UInt32) -> Color {
        Color(UIColor { traits in
            UIColor(Color(hex: traits.userInterfaceStyle == .dark ? dark : light))
        })
    }
}

extension ReadingStatus {
    var title: String {
        switch self {
        case .reading: return "Okunuyor"
        case .read: return "Okundu"
        default: return "Okunacak"
        }
    }

    var systemImage: String {
        switch self {
        case .reading: return "book.fill"
        case .read: return "checkmark.circle.fill"
        default: return "bookmark.fill"
        }
    }

    var color: Color {
        switch self {
        case .reading: return Theme.reading
        case .read: return Theme.read
        default: return Theme.wantToRead
        }
    }
}
