import Foundation

class BookViewModel: ObservableObject {
    @Published var books: [BookClass] = []
    @Published var libraryBooks: [BookClass] = []
    @Published var wantToReadBooks: [BookClass] = []
    @Published var currentlyReadingBooks: [BookClass] = []  // Şu an okunuyor
    @Published var isLoading = false
    @Published var isLoadingMore = false
    @Published var errorMessage: String?
    @Published var actionErrorMessage: String?
    
    // Hibrit arama: Google Books birincil, Open Library fallback
    // Servisler protokol üzerinden enjekte edilir (test edilebilirlik için)
    private let openLibraryService: BookDetailProviding
    private let googleBooksService: BookSearchService
    private let firestoreService: BookLibraryService
    private var readIds: Set<String> = []

    init(
        googleBooksService: BookSearchService = GoogleBooksService(),
        openLibraryService: BookDetailProviding = OpenLibraryService(),
        firestoreService: BookLibraryService = FirestoreService()
    ) {
        self.googleBooksService = googleBooksService
        self.openLibraryService = openLibraryService
        self.firestoreService = firestoreService
    }

    // Sayfalama state'i
    private var currentQuery: String = ""
    private var currentOffset: Int = 0
    private var totalCount: Int = 0
    private let pageSize: Int = 40

    // Arama yarış durumu (race condition) koruması: her yeni arama benzersiz bir
    // token alır; eski aramanın geç dönen sonucu yeniyi ezmesin diye completion
    // içinde token karşılaştırılır. Callback tabanlı servislerde URLSessionTask
    // iptali yerine bu "generation" yaklaşımı kullanılır.
    private var currentSearchToken = UUID()

    /// Geçerli sonuçların hangi kaynaktan geldiği (sayfalama sadece Open Library'de destekleniyor)
    private enum SearchSource {
        case google
        case openLibrary
    }
    private var currentSource: SearchSource = .openLibrary

    var hasMoreResults: Bool {
        guard currentSource == .openLibrary else { return false }
        return currentOffset + pageSize < totalCount
    }
    
    // Detaylar için geçici cache
    var detailCache: [String: OpenLibraryWorkDetail] = [:]
    
    // MARK: - Helpers
    private func isRead(_ book: BookClass) -> Bool {
        readIds.contains(book.id)
    }
    
    private func isWantToRead(_ book: BookClass) -> Bool {
        wantToReadBooks.contains(where: { $0.id == book.id })
    }
    
    
    func searchBooks(query: String) {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        errorMessage = nil

        // Sayfalama state'ini sıfırla
        currentQuery = trimmed
        currentOffset = 0
        totalCount = 0

        // Yeni arama: eski (in-flight) sonuçları geçersiz kıl
        let token = UUID()
        currentSearchToken = token
        isLoadingMore = false

        guard !trimmed.isEmpty else {
            // Arama temizlenince sonuçları temizle
            isLoading = false
            books = []
            return
        }

        fetchSearchResults(query: trimmed, token: token)
    }

    func loadMoreResults() {
        guard !currentQuery.isEmpty,
              !isLoading,
              !isLoadingMore,
              hasMoreResults else { return }

        fetchFromOpenLibrary(query: currentQuery, offset: currentOffset + pageSize, isLoadMore: true, token: currentSearchToken)
    }
    
    private func filteredByQuery(_ books: [BookClass], query: String) -> [BookClass] {
        let tokens = query
            .lowercased()
            .split(whereSeparator: { $0.isWhitespace })
            .map(String.init)
        
        guard !tokens.isEmpty else { return books }
        
        return books.filter { book in
            let title = book.title.lowercased()
            let authors = book.authors.map { $0.lowercased() }
            let description = book.description.lowercased()
            
            return tokens.allSatisfy { token in
                title.contains(token)
                || authors.contains(where: { $0.contains(token) })
                || description.contains(token)
            }
        }
    }
    
