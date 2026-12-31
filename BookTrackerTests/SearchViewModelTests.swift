import XCTest
@testable import BookTracker_iOS

final class SearchViewModelTests: XCTestCase {
    private var defaults: UserDefaults!
    private let suite = "SearchViewModelTests"

    override func setUp() {
        super.setUp()
        defaults = UserDefaults(suiteName: suite)
        defaults.removePersistentDomain(forName: suite)
    }

    /// Yanıtları testin istediği sırada veren arama servisi
    private final class ManualSearch: BookSearchService, BookDetailProviding {
        var googleRequests: [(query: String, respond: (Result<[BookClass], Error>) -> Void)] = []
        var openLibraryRequests: [(offset: Int, respond: (Result<SearchResult, Error>) -> Void)] = []

        func fetchBook(id: String, completion: @escaping (Result<BookClass, Error>) -> Void) {}
        func searchBooks(query: String, completion: @escaping (Result<[BookClass], Error>) -> Void) {
            googleRequests.append((query, completion))
        }
        func searchBooks(query: String, offset: Int, limit: Int, completion: @escaping (Result<SearchResult, Error>) -> Void) {
            openLibraryRequests.append((offset, completion))
        }
        func searchBooksByAuthor(author: String, excludeBookId: String?, limit: Int, completion: @escaping (Result<[BookClass], Error>) -> Void) {}
        func searchBooksByCategory(category: String, excludeBookId: String?, limit: Int, completion: @escaping (Result<[BookClass], Error>) -> Void) {}
        func fetchWorkDetails(for book: BookClass, completion: @escaping (Result<OpenLibraryWorkDetail, Error>) -> Void) {}
        func fetchAuthorWorks(authorKey: String, limit: Int, completion: @escaping (Result<[BookClass], Error>) -> Void) {}
        func fetchBooksBySubject(subject: String, limit: Int, completion: @escaping (Result<[BookClass], Error>) -> Void) {}
    }

    private func makeBook(_ id: String, language: String = "tr") -> BookClass {
        BookClass(
            id: id, title: id, authors: [], description: "", imageLinks: nil, averageRating: nil,
            language: language, publishedDate: "", publisher: nil, categories: nil, pageCount: nil,
            isbn: nil, industryIdentifiers: nil, userRating: nil, userReview: nil, ratingsAverage: nil,
            firstPublishYear: nil, editionCount: nil, authorKey: nil
        )
    }

    private func makeViewModel(_ search: ManualSearch, debounce: TimeInterval = 0, uid: String = "deniz") -> SearchViewModel {
        SearchViewModel(googleBooks: search, openLibrary: search, defaults: defaults, uid: uid, debounceInterval: debounce)
    }

    private func settle(_ interval: TimeInterval = 0.02) {
        let done = expectation(description: "bekleme")
        DispatchQueue.main.asyncAfter(deadline: .now() + interval) { done.fulfill() }
        wait(for: [done], timeout: 2)
    }

    func testLateResponseOfOldSearchIsIgnored() {
        let search = ManualSearch()
        let viewModel = makeViewModel(search)
        viewModel.submit("eski")
        viewModel.submit("yeni")

        search.googleRequests[1].respond(.success([makeBook("yeni")]))
        search.googleRequests[0].respond(.success([makeBook("eski")]))
        settle()

        XCTAssertEqual(viewModel.books.map { $0.id }, ["yeni"])
        XCTAssertEqual(viewModel.completedQuery, "yeni")
    }

    func testTypingIsDebouncedToSingleRequest() {
        let search = ManualSearch()
        let viewModel = makeViewModel(search, debounce: 0.05)
        ["du", "dun", "dune"].forEach(viewModel.queryChanged)
        settle(0.2)

        XCTAssertEqual(search.googleRequests.map { $0.query }, ["dune"])
    }

    func testSubmitCancelsPendingDebouncedSearch() {
        let search = ManualSearch()
        let viewModel = makeViewModel(search, debounce: 0.05)
        viewModel.queryChanged("dune")
        viewModel.submit("dune")
        settle(0.2)

        XCTAssertEqual(search.googleRequests.count, 1)
    }

    func testClearingQueryResetsResultsAndIgnoresInFlightResponse() {
        let search = ManualSearch()
        let viewModel = makeViewModel(search)
        viewModel.submit("dune")
        viewModel.queryChanged("")
        search.googleRequests[0].respond(.success([makeBook("dune")]))
        settle()

        XCTAssertTrue(viewModel.books.isEmpty)
        XCTAssertFalse(viewModel.isLoading)
    }

