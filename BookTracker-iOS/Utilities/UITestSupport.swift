#if DEBUG
import AuthenticationServices
import Foundation

/// Ekran testlerinde Firebase ve kitap API'leri yerine kullanılan bellek içi ortam.
/// `-UITest` argümanıyla açılır; yayın derlemesinde yer almaz.
struct UITestConfiguration {
    enum Library: String { case full, empty, error }
    enum Search: String { case ok, empty, error }

    let isSignedIn: Bool
    let library: Library
    let search: Search
    let failsWrites: Bool

    static let current: UITestConfiguration? = {
        let arguments = ProcessInfo.processInfo.arguments
        guard arguments.contains("-UITest") else { return nil }

        func value(after flag: String) -> String? {
            guard let index = arguments.firstIndex(of: flag), index + 1 < arguments.count else { return nil }
            return arguments[index + 1]
        }
        UserDefaults.standard.removeObject(forKey: "recent_searches")
        return UITestConfiguration(
            isSignedIn: !arguments.contains("-UITestSignedOut"),
            library: value(after: "-UITestLibrary").flatMap(Library.init) ?? .full,
            search: value(after: "-UITestSearch").flatMap(Search.init) ?? .ok,
            failsWrites: arguments.contains("-UITestFailWrites")
        )
    }()

    func makeServices() -> AppServices {
        let search = StubSearchService(mode: self.search)
        return AppServices(
            auth: StubAuthService(isSignedIn: isSignedIn),
            library: InMemoryLibraryService(
                lists: library == .full ? SampleBooks.lists() : [:],
                failsLoading: library == .error,
                failsWrites: failsWrites
            ),
            googleBooks: search,
            openLibrary: search
        )
    }
}

private let offlineError = NSError(domain: "FIRFirestoreErrorDomain", code: 14)

final class StubAuthService: AuthService {
    private(set) var currentAccount: UserAccount?
    private let account = UserAccount(uid: "test", name: "Deniz Yılmaz", email: "deniz@example.com", photoURL: nil)

    init(isSignedIn: Bool) {
        currentAccount = isSignedIn ? account : nil
    }

    func signInWithGoogle(completion: @escaping (Result<Void, Error>) -> Void) {
        currentAccount = account
        completion(.success(()))
    }

    func prepareAppleRequest(_ request: ASAuthorizationAppleIDRequest) {}

    func signInWithApple(_ result: Result<ASAuthorization, Error>, completion: @escaping (Result<Void, Error>) -> Void) {
        signInWithGoogle(completion: completion)
    }

    func signOut() throws {
        currentAccount = nil
    }

    func deleteAccount(
        cleanup: @escaping (@escaping (Result<Void, Error>) -> Void) -> Void,
        completion: @escaping (Result<Void, Error>) -> Void
    ) {
        cleanup { result in
            if case .success = result { self.currentAccount = nil }
            completion(result)
        }
    }
}

/// Firestore servisiyle aynı kuralları bellek içinde uygular
final class InMemoryLibraryService: LibraryService {
    private var lists: [BookList: [BookClass]]
    private var observers: [(id: UUID, list: BookList, onChange: (Result<[BookClass], Error>) -> Void)] = []
    private var failsLoading: Bool
    private let failsWrites: Bool

    init(lists: [BookList: [BookClass]] = [:], failsLoading: Bool = false, failsWrites: Bool = false) {
        self.lists = lists
        self.failsLoading = failsLoading
        self.failsWrites = failsWrites
    }

    func books(in list: BookList) -> [BookClass] { lists[list] ?? [] }

    private func book(_ id: String, in list: BookList) -> BookClass? { books(in: list).first { $0.id == id } }

    private func set(_ book: BookClass, in list: BookList) {
        lists[list] = books(in: list).filter { $0.id != book.id } + [book]
        notify(list)
    }

    private func delete(_ id: String, from list: BookList) {
        lists[list] = books(in: list).filter { $0.id != id }
        notify(list)
    }

    private func notify(_ list: BookList) {
        observers.filter { $0.list == list }.forEach { $0.onChange(.success(books(in: list))) }
    }

    private func write<T>(_ completion: @escaping (Result<T, Error>) -> Void, _ body: () throws -> T) {
        guard !failsWrites else {
            completion(.failure(offlineError))
            return
        }
        completion(Result { try body() })
    }

    func observe(_ list: BookList, onChange: @escaping (Result<[BookClass], Error>) -> Void) -> LibraryObservation {
        if failsLoading {
            // Son liste de hata verince düzelir; "Tekrar Dene" başarılı olsun
            if list == BookList.allCases.last { failsLoading = false }
            onChange(.failure(offlineError))
            return LibraryObservation {}
        }
        let id = UUID()
        observers.append((id, list, onChange))
        onChange(.success(books(in: list)))
        return LibraryObservation { [weak self] in self?.observers.removeAll { $0.id == id } }
    }

    func add(_ book: BookClass, to list: BookList, completion: @escaping (Result<Void, Error>) -> Void) {
        write(completion) { set(book, in: list) }
    }