    func addBook(_ book: BookClass) {
        actionErrorMessage = nil
        firestoreService.addBook(book) { [weak self] result in
            DispatchQueue.main.async {
                switch result {
                case .success:
                    guard let self else { return }
                    if !self.isRead(book) {
                        self.readIds.insert(book.id)
                        if self.libraryBooks.contains(where: { $0.id == book.id }) == false {
                            self.libraryBooks.append(book)
                        }
                    }
                case .failure(let error):
                    self?.actionErrorMessage = error.userFacingMessage
                }
            }
        }
    }
    
    func removeBook(_ bookId: String) {
        actionErrorMessage = nil
        firestoreService.removeBook(bookId) { [weak self] result in
            DispatchQueue.main.async {
                switch result {
                case .success:
                    self?.libraryBooks.removeAll { $0.id == bookId }
                    self?.readIds.remove(bookId)
                case .failure(let error):
                    self?.actionErrorMessage = error.userFacingMessage
                }
            }
        }
    }
    
    func updateReadRating(for book: BookClass, rating: Int?) {
        updateReadMeta(for: book, rating: rating, updateRating: true, review: nil, updateReview: false)
    }
    
    func updateReadReview(for book: BookClass, review: String) {
        updateReadMeta(for: book, rating: nil, updateRating: false, review: review, updateReview: true)
    }
    
    func addWantToRead(_ book: BookClass) {
        actionErrorMessage = nil
        firestoreService.addBookToWantToRead(book) { [weak self] result in
            DispatchQueue.main.async {
                switch result {
                case .success:
                    if self?.isWantToRead(book) == false {
                        self?.wantToReadBooks.append(book)
                    }
                case .failure(let error):
                    self?.actionErrorMessage = error.userFacingMessage
                }
            }
        }
    }
    
    func removeWantToRead(_ bookId: String) {
        actionErrorMessage = nil
        firestoreService.removeBookFromWantToRead(bookId) { [weak self] result in
            DispatchQueue.main.async {
                switch result {
                case .success:
                    self?.wantToReadBooks.removeAll { $0.id == bookId }
                case .failure(let error):
                    self?.actionErrorMessage = error.userFacingMessage
                }
            }
        }
    }
    
    func toggleWantToRead(_ book: BookClass) -> Bool {
        if isWantToRead(book) {
            removeWantToRead(book.id)
            return false
        } else {
            addWantToRead(book)
            return true
        }
    }
    
    func loadBooks() {
        isLoading = true
        errorMessage = nil
        firestoreService.loadBooks { [weak self] result in
            DispatchQueue.main.async {
                self?.isLoading = false
                switch result {
                case .success(let books):
                    self?.libraryBooks = books
                    self?.readIds = Set(books.map { $0.id })
                case .failure(let error):
                    self?.errorMessage = error.userFacingMessage
                }
            }
        }
    }
    
    func loadWantToReadBooks() {
        firestoreService.loadWantToReadBooks { [weak self] result in
            DispatchQueue.main.async {
                switch result {
                case .success(let books):
                    self?.wantToReadBooks = books
                case .failure(let error):
                    self?.errorMessage = error.userFacingMessage
                }
            }
        }
    }
    
    func loadCurrentlyReadingBooks() {
        firestoreService.loadCurrentlyReading { [weak self] result in
            DispatchQueue.main.async {
                switch result {
                case .success(let books):
                    self?.currentlyReadingBooks = books
                case .failure(let error):
                    self?.errorMessage = error.userFacingMessage
                }
            }
        }
    }
    
    // MARK: - Okuma Durumu Yazma İşlemleri

    /// Kitabı "Şu an okunuyor" listesine ekler ve okunacaktan düşer; güncel kaydı (varsa mevcut ilerlemesiyle) döndürür
    func addToCurrentlyReading(_ book: BookClass, completion: @escaping (BookClass?) -> Void) {
        actionErrorMessage = nil
        firestoreService.addToCurrentlyReading(book) { [weak self] result in
            DispatchQueue.main.async {
                switch result {
                case .success(let updatedBook):
                    self?.wantToReadBooks.removeAll { $0.id == updatedBook.id }
                    self?.currentlyReadingBooks.removeAll { $0.id == updatedBook.id }
                    self?.currentlyReadingBooks.append(updatedBook)
                    completion(updatedBook)
                case .failure(let error):
                    self?.actionErrorMessage = error.userFacingMessage
                    completion(nil)
                }
            }
        }
    }

