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
        /// Tercih edilen dilde yapılan ek aramalar; yanıtı hemen döner
        var localizedRequests: [(query: String, code: String)] = []
        var localizedResult: Result<[BookClass], Error> = .success([])
        func searchBooks(query: String, inLanguage code: String, completion: @escaping (Result<[BookClass], Error>) -> Void) {
            localizedRequests.append((query, code))
            completion(localizedResult)
        }
        func searchEditions(of book: BookClass, completion: @escaping (Result<[BookClass], Error>) -> Void) {
            completion(localizedResult)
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
        SearchViewModel(googleBooks: search, openLibrary: search, defaults: defaults, uid: uid, debounceInterval: debounce, preferredLanguage: { "tr" })
    }

    /// Arama ana iş parçacığı ile birleştirme kuyruğu arasında birkaç kez gidip gelir; sabit süre yetmeyebilir
    private func settle(_ interval: TimeInterval = 0.15) {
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

    // MARK: - Baskılar ve dil

    private func edition(
        _ id: String, _ title: String, _ author: String?, language: String = "tr",
        pages: Int? = nil, cover: Bool = false, description: String = ""
    ) -> BookClass {
        BookClass(
            id: id, title: title, authors: author.map { [$0] } ?? [], description: description,
            imageLinks: cover ? ImageLinks(smallThumbnail: nil, thumbnail: "https://kapak.invalid/\(id).jpg") : nil,
            averageRating: nil, language: language, publishedDate: "", publisher: nil, categories: nil, pageCount: pages,
            isbn: nil, industryIdentifiers: nil, userRating: nil, userReview: nil, ratingsAverage: nil,
            firstPublishYear: nil, editionCount: nil, authorKey: nil
        )
    }

    private let dutch = "Veronica besluit te sterven. - Een jonge vrouw doet een mislukte zelfmoordpoging en komt in een inrichting terecht."
    private let turkish = "Veronika genç ve güzel bir kadındır, ama hayatında bir şeylerin eksik olduğunu hisseder ve ölmeye karar verir."

    /// Google Books'un bu arama için döndürdüğü kayıtlar
    private var veronikaEditions: [BookClass] {
        [
            edition("v203", "Veronika ölmek istiyor", "Paulo Coelho", pages: 203, description: dutch),
            edition("v196", "Veronika ölmek istiyor: roman", "Paulo Coelho", pages: 196, cover: true, description: dutch),
            edition("v153", "Veronika Ölmek İstiyor", "Paulo Coelho", pages: 153, cover: true),
            edition("v201", "Veronika Ölmek Istiyor", "Paulo Coelho", pages: 201),
            edition("v248", "Veronika Ölmek Istiyor", "Paulo Coelho", pages: 248)
        ]
    }

    func testEditionsOfSameBookBecomeSingleResult() throws {
        let merged = BookClass.mergingEditions(veronikaEditions, preferred: "tur")
        XCTAssertEqual(merged.map { $0.id }, ["v153"], "Kapağı olan Türkçe baskı öne çıkmalı")
        XCTAssertEqual(merged[0].allEditions.map { $0.id }, ["v153", "v203", "v196", "v201", "v248"])
        XCTAssertEqual(merged[0].description, "", "Türkçe kitaba Felemenkçe açıklama taşınmamalı")
        XCTAssertEqual(BookClass.mergingEditions(merged + veronikaEditions, preferred: "tur").count, 1, "Sonraki sayfa yeniden çoğaltmamalı")
    }

    func testForeignDescriptionIsReplacedByTurkishEdition() {
        let books = [
            edition("a", "Veronika ölmek istiyor", "Paulo Coelho", pages: 203, cover: true, description: dutch),
            edition("b", "Veronika Ölmek İstiyor", "Paulo Coelho", description: turkish)
        ]
        XCTAssertEqual(BookClass.mergingEditions(books, preferred: "tur").map { $0.description }, [turkish])
    }

    func testDifferentWorksStaySeparate() {
        let books = [
            edition("1", "Simyacı", "Paulo Coelho"), edition("2", "Simyacı", "Jorge Angel Livraga Rizzi"),
            edition("3", "Sefiller", "Victor Hugo"), edition("4", "Sefiller II", "Victor Hugo"),
            edition("5", "Simyacı", nil),
            edition("6", "Dune", "Frank Herbert"), edition("7", "Dune: Butleryan Cihadı", "Brian Herbert")
        ]
        XCTAssertEqual(BookClass.mergingEditions(books, preferred: "tur").map { $0.id }, ["1", "2", "3", "4", "5", "6", "7"])
    }

    func testAuthorSpellingsAndEditionNotesAreSameWork() {
        let books = [
            edition("1", "Suç ve Ceza", "Fyodor Dostoyevski "), edition("2", "Suc ve ceza", "Fedor Michajlovič Dostoevskij"),
            edition("3", "Suç Ve Ceza - Özel Baskı Ciltli", "Фёдор Михайлович Достоевский"), edition("4", "Suç ve ceza", nil),
            edition("5", "Suç ve ceza: Roman", "Fyodor Dostoyevski")
        ]
        XCTAssertEqual(BookClass.mergingEditions(books, preferred: "tur").count, 1)
    }

    func testTurkishBooksAreSearchedSeparatelyAndOthersAreHeldBack() {
        let search = ManualSearch()
        search.localizedResult = .success(veronikaEditions + [edition("x", "Ann Veronica", "H. G. Wells", language: "en")])
        let viewModel = makeViewModel(search)
        viewModel.submit("Veronica")
        search.googleRequests[0].respond(.success([
            edition("e1", "Veronica", "Nicholas Christopher", language: "en"),
            edition("e2", "Veronica", "Mary Gaitskill", language: "en")
        ]))
        settle()

        XCTAssertEqual(search.localizedRequests.map { $0.code }, ["tr"])
        XCTAssertEqual(viewModel.books.map { $0.id }, ["v153"])
        XCTAssertEqual(viewModel.otherLanguageBooks.map { $0.id }, ["e1", "e2"])

        viewModel.showOtherLanguages()
        XCTAssertEqual(viewModel.books.map { $0.id }, ["v153", "e1", "e2"])
        XCTAssertTrue(viewModel.otherLanguageBooks.isEmpty)
    }

    func testEverythingIsShownWhenNothingIsTurkish() {
        let search = ManualSearch()
        search.localizedResult = .failure(URLError(.timedOut))
        let viewModel = makeViewModel(search)
        viewModel.submit("gaitskill")
        search.googleRequests[0].respond(.success([edition("e1", "Veronica", "Mary Gaitskill", language: "en")]))
        settle()

        XCTAssertEqual(viewModel.books.map { $0.id }, ["e1"])
        XCTAssertNil(viewModel.errorMessage)
    }

    func testNoExtraRequestWhenEnoughTurkishBooksOrISBN() {
        let search = ManualSearch()
        let viewModel = makeViewModel(search)
        viewModel.submit("roman")
        search.googleRequests[0].respond(.success([makeBook("1"), makeBook("2"), makeBook("3")]))
        settle()
        viewModel.submit("978-975-07-0000-1")
        search.googleRequests[1].respond(.success([makeBook("4", language: "en")]))
        settle()
        XCTAssertTrue(search.localizedRequests.isEmpty)
    }

    func testCoverOptionsAreDistinctAndOnlyFromSameWork() {
        let search = ManualSearch()
        search.localizedResult = .success([
            edition("v153", "Veronika Ölmek İstiyor", "Paulo Coelho", cover: true),
            edition("v196", "Veronika ölmek istiyor", "Paulo Coelho", cover: true),
            edition("kirik", "Veronika Ölmek İstiyor", "Paulo Coelho", cover: true),
            edition("elif", "Elif", "Paulo Coelho", cover: true),
            edition("v201", "Veronika Ölmek Istiyor", "Paulo Coelho")
        ])
        var requested: [String] = []
        let cover = UIImage(data: try! Data(contentsOf: URL(string: SampleBooks.coverURL(.systemOrange))!))
        let detail = BookDetailViewModel(book: veronikaEditions[2], googleBooks: search, openLibrary: search) { url, completion in
            requested.append(url.lastPathComponent)
            completion(url.lastPathComponent == "kirik.jpg" ? nil : cover)
        }
        detail.loadCovers()
        search.openLibraryRequests[0].respond(.failure(URLError(.timedOut)))
        settle()

        XCTAssertEqual(detail.coverOptions.map { $0.id }, ["v153", "v196"], "İnmeyen kapak seçenek olmamalı")
        XCTAssertEqual(requested, ["v153.jpg", "v196.jpg", "kirik.jpg"])
        XCTAssertFalse(detail.coversFailed)
        XCTAssertFalse(detail.isLoadingCovers)
    }

    func testScannedPagesAndBlankBindingsAreNotCovers() throws {
        func image(_ background: UIColor, _ mark: UIColor? = nil, height: CGFloat = 0) -> UIImage {
            UIGraphicsImageRenderer(size: CGSize(width: 120, height: 180)).image { context in
                background.setFill()
                context.fill(CGRect(x: 0, y: 0, width: 120, height: 180))
                mark?.setFill()
                context.fill(CGRect(x: 20, y: 40, width: 80, height: height))
            }
        }
        XCTAssertFalse(image(.white, .black, height: 20).looksLikeCover, "İç sayfa")
        XCTAssertFalse(image(.brown).looksLikeCover, "Cilt bezi")
        XCTAssertTrue(image(.white, .systemRed, height: 60).looksLikeCover, "Beyaz zeminli kapak")
    }

    func testBooksWithoutCoverComeLastUnlessTitleMatches() {
        let search = ManualSearch()
        let viewModel = makeViewModel(search)
        viewModel.submit("simyaci")
        search.googleRequests[0].respond(.success([
            edition("1", "Simyacının Günlüğü", "A B"), edition("2", "Simyacı", "Livraga Rizzi"), edition("3", "Elif", "Paulo Coelho", cover: true)
        ]))
        settle()
        XCTAssertEqual(viewModel.books.map { $0.id }, ["2", "3", "1"])
    }

    func testForeignDescriptionIsLabelled() {
        let key = "preferred_language_code2"
        let previous = UserDefaults.standard.string(forKey: key)
        UserDefaults.standard.set("tr", forKey: key)
        defer { UserDefaults.standard.set(previous, forKey: key) }
        let search = ManualSearch()
        func note(_ book: BookClass) -> String? {
            BookDetailViewModel(book: book, googleBooks: search, openLibrary: search).descriptionLanguageNote
        }
        XCTAssertEqual(note(veronikaEditions[0]), "Kaynaktaki tanıtım yazısı bu dilde: Felemenkçe.")
        XCTAssertNil(note(edition("a", "A", nil, description: turkish)))
        XCTAssertNil(note(edition("a", "A", nil, language: "nl", description: dutch)))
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