    func testFallsBackToOpenLibraryAndPaginates() {
        let search = ManualSearch()
        let viewModel = makeViewModel(search)
        viewModel.submit("dune")
        search.googleRequests[0].respond(.failure(URLError(.timedOut)))
        settle()
        search.openLibraryRequests[0].respond(.success(SearchResult(books: [makeBook("1"), makeBook("2")], totalCount: 60, offset: 0)))
        settle()
        XCTAssertTrue(viewModel.hasMoreResults)

        viewModel.loadMoreIfNeeded()
        viewModel.loadMoreIfNeeded()
        XCTAssertEqual(search.openLibraryRequests.map { $0.offset }, [0, 40])
        search.openLibraryRequests[1].respond(.success(SearchResult(books: [makeBook("2"), makeBook("3")], totalCount: 60, offset: 40)))
        settle()

        XCTAssertEqual(viewModel.books.map { $0.id }, ["1", "2", "3"])
        XCTAssertFalse(viewModel.hasMoreResults)
    }

    func testFailedNextPageKeepsExistingResults() {
        let search = ManualSearch()
        let viewModel = makeViewModel(search)
        viewModel.submit("dune")
        search.googleRequests[0].respond(.success([]))
        settle()
        search.openLibraryRequests[0].respond(.success(SearchResult(books: [makeBook("1")], totalCount: 60, offset: 0)))
        settle()
        viewModel.loadMoreIfNeeded()
        search.openLibraryRequests[1].respond(.failure(URLError(.timedOut)))
        settle()

        XCTAssertEqual(viewModel.books.count, 1)
        XCTAssertNil(viewModel.errorMessage)
        XCTAssertTrue(viewModel.hasMoreResults)
        XCTAssertTrue(viewModel.loadMoreFailed, "Kullanıcı hatayı görüp yeniden deneyebilmeli")

        viewModel.loadMoreIfNeeded()
        XCTAssertFalse(viewModel.loadMoreFailed)
        search.openLibraryRequests[2].respond(.success(SearchResult(books: [makeBook("2")], totalCount: 60, offset: 40)))
        settle()
        XCTAssertEqual(viewModel.books.map { $0.id }, ["1", "2"])
    }

    func testErrorThenRetry() {
        let search = ManualSearch()
        let viewModel = makeViewModel(search)
        viewModel.submit("dune")
        search.googleRequests[0].respond(.failure(URLError(.notConnectedToInternet)))
        settle()
        search.openLibraryRequests[0].respond(.failure(URLError(.notConnectedToInternet)))
        settle()
        XCTAssertNotNil(viewModel.errorMessage)

        viewModel.retry()
        search.googleRequests[1].respond(.success([makeBook("1")]))
        settle()

        XCTAssertNil(viewModel.errorMessage)
        XCTAssertEqual(viewModel.books.count, 1)
    }

    func testPreferredLanguageComesFirstWithoutDroppingOrReordering() {
        let books = [makeBook("en1", language: "en"), makeBook("tr1"), makeBook("en2", language: "eng"), makeBook("tr2", language: "tur")]
        let sorted = SearchViewModel.prioritizedByPreferredLanguage(books, preferred: "tur")
        XCTAssertEqual(sorted.map { $0.id }, ["tr1", "tr2", "en1", "en2"])
    }

    func testRecentSearchesAreSeparatePerAccount() {
        let search = ManualSearch()
        defaults.set(["eski ortak arama"], forKey: "recent_searches")
        makeViewModel(search, uid: "deniz").submit("dune")

        XCTAssertTrue(makeViewModel(search, uid: "ayse").recentSearches.isEmpty)
        XCTAssertEqual(makeViewModel(search, uid: "deniz").recentSearches, ["dune"])
        XCTAssertNil(defaults.object(forKey: "recent_searches"))
    }

    func testRecentSearchesAreUniqueLimitedAndPersisted() {
        let search = ManualSearch()
        let viewModel = makeViewModel(search)
        ["bir", "iki", "üç", "dört", "beş", "altı", "yedi", "İKİ"].forEach(viewModel.submit)

        XCTAssertEqual(viewModel.recentSearches, ["İKİ", "yedi", "altı", "beş", "dört", "üç"])
        XCTAssertEqual(makeViewModel(search).recentSearches, viewModel.recentSearches)

        viewModel.clearRecentSearches()
        XCTAssertTrue(makeViewModel(search).recentSearches.isEmpty)
    }
}
