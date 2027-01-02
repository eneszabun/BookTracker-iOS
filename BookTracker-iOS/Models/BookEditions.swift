import Foundation
import NaturalLanguage

/// Kaynaklar her baskıyı ayrı kitap sayar; burada aynı eserin baskıları tek kayıtta toplanır
extension BookClass {
    /// Alt başlıksız ad; baskı aramalarında kullanılır
    var mainTitle: String {
        title.components(separatedBy: ": ").first ?? title
    }

    /// İlk yazarın soyadı
    var authorSurname: String? {
        authors.first?.split(whereSeparator: \.isWhitespace).last.map(String.init)
    }

    /// Yalnızca genel ekler; "Dune: Butleryan Cihadı" gibi alt başlıklar ayrı kitaptır
    private static let editionMarkers =
        "( (roman|oyku(ler)?|hikaye(ler)?|siir(ler)?|a novel|tam metin|mini kitap|(film )?ozel baski(si)?|ciltli|karton kapak|cep boy|midi boy|annotated( edition)?|illustrated( edition)?))+$"

    private static func folded(_ text: String) -> String {
        BookListFilter.normalized(text.applyingTransform(.toLatin, reverse: false) ?? text)
            .replacingOccurrences(of: "[^\\p{L}\\p{N}]+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespaces)
    }

    private static let titleKeys = NSCache<NSString, NSString>()

    /// Ayraçtan sonra gelen yayınevi dizisi; rakam varsa birden çok kitaplık set olabilir
    private static let seriesMarker = "^[^0-9]*\\b(serisi|dizisi|klasikleri|klasikler|resimli)$"

    /// Aynı eserin baskılarında ortak ad. Hesabı pahalıdır, sonuç saklanır.
    var titleKey: String {
        let cacheKey = "\(title)\n\(authors.first ?? "")" as NSString
        if let key = Self.titleKeys.object(forKey: cacheKey) { return key as String }
        var name = title
        if let separator = title.range(of: ": | - | – ", options: [.regularExpression]) {
            let suffix = Self.folded(String(title[separator.upperBound...]))
            if authors.contains(where: { Self.folded($0) == suffix }) || suffix.range(of: Self.seriesMarker, options: .regularExpression) != nil {
                name = String(title[..<separator.lowerBound])
            }
        }
        let key = Self.folded(name).replacingOccurrences(of: Self.editionMarkers, with: "", options: .regularExpression)
        Self.titleKeys.setObject(key as NSString, forKey: cacheKey)
        return key
    }

    /// Soyadının ilk dört harfi: "Dostoyevski", "Dostoyevsky" ve "Dostoevskij" aynı yazardır
    private var authorKeys: Set<String> {
        Set(authors.compactMap { Self.folded($0).split(separator: " ").last.map { String($0.prefix(4)) } })
    }

    func isSameWork(as other: BookClass) -> Bool {
        guard titleKey == other.titleKey else { return false }
        let mine = authorKeys, theirs = other.authorKeys
        return mine.isEmpty || theirs.isEmpty || !mine.isDisjoint(with: theirs)
    }

    /// Kitabın kendisi ve birleştirilen diğer baskıları
    var allEditions: [BookClass] {
        var own = self
        own.otherEditions = nil
        return [own] + (otherEditions ?? [])
    }

    /// Baskıları birleştirir; her eser ilk görüldüğü sırada kalır.
    /// Yazarı bilinmeyen kayıt, yalnızca aynı adlı tek bir eser varsa ona katılır.
    static func mergingEditions(_ books: [BookClass], preferred: String) -> [BookClass] {
        var seen = Set<String>()
        let editions = books.flatMap { $0.allEditions }.filter { seen.insert($0.id).inserted }
        var groups: [[BookClass]] = []
        var authored: [String: [Int]] = [:]
        var authorless: [(key: String, index: Int)] = []

        for edition in editions {
            let key = edition.titleKey, authors = edition.authorKeys
            if authors.isEmpty {
                authorless.append((key, groups.count))
            } else if let index = authored[key]?.first(where: { groups[$0].contains { !$0.authorKeys.isDisjoint(with: authors) } }) {
                groups[index].append(edition)
                continue
            } else {
                authored[key, default: []].append(groups.count)
            }
            groups.append([edition])
        }
        for (key, index) in authorless {
            guard let matches = authored[key], matches.count == 1 else { continue }
            groups[matches[0]] += groups[index]
            groups[index] = []
        }
        return groups.filter { !$0.isEmpty }.map { representative(of: $0, preferred: preferred) }
    }

    /// Tercih edilen dildeki, kapağı, sayfa sayısı ve kendi dilinde açıklaması olan baskı öne çıkar; eksikleri diğerlerinden tamamlanır
    private static func representative(of editions: [BookClass], preferred: String) -> BookClass {
        guard editions.count > 1 else { return editions[0] }
        func hasForeignDescription(_ book: BookClass) -> Bool {
            languageCode(of: book.description).map { $0 != LanguagePreferenceManager.normalizedLanguageCode(book.language) } ?? false
        }
        func score(_ book: BookClass) -> Int {
            (LanguagePreferenceManager.normalizedLanguageCode(book.language) == preferred ? 8 : 0)
                + (book.displayImageURL != nil ? 4 : 0)
                + (book.pageCount ?? 0 > 0 ? 2 : 0)
                + (hasForeignDescription(book) ? 0 : 1)
        }
        let best = editions.map(score).max()
        var result = editions.first { score($0) == best } ?? editions[0]
        result.otherEditions = editions.filter { $0.id != result.id }
        // "Huzur: Modern Klasikler Dizisi" yerine eserin yalın adı
        if let plain = editions.filter({ $0.language == result.language && $0.titleKey == result.titleKey }).map(\.title).min(by: { $0.count < $1.count }) {
            result.title = plain
        }

        if result.displayImageURL == nil {
            result.imageLinks = editions.first { $0.displayImageURL != nil }?.imageLinks
        }
        let language = LanguagePreferenceManager.normalizedLanguageCode(result.language)
        if result.description.isEmpty || hasForeignDescription(result),
           let match = editions.first(where: { languageCode(of: $0.description) == language }) {
            result.description = match.description
        }
        return result
    }

    /// Metnin üç harfli dil kodu; kısa ya da belirsiz metinde nil
    static func languageCode(of text: String) -> String? {
        guard text.count >= 40 else { return nil }
        let recognizer = NLLanguageRecognizer()
        recognizer.processString(text)
        guard let (language, confidence) = recognizer.languageHypotheses(withMaximum: 1).first, confidence > 0.7 else { return nil }
        return LanguagePreferenceManager.normalizedLanguageCode(language.rawValue)
    }
}
