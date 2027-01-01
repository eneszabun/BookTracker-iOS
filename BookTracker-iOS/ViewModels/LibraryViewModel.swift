import Foundation

/// Kullanıcının üç listesinin tek kaynağı. Bütün ekranlar aynı örneği paylaşır;
/// listeler servisin canlı dinlemesinden beslenir.
final class LibraryViewModel: ObservableObject {
    @Published private(set) var readBooks: [BookClass] = []
    @Published private(set) var wantToReadBooks: [BookClass] = []
    @Published private(set) var currentlyReadingBooks: [BookClass] = []
    @Published private(set) var isLoading = true
    /// Üzerinde işlem süren kitaplar; çift dokunuşla iki kez yazılmasını önler
    @Published private(set) var busyBookIds: Set<String> = []
    @Published var errorMessage: String?
    @Published var actionErrorMessage: String?
    /// Kaydedilemeyen yorumlar; yorum ekranı yeniden açılınca metin geri gelir
    @Published var unsavedReviews: [String: String] = [:]

    /// Üç liste de yüklendikten sonra her değişiklikte çağrılır
    var onChange: ((SharedLibrary) -> Void)?

    private let service: LibraryService
    private var observations: [LibraryObservation] = []
    private var loadedLists: Set<BookList> = []

    init(service: LibraryService = AppServices.shared.library) {
        self.service = service
    }

    // MARK: - Yükleme

    func start() {
        guard observations.isEmpty else { return }
        reload()
    }

    func reload() {
        observations = []
        loadedLists = []
        errorMessage = nil
        isLoading = true
        observations = BookList.allCases.map { list in
            service.observe(list) { [weak self] result in
                DispatchQueue.main.async { self?.receive(result, for: list) }
            }
        }
    }

    private func receive(_ result: Result<[BookClass], Error>, for list: BookList) {
        switch result {
        case .success(let books):
            setBooks(books, for: list)
            loadedLists.insert(list)
            if loadedLists.count == BookList.allCases.count {
                isLoading = false
                onChange?(SharedLibrary(reading: currentlyReadingBooks, wantToRead: wantToReadBooks, read: readBooks))
            }
        case .failure(let error):
            // Dinleme hatayla sonlanır; kullanıcı "Tekrar Dene" ile yeniden başlatır
            errorMessage = error.userFacingMessage
            isLoading = false
        }
    }

    private func setBooks(_ books: [BookClass], for list: BookList) {
        switch list {
        case .read:
            readBooks = books.sorted { ($0.readDate ?? .distantPast, $1.title) > ($1.readDate ?? .distantPast, $0.title) }
        case .wantToRead:
            wantToReadBooks = books.sorted { $0.title < $1.title }
        case .currentlyReading:
            currentlyReadingBooks = books.sorted { $0.lastActivityDate > $1.lastActivityDate }
        }
    }

    private func books(in list: BookList) -> [BookClass] {
        switch list {
        case .read: return readBooks
        case .wantToRead: return wantToReadBooks
        case .currentlyReading: return currentlyReadingBooks
        }
    }

    // MARK: - Sorgular

    /// Tekrar okunan kitap hem "Okundu" hem "Okunuyor"da bulunur; etkin durum okunuyordur
    func status(of bookId: String) -> ReadingStatus? {
        if currentlyReadingBooks.contains(where: { $0.id == bookId }) { return .reading }
        if readBooks.contains(where: { $0.id == bookId }) { return .read }
        if wantToReadBooks.contains(where: { $0.id == bookId }) { return .wantToRead }
        return nil
    }

    /// Kitabın listelerdeki kaydı (ilerleme, puan, yorum dahil); listelerde yoksa kitabın kendisi
    func storedVersion(of book: BookClass) -> BookClass {
        let readBook = readBooks.first { $0.id == book.id }
        guard let readingBook = currentlyReadingBooks.first(where: { $0.id == book.id }) else {
            return readBook ?? wantToReadBooks.first { $0.id == book.id } ?? book
        }
        guard let readBook else { return readingBook }
        return readingBook.updatingUserMeta(userRating: readBook.userRating, userReview: readBook.userReview)
    }

    /// Baskılardan biri listelerdeyse onun kaydı; arama sonucu kitabın eklendiğini böyle bilir
    func savedEdition(of book: BookClass) -> BookClass? {
        book.allEditions.first { status(of: $0.id) != nil }.map(storedVersion)
    }

    func isBusy(_ bookId: String) -> Bool {
        busyBookIds.contains(bookId)
    }

    // MARK: - İşlemler

