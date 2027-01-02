import Foundation

/// Hesapsız kullanımda listeleri yalnızca cihazda saklar
class LocalLibraryService: LibraryService {
    private struct Archive: Codable {
        var books: [ListedBook] = []
        var goals: [Int: ReadingGoal] = [:]
    }

    static let guest = LocalLibraryService(
        fileURL: URL.applicationSupportDirectory.appending(path: "misafir-kutuphane.json")
    )

    private let fileURL: URL?
    private var archive: Archive
    private var listObservers: [(id: UUID, list: BookList, onChange: (Result<[BookClass], Error>) -> Void)] = []
    private var goalObservers: [(id: UUID, onChange: (Result<[Int: ReadingGoal], Error>) -> Void)] = []

    init(fileURL: URL?, books: [ListedBook] = []) {
        self.fileURL = fileURL
        let saved = fileURL.flatMap { try? Data(contentsOf: $0) }.flatMap { try? JSONDecoder().decode(Archive.self, from: $0) }
        archive = saved ?? Archive(books: books)
    }

    var allBooks: [ListedBook] { archive.books }
    var goals: [Int: ReadingGoal] { archive.goals }

    func books(in list: BookList) -> [BookClass] {
        archive.books.filter { $0.list == list }.map(\.book)
    }

    /// Değişiklik diske yazılamazsa bellekteki hâl de eskisine döner; ekran kaydedilmemiş bilgi göstermez
    func write<T>(_ completion: (Result<T, Error>) -> Void, _ body: () throws -> T) {
        let previous = archive
        do {
            let value = try body()
            if let fileURL {
                try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
                try JSONEncoder().encode(archive).write(to: fileURL, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            }
            for observer in listObservers { observer.onChange(.success(books(in: observer.list))) }
            goalObservers.forEach { $0.onChange(.success(archive.goals)) }
            completion(.success(value))
        } catch {
            archive = previous
            completion(.failure(error))
        }
    }

    private func set(_ book: BookClass, in list: BookList) {
        delete(book.id, from: list)
        archive.books.append(ListedBook(list: list, book: book))
    }

    private func delete(_ id: String, from list: BookList) {
        archive.books.removeAll { $0.list == list && $0.book.id == id }
    }

    func observe(_ list: BookList, onChange: @escaping (Result<[BookClass], Error>) -> Void) -> LibraryObservation {
        let id = UUID()
        listObservers.append((id, list, onChange))
        onChange(.success(books(in: list)))
        return LibraryObservation { [weak self] in self?.listObservers.removeAll { $0.id == id } }
    }

    func add(_ book: BookClass, to list: BookList, completion: @escaping (Result<Void, Error>) -> Void) {
        write(completion) { set(book, in: list) }
    }

    func remove(_ bookId: String, from list: BookList, completion: @escaping (Result<Void, Error>) -> Void) {
        write(completion) { delete(bookId, from: list) }
    }

    func perform(_ operation: LibraryOperation, on book: BookClass, completion: @escaping (Result<BookPlacement, Error>) -> Void) {
        write(completion) {
            var stored: LibraryOperation.Stored = [:]
            for list in BookList.allCases { stored[list] = books(in: list).first { $0.id == book.id } }
            let placement = try operation.run(stored)
            placement.removedFrom.forEach { delete(book.id, from: $0) }
            set(placement.book, in: placement.list)
            return placement
        }
    }

    func update(_ bookId: String, in lists: [BookList], change: BookChange, completion: @escaping (Result<Void, Error>) -> Void) {
        write(completion) {
            for list in lists {
                guard let book = books(in: list).first(where: { $0.id == bookId }) else { continue }
                set(change.applied(to: book), in: list)
            }
        }
    }

    func updateQueue(_ orders: [String: Double], completion: @escaping (Result<Void, Error>) -> Void) {
        write(completion) {
            for book in books(in: .wantToRead) {
                guard let order = orders[book.id] else { continue }
                set(BookChange.queueOrder(order).applied(to: book), in: .wantToRead)
            }
        }
    }

    func updateReadMeta(for book: BookClass, rating: Int?, updateRating: Bool, review: String?, updateReview: Bool, completion: @escaping (Result<Void, Error>) -> Void) {
        write(completion) {
            var stored = books(in: .read).first { $0.id == book.id } ?? book
            if updateRating { stored.userRating = rating }
            if updateReview {
                let trimmed = review?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                stored.userReview = trimmed.isEmpty ? nil : trimmed
            }
            set(stored, in: .read)
        }
    }

    func importBooks(_ books: [ListedBook], completion: @escaping (Result<Void, Error>) -> Void) {
        write(completion) { books.forEach { set($0.book, in: $0.list) } }
    }

    func observeGoals(onChange: @escaping (Result<[Int: ReadingGoal], Error>) -> Void) -> LibraryObservation {
        let id = UUID()
        goalObservers.append((id, onChange))
        onChange(.success(archive.goals))
        return LibraryObservation { [weak self] in self?.goalObservers.removeAll { $0.id == id } }
    }

    func saveGoal(_ goal: ReadingGoal, for year: Int, completion: @escaping (Result<Void, Error>) -> Void) {
        write(completion) { archive.goals[year] = goal }
    }

    func deleteAllUserData(completion: @escaping (Result<Void, Error>) -> Void) {
        write(completion) { archive = Archive() }
    }
}
