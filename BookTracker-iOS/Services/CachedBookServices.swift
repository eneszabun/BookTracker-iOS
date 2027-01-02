import Foundation

/// Başarılı yanıtları kısa süre bellekte tutar; aynı arama ya da ekran yeniden açılınca ağa çıkılmaz
final class ResponseCache<Value> {
    private let lifetime: TimeInterval
    private let limit: Int
    private let now: () -> Date
    private let lock = NSLock()
    private var entries: [String: (value: Value, date: Date)] = [:]

    init(lifetime: TimeInterval = 15 * 60, limit: Int = 60, now: @escaping () -> Date = Date.init) {
        self.lifetime = lifetime
        self.limit = limit
        self.now = now
    }

    func value(
        for key: String,
        completion: @escaping (Result<Value, Error>) -> Void,
        fetch: (@escaping (Result<Value, Error>) -> Void) -> Void
    ) {
        lock.lock()
        let entry = entries[key]
        lock.unlock()
        if let entry, now().timeIntervalSince(entry.date) < lifetime {
            completion(.success(entry.value))
            return
        }
        fetch { result in
            if case .success(let value) = result { self.store(value, for: key) }
            completion(result)
        }
    }

    private func store(_ value: Value, for key: String) {
        lock.lock()
        defer { lock.unlock() }
        entries[key] = (value, now())
        if entries.count > limit, let oldest = entries.min(by: { $0.value.date < $1.value.date })?.key { entries[oldest] = nil }
    }
}

struct CachedBookSearchService: BookSearchService {
    let base: BookSearchService
    private let lists = ResponseCache<[BookClass]>()
    private let books = ResponseCache<BookClass>()

    init(base: BookSearchService) { self.base = base }

    func fetchBook(id: String, completion: @escaping (Result<BookClass, Error>) -> Void) {
        books.value(for: id, completion: completion) { base.fetchBook(id: id, completion: $0) }
    }

    func searchBooks(query: String, completion: @escaping (Result<[BookClass], Error>) -> Void) {
        lists.value(for: "q|\(query)", completion: completion) { base.searchBooks(query: query, completion: $0) }
    }

    func searchBooks(query: String, inLanguage code: String, completion: @escaping (Result<[BookClass], Error>) -> Void) {
        lists.value(for: "l|\(code)|\(query)", completion: completion) { base.searchBooks(query: query, inLanguage: code, completion: $0) }
    }

    func searchEditions(of book: BookClass, completion: @escaping (Result<[BookClass], Error>) -> Void) {
        lists.value(for: "e|\(book.mainTitle)|\(book.authorSurname ?? "")", completion: completion) { base.searchEditions(of: book, completion: $0) }
    }

    func searchBooksByAuthor(author: String, excludeBookId: String?, limit: Int, completion: @escaping (Result<[BookClass], Error>) -> Void) {
        lists.value(for: "a|\(author)|\(excludeBookId ?? "")|\(limit)", completion: completion) {
            base.searchBooksByAuthor(author: author, excludeBookId: excludeBookId, limit: limit, completion: $0)
        }
    }

    func searchBooksByCategory(category: String, excludeBookId: String?, limit: Int, completion: @escaping (Result<[BookClass], Error>) -> Void) {
        lists.value(for: "c|\(category)|\(excludeBookId ?? "")|\(limit)", completion: completion) {
            base.searchBooksByCategory(category: category, excludeBookId: excludeBookId, limit: limit, completion: $0)
        }
    }
}

struct CachedBookDetailService: BookDetailProviding {
    let base: BookDetailProviding
    private let searches = ResponseCache<SearchResult>()
    private let works = ResponseCache<OpenLibraryWorkDetail>()
    private let lists = ResponseCache<[BookClass]>()

    init(base: BookDetailProviding) { self.base = base }

    func searchBooks(query: String, offset: Int, limit: Int, completion: @escaping (Result<SearchResult, Error>) -> Void) {
        searches.value(for: "\(offset)|\(limit)|\(query)", completion: completion) {
            base.searchBooks(query: query, offset: offset, limit: limit, completion: $0)
        }
    }

    func fetchWorkDetails(for book: BookClass, completion: @escaping (Result<OpenLibraryWorkDetail, Error>) -> Void) {
        works.value(for: book.openLibraryWorkKey ?? book.id, completion: completion) { base.fetchWorkDetails(for: book, completion: $0) }
    }

    func fetchAuthorWorks(authorKey: String, limit: Int, completion: @escaping (Result<[BookClass], Error>) -> Void) {
        lists.value(for: "a|\(authorKey)|\(limit)", completion: completion) { base.fetchAuthorWorks(authorKey: authorKey, limit: limit, completion: $0) }
    }

    func fetchBooksBySubject(subject: String, limit: Int, completion: @escaping (Result<[BookClass], Error>) -> Void) {
        lists.value(for: "s|\(subject)|\(limit)", completion: completion) { base.fetchBooksBySubject(subject: subject, limit: limit, completion: $0) }
    }
}
