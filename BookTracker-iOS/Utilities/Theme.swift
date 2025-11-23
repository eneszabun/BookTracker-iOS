import SwiftUI

struct Theme {
    // Renkler
    static let primaryColor = Color(red: 0.1, green: 0.2, blue: 0.4) // Koyu Mavi
    static let secondaryColor = Color(red: 1.0, green: 0.6, blue: 0.2) // Turuncu
    static let backgroundColor = Color(red: 0.1, green: 0.3, blue: 0.2) // Koyu Yeşil
    static let accentColor = Color(red: 1.0, green: 0.4, blue: 0.1) // Koyu Turuncu
    static let cardBackground = Color.white
    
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
