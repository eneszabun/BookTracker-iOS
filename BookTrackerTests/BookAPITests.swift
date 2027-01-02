import XCTest
@testable import BookTracker_iOS

/// Kitap API'lerinin gerçek yanıt biçimlerini ağa çıkmadan servislerden geçirir.
final class BookAPITests: XCTestCase {

    private final class StubProtocol: URLProtocol {
        static var responses: [String: [(status: Int, body: String)]] = [:]
        static var requests: [URLRequest] = []

        override class func canInit(with request: URLRequest) -> Bool {
            ["www.googleapis.com", "openlibrary.org"].contains(request.url?.host ?? "")
        }
        override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
        override func stopLoading() {}

        override func startLoading() {
            Self.requests.append(request)
            let path = request.url?.path ?? ""
            var queue = Self.responses[path] ?? []
            let response = queue.isEmpty ? (status: 404, body: "{}") : queue.removeFirst()
            if !queue.isEmpty { Self.responses[path] = queue }
            client?.urlProtocol(
                self,
                didReceive: HTTPURLResponse(url: request.url!, statusCode: response.status, httpVersion: "HTTP/1.1", headerFields: nil)!,
                cacheStoragePolicy: .notAllowed
            )
            client?.urlProtocol(self, didLoad: Data(response.body.utf8))
            client?.urlProtocolDidFinishLoading(self)
        }
    }

    private let google = GoogleBooksService()
    private let openLibrary = OpenLibraryService()

    override func setUp() {
        super.setUp()
        StubProtocol.responses = [:]
        StubProtocol.requests = []
        URLProtocol.registerClass(StubProtocol.self)
    }

    override func tearDown() {
        URLProtocol.unregisterClass(StubProtocol.self)
        super.tearDown()
    }

    private func wait<T>(_ operation: (@escaping (Result<T, Error>) -> Void) -> Void) throws -> T {
        let finished = expectation(description: "yanıt")
        var outcome: Result<T, Error>?
        operation {
            outcome = $0
            finished.fulfill()
        }
        wait(for: [finished], timeout: 10)
        return try XCTUnwrap(outcome).get()
    }

    private let googlePath = "/books/v1/volumes"

    func testGoogleBooksResponse() throws {
        StubProtocol.responses[googlePath] = [(200, """
        {"totalItems": 2, "items": [
          {"id": "abc", "volumeInfo": {"title": "Kürk Mantolu Madonna", "subtitle": "Roman", "authors": ["Sabahattin Ali"],
            "publishedDate": "2019-05", "pageCount": 160, "language": "tr", "averageRating": 4.5,
            "industryIdentifiers": [{"type": "ISBN_13", "identifier": "9789753638029"}],
            "imageLinks": {"thumbnail": "http://books.google.com/books/content?id=abc&edge=curl"}}},
          {"id": "bos", "volumeInfo": {}}
        ]}
        """)]

        let books: [BookClass] = try wait { google.searchBooks(query: "madonna", completion: $0) }

        XCTAssertEqual(books.map { $0.id }, ["abc", "bos"])
        XCTAssertEqual(books[0].title, "Kürk Mantolu Madonna: Roman")
        XCTAssertEqual(books[0].isbn, "9789753638029")
        XCTAssertEqual(books[0].publishedDateText, "Mayıs 2019")
        XCTAssertEqual(books[0].displayImageURL?.scheme, "https")
        XCTAssertEqual(books[1].authorText, "Bilinmeyen yazar")
        XCTAssertEqual(books[1].language, "", "Bilinmeyen dil İngilizce sayılmamalı")
    }

