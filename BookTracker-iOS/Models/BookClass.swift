import Foundation

struct BookClass: Identifiable, Codable, Equatable {
    let id: String
    let title: String
    let authors: [String]
    let description: String
    let imageLinks: ImageLinks?
    let averageRating: Double?
    let language: String
    let publishedDate: String
    let publisher: String?
    let categories: [String]?
    let pageCount: Int?
    let isbn: String?
    let industryIdentifiers: [IndustryIdentifier]?
    
    enum CodingKeys: String, CodingKey {
        case id
        case title
        case authors
        case description
        case imageLinks
        case averageRating
        case language
        case publishedDate
        case publisher
        case categories
        case pageCount
        case isbn
        case industryIdentifiers
    }
}

extension BookClass {
    static func == (lhs: BookClass, rhs: BookClass) -> Bool {
        lhs.id == rhs.id
    }
}

struct ImageLinks: Codable {
    let smallThumbnail: String?
    let thumbnail: String?
    
    enum CodingKeys: String, CodingKey {
        case smallThumbnail
        case thumbnail
    }
}

struct IndustryIdentifier: Codable {
    let type: String
    let identifier: String
}

extension BookClass {
    var displayImageURL: URL? {
        // Google Books bazen http döner, ATS için https'e yükselt
        if let thumbnail = imageLinks?.thumbnail {
            return URL(string: thumbnail.replacingOccurrences(of: "http://", with: "https://"))
        }
        if let smallThumbnail = imageLinks?.smallThumbnail {
            return URL(string: smallThumbnail.replacingOccurrences(of: "http://", with: "https://"))
        }
        return nil
    }
    
    var publishedYear: Int? {
        let trimmed = publishedDate.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        return Int(trimmed.prefix(4))
    }
    
    var publishedYearText: String? {
        guard let year = publishedYear else { return nil }
        return String(year)
    }
    
    /// Firestore doküman id'si olarak kullanılacak güvenli sürüm ("/" gibi ayrıştırıcı karakterler temizlenir)
    var firestoreId: String {
        id.replacingOccurrences(of: "/", with: "_")
    }
    
    var workKey: String? {
        guard id.contains("OL") else { return nil }
        if id.hasPrefix("/works/") || id.hasPrefix("works/") {
            return id
        }
        return "/works/\(id)"
    }
}