    /// Kitabı "Şu an okunuyor" listesinden kaldırır
    func removeFromCurrentlyReading(_ bookId: String, completion: @escaping (Bool) -> Void) {
        actionErrorMessage = nil
        firestoreService.removeFromCurrentlyReading(bookId) { [weak self] result in
            DispatchQueue.main.async {
                switch result {
                case .success:
                    self?.currentlyReadingBooks.removeAll { $0.id == bookId }
                    completion(true)
                case .failure(let error):
                    self?.actionErrorMessage = error.userFacingMessage
                    completion(false)
                }
            }
        }
    }

    /// Kitabı verilen tarihle "Okundu" olarak işaretler
    func markAsRead(_ book: BookClass, readDate: Date, completion: @escaping (Bool) -> Void) {
        actionErrorMessage = nil
        firestoreService.markAsRead(book, readDate: readDate) { [weak self] result in
            DispatchQueue.main.async {
                switch result {
                case .success(let updatedBook):
                    self?.applyFinishedLocally(updatedBook)
                    completion(true)
                case .failure(let error):
                    self?.actionErrorMessage = error.userFacingMessage
                    completion(false)
                }
            }
        }
    }

    /// Okuma günlüğüne giriş ekler; güncellenmiş kitabı (otomatik "Okundu" taşınması dahil) geri döndürür
    func addReadingEntry(for book: BookClass, pagesRead: Int, note: String?, completion: @escaping (BookClass?) -> Void) {
        actionErrorMessage = nil
        firestoreService.addReadingEntry(for: book, pagesRead: pagesRead, note: note) { [weak self] result in
            DispatchQueue.main.async {
                switch result {
                case .success(let updatedBook):
                    if updatedBook.readingStatus == .read {
                        self?.applyFinishedLocally(updatedBook)
                    } else if let index = self?.currentlyReadingBooks.firstIndex(where: { $0.id == updatedBook.id }) {
                        self?.currentlyReadingBooks[index] = updatedBook
                    }
                    completion(updatedBook)
                case .failure(let error):
                    self?.actionErrorMessage = error.userFacingMessage
                    completion(nil)
                }
            }
        }
    }

    private func applyFinishedLocally(_ book: BookClass) {
        currentlyReadingBooks.removeAll { $0.id == book.id }
        wantToReadBooks.removeAll { $0.id == book.id }
        libraryBooks.removeAll { $0.id == book.id }
        libraryBooks.append(book)
        readIds.insert(book.id)
    }

    /// Kitabın kullanıcı listelerindeki kaydı (ilerleme, puan, yorum dahil); listelerde yoksa kitabın kendisi
    func storedVersion(of book: BookClass) -> BookClass {
        let readBook = libraryBooks.first { $0.id == book.id }
        guard let readingBook = currentlyReadingBooks.first(where: { $0.id == book.id }) else {
            return readBook ?? book
        }
        guard let readBook else { return readingBook }
        return readingBook.updatingUserMeta(userRating: readBook.userRating, userReview: readBook.userReview)
    }

    /// Tüm koleksiyonları yükle. `showsLoading: false` ekrandaki listeyi (ve açık
    /// navigasyonu) bozmadan arka planda tazeler.
    func loadAllCollections(showsLoading: Bool = true) {
        if showsLoading {
            isLoading = true
            errorMessage = nil
        }
        
        let group = DispatchGroup()
        
        group.enter()
        firestoreService.loadBooks { [weak self] result in
            DispatchQueue.main.async {
                if case .success(let books) = result {
                    self?.libraryBooks = books
                    self?.readIds = Set(books.map { $0.id })
                }
                group.leave()
            }
        }
        
        group.enter()
        firestoreService.loadWantToReadBooks { [weak self] result in
            DispatchQueue.main.async {
                if case .success(let books) = result {
                    self?.wantToReadBooks = books
                }
                group.leave()
            }
        }
        
        group.enter()
        firestoreService.loadCurrentlyReading { [weak self] result in
            DispatchQueue.main.async {
                if case .success(let books) = result {
                    self?.currentlyReadingBooks = books
                }
                group.leave()
            }
        }
        
        group.notify(queue: .main) { [weak self] in
            if showsLoading { self?.isLoading = false }
        }
    }
    