    func testGoogleReturnsEmptyListWhenNothingFound() throws {
        StubProtocol.responses[googlePath] = [(200, #"{"kind": "books#volumes", "totalItems": 0}"#)]
        let books: [BookClass] = try wait { google.searchBooks(query: "yok", completion: $0) }
        XCTAssertTrue(books.isEmpty)
    }

    func testGoogleRetriesTemporaryFailure() throws {
        StubProtocol.responses[googlePath] = [(503, ""), (200, #"{"items": [{"id": "a", "volumeInfo": {"title": "A"}}]}"#)]
        let books: [BookClass] = try wait { google.searchBooks(query: "a", completion: $0) }
        XCTAssertEqual(books.count, 1)
        XCTAssertEqual(StubProtocol.requests.count, 2)
    }

    func testGoogleKeyErrorIsReportedWithoutRetry() {
        StubProtocol.responses[googlePath] = [(403, #"{"error": {"code": 403}}"#)]
        XCTAssertThrowsError(try wait { google.searchBooks(query: "a", completion: $0) } as [BookClass]) { error in
            XCTAssertEqual(error.userFacingMessage, "Sunucudan yanıt alınamadı. Daha sonra tekrar dene.")
        }
        XCTAssertEqual(StubProtocol.requests.count, 1)
    }

    func testSingleBookBringsDescription() throws {
        StubProtocol.responses[googlePath + "/abc"] = [(200, #"{"id": "abc", "volumeInfo": {"title": "Huzur", "description": "<p>Mümtaz</p>"}}"#)]
        let book: BookClass = try wait { google.fetchBook(id: "abc", completion: $0) }
        XCTAssertEqual(BookClass.cleanedDescription(book.description), "Mümtaz")
    }

    func testAuthorSearchExcludesCurrentBook() throws {
        StubProtocol.responses[googlePath] = [(200, #"{"items": [{"id": "a", "volumeInfo": {}}, {"id": "b", "volumeInfo": {}}]}"#)]
        let books: [BookClass] = try wait {
            google.searchBooksByAuthor(author: "Oğuz Atay", excludeBookId: "a", limit: 10, completion: $0)
        }
        XCTAssertEqual(books.map { $0.id }, ["b"])
        XCTAssertEqual(
            StubProtocol.requests.first?.url.flatMap { URLComponents(url: $0, resolvingAgainstBaseURL: false) }?
                .queryItems?.first { $0.name == "q" }?.value,
            "inauthor:\"Oğuz Atay\""
        )
    }

    func testLocalizedSearchLooksInTitleAndAuthor() throws {
        StubProtocol.responses[googlePath] = [(200, #"{"items": [{"id": "a", "volumeInfo": {"title": "A"}}]}"#)]
        let books: [BookClass] = try wait { google.searchBooks(query: "Veronica", inLanguage: "tr", completion: $0) }
        let items = StubProtocol.requests.compactMap { URLComponents(url: $0.url!, resolvingAgainstBaseURL: false)?.queryItems }

        XCTAssertEqual(books.count, 2)
        XCTAssertEqual(Set(items.compactMap { $0.first { $0.name == "q" }?.value }), ["intitle:Veronika", "inauthor:\"Veronica\""])
        XCTAssertTrue(items.allSatisfy { $0.contains(URLQueryItem(name: "langRestrict", value: "tr")) })
        XCTAssertEqual(GoogleBooksService.turkishSpelling(of: "Victor C++ Suç Gece"), "Viktor C++ Suç Gece")
    }

    func testOpenLibraryUsesLanguageOfEdition() throws {
        StubProtocol.responses["/search.json"] = [(200, """
        {"numFound": 2, "docs": [
          {"key": "/works/OL1W", "title": "Divergent", "language": ["heb", "tur"],
            "editions": {"docs": [{"key": "/books/OL1M", "title": "Uyumsuz", "language": ["tur"]}]}},
          {"key": "/works/OL2W", "title": "Four", "language": ["lit", "eng"], "editions": {"docs": [{"key": "/books/OL2M", "title": "Quatre"}]}}
        ]}
        """)]
        let page: SearchResult = try wait { openLibrary.searchBooks(query: "veronica", offset: 0, limit: 40, completion: $0) }
        XCTAssertEqual(page.books.map { $0.language }, ["tur", ""])
    }

    func testOpenLibrarySearchThenWorkDetails() throws {
        StubProtocol.responses["/search.json"] = [(200, """
        {"numFound": 55, "docs": [{"key": "/works/OL1W", "title": "Dune", "author_name": ["Frank Herbert"], "author_key": ["OL9A"],
          "cover_i": 12, "language": ["eng"], "first_publish_year": 1965, "ratings_average": 4.3,
          "editions": {"docs": [{"key": "/books/OL7M", "title": "Dune (Türkçe)"}]}}]}
        """)]
        StubProtocol.responses["/works/OL1W.json"] = [(200, """
        {"key": "/works/OL1W", "description": {"type": "/type/text", "value": "Çöl gezegeni."}, "subjects": ["Science fiction"], "covers": [-1, 34]}
        """)]

        let page: SearchResult = try wait { openLibrary.searchBooks(query: "dune", offset: 0, limit: 40, completion: $0) }
        let book = try XCTUnwrap(page.books.first)
        XCTAssertEqual(page.totalCount, 55)
        XCTAssertEqual(book.id, "/books/OL7M")
        XCTAssertEqual(book.title, "Dune (Türkçe)")
        XCTAssertEqual(book.openLibraryWorkKey, "/works/OL1W")
        XCTAssertEqual(book.largeImageURL?.absoluteString, "https://covers.openlibrary.org/b/id/12-L.jpg")

        let detail: OpenLibraryWorkDetail = try wait { openLibrary.fetchWorkDetails(for: book, completion: $0) }
        XCTAssertEqual(detail.description?.text, "Çöl gezegeni.")
    }

    func testOldRecordWithOnlyEditionKeyFindsItsWork() throws {
        StubProtocol.responses["/books/OL7M.json"] = [(200, #"{"works": [{"key": "/works/OL1W"}]}"#)]
        StubProtocol.responses["/works/OL1W.json"] = [(200, #"{"key": "/works/OL1W", "description": "Metin"}"#)]
        let book = BookClass(
            id: "/books/OL7M", title: "Dune", authors: [], description: "", imageLinks: nil, averageRating: nil,
            language: "", publishedDate: "", publisher: nil, categories: nil, pageCount: nil, isbn: nil,
            industryIdentifiers: nil, userRating: nil, userReview: nil, ratingsAverage: nil,
            firstPublishYear: nil, editionCount: nil, authorKey: nil
        )
        let detail: OpenLibraryWorkDetail = try wait { openLibrary.fetchWorkDetails(for: book, completion: $0) }
        XCTAssertEqual(detail.description?.text, "Metin")
    }

    func testAuthorWorksAndSubjects() throws {
        StubProtocol.responses["/authors/OL9A/works.json"] = [(200, """
        {"entries": [{"key": "/works/OL2W", "title": "Messiah", "covers": [-1]}, {"key": "/works/OL3W"}]}
        """)]
        StubProtocol.responses["/subjects/science_fiction.json"] = [(200, """
        {"works": [{"key": "/works/OL4W", "title": "Foundation", "cover_id": null, "authors": [{"key": "/authors/OL5A", "name": "Isaac Asimov"}]}]}
        """)]

        let works: [BookClass] = try wait { openLibrary.fetchAuthorWorks(authorKey: "OL9A", limit: 5, completion: $0) }
        XCTAssertEqual(works.map { $0.title }, ["Messiah"])
        XCTAssertNil(works.first?.displayImageURL, "-1 geçerli bir kapak kimliği değil")

        let similar: [BookClass] = try wait { openLibrary.fetchBooksBySubject(subject: "Science fiction", limit: 5, completion: $0) }
        XCTAssertEqual(similar.first?.authors, ["Isaac Asimov"])
    }

    func testISBNRecognition() {
        XCTAssertTrue(ISBN.isValid("9789753630122") || ISBN.isValid("9789750719387"))
        XCTAssertTrue(ISBN.isValid("9780306406157"))
        for text in ["9780306406158", "8690000000005", "978030640615", "abc"] { XCTAssertFalse(ISBN.isValid(text), text) }
        XCTAssertEqual(ISBN.normalized("978-0-306-40615-7"), "9780306406157")
        XCTAssertEqual(ISBN.normalized("0-306-40615-2"), "0306406152")
        XCTAssertNil(ISBN.normalized("1984"))
    }

    func testResponsesAreCachedUntilTheyExpireAndFailuresAreNot() {
        var now = Date(), calls = 0
        let cache = ResponseCache<Int>(lifetime: 60, limit: 2, now: { now })
        func ask(_ key: String, _ result: Result<Int, Error> = .success(1)) {
            cache.value(for: key, completion: { _ in }) { calls += 1; $0(result) }
        }
        ask("a", .failure(URLError(.timedOut)))
        ask("a"); ask("a")
        XCTAssertEqual(calls, 2)
        now += 61
        ask("a")
        XCTAssertEqual(calls, 3)
        now += 1
        ask("b"); ask("c"); ask("a")
        XCTAssertEqual(calls, 6, "Sınır aşılınca en eski yanıt silinir")
    }
}