    func addToWantToRead(_ book: BookClass) {
        actionErrorMessage = nil
        service.add(book, to: .wantToRead) { [weak self] result in
            self?.reportFailure(of: result)
        }
    }

    func remove(_ book: BookClass, from list: BookList) {
        actionErrorMessage = nil
        service.remove(book.id, from: list) { [weak self] result in
            self?.reportFailure(of: result)
        }
    }

    func startReading(_ book: BookClass, completion: @escaping (BookClass?) -> Void = { _ in }) {
        perform(on: book, completion: completion) { self.service.startReading(book, completion: $0) }
    }

    func addReadingEntry(for book: BookClass, pagesRead: Int, note: String?, completion: @escaping (BookClass?) -> Void = { _ in }) {
        perform(on: book, completion: completion) {
            self.service.addReadingEntry(for: book, pagesRead: pagesRead, note: note, completion: $0)
        }
    }

    func removeReadingEntry(_ entryId: String, from book: BookClass, completion: @escaping (BookClass?) -> Void = { _ in }) {
        perform(on: book, completion: completion) {
            self.service.removeReadingEntry(entryId, from: book, completion: $0)
        }
    }

    func markAsRead(_ book: BookClass, readDate: Date, completion: @escaping (BookClass?) -> Void = { _ in }) {
        perform(on: book, completion: completion) {
            self.service.markAsRead(book, readDate: readDate, completion: $0)
        }
    }

    func updatePageCount(for book: BookClass, pageCount: Int) {
        let currentPage = storedVersion(of: book).currentPage ?? 0
        guard pageCount <= 0 || pageCount >= currentPage else {
            actionErrorMessage = "Zaten \(currentPage). sayfadasın; toplam sayfa bundan az olamaz."
            return
        }
        actionErrorMessage = nil
        service.updatePageCount(for: book.id, pageCount: pageCount) { [weak self] result in
            self?.reportFailure(of: result)
        }
    }

    func updateCover(for book: BookClass, imageLinks: ImageLinks) {
        actionErrorMessage = nil
        let lists = BookList.allCases.filter { books(in: $0).contains { $0.id == book.id } }
        service.updateCover(for: book.id, in: lists, imageLinks: imageLinks) { [weak self] result in
            self?.reportFailure(of: result)
        }
    }

    func updateRating(for book: BookClass, rating: Int?) {
        actionErrorMessage = nil
        service.updateReadMeta(for: book, rating: rating, updateRating: true, review: nil, updateReview: false) { [weak self] result in
            self?.reportFailure(of: result)
        }
    }

    func updateReview(for book: BookClass, review: String) {
        actionErrorMessage = nil
        unsavedReviews[book.id] = nil
        service.updateReadMeta(for: book, rating: nil, updateRating: false, review: review, updateReview: true) { [weak self] result in
            guard case .failure = result else { return }
            DispatchQueue.main.async {
                self?.unsavedReviews[book.id] = review
                self?.actionErrorMessage = "Yorumun kaydedilemedi, yazdığın metin duruyor."
            }
        }
    }

    // MARK: - Yardımcılar

    private func perform(
        on book: BookClass,
        completion: @escaping (BookClass?) -> Void,
        operation: (@escaping (Result<BookClass, Error>) -> Void) -> Void
    ) {
        guard !busyBookIds.contains(book.id) else { return }
        actionErrorMessage = nil
        busyBookIds.insert(book.id)

        operation { [weak self] result in
            DispatchQueue.main.async {
                guard let self else { return }
                self.busyBookIds.remove(book.id)
                switch result {
                case .success(let updated):
                    self.place(updated)
                    completion(updated)
                case .failure(let error):
                    self.actionErrorMessage = error.userFacingMessage
                    completion(nil)
                }
            }
        }
    }

    /// Dinleme yeni durumu birkaç yüz ms sonra bildirir; ekran o arada eski hâle dönmesin
    private func place(_ book: BookClass) {
        let target: BookList = book.readingStatus == .read ? .read : .currentlyReading
        setBooks(wantToReadBooks.filter { $0.id != book.id }, for: .wantToRead)
        setBooks(currentlyReadingBooks.filter { $0.id != book.id }, for: .currentlyReading)
        setBooks(books(in: target).filter { $0.id != book.id } + [book], for: target)
    }

    private func reportFailure(of result: Result<Void, Error>) {
        guard case .failure(let error) = result else { return }
        DispatchQueue.main.async { self.actionErrorMessage = error.userFacingMessage }
    }
}

private extension BookClass {
    var lastActivityDate: Date {
        readingEntries?.map { $0.date }.max() ?? startedReadingDate ?? .distantPast
    }
}
