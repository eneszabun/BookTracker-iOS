import SwiftUI

struct Theme {
    // Renkler
    static let primaryColor = Color(red: 0.1, green: 0.3, blue: 0.2) // Koyu Yeşil (Ana renk)
    static let secondaryColor = Color(red: 0.2, green: 0.5, blue: 0.3) // Açık Yeşil
    static let backgroundColor = Color(red: 0.1, green: 0.3, blue: 0.2) // Koyu Yeşil arka plan
    static let accentColor = Color(red: 0.118, green: 0.533, blue: 0.898) // Mavi (Accent/Buton)
    static let cardBackground = Color.white
    
    // Metin Renkleri
    static let textPrimary = Color(red: 1.0, green: 1.0, blue: 1.0) // Beyaz metin
    static let textSecondary = Color(red: 0.85, green: 0.85, blue: 0.85) // Açık Gri metin
    static let textTertiary = Color(red: 0.7, green: 0.7, blue: 0.7) // Orta Gri
    
    // Typography
    static func largeTitle() -> Font {
        return .system(size: 34, weight: .bold)
    }
    
    static func title() -> Font {
        return .system(size: 28, weight: .bold)
    }
    
    static func headline() -> Font {
        return .system(size: 17, weight: .semibold)
    }
    
    static func body() -> Font {
        return .system(size: 17, weight: .regular)
    }
    
    static func caption() -> Font {
        return .system(size: 12, weight: .regular)
    }
}
