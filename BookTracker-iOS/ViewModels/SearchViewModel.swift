import Foundation

/// Hibrit kitap araması: Google Books birincil, sonuç yoksa veya hata varsa Open Library
final class SearchViewModel: ObservableObject {
    @Published private(set) var books: [BookClass] = []
    @Published private(set) var isLoading = false
    @Published private(set) var isLoadingMore = false
    @Published private(set) var errorMessage: String?
    /// Sonuçları ekranda olan sorgu; henüz arama yapılmadıysa boş
    @Published private(set) var completedQuery = ""
    @Published private(set) var recentSearches: [String]

    @Published private(set) var loadMoreFailed = false

    static let minimumQueryLength = 2

    /// Son aramalar kişiseldir; aynı cihazdaki hesaplar birbirininkini görmez
    static func recentsKey(uid: String) -> String { "recent_searches_\(uid)" }

    private let googleBooks: BookSearchService
    private let openLibrary: BookDetailProviding
    private let defaults: UserDefaults
    private let debounceInterval: TimeInterval
    private let recentsKey: String

    private var currentQuery = ""
    private var currentOffset = 0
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
        debounceInterval: TimeInterval = 0.6
    ) {
        self.googleBooks = googleBooks
        self.openLibrary = openLibrary
        self.defaults = defaults
        self.debounceInterval = debounceInterval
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

        googleBooks.searchBooks(query: query) { [weak self] result in
            DispatchQueue.main.async {
                guard let self, token == self.currentSearchToken else { return }
                if case .success(let books) = result, !books.isEmpty {
                    self.isLoading = false
                    self.completedQuery = query
                    self.books = Self.prioritizedByPreferredLanguage(books.uniqued())
                } else {
                    self.fetchFromOpenLibrary(offset: 0, isLoadMore: false, token: token)
                }
            }
        }
    }

    private func fetchFromOpenLibrary(offset: Int, isLoadMore: Bool, token: UUID) {
        if isLoadMore { isLoadingMore = true }
        let query = currentQuery

        openLibrary.searchBooks(query: query, offset: offset, limit: pageSize) { [weak self] result in
            DispatchQueue.main.async {
                guard let self, token == self.currentSearchToken else { return }
                self.isLoading = false
                self.isLoadingMore = false

                switch result {
                case .success(let page):
                    self.isPaginated = true
                    self.totalCount = page.totalCount
                    self.currentOffset = offset
                    self.completedQuery = query
                    let incoming = Self.prioritizedByPreferredLanguage(page.books)
                    self.books = ((isLoadMore ? self.books : []) + incoming).uniqued()
                case .failure(let error):
                    // Sonraki sayfa yüklenemezse eldeki sonuçlar korunur
                    guard !isLoadMore else {
                        self.loadMoreFailed = true
                        return
                    }
                    self.books = []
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

private extension Array where Element == BookClass {
    /// API'ler aynı kitabı iki kez döndürebiliyor; yinelenen id listeyi bozar
    func uniqued() -> [BookClass] {
        var seen = Set<String>()
        return filter { seen.insert($0.id).inserted }
    }
}
