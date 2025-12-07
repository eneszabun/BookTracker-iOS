import Foundation

class BookViewModel: ObservableObject {
    @Published var books: [BookClass] = []
    @Published var wantToReadBooks: [BookClass] = []
    @Published var isLoading = false
    @Published var errorMessage: String?
    
    private let googleBooksService = GoogleBooksService()
    private let firestoreService = FirestoreService()
    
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
        
        isLoading = true
        errorMessage = nil
        googleBooksService.searchBooks(query: trimmed) { [weak self] result in
            DispatchQueue.main.async {
                self?.isLoading = false
                switch result {
                case .success(let books):
                    self?.books = books
                case .failure(let error):
                    self?.books = []
                    self?.errorMessage = error.localizedDescription
                }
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
}
