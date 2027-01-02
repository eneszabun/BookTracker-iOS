import Foundation

/// Hibrit kitap araması: Google Books birincil, sonuç yoksa veya hata varsa Open Library
final class SearchViewModel: ObservableObject {
    @Published private(set) var books: [BookClass] = []
    /// Tercih edilen dilde sonuç varken geride tutulanlar
    @Published private(set) var otherLanguageBooks: [BookClass] = []
    @Published private(set) var isLoading = false
    @Published private(set) var isLoadingMore = false
    @Published private(set) var errorMessage: String?
    /// Sonuçları ekranda olan sorgu; henüz arama yapılmadıysa boş
    @Published private(set) var completedQuery = ""
    @Published private(set) var recentSearches: [String]

    @Published private(set) var loadMoreFailed = false

    static let minimumQueryLength = 2
    /// Tercih edilen dilde bundan az kitap gelirse o dilde ayrıca aranır
    private static let minimumPreferredCount = 3

    /// Son aramalar kişiseldir; aynı cihazdaki hesaplar birbirininkini görmez
    static func recentsKey(uid: String) -> String { "recent_searches_\(uid)" }

    private let googleBooks: BookSearchService
    private let openLibrary: BookDetailProviding
    private let defaults: UserDefaults
    private let debounceInterval: TimeInterval
    private let preferredLanguage: () -> String
    private let recentsKey: String

    private let workQueue = DispatchQueue(label: "search.merge", qos: .userInitiated)
    private var currentQuery = ""
    private(set) var currentOffset = 0
    private var totalCount = 0
    private let pageSize = 40
    private var isPaginated = false
    private var pendingSearch: DispatchWorkItem?

    // Her yeni arama benzersiz bir token alır; eski aramanın geç dönen sonucu yeniyi ezmez
    private var currentSearchToken = UUID()

    init(
        googleBooks: BookSearchService = AppServices.shared.googleBooks,
        openLibrary: BookDetailProviding = AppServices.shared.openLibrary,
        defaults: UserDefaults = .standard,
        uid: String = AppServices.shared.auth.currentAccount?.uid ?? "",
        debounceInterval: TimeInterval = 0.6,
        preferredLanguage: @escaping () -> String = { LanguagePreferenceManager.shared.preferredLanguage2 }
    ) {
        self.googleBooks = googleBooks
        self.openLibrary = openLibrary
        self.defaults = defaults
        self.debounceInterval = debounceInterval
        self.preferredLanguage = preferredLanguage
        recentsKey = Self.recentsKey(uid: uid)
        // Eski sürümün hesaplar arasında ortak kaydı; kime ait olduğu bilinmiyor
        defaults.removeObject(forKey: "recent_searches")
        recentSearches = defaults.stringArray(forKey: recentsKey) ?? []
    }

    var hasMoreResults: Bool {
        isPaginated && currentOffset + pageSize < totalCount
    }

    // MARK: - Arama

    /// Yazarken çağrılır; kullanıcı duraklayınca arar
    func queryChanged(_ text: String) {
        let query = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard query != currentQuery else { return }
        pendingSearch?.cancel()

        guard query.count >= Self.minimumQueryLength else {
            reset()
            return
        }

        let work = DispatchWorkItem { [weak self] in self?.search(query) }
        pendingSearch = work
        DispatchQueue.main.asyncAfter(deadline: .now() + debounceInterval, execute: work)
    }

