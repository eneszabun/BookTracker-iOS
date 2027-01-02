import Foundation

/// Diğer kullanıcılara görünen profil
struct UserProfile: Hashable, Identifiable {
    let uid: String
    let username: String
    let displayName: String
    let photoURL: URL?
    let sharesLibrary: Bool

    /// Yalnızca Google profil fotoğrafları yayımlanır; başka adresler bakan kişinin IP'sini toplayabilir
    static func allowedPhotoURL(_ url: URL?) -> URL? {
        guard let url, url.scheme == "https", url.host()?.hasSuffix(".googleusercontent.com") == true else { return nil }
        return url
    }

    var id: String { uid }
}

enum Username {
    static let lengthRange = 3...20

    /// "@Ayşe Işık" → "ayseisik"
    static func normalized(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "ı", with: "i")
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en_US_POSIX"))
            .lowercased()
            .filter { isAllowed($0) }
    }

    static func isValid(_ username: String) -> Bool {
        lengthRange.contains(username.count) && username.allSatisfy(isAllowed)
    }

    private static let forbiddenParts = ["booktracker", "orospu", "siktir", "pezevenk", "amcık", "amcik", "fuck", "nigger", "hitler"]
    private static let forbiddenWords: Set<String> = ["admin", "moderator", "moderatör", "destek", "support", "resmi", "yönetici", "yonetici"]

    /// Uygulama adına konuşuyormuş gibi görünen ve hakaret içeren adları ayıklar; `firestore.rules` ile aynı liste
    static func isAllowedName(_ name: String) -> Bool {
        let name = name.lowercased(with: Constants.locale)
        let words = name.components(separatedBy: CharacterSet(charactersIn: " _.-0123456789"))
        // "ADMIN" Türkçe küçültmeyle "admın" olur
        let plain = name.replacingOccurrences(of: "ı", with: "i")
        let plainWords = plain.components(separatedBy: CharacterSet(charactersIn: " _.-0123456789"))
        return !forbiddenParts.contains { name.contains($0) || plain.contains($0) }
            && forbiddenWords.isDisjoint(with: words + plainWords)
    }

    private static func isAllowed(_ character: Character) -> Bool {
        character.isASCII && (character.isLowercase || character.isNumber || character == "_")
    }
}

/// İki kullanıcı arasındaki ilişki; istek, arkadaşlık ve engel aynı dokümanda tutulur
struct Friendship: Hashable, Identifiable {
    enum Status: String {
        case pending
        case accepted
        case blocked
        case declined
    }

    enum ReportReason: String, CaseIterable, Identifiable {
        case name
        case photo
        case harassment
        case other

        var id: String { rawValue }
        var title: String {
            switch self {
            case .name: return "Uygunsuz ad"
            case .photo: return "Uygunsuz fotoğraf"
            case .harassment: return "Rahatsız etme"
            case .other: return "Diğer"
            }
        }
    }

    let members: [String]
    let requestedBy: String
    var status: Status
    var blockedBy: String?

    var id: String { members.joined(separator: "_") }

    init(members: [String], requestedBy: String, status: Status, blockedBy: String? = nil) {
        self.members = members.sorted()
        self.requestedBy = requestedBy
        self.status = status
        self.blockedBy = blockedBy
    }

    func otherMember(than uid: String) -> String? {
        members.first { $0 != uid }
    }
}

/// Arkadaşların gördüğü kitap. Okuma notları ve yorumlar bilerek yer almaz.
struct SharedBook: Codable, Hashable, Identifiable {
    let id: String
    let title: String
    let authors: [String]
    let image: String?
    let language: String
    let publishedDate: String
    let publisher: String?
    let categories: [String]
    let isbn: String?
    let pageCount: Int?
    let workKey: String?
    let authorKey: String?
    let currentPage: Int?
    let rating: Int?
    var unit: ReadingUnit?
    var durationMinutes: Int?

    init(_ book: BookClass) {
        id = book.id
        title = String(book.title.prefix(200))
        authors = book.authors.prefix(3).map { String($0.prefix(80)) }
        // Kullanıcının kendi çektiği kapak paylaşılmaz; özet de büyümez
        image = book.displayImageURL.flatMap { $0.scheme == "data" ? nil : $0.absoluteString }
        language = book.language
        publishedDate = book.publishedDate
        publisher = book.publisher.map { String($0.prefix(80)) }
        categories = (book.categories ?? []).prefix(2).map { String($0.prefix(60)) }
        isbn = book.isbn
        pageCount = book.pageCount
        workKey = book.openLibraryWorkKey
        authorKey = book.authorKey
        currentPage = book.currentPage
        rating = book.userRating
        unit = book.unit
        durationMinutes = book.durationMinutes
    }