    func remove(_ bookId: String, from list: BookList, completion: @escaping (Result<Void, Error>) -> Void) {
        write(completion) { delete(bookId, from: list) }
    }

    func updatePageCount(for bookId: String, pageCount: Int, completion: @escaping (Result<Void, Error>) -> Void) {
        write(completion) {
            guard var stored = book(bookId, in: .currentlyReading) else { throw FirestoreServiceError.invalidBook }
            stored.pageCount = pageCount
            set(stored, in: .currentlyReading)
        }
    }

    func updateReadMeta(for book: BookClass, rating: Int?, updateRating: Bool, review: String?, updateReview: Bool, completion: @escaping (Result<Void, Error>) -> Void) {
        write(completion) {
            var stored = self.book(book.id, in: .read) ?? book
            if updateRating { stored.userRating = rating }
            if updateReview {
                let trimmed = review?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                stored.userReview = trimmed.isEmpty ? nil : trimmed
            }
            set(stored, in: .read)
        }
    }

    func deleteAllUserData(completion: @escaping (Result<Void, Error>) -> Void) {
        write(completion) {
            lists = [:]
            BookList.allCases.forEach(notify)
        }
    }

    func startReading(_ book: BookClass, completion: @escaping (Result<BookClass, Error>) -> Void) {
        write(completion) {
            let started = self.book(book.id, in: .currentlyReading) ?? book.startingReading(at: Date())
            set(started, in: .currentlyReading)
            delete(book.id, from: .wantToRead)
            return started
        }
    }

    func addReadingEntry(for book: BookClass, pagesRead: Int, note: String?, completion: @escaping (Result<BookClass, Error>) -> Void) {
        write(completion) {
            let updated = (self.book(book.id, in: .currentlyReading) ?? book)
                .addingReadingEntry(ReadingEntry(pagesRead: pagesRead, note: note))
            if let total = updated.pageCount, total > 0, (updated.currentPage ?? 0) >= total {
                return moveToRead(updated, date: Date())
            }
            set(updated, in: .currentlyReading)
            return updated
        }
    }

    func removeReadingEntry(_ entryId: String, from book: BookClass, completion: @escaping (Result<BookClass, Error>) -> Void) {
        write(completion) {
            guard let stored = self.book(book.id, in: .currentlyReading) else { throw FirestoreServiceError.invalidBook }
            let updated = stored.removingReadingEntry(id: entryId)
            set(updated, in: .currentlyReading)
            return updated
        }
    }

    func markAsRead(_ book: BookClass, readDate: Date, completion: @escaping (Result<BookClass, Error>) -> Void) {
        write(completion) { moveToRead(self.book(book.id, in: .currentlyReading) ?? book, date: readDate) }
    }

    private func moveToRead(_ book: BookClass, date: Date) -> BookClass {
        let finished = book.finishingReading(at: date, previousRead: self.book(book.id, in: .read))
        set(finished, in: .read)
        delete(book.id, from: .currentlyReading)
        delete(book.id, from: .wantToRead)
        return finished
    }
}

struct StubSearchService: BookSearchService, BookDetailProviding {
    let mode: UITestConfiguration.Search

    private func respond<T>(_ value: T, empty: T, _ completion: @escaping (Result<T, Error>) -> Void) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            switch mode {
            case .ok: completion(.success(value))
            case .empty: completion(.success(empty))
            case .error: completion(.failure(URLError(.notConnectedToInternet)))
            }
        }
    }

    func searchBooks(query: String, completion: @escaping (Result<[BookClass], Error>) -> Void) {
        respond(SampleBooks.searchResults, empty: [], completion)
    }

    func searchBooksByAuthor(author: String, excludeBookId: String?, limit: Int, completion: @escaping (Result<[BookClass], Error>) -> Void) {
        respond(Array(SampleBooks.searchResults.prefix(3)), empty: [], completion)
    }

    func searchBooksByCategory(category: String, excludeBookId: String?, limit: Int, completion: @escaping (Result<[BookClass], Error>) -> Void) {
        respond(Array(SampleBooks.searchResults.suffix(4)), empty: [], completion)
    }

    func searchBooks(query: String, offset: Int, limit: Int, completion: @escaping (Result<SearchResult, Error>) -> Void) {
        respond(SearchResult(books: [], totalCount: 0, offset: 0), empty: SearchResult(books: [], totalCount: 0, offset: 0), completion)
    }

    func fetchWorkDetails(for book: BookClass, completion: @escaping (Result<OpenLibraryWorkDetail, Error>) -> Void) {
        completion(.failure(URLError(.notConnectedToInternet)))
    }

    func fetchAuthorWorks(authorKey: String, limit: Int, completion: @escaping (Result<[BookClass], Error>) -> Void) {
        respond([], empty: [], completion)
    }

    func fetchBooksBySubject(subject: String, limit: Int, completion: @escaping (Result<[BookClass], Error>) -> Void) {
        respond([], empty: [], completion)
    }
}

