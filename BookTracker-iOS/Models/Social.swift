import Foundation

/// Diğer kullanıcılara görünen profil
struct UserProfile: Hashable, Identifiable {
    let uid: String
    let username: String
    let displayName: String
    let photoURL: URL?
    let sharesLibrary: Bool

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

    init(_ book: BookClass) {
        id = book.id
        title = String(book.title.prefix(200))
        authors = book.authors.prefix(3).map { String($0.prefix(80)) }
        image = book.displayImageURL?.absoluteString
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
        case .read: return "Okudu" + (shared.rating.map { " · Puanı \($0)" } ?? "")
        }
    }
}

struct SharedLibrary: Codable, Equatable {
    /// Firestore dokümanı 1 MB'ı aşamaz; uzun listelerin en güncel kısmı paylaşılır
    static let listLimit = 400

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

    func books(in list: BookList) -> [SharedBook] {
        switch list {
        case .currentlyReading: return reading
        case .wantToRead: return wantToRead
        case .read: return read
        }
    }

    func count(in list: BookList) -> Int {
        switch list {
        case .currentlyReading: return reading.count
        case .wantToRead: return wantToReadCount
        case .read: return readCount
        }
    }
}
