import Foundation

enum ISBN {
    /// Market ürünlerinin barkodu da EAN-13'tür; kitaplarınki 978 ya da 979 ile başlar
    static func isValid(_ text: String) -> Bool {
        let digits = text.compactMap(\.wholeNumberValue)
        guard digits.count == 13, text.count == 13, text.hasPrefix("978") || text.hasPrefix("979") else { return false }
        return digits.enumerated().reduce(0) { $0 + $1.element * ($1.offset.isMultiple(of: 2) ? 1 : 3) }.isMultiple(of: 10)
    }

    /// Tire ve boşluk içerebilen ISBN-10 ya da ISBN-13; başka bir sorguysa nil
    static func normalized(_ query: String) -> String? {
        let compact = query.uppercased().filter { !$0.isWhitespace && $0 != "-" }
        // Yanlış yazılmış kontrol basamağı da ISBN aramasıdır; başlık araması yapılmaz
        return compact.range(of: "^([0-9]{9}[0-9X]|97[89][0-9]{10})$", options: .regularExpression) != nil ? compact : nil
    }
}
