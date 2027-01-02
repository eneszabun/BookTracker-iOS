import Foundation

// MARK: - Okuma Durumu
enum ReadingStatus: String, Codable, CaseIterable {
    case wantToRead = "wantToRead"       // Okunacak
    case reading = "reading"             // Şu an okunuyor
    case read = "read"                   // Okundu
    case abandoned = "abandoned"         // Yarım bırakıldı
}

/// İlerlemenin ölçüldüğü birim; sesli kitaplar dakikayla takip edilir
enum ReadingUnit: String, Codable, CaseIterable {
    case pages
    case minutes

    var name: String { self == .pages ? "sayfa" : "dakika" }
}

// MARK: - Okuma Günlüğü Girişi
struct ReadingEntry: Codable, Identifiable, Equatable {
    let id: String
    var date: Date
    /// Kitabın biriminde okunan miktar; yalnızca not olan girişte 0
    var pagesRead: Int
    var note: String?
    /// Not, kitaptan alıntıysa true
    var isQuote: Bool?
    /// nil ise sayfa
    var unit: ReadingUnit?

    init(
        id: String = UUID().uuidString,
        date: Date = Date(),
        pagesRead: Int,
        note: String? = nil,
        isQuote: Bool? = nil,
        unit: ReadingUnit? = nil
    ) {
        self.id = id
        self.date = date
        self.pagesRead = pagesRead
        self.note = note
        self.isQuote = isQuote
        self.unit = unit
    }
}

/// Tekrar okunan kitabın daha önce tamamlanmış okuması
struct PastReading: Codable, Identifiable, Equatable {
    var id = UUID().uuidString
    var startedDate: Date?
    var finishedDate: Date?
    var amount: Int?
    var unit: ReadingUnit?
    var rating: Int?
}

struct BookClass: Identifiable, Codable, Hashable {
    let id: String
    var title: String
    var authors: [String]
    var description: String
    var imageLinks: ImageLinks?
    let averageRating: Double?
    let language: String
    let publishedDate: String
    var publisher: String?
    let categories: [String]?
    var pageCount: Int?
    var isbn: String?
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

    /// Takibe başlanan yer; daha önce okunan bu kısım hiçbir güne yazılmaz
    var startPage: Int?
    /// Bu okumadan önce tamamlanan okumalar, eskiden yeniye
    var pastReadings: [PastReading]?
    /// nil ise sayfa
    var unit: ReadingUnit?
    /// Sesli kitabın süresi
    var durationMinutes: Int?

    // Kişisel düzen
    var addedDate: Date?
    var tags: [String]?
    /// Arkadaşlara gösterilmez
    var isHidden: Bool?
    /// Okunacaklar sırası; elle sıralanmadıysa nil
    var queueOrder: Double?
    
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
        case startPage
        case pastReadings
        case unit
        case durationMinutes
        case addedDate
        case tags
        case isHidden
        case queueOrder
    }
}

extension BookClass {
    // Eşitlik bütün alanlara bakar: ekranlar yalnızca değişen kitabı yeniden çizer, `id` karşılaştırması
    // ilerlemenin ekranda eski kalmasına yol açıyordu. Aynı kitabı ararken `id` karşılaştırılmalı.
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
    
    /// Elle eklenen ya da içe aktarılan, kitap kaynaklarında karşılığı olmayan kayıtların kimlik öneki
    static let localIdPrefix = "manual-"
    var isLocalRecord: Bool { id.hasPrefix(Self.localIdPrefix) }

    /// Kitabın kaynak sitesindeki sayfası
    var sourceURL: URL? {
        if isLocalRecord { return nil }
        if isFromOpenLibrary { return URL(string: "https://openlibrary.org/" + (id.hasPrefix("/") ? String(id.dropFirst()) : id)) }
        var components = URLComponents(string: "https://books.google.com/books")
        components?.queryItems = [URLQueryItem(name: "id", value: id)]
        return components?.url
    }

    var readingUnit: ReadingUnit { unit ?? .pages }

    /// Kitabın kendi birimindeki uzunluğu
    var totalAmount: Int? { readingUnit == .pages ? pageCount : durationMinutes }

    /// Okuma günlüğüne yeni giriş ekle
    func addingReadingEntry(_ entry: ReadingEntry) -> BookClass {
        withEntries((readingEntries ?? []) + [entry])
    }

    /// Tarih, miktar ya da not düzeltmesi
    func replacingReadingEntry(_ entry: ReadingEntry) -> BookClass {
        withEntries((readingEntries ?? []).map { $0.id == entry.id ? entry : $0 })
    }

    /// Hatalı girilen bir günlük kaydını siler; ilerleme kalan girişlerden yeniden hesaplanır
    func removingReadingEntry(id entryId: String) -> BookClass {
        withEntries((readingEntries ?? []).filter { $0.id != entryId })
    }

    /// Takibe kitabın ortasından başlatır
    func startingTracking(from page: Int) -> BookClass {
        var copy = self
        copy.startPage = page
        return copy.withEntries(readingEntries ?? [])
    }