enum SampleBooks {
    private static func book(_ id: String, _ title: String, _ author: String, pages: Int?, year: String, category: String = "Roman", rating: Double? = nil, description: String = "") -> BookClass {
        BookClass(
            id: id, title: title, authors: [author], description: description, imageLinks: nil,
            averageRating: rating, language: "tr", publishedDate: year, publisher: "Örnek Yayınları",
            categories: [category], pageCount: pages, isbn: "9780000000000", industryIdentifiers: nil,
            userRating: nil, userReview: nil, ratingsAverage: nil, firstPublishYear: nil,
            editionCount: nil, authorKey: nil
        )
    }

    private static let longDescription = """
    Memur Raif Efendi'nin sessiz hayatının ardında, gençliğinde Berlin'de geçirdiği günlerin ve bir tablonun \
    önünde başlayan tutkulu bir aşkın hikâyesi saklıdır. Yıllar sonra ortaya çıkan siyah kaplı bir defter, \
    herkesin görmezden geldiği bu adamın iç dünyasını bütün açıklığıyla anlatır. Yalnızlık, pişmanlık ve \
    söylenememiş sözler üzerine yazılmış, Türk edebiyatının en çok okunan romanlarından biri.
    """

    static let searchResults: [BookClass] = [
        book("s1", "Kürk Mantolu Madonna", "Sabahattin Ali", pages: 160, year: "1943", rating: 4.6, description: longDescription),
        book("s2", "Kuyucaklı Yusuf", "Sabahattin Ali", pages: 220, year: "1937", rating: 4.4),
        book("s3", "İçimizdeki Şeytan", "Sabahattin Ali", pages: 268, year: "1940", rating: 4.5),
        book("s4", "Tutunamayanlar", "Oğuz Atay", pages: 724, year: "1972", rating: 4.7),
        book("s5", "Saatleri Ayarlama Enstitüsü", "Ahmet Hamdi Tanpınar", pages: 382, year: "1961", rating: 4.5),
        book("s6", "Dune", "Frank Herbert", pages: nil, year: "1965", category: "Bilim Kurgu", rating: 4.3),
        book("s7", "Aylak Adam", "Yusuf Atılgan", pages: 157, year: "1959", rating: 4.2)
    ]

    static func lists(now: Date = Date()) -> [BookList: [BookClass]] {
        func day(_ offset: Int) -> Date { now.addingTimeInterval(Double(offset) * 86_400) }

        let entries = [(-5, 24, nil), (-4, 31, nil), (-2, 18, "Mümtaz'ın İstanbul'u anlatışı bir müzik parçası gibi akıyor."), (-1, 42, nil), (0, 27, "Boğaz gecesi bölümünü yeniden okuyacağım.")]
        var huzur = book("r1", "Huzur", "Ahmet Hamdi Tanpınar", pages: 391, year: "1949", rating: 4.5, description: longDescription)
            .startingReading(at: day(-6))
        for (offset, pages, note) in entries {
            huzur = huzur.addingReadingEntry(ReadingEntry(date: day(offset), pagesRead: pages, note: note))
        }
        let dune = book("r2", "Karanlığın Sol Eli", "Ursula K. Le Guin", pages: nil, year: "1969", category: "Bilim Kurgu")
            .startingReading(at: day(-1))

        let finished: [(String, String, String, Int, Int, Int?)] = [
            ("f1", "İnce Memed", "Yaşar Kemal", 436, -12, 5),
            ("f2", "Puslu Kıtalar Atlası", "İhsan Oktay Anar", 238, -30, 4),
            ("f3", "Yabancı", "Albert Camus", 111, -52, 4),
            ("f4", "Şu Çılgın Türkler", "Turgut Özakman", 748, -75, nil),
            ("f5", "Bir Ömür Nasıl Yaşanır?", "İlber Ortaylı", 288, -98, 3),
            ("f6", "Sineklerin Tanrısı", "William Golding", 261, -140, 5),
            ("f7", "Benim Adım Kırmızı", "Orhan Pamuk", 472, -500, 5)
        ]
        let read = finished.map { id, title, author, pages, offset, rating -> BookClass in
            var item = book(id, title, author, pages: pages, year: "1998-10-01", rating: 4.1, description: longDescription)
                .finishingReading(at: day(offset), previousRead: nil)
            item.userRating = rating
            return item
        }

        let want = [
            book("w1", "Kara Kitap", "Orhan Pamuk", pages: 480, year: "1990", rating: 4.0, description: longDescription),
            book("w2", "Mülksüzler", "Ursula K. Le Guin", pages: 344, year: "1974", category: "Bilim Kurgu", rating: 4.6),
            book("w3", "Suç ve Ceza", "Fyodor Dostoyevski", pages: 687, year: "1866", rating: 4.8),
            book("w4", "Aylak Adam", "Yusuf Atılgan", pages: 157, year: "1959", rating: 4.2)
        ]
        return [.currentlyReading: [huzur, dune], .read: read, .wantToRead: want]
    }
}
#endif
