import Foundation

class BookViewModel: ObservableObject {
    @Published var books: [BookClass] = []
    @Published var libraryBooks: [BookClass] = []
    @Published var wantToReadBooks: [BookClass] = []
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var actionErrorMessage: String?
    
    private let openLibraryService = OpenLibraryService()
    private let firestoreService = FirestoreService()
    private var readIds: Set<String> = []
    
    // Detaylar için geçici cache
    var detailCache: [String: OpenLibraryWorkDetail] = [:]
    
    // MARK: - Helpers
    private func isRead(_ book: BookClass) -> Bool {
        readIds.contains(book.id)
    }
    
    private func isWantToRead(_ book: BookClass) -> Bool {
        wantToReadBooks.contains(where: { $0.id == book.id })
    }
    
    
    func searchBooks(query: String, allowLocalFallbackOnEmpty: Bool = true) {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        errorMessage = nil
        guard !trimmed.isEmpty else {
            if allowLocalFallbackOnEmpty {
                // Arama temizlenince kullanıcının kayıtlı kitaplarını getir
                books = libraryBooks
            } else {
                // Boş aramada sonuç göstermeyelim
                books = []
            }
            return
        }
        
        fetchFromOpenLibrary(query: trimmed)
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
        isLoading = true
        errorMessage = nil
        firestoreService.loadWantToReadBooks { [weak self] result in
            DispatchQueue.main.async {
                self?.isLoading = false
                switch result {
                case .success(let books):
                    self?.wantToReadBooks = books
                case .failure(let error):
                    self?.errorMessage = error.userFacingMessage
                }
            }
        }
    }
    
    private func fetchFromOpenLibrary(query: String) {
        isLoading = true
        errorMessage = nil
        openLibraryService.searchBooks(query: query) { [weak self] result in
            DispatchQueue.main.async {
                switch result {
                case .success(let books):
                    let filtered = self?.filteredByQuery(books, query: query) ?? books
                    self?.isLoading = false
                    if filtered.isEmpty {
                        self?.books = books
                    } else {
                        self?.books = filtered
                    }
                case .failure(let error):
                    self?.isLoading = false
                    self?.books = []
                    self?.errorMessage = error.userFacingMessage
                }
            }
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