    private func withEntries(_ entries: [ReadingEntry]) -> BookClass {
        var copy = self
        copy.readingEntries = entries
        // Bitmiş kitapta günlük düzeltmesi kitabın bittiği gerçeğini değiştirmez
        if readingStatus != .read || (totalAmount ?? 0) <= 0 {
            copy.currentPage = (startPage ?? 0) + entries.reduce(0) { $0 + $1.pagesRead }
        }
        return copy
    }

    /// Yeni bir okumayı sıfırdan başlatır; önceki okumalar "Okundu" kaydında kalır
    func startingReading(at date: Date) -> BookClass {
        var copy = self
        copy.readingStatus = .reading
        copy.startedReadingDate = date
        copy.currentPage = 0
        copy.startPage = nil
        copy.readDate = nil
        copy.readingEntries = nil
        copy.pastReadings = nil
        copy.queueOrder = nil
        return copy
    }

    /// Okumayı bitirir. Kitap daha önce de okunduysa o okuma ayrı kayıt olarak saklanır, günlükler birleşir;
    /// puan ve yorum için "Okundu" kaydı esas alınır.
    func finishingReading(at date: Date?, previousRead: BookClass?) -> BookClass {
        var copy = self
        copy.readingStatus = .read
        copy.readDate = date
        copy.queueOrder = nil
        if let total = totalAmount, total > 0 { copy.currentPage = total }

        if let previousRead {
            let entries = readingEntries ?? []
            let entryIds = Set(entries.map { $0.id })
            let olderEntries = (previousRead.readingEntries ?? []).filter { !entryIds.contains($0.id) }
            copy.readingEntries = olderEntries + entries
            copy.pastReadings = previousRead.completedReadings
            copy.userRating = previousRead.userRating
            copy.userReview = previousRead.userReview
            copy.addedDate = previousRead.addedDate ?? addedDate
            copy.tags = tags ?? previousRead.tags
            copy.isHidden = isHidden ?? previousRead.isHidden
        }
        return copy
    }

    /// Tamamlanan bütün okumalar; sonuncusu kitabın kendi alanlarından okunur
    var completedReadings: [PastReading] {
        guard readingStatus == .read || readDate != nil else { return pastReadings ?? [] }
        let latest = PastReading(
            id: "\(firestoreId)-\((pastReadings ?? []).count)",
            startedDate: startedReadingDate,
            finishedDate: readDate,
            amount: currentPage,
            unit: unit,
            rating: userRating
        )
        return (pastReadings ?? []) + [latest]
    }

    /// Tamamlanan okumanın günlüğe girilmemiş kısmı
    func unloggedAmount(of reading: PastReading) -> Int {
        let readings = completedReadings
        // Giriş, tarihinden sonra biten ilk okumaya aittir
        let logged = (readingEntries ?? []).filter { entry in
            (readings.first { $0.finishedDate.map { Calendar.current.startOfDay(for: entry.date) <= $0 } ?? false } ?? readings.last)?.id == reading.id
        }
        return max((reading.amount ?? 0) - logged.reduce(0) { $0 + $1.pagesRead }, 0)
    }

    /// Son iki haftanın hızıyla kitabın biteceği gün; en az iki ayrı günde okunmuşsa hesaplanır
    func estimatedFinish(now: Date = Date(), calendar: Calendar = .current) -> Date? {
        guard readingStatus == .reading, let left = remainingPages, left > 0,
              let windowStart = calendar.date(byAdding: .day, value: -13, to: calendar.startOfDay(for: now)) else { return nil }
        let recent = (readingEntries ?? []).filter { $0.pagesRead > 0 && $0.date >= windowStart && $0.date <= now }
        let days = Set(recent.map { calendar.startOfDay(for: $0.date) })
        guard days.count >= 2, let first = days.min(),
              let span = calendar.dateComponents([.day], from: first, to: calendar.startOfDay(for: now)).day else { return nil }
        let perDay = Double(recent.reduce(0) { $0 + $1.pagesRead }) / Double(span + 1)
        let daysLeft = Int((Double(left) / perDay).rounded(.up))
        guard daysLeft <= 365 else { return nil }
        return calendar.date(byAdding: .day, value: daysLeft, to: now)
    }

    /// Okuma ilerleme yüzdesi
    var readingProgressPercentage: Double {
        guard let total = totalAmount, total > 0, let current = currentPage else { return 0 }
        return min(Double(current) / Double(total) * 100, 100)
    }
    
    /// Kalan sayfa sayısı
    var remainingPages: Int? {
        guard let total = totalAmount, let current = currentPage else { return nil }
        return max(total - current, 0)
    }
}

struct ImageLinks: Codable, Equatable {
    let smallThumbnail: String?
    let thumbnail: String?
    
    enum CodingKeys: String, CodingKey {
        case smallThumbnail
        case thumbnail
    }
}

struct IndustryIdentifier: Codable, Equatable {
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
