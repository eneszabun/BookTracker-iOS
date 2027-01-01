import Foundation

struct LanguageOption: Identifiable {
    let code2: String
    let code3: String
    let label: String
    
    var id: String { code2 }
}

final class LanguagePreferenceManager {
    static let shared = LanguagePreferenceManager()
    
    private let key = "preferred_language_code2"
    private let defaults = UserDefaults.standard
    
    private init() {}
    
    var preferredLanguage2: String {
        get {
            if let stored = defaults.string(forKey: key)?.lowercased(), !stored.isEmpty {
                return stored
            }
            return Self.systemLanguageCode()
        }
        set {
            defaults.set(newValue.lowercased(), forKey: key)
        }
    }
    
    var preferredLanguage3: String {
        Self.language2To3(preferredLanguage2).lowercased()
    }
    
    var availableLanguageOptions: [LanguageOption] {
        let baseCodes = Set(Self.languageMap.keys)
        let additional: Set<String> = [preferredLanguage2, "en"]
        let merged = baseCodes.union(additional)
        
        return merged.sorted().map { code in
            let label = Self.displayName(for: code)
            return LanguageOption(code2: code, code3: Self.language2To3(code), label: label)
        }
    }
    
    func resetToSystemLanguage() {
        defaults.removeObject(forKey: key)
    }
    
    // MARK: - Helpers
    static func language2To3(_ code: String) -> String {
        let lower = code.lowercased()
        return languageMap[lower] ?? lower
    }

    /// Karşılaştırma için dil kodunu 3 harfli forma normalize eder (2 harfliyse haritadan çevirir, değilse olduğu gibi kullanılır)
    static func normalizedLanguageCode(_ code: String) -> String {
        // "pt-BR" gibi bölge eki dili değiştirmez
        let lower = code.trimmingCharacters(in: .whitespacesAndNewlines).lowercased().components(separatedBy: "-")[0]
        guard lower.count == 2 else { return lower }
        return language2To3(lower)
    }
    
    static func displayName(for code: String) -> String {
        let locale = Locale(identifier: "tr_TR")
        let name = locale.localizedString(forLanguageCode: code) ?? code
        return name.capitalized(with: locale)
    }
    
    /// Uygulama yalnızca Türkçe olduğu için `Locale.current` hep Türkçe döner; cihaz tercihi okunur
    static func systemLanguageCode() -> String {
        let code = Locale.preferredLanguages.first?.split(separator: "-").first.map(String.init)
        return code?.lowercased() ?? "tr"
    }
    
    private static let languageMap: [String: String] = [
        "en": "eng",
        "tr": "tur",
        "es": "spa",
        "fr": "fre",
        "de": "ger",
        "it": "ita",
        "pt": "por",
        "ru": "rus",
        "ar": "ara",
        "zh": "chi",
        "ja": "jpn",
        "ko": "kor",
        "nl": "dut",
        "sv": "swe",
        "no": "nor",
        "da": "dan",
        "fi": "fin",
        "pl": "pol"
    ]
}
