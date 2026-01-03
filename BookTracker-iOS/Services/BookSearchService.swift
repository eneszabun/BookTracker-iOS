import Foundation

/// Hibrit arama servisi: Google Books birincil, Open Library fallback
/// Detay ve öneri işlemleri için Open Library kullanılır
class BookSearchService {
    static let shared = BookSearchService()
    
    private let googleBooksService = GoogleBooksService()
    private let openLibraryService = OpenLibraryService()
    
    // MARK: - Arama Stratejisi
    enum SearchStrategy {
        case googleFirst      // Google Books birincil, Open Library fallback
        case openLibraryFirst // Open Library birincil, Google Books fallback
        case googleOnly       // Sadece Google Books
        case openLibraryOnly  // Sadece Open Library
    }
    
    private var strategy: SearchStrategy = .googleFirst
    
    // MARK: - Sayfalama State
    private var currentQuery: String = ""
    private var currentOffset: Int = 0
    private var totalCount: Int = 0
    private let pageSize: Int = 40
    private var lastUsedAPI: APISource = .google
    
    enum APISource {
        case google
        case openLibrary
    }
    
    var hasMoreResults: Bool {
        // Open Library için sayfalama desteği var, Google Books için sınırlı
        if lastUsedAPI == .openLibrary {
            return currentOffset + pageSize < totalCount
        }
        return false // Google Books sayfalama için ayrı mekanizma gerekir
    }
    
    // MARK: - Ana Arama Fonksiyonu
    func searchBooks(
        query: String,
        offset: Int = 0,
        completion: @escaping (Result<HybridSearchResult, Error>) -> Void
    ) {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            completion(.success(HybridSearchResult(books: [], totalCount: 0, source: .google)))
            return
        }
        
        // Yeni arama mı kontrol et
        if offset == 0 {
            currentQuery = trimmed
            currentOffset = 0
            totalCount = 0
        }
        
