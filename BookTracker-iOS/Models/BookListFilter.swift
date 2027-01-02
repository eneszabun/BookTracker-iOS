import Foundation

enum BookSortOption: String, CaseIterable, Identifiable {
    case relevance = "Önerilen"
    case newest = "Yeni yayınlar"
    case oldest = "Eski yayınlar"
    case recentlyAdded = "Son eklenen"
    case titleAZ = "Başlık (A–Z)"
    case ratingHigh = "En yüksek puan"

    var id: String { rawValue }
}

enum BookYearFilter: String, CaseIterable, Identifiable {
    case all = "Tüm yıllar"
    case last5 = "Son 5 yıl"
    case last10 = "Son 10 yıl"
    case last20 = "Son 20 yıl"

    var id: String { rawValue }

    var span: Int? {
        switch self {
        case .all: return nil
        case .last5: return 5
        case .last10: return 10
        case .last20: return 20
        }
    }
}

/// Kütüphane ve arama sonuçlarının ortak sıralama/filtre durumu
struct BookListFilter: Equatable {
    var sort: BookSortOption = .relevance
    var year: BookYearFilter = .all
    var author: String?
    var category: String?
    var tag: String?

    var isFiltering: Bool {
        year != .all || author != nil || category != nil || tag != nil
    }

    mutating func clearFilters() {
        year = .all
        author = nil
        category = nil
        tag = nil
    }

    func apply(to books: [BookClass], searchText: String = "", now: Date = Date()) -> [BookClass] {
        let currentYear = Calendar(identifier: .gregorian).component(.year, from: now)

        let filtered = books.filter { book in
            if let span = year.span {
                guard let published = book.publishedYear, published > currentYear - span else { return false }
            }
            if let author, !book.authors.contains(where: { Self.matches($0, author) }) { return false }
            if let category, !(book.categories ?? []).contains(where: { Self.matches($0, category) }) { return false }
            if let tag, !(book.tags ?? []).contains(where: { Self.matches($0, tag) }) { return false }
            return Self.matchesSearch(book, searchText: searchText)
        }
        return sorted(filtered)
    }

    private func sorted(_ books: [BookClass]) -> [BookClass] {
        switch sort {
        case .relevance:
            return books
        case .newest:
            return books.sorted { Self.isOrdered($0, $1, by: >) }
        case .oldest:
            return books.sorted { Self.isOrdered($0, $1, by: <) }
        case .recentlyAdded:
            return books.sorted { ($0.addedDate ?? .distantPast) > ($1.addedDate ?? .distantPast) }
        case .titleAZ:
            return books.sorted(by: Self.isTitleOrdered)
        case .ratingHigh:
            return books.sorted { lhs, rhs in
                let l = lhs.displayRating ?? 0, r = rhs.displayRating ?? 0
                return l == r ? Self.isTitleOrdered(lhs, rhs) : l > r
            }
        }
    }

    /// Yılı bilinmeyen kitaplar her iki yönde de sona kalır
    private static func isOrdered(_ lhs: BookClass, _ rhs: BookClass, by areInOrder: (Int, Int) -> Bool) -> Bool {
        switch (lhs.publishedYear, rhs.publishedYear) {
        case let (l?, r?): return l == r ? isTitleOrdered(lhs, rhs) : areInOrder(l, r)
        case (nil, nil): return isTitleOrdered(lhs, rhs)
        case (nil, _): return false
        case (_, nil): return true
        }
    }

    static func isTitleOrdered(_ lhs: BookClass, _ rhs: BookClass) -> Bool {
        lhs.title.compare(rhs.title, options: .caseInsensitive, range: nil, locale: turkish) == .orderedAscending
    }

    private static let turkish = Locale(identifier: "tr_TR")

    private static func matches(_ lhs: String, _ rhs: String) -> Bool {
        normalized(lhs) == normalized(rhs)
    }

    /// "İnsan", "INSAN" ve "insan" aynı sayılsın diye Türkçe i/ı ayrımı ve aksanlar yok sayılır
    static func normalized(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "ı", with: "i")
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "en_US_POSIX"))
    }

    private static func matchesSearch(_ book: BookClass, searchText: String) -> Bool {
        let tokens = normalized(searchText).split(whereSeparator: { $0.isWhitespace })
        guard !tokens.isEmpty else { return true }
        let haystack = normalized(([book.title] + book.authors + (book.tags ?? [])).joined(separator: " "))
        return tokens.allSatisfy { haystack.contains($0) }
    }

    /// Listede en sık geçen değerler (filtre menüsü için)
    static func topValues(_ values: [String], limit: Int = 12) -> [String] {
        var counts: [String: Int] = [:]
        var order: [String] = []
        for value in values {
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            if counts[trimmed] == nil { order.append(trimmed) }
            counts[trimmed, default: 0] += 1
        }
        let ranked = order.enumerated().sorted { lhs, rhs in
            let l = counts[lhs.element] ?? 0, r = counts[rhs.element] ?? 0
            return l == r ? lhs.offset < rhs.offset : l > r
        }
        return ranked.prefix(limit).map { $0.element }
    }
}

extension BookClass {
    /// Kullanıcının puanı varsa o, yoksa kaynağın ortalaması
    var displayRating: Double? {
        userRating.map(Double.init) ?? averageRating ?? ratingsAverage
    }
}
