import Foundation

/// Kullanıcının kitap listeleri
enum BookList: String, Codable, CaseIterable {
    case read
    case wantToRead
    case currentlyReading
    case abandoned

    var collectionName: String {
        switch self {
        case .read: return Constants.Firestore.booksCollection
        case .wantToRead: return Constants.Firestore.wantToReadCollection
        case .currentlyReading: return Constants.Firestore.currentlyReadingCollection
        case .abandoned: return Constants.Firestore.abandonedCollection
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

/// İçe aktarılacak kitap ve gideceği liste
struct ListedBook: Codable, Equatable {
    let list: BookList
    let book: BookClass
}

/// Kitap listelerinin saklandığı katman
protocol LibraryService: AnyObject {
    func observe(_ list: BookList, onChange: @escaping (Result<[BookClass], Error>) -> Void) -> LibraryObservation

    func add(_ book: BookClass, to list: BookList, completion: @escaping (Result<Void, Error>) -> Void)
    func remove(_ bookId: String, from list: BookList, completion: @escaping (Result<Void, Error>) -> Void)
    /// Kitabın kayıtlı hâlini okuyup kuralı uygular ve sonucu tek seferde yazar
    func perform(_ operation: LibraryOperation, on book: BookClass, completion: @escaping (Result<BookPlacement, Error>) -> Void)
    func update(_ bookId: String, in lists: [BookList], change: BookChange, completion: @escaping (Result<Void, Error>) -> Void)
    func updateQueue(_ orders: [String: Double], completion: @escaping (Result<Void, Error>) -> Void)
    func updateReadMeta(for book: BookClass, rating: Int?, updateRating: Bool, review: String?, updateReview: Bool, completion: @escaping (Result<Void, Error>) -> Void)
    func importBooks(_ books: [ListedBook], completion: @escaping (Result<Void, Error>) -> Void)

    /// Yıla göre hedefler
    func observeGoals(onChange: @escaping (Result<[Int: ReadingGoal], Error>) -> Void) -> LibraryObservation
    func saveGoal(_ goal: ReadingGoal, for year: Int, completion: @escaping (Result<Void, Error>) -> Void)

    func deleteAllUserData(completion: @escaping (Result<Void, Error>) -> Void)
}
