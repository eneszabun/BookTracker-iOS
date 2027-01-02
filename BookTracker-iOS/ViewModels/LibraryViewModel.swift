import Foundation

/// Kullanıcının listelerinin tek kaynağı. Bütün ekranlar aynı örneği paylaşır;
/// listeler servisin canlı dinlemesinden beslenir.
final class LibraryViewModel: ObservableObject {
    @Published private(set) var readBooks: [BookClass] = []
    @Published private(set) var wantToReadBooks: [BookClass] = []
    @Published private(set) var currentlyReadingBooks: [BookClass] = []
    @Published private(set) var abandonedBooks: [BookClass] = []
    @Published private(set) var goals: [Int: ReadingGoal] = [:]
    /// Yalnızca veri ya da gün değişince hesaplanır; ekranlar her çizimde yeniden hesaplamaz
    @Published private(set) var stats = ReadingStats(read: [], reading: [])
    @Published private(set) var isLoading = true
    /// Üzerinde işlem süren kitaplar; çift dokunuşla iki kez yazılmasını önler
    @Published private(set) var busyBookIds: Set<String> = []
    @Published var errorMessage: String?
    @Published var actionErrorMessage: String?
    /// Kaydedilemeyen yorumlar; yorum ekranı yeniden açılınca metin geri gelir
    @Published var unsavedReviews: [String: String] = [:]

    /// Bütün listeler yüklendikten sonra her değişiklikte çağrılır
    var onChange: ((SharedLibrary) -> Void)?

