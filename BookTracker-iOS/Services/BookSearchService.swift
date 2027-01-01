import Foundation

/// Google Books arama servisi soyutlaması
protocol BookSearchService {
    func fetchBook(id: String, completion: @escaping (Result<BookClass, Error>) -> Void)
    func searchBooks(query: String, completion: @escaping (Result<[BookClass], Error>) -> Void)
    /// Başlığı ya da yazarı sorguyla eşleşen, verilen dildeki kitaplar
    func searchBooks(query: String, inLanguage code: String, completion: @escaping (Result<[BookClass], Error>) -> Void)
    /// Aynı adlı ve aynı yazarlı baskılar
    func searchEditions(of book: BookClass, completion: @escaping (Result<[BookClass], Error>) -> Void)
    func searchBooksByAuthor(author: String, excludeBookId: String?, limit: Int, completion: @escaping (Result<[BookClass], Error>) -> Void)
    func searchBooksByCategory(category: String, excludeBookId: String?, limit: Int, completion: @escaping (Result<[BookClass], Error>) -> Void)
}

/// Open Library arama ve detay servisi soyutlaması
protocol BookDetailProviding {
    func searchBooks(query: String, offset: Int, limit: Int, completion: @escaping (Result<SearchResult, Error>) -> Void)
    func fetchWorkDetails(for book: BookClass, completion: @escaping (Result<OpenLibraryWorkDetail, Error>) -> Void)
    func fetchAuthorWorks(authorKey: String, limit: Int, completion: @escaping (Result<[BookClass], Error>) -> Void)
    func fetchBooksBySubject(subject: String, limit: Int, completion: @escaping (Result<[BookClass], Error>) -> Void)
}

extension GoogleBooksService: BookSearchService {}
extension OpenLibraryService: BookDetailProviding {}
