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

struct BookClass: Identifiable, Codable, Hashable {
    let id: String
    let title: String
    var authors: [String]
    var description: String
    var imageLinks: ImageLinks?
    let averageRating: Double?
    let language: String
    let publishedDate: String
    let publisher: String?
    let categories: [String]?
    var pageCount: Int?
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
    
    /// Open Library sonuçlarında `id` baskıya ait olabilir; detaylar eser (work) üzerinden çekilir
    var openLibraryWorkKey: String? = nil

    /// Arama sonucunda birleştirilen diğer baskılar; kaydedilmez
    var otherEditions: [BookClass]? = nil
    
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
        case openLibraryWorkKey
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

    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
}

extension BookClass {
    func updatingUserMeta(userRating: Int?, userReview: String?) -> BookClass {
        var copy = self
        copy.userRating = userRating
        copy.userReview = userReview
        return copy
    }
    
    func withAuthors(_ authors: [String]) -> BookClass {
        var copy = self
        copy.authors = authors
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
    
    /// Hatalı girilen bir günlük kaydını siler; ilerleme kalan girişlerden yeniden hesaplanır
    func removingReadingEntry(id entryId: String) -> BookClass {
        var copy = self
        let entries = (readingEntries ?? []).filter { $0.id != entryId }
        copy.readingEntries = entries
        copy.currentPage = entries.reduce(0) { $0 + $1.pagesRead }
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
        guard let raw = imageLinks?.thumbnail ?? imageLinks?.smallThumbnail else { return nil }
        // Google Books bazen http döner, ATS için https'e yükselt; kıvrık köşe efektini kaldır
        let cleaned = raw
            .replacingOccurrences(of: "http://", with: "https://")
            .replacingOccurrences(of: "&edge=curl", with: "")
        return URL(string: cleaned)
    }

    /// Detay ekranı için büyük kapak. Google'ın `zoom=2/3` boyutları pek çok kitapta
    /// "görsel yok" resmi döndürdüğünden yalnızca Open Library kapakları büyütülür.
    var largeImageURL: URL? {
        guard let url = displayImageURL else { return nil }
        guard url.host == "covers.openlibrary.org" else { return url }
        let large = url.absoluteString
            .replacingOccurrences(of: "-S.jpg", with: "-L.jpg")
            .replacingOccurrences(of: "-M.jpg", with: "-L.jpg")
        return URL(string: large)
    }

    var publishedYear: Int? {
        let pattern = "(?<![0-9])(1[0-9]{3}|20[0-9]{2})(?![0-9])"
        if let range = publishedDate.range(of: pattern, options: .regularExpression) {
            return Int(publishedDate[range])
        }
        return firstPublishYear
    }

    /// "2024-03-10" ve "2024-03" → "Mart 2024"; yalnızca yıl biliniyorsa yıl; tanınmayan biçim olduğu gibi
    var publishedDateText: String? {
        let raw = publishedDate.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty else { return firstPublishYear.map { String($0) } }

        let parts = raw.split(separator: "-").map(String.init)
        guard parts.count >= 2, parts[0].count == 4, Int(parts[0]) != nil,
              let month = Int(parts[1]), (1...12).contains(month) else { return raw }
        return "\(Self.monthNames[month - 1]) \(parts[0])"
    }

    static let monthNames = [
        "Ocak", "Şubat", "Mart", "Nisan", "Mayıs", "Haziran",
        "Temmuz", "Ağustos", "Eylül", "Ekim", "Kasım", "Aralık"
    ]

    var authorText: String {
        let names = authors
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        return names.isEmpty ? "Bilinmeyen yazar" : names.joined(separator: ", ")
    }

    /// Open Library açıklamalarındaki kaynakça ekini ve HTML etiketlerini temizler
    static func cleanedDescription(_ text: String) -> String {
        var result = text
        if let range = result.range(of: "-----") {
            let head = result[..<range.lowerBound].trimmingCharacters(in: .whitespacesAndNewlines)
            if !head.isEmpty { result = head }
        }
        result = result
            .replacingOccurrences(of: "<br\\s*/?>|</p>", with: "\n", options: [.regularExpression, .caseInsensitive])
            .replacingOccurrences(of: "</?[a-zA-Z][^>]*>", with: "", options: .regularExpression)
        for (entity, character) in [("&quot;", "\""), ("&#39;", "'"), ("&nbsp;", " "), ("&lt;", "<"), ("&gt;", ">"), ("&amp;", "&")] {
            result = result.replacingOccurrences(of: entity, with: character)
        }
        return result.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Firestore doküman id'si olarak kullanılacak güvenli sürüm ("/" gibi ayrıştırıcı karakterler temizlenir)
    var firestoreId: String {
        id.replacingOccurrences(of: "/", with: "_")
    }

    /// Google Books kimlikleri de "OL" harflerini içerebilir; bu yüzden biçimin tamamına bakılır
    var isFromOpenLibrary: Bool {
        id.range(of: "^/?((works|books)/)?OL[0-9]+[WM]$", options: .regularExpression) != nil
    }

    /// Kapağı olmayan kitaplar için her açılışta aynı kalan renk sırası
    func paletteIndex(count: Int) -> Int {
        guard count > 0 else { return 0 }
        let sum = title.unicodeScalars.reduce(0) { ($0 &* 31 &+ Int($1.value)) & 0xFFFFFF }
        return sum % count
    }
}
