import Foundation

/// Kullanıcının üç kitap listesi
enum BookList: CaseIterable {
    case read
    case wantToRead
    case currentlyReading

    var collectionName: String {
        switch self {
        case .read: return Constants.Firestore.booksCollection
        case .wantToRead: return Constants.Firestore.wantToReadCollection
        case .currentlyReading: return Constants.Firestore.currentlyReadingCollection
        }
    }
}

/// Canlı liste dinlemesi; nesne serbest kaldığında dinleme de biter
final class LibraryObservation {
    private let onCancel: () -> Void

    init(onCancel: @escaping () -> Void) {
        self.onCancel = onCancel
    }

    deinit {
        onCancel()
    }
}

/// Kitap listelerinin saklandığı katman
protocol LibraryService: AnyObject {
    func observe(_ list: BookList, onChange: @escaping (Result<[BookClass], Error>) -> Void) -> LibraryObservation

    func add(_ book: BookClass, to list: BookList, completion: @escaping (Result<Void, Error>) -> Void)
    func remove(_ bookId: String, from list: BookList, completion: @escaping (Result<Void, Error>) -> Void)
    func updatePageCount(for bookId: String, pageCount: Int, completion: @escaping (Result<Void, Error>) -> Void)
    func updateCover(for bookId: String, in lists: [BookList], imageLinks: ImageLinks, completion: @escaping (Result<Void, Error>) -> Void)
    func updateReadMeta(for book: BookClass, rating: Int?, updateRating: Bool, review: String?, updateReview: Bool, completion: @escaping (Result<Void, Error>) -> Void)
    func deleteAllUserData(completion: @escaping (Result<Void, Error>) -> Void)

    func startReading(_ book: BookClass, completion: @escaping (Result<BookClass, Error>) -> Void)
    func addReadingEntry(for book: BookClass, pagesRead: Int, note: String?, completion: @escaping (Result<BookClass, Error>) -> Void)
    func removeReadingEntry(_ entryId: String, from book: BookClass, completion: @escaping (Result<BookClass, Error>) -> Void)
    func markAsRead(_ book: BookClass, readDate: Date, completion: @escaping (Result<BookClass, Error>) -> Void)
}
