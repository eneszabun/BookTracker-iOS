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
    private let openLibraryService = OpenLibraryService()
    private let googleBooksService = GoogleBooksService()
    private let firestoreService = FirestoreService()
    private var readIds: Set<String> = []

    // Sayfalama state'i
    private var currentQuery: String = ""
    private var currentOffset: Int = 0
    private var totalCount: Int = 0
    private let pageSize: Int = 40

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
        
        guard !trimmed.isEmpty else {
            // Arama temizlenince sonuçları temizle
            books = []
            return
        }

        fetchSearchResults(query: trimmed)
    }
    
    func loadMoreResults() {
        guard !currentQuery.isEmpty,
              !isLoading,
              !isLoadingMore,
              hasMoreResults else { return }
        
        fetchFromOpenLibrary(query: currentQuery, offset: currentOffset + pageSize, isLoadMore: true)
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
    
    func toggleRead(_ book: BookClass) -> Bool {
        if isRead(book) {
            removeBook(book.id)
            return false
        } else {
            addBook(book)
            return true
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
    
    /// Tüm koleksiyonları yükle
    func loadAllCollections() {
        isLoading = true
        errorMessage = nil
        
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
            self?.isLoading = false
        }
    }
    
    // MARK: - Hibrit Arama (Google Books birincil, Open Library fallback)

    /// Yeni arama başlatır: önce Google Books denenir, boş/hatalı dönerse Open Library'ye düşülür
    private func fetchSearchResults(query: String) {
        isLoading = true
        errorMessage = nil

        googleBooksService.searchBooks(query: query) { [weak self] result in
            DispatchQueue.main.async {
                guard let self = self else { return }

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
                    self.fetchFromOpenLibrary(query: query, offset: 0, isLoadMore: false)
                }
            }
        }
    }

    private func fetchFromOpenLibrary(query: String, offset: Int, isLoadMore: Bool) {
        if isLoadMore {
            isLoadingMore = true
        } else {
            isLoading = true
        }
        errorMessage = nil

        openLibraryService.searchBooks(query: query, offset: offset, limit: pageSize) { [weak self] result in
            DispatchQueue.main.async {
                guard let self = self else { return }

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
