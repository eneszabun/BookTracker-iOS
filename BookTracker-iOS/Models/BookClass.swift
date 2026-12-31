import Foundation

// MARK: - Okuma Durumu
enum ReadingStatus: String, Codable, CaseIterable {
    case wantToRead = "wantToRead"       // Okunacak
    case reading = "reading"             // Şu an okunuyor
    case read = "read"                   // Okundu
}

// MARK: - Okuma Günlüğü Girişi
struct ReadingEntry: Codable, Identifiable, Equatable {
    let id: String
    let date: Date
    let pagesRead: Int
    let note: String?
    
    init(id: String = UUID().uuidString, date: Date = Date(), pagesRead: Int, note: String? = nil) {
        self.id = id
        self.date = date
        self.pagesRead = pagesRead
        self.note = note
    }
}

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
    var userRating: Int?
    var userReview: String?
    
    // Madde 13: Ek alanlar
    let ratingsAverage: Double?
    let firstPublishYear: Int?
    let editionCount: Int?
    
    // Madde 11: Yazar key (Authors API için)
    let authorKey: String?
    
    // Okuma İlerlemesi Alanları
    var readingStatus: ReadingStatus?
    var currentPage: Int?
    var readDate: Date?                    // Okuma tamamlanma tarihi (ay/yıl için)
    var startedReadingDate: Date?          // Okumaya başlama tarihi
    var readingEntries: [ReadingEntry]?    // Okuma günlüğü
    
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
        case userRating
        case userReview
        case ratingsAverage
        case firstPublishYear
        case editionCount
        case authorKey
        case readingStatus
        case currentPage
        case readDate
        case startedReadingDate
        case readingEntries
    }
}

extension BookClass {
    static func == (lhs: BookClass, rhs: BookClass) -> Bool {
        lhs.id == rhs.id
    }
}

extension BookClass {
    func updatingUserMeta(userRating: Int?, userReview: String?) -> BookClass {
        var copy = self
        copy.userRating = userRating
        copy.userReview = userReview
        return copy
    }
    
    /// Okuma ilerlemesi güncelleme
    func updatingReadingProgress(
        status: ReadingStatus? = nil,
        currentPage: Int? = nil,
        readDate: Date? = nil,
        startedReadingDate: Date? = nil,
        readingEntries: [ReadingEntry]? = nil
    ) -> BookClass {
        var copy = self
        if let status { copy.readingStatus = status }
        if let currentPage { copy.currentPage = currentPage }
        if let readDate { copy.readDate = readDate }
        if let startedReadingDate { copy.startedReadingDate = startedReadingDate }
        if let readingEntries { copy.readingEntries = readingEntries }
        return copy
    }
    
    /// Okuma günlüğüne yeni giriş ekle
    func addingReadingEntry(_ entry: ReadingEntry) -> BookClass {
        var copy = self
        var entries = copy.readingEntries ?? []
        entries.append(entry)
        copy.readingEntries = entries
        
        // Toplam okunan sayfayı hesapla
        let totalPagesRead = entries.reduce(0) { $0 + $1.pagesRead }
        copy.currentPage = totalPagesRead
        
        return copy
    }
    
    /// Yeni bir okumayı sıfırdan başlatır; önceki okumanın günlüğü ve bitiş tarihi taşınmaz
    func startingReading(at date: Date) -> BookClass {
        var copy = self
        copy.readingStatus = .reading
        copy.startedReadingDate = date
        copy.currentPage = 0
        copy.readDate = nil
        copy.readingEntries = nil
        return copy
    }

    /// Okumayı bitirir. Kitap daha önce de okunduysa eski günlük girişleri korunur,
    /// puan ve yorum için "Okundu" kaydı esas alınır.
    func finishingReading(at date: Date, previousRead: BookClass?) -> BookClass {
        var copy = self
        copy.readingStatus = .read
        copy.readDate = date
        copy.currentPage = pageCount ?? currentPage

        if let previousRead {
            let entries = readingEntries ?? []
            let entryIds = Set(entries.map { $0.id })
            let olderEntries = (previousRead.readingEntries ?? []).filter { !entryIds.contains($0.id) }
            copy.readingEntries = olderEntries + entries
            copy.userRating = previousRead.userRating
            copy.userReview = previousRead.userReview
        }
        return copy
    }

    /// Okuma ilerleme yüzdesi
    var readingProgressPercentage: Double {
        guard let total = pageCount, total > 0, let current = currentPage else { return 0 }
        return min(Double(current) / Double(total) * 100, 100)
    }
    
    /// Kalan sayfa sayısı
    var remainingPages: Int? {
        guard let total = pageCount, let current = currentPage else { return nil }
        return max(total - current, 0)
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
