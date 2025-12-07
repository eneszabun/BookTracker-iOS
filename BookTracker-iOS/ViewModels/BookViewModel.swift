import Foundation

class BookViewModel: ObservableObject {
    @Published var books: [BookClass] = []
    @Published var wantToReadBooks: [BookClass] = []
    @Published var isLoading = false
    @Published var errorMessage: String?
    
    private let googleBooksService = GoogleBooksService()
    private let firestoreService = FirestoreService()
    
    func searchBooks(query: String) {
        guard !query.isEmpty else {
            books = []
            errorMessage = nil
            return
        }
        
        isLoading = true
        errorMessage = nil
        googleBooksService.searchBooks(query: query) { [weak self] result in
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
                    self?.books.append(book)
                case .failure(let error):
                    self?.errorMessage = error.localizedDescription
                }
            }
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
        firestoreService.loadWantToReadBooks { [weak self] result in
            switch result {
            case .success(let books):
                self?.wantToReadBooks = books
            case .failure(let error):
                self?.errorMessage = error.localizedDescription
            }
        }
    }
}