        switch strategy {
        case .googleFirst:
            searchWithGoogleFirst(query: trimmed, offset: offset, completion: completion)
        case .openLibraryFirst:
            searchWithOpenLibraryFirst(query: trimmed, offset: offset, completion: completion)
        case .googleOnly:
            searchGoogleOnly(query: trimmed, completion: completion)
        case .openLibraryOnly:
            searchOpenLibraryOnly(query: trimmed, offset: offset, completion: completion)
        }
    }
    
    // MARK: - Daha Fazla Yükle (Sayfalama)
    func loadMoreResults(completion: @escaping (Result<HybridSearchResult, Error>) -> Void) {
        guard !currentQuery.isEmpty, hasMoreResults else {
            completion(.success(HybridSearchResult(books: [], totalCount: totalCount, source: lastUsedAPI)))
            return
        }
        
        let nextOffset = currentOffset + pageSize
        
        // Sayfalama sadece Open Library'de destekleniyor
        if lastUsedAPI == .openLibrary {
            openLibraryService.searchBooks(query: currentQuery, offset: nextOffset, limit: pageSize) { [weak self] result in
                guard let self = self else { return }
                switch result {
                case .success(let searchResult):
                    self.currentOffset = nextOffset
                    self.totalCount = searchResult.totalCount
                    completion(.success(HybridSearchResult(
                        books: searchResult.books,
                        totalCount: searchResult.totalCount,
                        source: .openLibrary
                    )))
                case .failure(let error):
                    completion(.failure(error))
                }
            }
        } else {
            completion(.success(HybridSearchResult(books: [], totalCount: 0, source: .google)))
        }
    }
    
    // MARK: - Private: Google First Strategy
    private func searchWithGoogleFirst(
        query: String,
        offset: Int,
        completion: @escaping (Result<HybridSearchResult, Error>) -> Void
    ) {
        // İlk sayfa için Google Books dene
        if offset == 0 {
            googleBooksService.searchBooks(query: query) { [weak self] result in
                guard let self = self else { return }
                switch result {
                case .success(let books):
                    if books.isEmpty {
                        // Google'dan sonuç yoksa Open Library'ye fallback
                        self.fallbackToOpenLibrary(query: query, offset: offset, completion: completion)
                    } else {
                        self.lastUsedAPI = .google
                        self.currentOffset = 0
                        self.totalCount = books.count // Google Books toplam sayı vermez
                        completion(.success(HybridSearchResult(
                            books: books,
                            totalCount: books.count,
                            source: .google
                        )))
                    }
                case .failure:
                    // Google hata verirse Open Library'ye fallback
                    self.fallbackToOpenLibrary(query: query, offset: offset, completion: completion)
                }
            }
        } else {
            // Sayfalama için Open Library kullan
            fallbackToOpenLibrary(query: query, offset: offset, completion: completion)
        }
    }
    
    // MARK: - Private: Open Library First Strategy
    private func searchWithOpenLibraryFirst(
        query: String,
        offset: Int,
        completion: @escaping (Result<HybridSearchResult, Error>) -> Void
    ) {
        openLibraryService.searchBooks(query: query, offset: offset, limit: pageSize) { [weak self] result in
            guard let self = self else { return }
            switch result {
            case .success(let searchResult):
                if searchResult.books.isEmpty && offset == 0 {
                    // Open Library'den sonuç yoksa Google'a fallback
                    self.fallbackToGoogle(query: query, completion: completion)
                } else {
                    self.lastUsedAPI = .openLibrary
                    self.currentOffset = offset
                    self.totalCount = searchResult.totalCount
                    completion(.success(HybridSearchResult(
                        books: searchResult.books,
                        totalCount: searchResult.totalCount,
                        source: .openLibrary
                    )))
                }
            case .failure:
                // Open Library hata verirse Google'a fallback
                self.fallbackToGoogle(query: query, completion: completion)
            }
        }
    }
    
    // MARK: - Private: Single API Strategies
    private func searchGoogleOnly(
        query: String,
        completion: @escaping (Result<HybridSearchResult, Error>) -> Void
    ) {
        googleBooksService.searchBooks(query: query) { [weak self] result in
            self?.lastUsedAPI = .google
            switch result {
            case .success(let books):
                completion(.success(HybridSearchResult(books: books, totalCount: books.count, source: .google)))
            case .failure(let error):
                completion(.failure(error))
            }
        }
    }
    
    private func searchOpenLibraryOnly(
        query: String,
        offset: Int,
        completion: @escaping (Result<HybridSearchResult, Error>) -> Void
    ) {
        openLibraryService.searchBooks(query: query, offset: offset, limit: pageSize) { [weak self] result in
            guard let self = self else { return }
            self.lastUsedAPI = .openLibrary
            switch result {
            case .success(let searchResult):
                self.currentOffset = offset
                self.totalCount = searchResult.totalCount
                completion(.success(HybridSearchResult(
                    books: searchResult.books,
                    totalCount: searchResult.totalCount,
                    source: .openLibrary
                )))
            case .failure(let error):
                completion(.failure(error))
            }
        }
    }
    
    // MARK: - Private: Fallback Methods
    private func fallbackToOpenLibrary(
        query: String,
        offset: Int,
        completion: @escaping (Result<HybridSearchResult, Error>) -> Void
    ) {
        print("[BookSearchService] Falling back to Open Library...")
        openLibraryService.searchBooks(query: query, offset: offset, limit: pageSize) { [weak self] result in
            guard let self = self else { return }
            switch result {
            case .success(let searchResult):
                self.lastUsedAPI = .openLibrary
                self.currentOffset = offset
                self.totalCount = searchResult.totalCount
                completion(.success(HybridSearchResult(
                    books: searchResult.books,
                    totalCount: searchResult.totalCount,
                    source: .openLibrary
                )))
            case .failure(let error):
                completion(.failure(error))
            }
        }
    }
    
    private func fallbackToGoogle(
        query: String,
        completion: @escaping (Result<HybridSearchResult, Error>) -> Void
    ) {
        print("[BookSearchService] Falling back to Google Books...")
        googleBooksService.searchBooks(query: query) { [weak self] result in
            self?.lastUsedAPI = .google
            switch result {
            case .success(let books):
                completion(.success(HybridSearchResult(books: books, totalCount: books.count, source: .google)))
            case .failure(let error):
                completion(.failure(error))
            }
        }
    }
    
    // MARK: - Detay ve Öneri İşlemleri (Open Library)
    func fetchAuthorWorks(authorKey: String, limit: Int = 8, completion: @escaping (Result<[BookClass], Error>) -> Void) {
        openLibraryService.fetchAuthorWorks(authorKey: authorKey, limit: limit, completion: completion)
    }
    
    func fetchBooksBySubject(subject: String, limit: Int = 8, completion: @escaping (Result<[BookClass], Error>) -> Void) {
        openLibraryService.fetchBooksBySubject(subject: subject, limit: limit, completion: completion)
    }
    
    func fetchWorkDetails(workKey: String, completion: @escaping (Result<OpenLibraryWorkDetail, Error>) -> Void) {
        openLibraryService.fetchWorkDetails(workKey: workKey, completion: completion)
    }
    
    func fetchBookByISBN(isbn: String, completion: @escaping (Result<BookClass?, Error>) -> Void) {
        openLibraryService.fetchBookByISBN(isbn: isbn, completion: completion)
    }
    
    // MARK: - Strateji Değiştirme
    func setStrategy(_ newStrategy: SearchStrategy) {
        strategy = newStrategy
    }
    
    func getCurrentStrategy() -> SearchStrategy {
        return strategy
    }
}

// MARK: - Hibrit Arama Sonucu
struct HybridSearchResult {
    let books: [BookClass]
    let totalCount: Int
    let source: BookSearchService.APISource
    
    var hasMore: Bool {
        books.count < totalCount
    }
}