    /// Arkadaşın ilerlemesi ve puanı olmadan, kendi listelerine eklenebilecek kitap
    var book: BookClass {
        BookClass(
            id: id, title: title, authors: authors, description: "",
            imageLinks: image.map { ImageLinks(smallThumbnail: $0, thumbnail: $0) },
            averageRating: nil, language: language, publishedDate: publishedDate, publisher: publisher,
            categories: categories, pageCount: pageCount, isbn: isbn, industryIdentifiers: nil,
            userRating: nil, userReview: nil, ratingsAverage: nil, firstPublishYear: nil,
            editionCount: nil, authorKey: authorKey, openLibraryWorkKey: workKey
        )
    }

    /// Arkadaşın listesinde gösterilen satır
    var friendsCopy: BookClass {
        var copy = book
        copy.currentPage = currentPage
        copy.userRating = rating
        copy.unit = unit
        copy.durationMinutes = durationMinutes
        return copy
    }
}

/// Arkadaşın kütüphanesinden açılan kitap ve arkadaşın ondaki durumu
struct FriendBook: Hashable {
    let friendName: String
    let list: BookList
    let shared: SharedBook

    var summary: String {
        switch list {
        case .currentlyReading: return "Okuyor · \(shared.friendsCopy.progressText)"
        case .wantToRead: return "Okumak istiyor"
        case .abandoned: return "Yarım bıraktı"
        case .read: return "Okudu" + (shared.rating.map { " · Puanı \($0)" } ?? "")
        }
    }
}

struct SharedLibrary: Codable, Equatable {
    /// Her listenin en güncel kısmı paylaşılır
    static let listLimit = 2_000
    /// Özet dokümanında kalan bölüm; devamı `parts` altında. Böylece doküman 1 MB'ı aşmaz ve
    /// bir kitap değişince bütün kütüphane yeniden yazılmaz.
    static let headSize = 50
    static let partSize = 100

    let reading: [SharedBook]
    let wantToRead: [SharedBook]
    let read: [SharedBook]
    let readCount: Int
    let wantToReadCount: Int

    init(reading: [BookClass], wantToRead: [BookClass], read: [BookClass]) {
        func shared(_ books: [BookClass]) -> [SharedBook] { books.prefix(Self.listLimit).map(SharedBook.init) }
        self.reading = shared(reading)
        self.wantToRead = shared(wantToRead)
        self.read = shared(read)
        readCount = read.count
        wantToReadCount = wantToRead.count
    }

    private init(reading: [SharedBook], wantToRead: [SharedBook], read: [SharedBook], readCount: Int, wantToReadCount: Int) {
        self.reading = reading
        self.wantToRead = wantToRead
        self.read = read
        self.readCount = readCount
        self.wantToReadCount = wantToReadCount
    }

    /// Özet dokümanı ve kimliğiyle birlikte devam parçaları
    func split() -> (head: SharedLibrary, parts: [String: [SharedBook]]) {
        var parts: [String: [SharedBook]] = [:]
        for (name, books) in [("reading", reading), ("wantToRead", wantToRead), ("read", read)] {
            let rest = Array(books.dropFirst(Self.headSize))
            for start in stride(from: 0, to: rest.count, by: Self.partSize) {
                parts["\(name)-\(start / Self.partSize)"] = Array(rest[start..<min(start + Self.partSize, rest.count)])
            }
        }
        let head = SharedLibrary(
            reading: Array(reading.prefix(Self.headSize)), wantToRead: Array(wantToRead.prefix(Self.headSize)),
            read: Array(read.prefix(Self.headSize)), readCount: readCount, wantToReadCount: wantToReadCount
        )
        return (head, parts)
    }

    func joined(with parts: [String: [SharedBook]]) -> SharedLibrary {
        func rest(_ name: String) -> [SharedBook] {
            (0..<(Self.listLimit / Self.partSize)).lazy.map { parts["\(name)-\($0)"] }.prefix { $0 != nil }.flatMap { $0 ?? [] }
        }
        return SharedLibrary(
            reading: reading + rest("reading"), wantToRead: wantToRead + rest("wantToRead"), read: read + rest("read"),
            readCount: readCount, wantToReadCount: wantToReadCount
        )
    }

    func books(in list: BookList) -> [SharedBook] {
        switch list {
        case .currentlyReading: return reading
        case .wantToRead: return wantToRead
        case .read: return read
        case .abandoned: return []
        }
    }

    func count(in list: BookList) -> Int {
        switch list {
        case .currentlyReading: return reading.count
        case .wantToRead: return wantToReadCount
        case .read: return readCount
        case .abandoned: return 0
        }
    }
}