    private let service: LibraryService
    private var observations: [LibraryObservation] = []
    private var loadedLists: Set<BookList> = []
    /// Arama sonuçlarının kütüphanedeki karşılığı satır başına bütün listeyi taramadan bulunsun
    private var worksByTitle: [String: [BookClass]] = [:]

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
        observations.append(service.observeGoals { [weak self] result in
            // Hedef okunamazsa varsayılan gösterilir; listelerin hatası zaten ekrandadır
            guard case .success(let goals) = result else { return }
            DispatchQueue.main.async { self?.goals = goals }
        })
    }

    private func receive(_ result: Result<[BookClass], Error>, for list: BookList) {
        switch result {
        case .success(let books):
            setBooks(books, for: list)
            loadedLists.insert(list)
            if loadedLists.count == BookList.allCases.count {
                isLoading = false
                listsDidChange()
            }
        case .failure(let error):
            // Dinleme hatayla sonlanır; kullanıcı "Tekrar Dene" ile yeniden başlatır
            errorMessage = error.userFacingMessage
            isLoading = false
        }
    }

    private func listsDidChange() {
        worksByTitle = Dictionary(grouping: BookList.allCases.flatMap { books(in: $0) }, by: \.titleKey)
        refreshStats()
        onChange?(SharedLibrary(
            reading: currentlyReadingBooks.filter { $0.isHidden != true },
            wantToRead: wantToReadBooks.filter { $0.isHidden != true },
            read: readBooks.filter { $0.isHidden != true }
        ))
    }

    /// Gün değişince seri ve "bugün" de değişir; uygulama öne gelince çağrılır
    func refreshStats() {
        stats = stats(for: nil)
        // Yarım yüklenen listeler widget'ı geçici olarak boşaltmasın
        if !isLoading, errorMessage == nil {
            WidgetUpdater.update(reading: currentlyReadingBooks.first, stats: stats, goal: goal(for: stats.year))
        }
    }

    func stats(for year: Int?) -> ReadingStats {
        ReadingStats(read: readBooks, reading: currentlyReadingBooks, abandoned: abandonedBooks, year: year)
    }

    private func setBooks(_ books: [BookClass], for list: BookList) {
        switch list {
        case .read: readBooks = books.sorted(by: Self.isFinishedLater)
        case .wantToRead: wantToReadBooks = books.sorted(by: Self.isEarlierInQueue)
        case .currentlyReading: currentlyReadingBooks = books.sorted { $0.lastActivityDate > $1.lastActivityDate }
        case .abandoned: abandonedBooks = books.sorted { $0.lastActivityDate > $1.lastActivityDate }
        }
    }

    private static func isFinishedLater(_ lhs: BookClass, _ rhs: BookClass) -> Bool {
        let l = lhs.readDate ?? .distantPast, r = rhs.readDate ?? .distantPast
        return l == r ? BookListFilter.isTitleOrdered(lhs, rhs) : l > r
    }

    /// Elle sıralananlar önce, sonra eklenme sırası. Tarihi olmayan eski kayıtlar başlığa göre dizilir.
    private static func isEarlierInQueue(_ lhs: BookClass, _ rhs: BookClass) -> Bool {
        let l = (lhs.queueOrder ?? .greatestFiniteMagnitude, lhs.addedDate ?? .distantPast)
        let r = (rhs.queueOrder ?? .greatestFiniteMagnitude, rhs.addedDate ?? .distantPast)
        return l == r ? BookListFilter.isTitleOrdered(lhs, rhs) : l < r
    }

    func books(in list: BookList) -> [BookClass] {
        switch list {
        case .read: return readBooks
        case .wantToRead: return wantToReadBooks
        case .currentlyReading: return currentlyReadingBooks
        case .abandoned: return abandonedBooks
        }
    }

    private func lists(containing bookId: String) -> [BookList] {
        BookList.allCases.filter { books(in: $0).contains { $0.id == bookId } }
    }

    var allTags: [String] {
        BookListFilter.topValues(BookList.allCases.flatMap { books(in: $0).flatMap { $0.tags ?? [] } }, limit: 50)
    }

    /// O yıl için hedef konmadıysa önceki yılın hedefi, o da yoksa bu cihazdaki eski ayar geçerlidir
    func goal(for year: Int) -> ReadingGoal {
        if let goal = goals[year] { return goal }
        if let latest = goals.keys.filter({ $0 < year }).max(), let goal = goals[latest] { return goal }
        let saved = UserDefaults.standard.integer(forKey: Constants.Preferences.readingGoal)
        return ReadingGoal(target: saved > 0 ? saved : Constants.Preferences.defaultReadingGoal)
    }

    // MARK: - Sorgular

    /// Tekrar okunan kitap hem "Okundu" hem "Okunuyor"da bulunur; etkin durum okunuyordur
    func status(of bookId: String) -> ReadingStatus? {
        if currentlyReadingBooks.contains(where: { $0.id == bookId }) { return .reading }
        if readBooks.contains(where: { $0.id == bookId }) { return .read }
        if wantToReadBooks.contains(where: { $0.id == bookId }) { return .wantToRead }
        if abandonedBooks.contains(where: { $0.id == bookId }) { return .abandoned }
        return nil
    }

    /// Kitabın listelerdeki kaydı (ilerleme, puan, yorum dahil); listelerde yoksa kitabın kendisi
    func storedVersion(of book: BookClass) -> BookClass {
        let readBook = readBooks.first { $0.id == book.id }
        guard let readingBook = currentlyReadingBooks.first(where: { $0.id == book.id }) else {
            return readBook ?? (wantToReadBooks + abandonedBooks).first { $0.id == book.id } ?? book
        }
        guard let readBook else { return readingBook }
        return readingBook.updatingUserMeta(userRating: readBook.userRating, userReview: readBook.userReview)
    }

    /// Baskılardan biri listelerdeyse onun kaydı; arama sonucu kitabın eklendiğini böyle bilir
    func savedEdition(of book: BookClass) -> BookClass? {
        book.allEditions.first { status(of: $0.id) != nil }.map(storedVersion) ?? savedSameWork(as: book)
    }

    /// Aynı eserin listelerde bulunan başka bir baskısı
    private func savedSameWork(as book: BookClass) -> BookClass? {
        worksByTitle[book.titleKey]?.first { $0.isSameWork(as: book) }.map(storedVersion)
    }

    func isBusy(_ bookId: String) -> Bool {
        busyBookIds.contains(bookId)
    }

    // MARK: - İşlemler

    func addToWantToRead(_ book: BookClass) {
        actionErrorMessage = nil
        var added = book
        added.addedDate = book.addedDate ?? Date()
        added.readingStatus = .wantToRead
        service.add(added, to: .wantToRead) { [weak self] result in
            if case .success = result { Telemetry.log(.bookAdded) }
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
        perform(.start(book), on: book, completion: completion)
    }

    func addReadingEntry(
        for book: BookClass,
        pagesRead: Int,
        note: String?,
        isQuote: Bool = false,
        date: Date = Date(),
        completion: @escaping (BookClass?) -> Void = { _ in }
    ) {
        let entry = ReadingEntry(date: date, pagesRead: pagesRead, note: note, isQuote: isQuote && note != nil ? true : nil, unit: book.unit)
        perform(.add(entry, to: book), on: book) { updated in
            if updated != nil { Telemetry.log(.entryAdded) }
            if updated?.readingStatus == .read { Telemetry.log(.bookFinished) }
            completion(updated)
        }
    }

    /// Takibe kitabın ortasından başlanan yer; okunan gün ve seri hesabına girmez
    func setStartPage(_ page: Int, for book: BookClass, completion: @escaping (BookClass?) -> Void = { _ in }) {
        perform(.edit(in: .currentlyReading) { $0.startingTracking(from: page) }, on: book, completion: completion)
    }

    /// Sayfa ilerletmeden not ya da alıntı ekler
    func addNote(_ text: String, isQuote: Bool, to book: BookClass, completion: @escaping (BookClass?) -> Void = { _ in }) {
        let entry = ReadingEntry(pagesRead: 0, note: text, isQuote: isQuote ? true : nil, unit: book.unit)
        perform(.edit(in: logList(of: book)) { $0.addingReadingEntry(entry) }, on: book, completion: completion)
    }

    func updateReadingEntry(_ entry: ReadingEntry, in book: BookClass, completion: @escaping (BookClass?) -> Void = { _ in }) {
        perform(.edit(in: logList(of: book)) { $0.replacingReadingEntry(entry) }, on: book, completion: completion)
    }

    func removeReadingEntry(_ entryId: String, from book: BookClass, completion: @escaping (BookClass?) -> Void = { _ in }) {
        perform(.edit(in: logList(of: book)) { $0.removingReadingEntry(id: entryId) }, on: book, completion: completion)
    }

    func markAsRead(_ book: BookClass, started: Date? = nil, readDate: Date?, completion: @escaping (BookClass?) -> Void = { _ in }) {
        perform(.finish(book, started: started, at: readDate), on: book) { updated in
            if updated != nil { Telemetry.log(.bookFinished) }
            completion(updated)
        }
    }

    func abandon(_ book: BookClass, completion: @escaping (BookClass?) -> Void = { _ in }) {
        perform(.abandon(book), on: book, completion: completion)
    }

    /// Günlüğü gösterilen kaydın bulunduğu liste
    private func logList(of book: BookClass) -> BookList {
        switch status(of: book.id) {
        case .read: return .read
        case .abandoned: return .abandoned
        default: return .currentlyReading
        }
    }

    func updatePageCount(for book: BookClass, pageCount: Int) {
        updateTotal(.pageCount(pageCount), amount: pageCount, unit: .pages, for: book)
    }

    func updateDuration(for book: BookClass, minutes: Int) {
        updateTotal(.duration(minutes), amount: minutes, unit: .minutes, for: book)
    }

    private func updateTotal(_ change: BookChange, amount: Int, unit: ReadingUnit, for book: BookClass) {
        let stored = storedVersion(of: book)
        let current = stored.readingUnit == unit ? stored.currentPage ?? 0 : 0
        guard amount > 0, amount < 100_000 else {
            actionErrorMessage = "Geçerli bir \(unit.name) sayısı gir."
            return
        }
        guard status(of: book.id) == .read || amount >= current else {
            actionErrorMessage = "Zaten \(current). \(unit.name)dasın; toplam bundan az olamaz."
            return
        }
        update(book, change)
    }

    /// Kitabı bulunduğu bütün listelerde değiştirir
    func update(_ book: BookClass, _ change: BookChange) {
        actionErrorMessage = nil
        service.update(book.id, in: lists(containing: book.id), change: change) { [weak self] result in
            self?.reportFailure(of: result)
        }
    }

    func updateCover(for book: BookClass, imageLinks: ImageLinks) {
        update(book, .cover(imageLinks))
    }

    func saveQueue(_ books: [BookClass]) {
        actionErrorMessage = nil
        let orders = Dictionary(books.enumerated().map { ($0.element.id, Double($0.offset)) }, uniquingKeysWith: { first, _ in first })
        service.updateQueue(orders) { [weak self] result in
            self?.reportFailure(of: result)
        }
    }

    func saveGoal(_ goal: ReadingGoal, for year: Int) {
        actionErrorMessage = nil
        goals[year] = goal
        service.saveGoal(goal, for: year) { [weak self] result in
            self?.reportFailure(of: result)
        }
    }

    /// Kütüphanede zaten bulunan eserleri atlar; eklenen kitap sayısını bildirir
    func importBooks(_ books: [ListedBook], completion: @escaping (Int?) -> Void) {
        actionErrorMessage = nil
        let existing = BookList.allCases.flatMap { self.books(in: $0) }
        DispatchQueue.global(qos: .userInitiated).async { [weak self, service] in
            let new = ListedBook.new(in: books, comparedTo: existing)
            service.importBooks(new) { result in
                self?.reportFailure(of: result)
                DispatchQueue.main.async {
                    if case .success = result {
                        Telemetry.log(.libraryImported)
                        completion(new.count)
                    } else { completion(nil) }
                }
            }
        }
    }

    /// Hesapsız kullanımda biriken kitap ve hedefleri hesaba taşır; yalnızca başarılı olursa cihazdakiler silinir
    func importGuestLibrary(_ guest: LocalLibraryService) {
        let missingGoals = guest.goals.filter { goals[$0.key] == nil }
        importBooks(guest.allBooks) { [weak self] count in
            guard count != nil else { return }
            missingGoals.forEach { self?.saveGoal($0.value, for: $0.key) }
            guest.deleteAllUserData { _ in }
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

    private func perform(_ operation: LibraryOperation, on book: BookClass, completion: @escaping (BookClass?) -> Void) {
        guard !busyBookIds.contains(book.id) else { return }
        actionErrorMessage = nil
        busyBookIds.insert(book.id)

        service.perform(operation, on: book) { [weak self] result in
            DispatchQueue.main.async {
                guard let self else { return }
                self.busyBookIds.remove(book.id)
                switch result {
                case .success(let placement):
                    self.place(placement)
                    completion(placement.book)
                case .failure(let error):
                    self.actionErrorMessage = error.userFacingMessage
                    completion(nil)
                }
            }
        }
    }

    /// Dinleme yeni durumu birkaç yüz ms sonra bildirir; ekran o arada eski hâle dönmesin
    private func place(_ placement: BookPlacement) {
        for list in placement.removedFrom {
            setBooks(books(in: list).filter { $0.id != placement.book.id }, for: list)
        }
        setBooks(books(in: placement.list).filter { $0.id != placement.book.id } + [placement.book], for: placement.list)
        listsDidChange()
    }

    private func reportFailure(of result: Result<Void, Error>) {
        guard case .failure(let error) = result else { return }
        Telemetry.record(error)
        DispatchQueue.main.async { self.actionErrorMessage = error.userFacingMessage }
    }
}

private extension BookClass {
    var lastActivityDate: Date {
        readingEntries?.map { $0.date }.max() ?? startedReadingDate ?? .distantPast
    }
}
