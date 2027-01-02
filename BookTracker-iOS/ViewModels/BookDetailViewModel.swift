import UIKit

/// Detay ekranının kaynak API'lerden tamamlanan bilgileri: açıklama, türler ve öneriler
final class BookDetailViewModel: ObservableObject {
    @Published private(set) var description: String
    @Published private(set) var subjects: [String]
    @Published private(set) var coverURL: URL?
    /// Kaynağın vermediği sayfa sayısı için aynı dildeki başka baskının değeri
    @Published private(set) var suggestedPageCount: Int?
    @Published private(set) var authorBooks: [BookClass] = []
    @Published private(set) var similarBooks: [BookClass] = []
    /// Kapağı inmiş ve birbirinden farklı baskılar
    @Published private(set) var coverOptions: [BookClass] = []
    @Published private(set) var isLoadingCovers = false
    @Published private(set) var coversFailed = false

    private let book: BookClass
    private let googleBooks: BookSearchService
    private let openLibrary: BookDetailProviding
    private var hasLoaded = false
    private var hasLoadedCovers = false
    private var requestedCovers = Set<URL>()
    private var pendingCoverTasks = 0
    private var failedCoverSources = 0
    private let loadCover: (URL, @escaping (UIImage?) -> Void) -> Void
    private let limit = 10

    init(
        book: BookClass,
        googleBooks: BookSearchService = AppServices.shared.googleBooks,
        openLibrary: BookDetailProviding = AppServices.shared.openLibrary,
        loadCover: @escaping (URL, @escaping (UIImage?) -> Void) -> Void = CoverImageLoader.shared.load
    ) {
        self.book = book
        self.googleBooks = googleBooks
        self.openLibrary = openLibrary
        self.loadCover = loadCover
        description = BookClass.cleanedDescription(book.description)
        subjects = book.categories ?? []
        coverURL = book.largeImageURL
    }

    /// Türkçe kitabın tanıtım yazısı kaynakta başka dildeyse bunu söyler
    var descriptionLanguageNote: String? {
        let preferred = LanguagePreferenceManager.shared.preferredLanguage3
        guard LanguagePreferenceManager.normalizedLanguageCode(book.language) == preferred,
              let code = BookClass.languageCode(of: description), code != preferred else { return nil }
        return "Kaynaktaki tanıtım yazısı bu dilde: \(LanguagePreferenceManager.displayName(for: code))."
    }

    // MARK: - Kapaklar

    /// Kapaksız kitaba kendiliğinden konabilecek kapak; yazarı bilinmeyen eşleşmeye güvenilmez
    var suggestedCover: ImageLinks? {
        guard !book.authors.isEmpty else { return nil }
        return coverOptions.first { !$0.authors.isEmpty }?.imageLinks
    }

    func loadCovers() {
        guard !isLoadingCovers, !hasLoadedCovers else { return }
        isLoadingCovers = true
        coversFailed = false
        failedCoverSources = 0
        pendingCoverTasks = 2
        addCovers(from: book.allEditions)

        googleBooks.searchEditions(of: book) { [weak self] result in
            DispatchQueue.main.async { self?.receiveEditions(result) }
        }
        let query = [book.mainTitle, book.authorSurname].compactMap { $0 }.joined(separator: " ")
        openLibrary.searchBooks(query: query, offset: 0, limit: 40) { [weak self] result in
            DispatchQueue.main.async { self?.receiveEditions(result.map { $0.books }) }
        }
    }

    private func receiveEditions(_ result: Result<[BookClass], Error>) {
        switch result {
        case .success(let editions):
            let matches = editions.filter { $0.isSameWork(as: book) }
            addCovers(from: matches)
            suggestPageCount(from: matches)
        case .failure: failedCoverSources += 1
        }
        finishCoverTask()
    }

    private func suggestPageCount(from editions: [BookClass]) {
        guard book.pageCount ?? 0 <= 0, suggestedPageCount == nil, !book.authors.isEmpty else { return }
        let language = LanguagePreferenceManager.normalizedLanguageCode(book.language)
        suggestedPageCount = editions.first {
            $0.pageCount ?? 0 > 0 && !$0.authors.isEmpty
                && (book.language.isEmpty || LanguagePreferenceManager.normalizedLanguageCode($0.language) == language)
        }?.pageCount
    }

    /// Kapak ancak görseli indikten sonra seçenek olur; temsili kapak seçtirilmez
    private func addCovers(from editions: [BookClass]) {
        for edition in editions {
            guard let url = edition.displayImageURL, requestedCovers.insert(url).inserted else { continue }
            pendingCoverTasks += 1
            loadCover(url) { [weak self] image in
                guard let self else { return }
                if let image {
                    if image.looksLikeCover { self.coverOptions.append(edition) }
                } else {
                    self.requestedCovers.remove(url)
                }
                self.finishCoverTask()
            }
        }
    }

    private func finishCoverTask() {
        pendingCoverTasks -= 1
        guard pendingCoverTasks == 0 else { return }
        isLoadingCovers = false
        coversFailed = failedCoverSources == 2
        hasLoadedCovers = !coversFailed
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
            if description.isEmpty, !book.isLocalRecord { loadDescription() }
            loadSimilarBooks()
        }
        loadAuthorBooks()
        if book.displayImageURL == nil || book.pageCount ?? 0 <= 0 { loadCovers() }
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
