import Foundation

/// Detay ekranının kaynak API'lerden tamamlanan bilgileri: açıklama, türler ve öneriler
final class BookDetailViewModel: ObservableObject {
    @Published private(set) var description: String
    @Published private(set) var subjects: [String]
    @Published private(set) var coverURL: URL?
    @Published private(set) var authorBooks: [BookClass] = []
    @Published private(set) var similarBooks: [BookClass] = []

    private let book: BookClass
    private let googleBooks: BookSearchService
    private let openLibrary: BookDetailProviding
    private var hasLoaded = false
    private let limit = 10

    init(
        book: BookClass,
        googleBooks: BookSearchService = AppServices.shared.googleBooks,
        openLibrary: BookDetailProviding = AppServices.shared.openLibrary
    ) {
        self.book = book
        self.googleBooks = googleBooks
        self.openLibrary = openLibrary
        description = BookClass.cleanedDescription(book.description)
        subjects = book.categories ?? []
        coverURL = book.largeImageURL
    }

    func load() {
        guard !hasLoaded else { return }
        hasLoaded = true

        if book.isFromOpenLibrary {
            openLibrary.fetchWorkDetails(for: book) { [weak self] result in
                DispatchQueue.main.async {
                    guard let self else { return }
                    if case .success(let detail) = result { self.apply(detail) }
                    self.loadSimilarBooks()
                }
            }
        } else {
            if description.isEmpty { loadDescription() }
            loadSimilarBooks()
        }
        loadAuthorBooks()
    }

    /// Arkadaş kütüphanesinden açılan kitaplar açıklamasız gelir
    private func loadDescription() {
        googleBooks.fetchBook(id: book.id) { [weak self] result in
            DispatchQueue.main.async {
                guard let self, case .success(let fullBook) = result else { return }
                self.description = BookClass.cleanedDescription(fullBook.description)
            }
        }
    }

    private func apply(_ detail: OpenLibraryWorkDetail) {
        let text = BookClass.cleanedDescription(detail.description?.text ?? "")
        if !text.isEmpty { description = text }
        if let detailSubjects = detail.subjects, !detailSubjects.isEmpty { subjects = detailSubjects }
        if coverURL == nil, let coverId = detail.covers?.first(where: { $0 > 0 }) {
            coverURL = URL(string: "https://covers.openlibrary.org/b/id/\(coverId)-L.jpg")
        }
    }

    private func loadAuthorBooks() {
        let handle: (Result<[BookClass], Error>) -> Void = { [weak self] result in
            DispatchQueue.main.async {
                guard let self, case .success(let books) = result else { return }
                self.authorBooks = self.recommendations(from: books)
            }
        }

        if book.isFromOpenLibrary, let authorKey = book.authorKey, !authorKey.isEmpty {
            openLibrary.fetchAuthorWorks(authorKey: authorKey, limit: limit) { [book] result in
                // Bu uç nokta yazar adını döndürmez
                handle(result.map { $0.map { $0.withAuthors(book.authors) } })
            }
        } else if let author = book.authors.first {
            googleBooks.searchBooksByAuthor(author: author, excludeBookId: book.id, limit: limit, completion: handle)
        }
    }

    private func loadSimilarBooks() {
        guard let subject = subjects.first?.trimmingCharacters(in: .whitespacesAndNewlines), !subject.isEmpty else { return }
        let handle: (Result<[BookClass], Error>) -> Void = { [weak self] result in
            DispatchQueue.main.async {
                guard let self, case .success(let books) = result else { return }
                self.similarBooks = self.recommendations(from: books)
            }
        }

        if book.isFromOpenLibrary {
            openLibrary.fetchBooksBySubject(subject: subject, limit: limit, completion: handle)
        } else {
            googleBooks.searchBooksByCategory(category: subject, excludeBookId: book.id, limit: limit, completion: handle)
        }
    }

    /// Kitabın kendisini ve aynı başlıklı diğer baskılarını ayıklar
    private func recommendations(from books: [BookClass]) -> [BookClass] {
        var seenTitles: Set<String> = [BookListFilter.normalized(book.title)]
        return books.filter {
            $0.id != book.id && $0.id != book.openLibraryWorkKey
                && seenTitles.insert(BookListFilter.normalized($0.title)).inserted
        }
    }
}