    // MARK: - Hibrit Arama (Google Books birincil, Open Library fallback)

    /// Yeni arama başlatır: önce Google Books denenir, boş/hatalı dönerse Open Library'ye düşülür
    private func fetchSearchResults(query: String, token: UUID) {
        isLoading = true
        errorMessage = nil

        googleBooksService.searchBooks(query: query) { [weak self] result in
            DispatchQueue.main.async {
                guard let self = self else { return }
                // Eski aramanın geç dönen sonucu yeniyi ezmesin
                guard token == self.currentSearchToken else { return }

                switch result {
                case .success(let books) where !books.isEmpty:
                    self.isLoading = false
                    self.currentSource = .google
                    self.currentOffset = 0
                    self.totalCount = books.count

                    let filtered = self.filteredByQuery(books, query: query)
                    let incoming = filtered.isEmpty ? books : filtered
                    self.books = self.prioritizedByPreferredLanguage(incoming)

                default:
                    // Google boş/hatalı döndüyse Open Library'ye düş
                    self.fetchFromOpenLibrary(query: query, offset: 0, isLoadMore: false, token: token)
                }
            }
        }
    }

    private func fetchFromOpenLibrary(query: String, offset: Int, isLoadMore: Bool, token: UUID) {
        if isLoadMore {
            isLoadingMore = true
        } else {
            isLoading = true
        }
        errorMessage = nil

        openLibraryService.searchBooks(query: query, offset: offset, limit: pageSize) { [weak self] result in
            DispatchQueue.main.async {
                guard let self = self else { return }
                // Eski aramanın geç dönen sonucu yeniyi ezmesin
                guard token == self.currentSearchToken else { return }

                if isLoadMore {
                    self.isLoadingMore = false
                } else {
                    self.isLoading = false
                }

                switch result {
                case .success(let searchResult):
                    self.currentSource = .openLibrary
                    self.totalCount = searchResult.totalCount
                    self.currentOffset = offset

                    let filtered = self.filteredByQuery(searchResult.books, query: query)
                    let incoming = filtered.isEmpty ? searchResult.books : filtered
                    let sorted = self.prioritizedByPreferredLanguage(incoming)

                    if isLoadMore {
                        let existingIds = Set(self.books.map { $0.id })
                        let uniqueNewBooks = sorted.filter { !existingIds.contains($0.id) }
                        self.books.append(contentsOf: uniqueNewBooks)
                    } else {
                        self.books = sorted
                    }

                case .failure(let error):
                    if !isLoadMore {
                        self.books = []
                    }
                    self.errorMessage = error.userFacingMessage
                }
            }
        }
    }

    /// Kullanıcının tercih ettiği dile göre sonuçları önceliklendirir (diğer diller elenmez, sadece geriye alınır)
    private func prioritizedByPreferredLanguage(_ books: [BookClass]) -> [BookClass] {
        let preferred3 = LanguagePreferenceManager.shared.preferredLanguage3
        // sorted(by:) Swift 5'ten beri stabildir; eşit öncelikli kitaplar arasında
        // API'nin relevance sırası korunur, sadece tercih edilen dil öne alınır
        return books.sorted { lhs, rhs in
            let lhsMatch = LanguagePreferenceManager.normalizedLanguageCode(lhs.language) == preferred3
            let rhsMatch = LanguagePreferenceManager.normalizedLanguageCode(rhs.language) == preferred3
            guard lhsMatch != rhsMatch else { return false }
            return lhsMatch
        }
    }
    
    // MARK: - Detail fetch for OpenLibrary works
    func fetchOpenLibraryDetail(for book: BookClass, completion: @escaping (OpenLibraryWorkDetail?) -> Void) {
        // Sadece Open Library id'leri için çalıştır
        guard book.id.contains("OL") else {
            completion(nil)
            return
        }
        
        if let cached = detailCache[book.id] {
            completion(cached)
            return
        }
        
        openLibraryService.fetchWorkDetails(workKey: book.id) { [weak self] result in
            DispatchQueue.main.async {
                switch result {
                case .success(let detail):
                    self?.detailCache[book.id] = detail
                    completion(detail)
                case .failure:
                    completion(nil)
                }
            }
        }
    }
    