    /// Klavyeden "Ara" ya da son aramalar: beklemeden arar
    func submit(_ text: String) {
        let query = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return }
        pendingSearch?.cancel()
        remember(query)
        if query != currentQuery || errorMessage != nil { search(query) }
    }

    func retry() {
        guard !currentQuery.isEmpty else { return }
        search(currentQuery)
    }

    func loadMoreIfNeeded() {
        guard !isLoading, !isLoadingMore, hasMoreResults else { return }
        loadMoreFailed = false
        fetchFromOpenLibrary(offset: currentOffset + pageSize, isLoadMore: true, token: currentSearchToken)
    }

    private func reset() {
        currentSearchToken = UUID()
        currentQuery = ""
        completedQuery = ""
        books = []
        otherLanguageBooks = []
        errorMessage = nil
        isLoading = false
        isLoadingMore = false
        loadMoreFailed = false
        isPaginated = false
    }

    private func search(_ query: String) {
        let token = UUID()
        currentSearchToken = token
        currentQuery = query
        currentOffset = 0
        totalCount = 0
        isPaginated = false
        isLoadingMore = false
        loadMoreFailed = false
        isLoading = true
        errorMessage = nil

        // ISBN yazımındaki tireler eşleşmeyi bozar
        googleBooks.searchBooks(query: ISBN.normalized(query).map { "isbn:\($0)" } ?? query) { [weak self] result in
            DispatchQueue.main.async {
                guard let self, token == self.currentSearchToken else { return }
                if case .success(let books) = result, !books.isEmpty {
                    self.completeWithPreferredLanguage(books, query: query, token: token)
                } else {
                    self.fetchFromOpenLibrary(offset: 0, isLoadMore: false, token: token)
                }
            }
        }
    }

    /// Baskı birleştirme yavaş cihazda ekranı dondurabilir; ana iş parçacığı dışında yapılır ve
    /// sonuç, bu arada yeni arama başlamadıysa gösterilir
    private func merge(_ books: [BookClass], token: UUID, then handle: @escaping ([BookClass]) -> Void) {
        let preferred = LanguagePreferenceManager.language2To3(preferredLanguage())
        workQueue.async { [weak self] in
            let merged = BookClass.mergingEditions(Self.prioritizedByPreferredLanguage(books, preferred: preferred), preferred: preferred)
            DispatchQueue.main.async {
                guard let self, token == self.currentSearchToken else { return }
                handle(merged)
            }
        }
    }

    private func completeWithPreferredLanguage(_ books: [BookClass], query: String, token: UUID) {
        merge(books, token: token) { [weak self] works in
            guard let self else { return }
            guard ISBN.normalized(query) == nil, works.filter(self.isPreferred).count < Self.minimumPreferredCount else {
                self.show(works, query: query)
                return
            }
            self.googleBooks.searchBooks(query: query, inLanguage: self.preferredLanguage()) { [weak self] result in
                DispatchQueue.main.async {
                    guard let self, token == self.currentSearchToken else { return }
                    let extra = ((try? result.get()) ?? []).filter(self.isPreferred)
                    guard !extra.isEmpty else {
                        self.show(works, query: query)
                        return
                    }
                    self.merge(works + extra, token: token) { [weak self] in self?.show($0, query: query) }
                }
            }
        }
    }

    private func show(_ all: [BookClass], query: String) {
        // Kapağı bulunmayan nadir baskılar, adı aranan kitabın kendisi değilse sona kalır
        let isUpfront: (BookClass) -> Bool = {
            $0.displayImageURL != nil || BookListFilter.normalized($0.mainTitle) == BookListFilter.normalized(query)
        }
        let works = all.filter(isUpfront) + all.filter { !isUpfront($0) }
        // Dili bilinmeyen kitap gizlenmez
        let isOther: (BookClass) -> Bool = { !$0.language.isEmpty && !self.isPreferred($0) }
        let hidesOthers = works.contains(where: isPreferred)
        isLoading = false
        completedQuery = query
        books = hidesOthers ? works.filter { !isOther($0) } : works
        otherLanguageBooks = hidesOthers ? works.filter(isOther) : []
    }

    func showOtherLanguages() {
        books += otherLanguageBooks
        otherLanguageBooks = []
    }

    private func isPreferred(_ book: BookClass) -> Bool {
        LanguagePreferenceManager.normalizedLanguageCode(book.language) == LanguagePreferenceManager.language2To3(preferredLanguage())
    }

    private func fetchFromOpenLibrary(offset: Int, isLoadMore: Bool, token: UUID) {
        if isLoadMore { isLoadingMore = true }
        let query = currentQuery

        openLibrary.searchBooks(query: query, offset: offset, limit: pageSize) { [weak self] result in
            DispatchQueue.main.async {
                guard let self, token == self.currentSearchToken else { return }
                switch result {
                case .success(let page):
                    self.merge((isLoadMore ? self.books : []) + page.books, token: token) { [weak self] works in
                        guard let self else { return }
                        self.isLoading = false
                        self.isLoadingMore = false
                        self.isPaginated = true
                        self.totalCount = page.totalCount
                        self.currentOffset = offset
                        self.completedQuery = query
                        self.otherLanguageBooks = []
                        self.books = works
                    }
                case .failure(let error):
                    self.isLoading = false
                    self.isLoadingMore = false
                    // Sonraki sayfa yüklenemezse eldeki sonuçlar korunur
                    guard !isLoadMore else {
                        self.loadMoreFailed = true
                        return
                    }
                    self.books = []
                    self.otherLanguageBooks = []
                    self.errorMessage = error.userFacingMessage
                }
            }
        }
    }

    /// Tercih edilen dildeki kitapları öne alır; hiçbir sonuç elenmez, kaynağın sırası korunur
    static func prioritizedByPreferredLanguage(
        _ books: [BookClass],
        preferred: String = LanguagePreferenceManager.shared.preferredLanguage3
    ) -> [BookClass] {
        let isPreferred: (BookClass) -> Bool = {
            LanguagePreferenceManager.normalizedLanguageCode($0.language) == preferred
        }
        return books.filter(isPreferred) + books.filter { !isPreferred($0) }
    }

    // MARK: - Son aramalar

    private func remember(_ query: String) {
        let others = recentSearches.filter { BookListFilter.normalized($0) != BookListFilter.normalized(query) }
        recentSearches = Array(([query] + others).prefix(6))
        defaults.set(recentSearches, forKey: recentsKey)
    }

    func clearRecentSearches() {
        recentSearches = []
        defaults.removeObject(forKey: recentsKey)
    }
}
