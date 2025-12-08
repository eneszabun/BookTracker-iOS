import Foundation

class BookViewModel: ObservableObject {
    @Published var books: [BookClass] = []
    @Published var wantToReadBooks: [BookClass] = []
    @Published var isLoading = false
    @Published var errorMessage: String?
    
    private let googleBooksService = GoogleBooksService()
    private let openLibraryService = OpenLibraryService()
    private let firestoreService = FirestoreService()
    
    // Detaylar için geçici cache
    var detailCache: [String: OpenLibraryWorkDetail] = [:]
    
    // MARK: - Helpers
    private func isRead(_ book: BookClass) -> Bool {
        books.contains(where: { $0.id == book.id })
    }
    
    private func isWantToRead(_ book: BookClass) -> Bool {
        wantToReadBooks.contains(where: { $0.id == book.id })
    }
    
    func searchBooks(query: String) {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            // Arama temizlenince kullanıcının kayıtlı kitaplarını getir
            loadBooks()
            return
        }
        
        errorMessage = nil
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
        firestoreService.addBook(book) { [weak self] result in
            DispatchQueue.main.async {
                switch result {
                case .success:
                    if self?.isRead(book) == false {
                        self?.books.append(book)
                    }
                case .failure(let error):
                    self?.errorMessage = error.localizedDescription
                }
            }
        }
    }
    
    func removeBook(_ bookId: String) {
        firestoreService.removeBook(bookId) { [weak self] result in
            DispatchQueue.main.async {
                switch result {
                case .success:
                    self?.books.removeAll { $0.id == bookId }
                case .failure(let error):
                    self?.errorMessage = error.localizedDescription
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
    
    func addWantToRead(_ book: BookClass) {
        firestoreService.addBookToWantToRead(book) { [weak self] result in
            DispatchQueue.main.async {
                switch result {
                case .success:
                    if self?.isWantToRead(book) == false {
                        self?.wantToReadBooks.append(book)
                    }
                case .failure(let error):
                    self?.errorMessage = error.localizedDescription
                }
            }
        }
    }
    
    func removeWantToRead(_ bookId: String) {
        firestoreService.removeBookFromWantToRead(bookId) { [weak self] result in
            DispatchQueue.main.async {
                switch result {
                case .success:
                    self?.wantToReadBooks.removeAll { $0.id == bookId }
                case .failure(let error):
                    self?.errorMessage = error.localizedDescription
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
        firestoreService.loadBooks { [weak self] result in
            DispatchQueue.main.async {
                self?.isLoading = false
                switch result {
                case .success(let books):
                    self?.books = books
                case .failure(let error):
                    self?.errorMessage = error.localizedDescription
                }
            }
        }
    }
    
    func loadWantToReadBooks() {
        isLoading = true
        firestoreService.loadWantToReadBooks { [weak self] result in
            DispatchQueue.main.async {
                self?.isLoading = false
                switch result {
                case .success(let books):
                    self?.wantToReadBooks = books
                case .failure(let error):
                    self?.errorMessage = error.localizedDescription
                }
            }
        }
    }
    
    private func fetchFromOpenLibrary(query: String) {
        isLoading = true
        openLibraryService.searchBooks(query: query) { [weak self] result in
            DispatchQueue.main.async {
                switch result {
                case .success(let books):
                    let filtered = self?.filteredByQuery(books, query: query) ?? books
                    self?.isLoading = false
                    // OpenLibrary sonuçları varsa onları göster; tamamen boşsa Google'a düş
                    if filtered.isEmpty && books.isEmpty {
                        self?.fetchFromGoogleBooks(query: query)
                    } else if filtered.isEmpty {
                        self?.books = books
                    } else {
                        self?.books = filtered
                    }
                case .failure:
                    self?.fetchFromGoogleBooks(query: query)
                }
            }
        }
    }
    
    private func fetchFromGoogleBooks(query: String) {
        isLoading = true
        googleBooksService.searchBooks(query: query) { [weak self] result in
            DispatchQueue.main.async {
                self?.isLoading = false
                switch result {
                case .success(let books):
                    self?.books = self?.filteredByQuery(books, query: query) ?? books
                case .failure(let error):
                    self?.books = []
                    self?.errorMessage = error.localizedDescription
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
}