    private func updateReadMeta(
        for book: BookClass,
        rating: Int?,
        updateRating: Bool,
        review: String?,
        updateReview: Bool
    ) {
        actionErrorMessage = nil
        
        firestoreService.updateReadMeta(
            for: book,
            rating: rating,
            updateRating: updateRating,
            review: review,
            updateReview: updateReview
        ) { [weak self] result in
            DispatchQueue.main.async {
                switch result {
                case .success:
                    self?.applyReadMetaLocally(
                        for: book,
                        rating: rating,
                        updateRating: updateRating,
                        review: review,
                        updateReview: updateReview
                    )
                case .failure(let error):
                    self?.actionErrorMessage = error.userFacingMessage
                }
            }
        }
    }
    
    private func applyReadMetaLocally(
        for book: BookClass,
        rating: Int?,
        updateRating: Bool,
        review: String?,
        updateReview: Bool
    ) {
        let trimmedReview = review?.trimmingCharacters(in: .whitespacesAndNewlines)
        let normalizedReview = (updateReview && (trimmedReview ?? "").isEmpty) ? nil : trimmedReview
        let baseBook = libraryBooks.first(where: { $0.id == book.id }) ?? book
        let nextRating = updateRating ? rating : baseBook.userRating
        let nextReview = updateReview ? normalizedReview : baseBook.userReview
        let updatedBook = baseBook.updatingUserMeta(userRating: nextRating, userReview: nextReview)
        
        if let index = libraryBooks.firstIndex(where: { $0.id == book.id }) {
            libraryBooks[index] = updatedBook
        } else {
            libraryBooks.append(updatedBook)
        }
        readIds.insert(book.id)
    }
}

// MARK: - Servis Protokolleri (bağımlılık enjeksiyonu / test edilebilirlik)

/// Google Books arama servisi soyutlaması
protocol BookSearchService {
    func searchBooks(query: String, completion: @escaping (Result<[BookClass], Error>) -> Void)
}

/// Open Library arama + detay servisi soyutlaması
protocol BookDetailProviding {
    func searchBooks(query: String, offset: Int, limit: Int, completion: @escaping (Result<SearchResult, Error>) -> Void)
    func fetchWorkDetails(workKey: String, completion: @escaping (Result<OpenLibraryWorkDetail, Error>) -> Void)
}

/// Firestore koleksiyon (Okundu/Okunacak/Okunuyor) CRUD soyutlaması
protocol BookLibraryService {
    func addBook(_ book: BookClass, completion: @escaping (Result<Void, Error>) -> Void)
    func removeBook(_ bookId: String, completion: @escaping (Result<Void, Error>) -> Void)
    func addBookToWantToRead(_ book: BookClass, completion: @escaping (Result<Void, Error>) -> Void)
    func removeBookFromWantToRead(_ bookId: String, completion: @escaping (Result<Void, Error>) -> Void)
    func loadBooks(completion: @escaping (Result<[BookClass], Error>) -> Void)
    func loadWantToReadBooks(completion: @escaping (Result<[BookClass], Error>) -> Void)
    func loadCurrentlyReading(completion: @escaping (Result<[BookClass], Error>) -> Void)
    func addToCurrentlyReading(_ book: BookClass, completion: @escaping (Result<BookClass, Error>) -> Void)
    func removeFromCurrentlyReading(_ bookId: String, completion: @escaping (Result<Void, Error>) -> Void)
    func markAsRead(_ book: BookClass, readDate: Date, completion: @escaping (Result<BookClass, Error>) -> Void)
    func addReadingEntry(for book: BookClass, pagesRead: Int, note: String?, completion: @escaping (Result<BookClass, Error>) -> Void)
    func updateReadMeta(for book: BookClass, rating: Int?, updateRating: Bool, review: String?, updateReview: Bool, completion: @escaping (Result<Void, Error>) -> Void)
}

extension GoogleBooksService: BookSearchService {}
extension OpenLibraryService: BookDetailProviding {}
extension FirestoreService: BookLibraryService {}
