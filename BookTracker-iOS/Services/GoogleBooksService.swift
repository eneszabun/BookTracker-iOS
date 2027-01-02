import Foundation

final class GoogleBooksService {
    private let baseURL = "\(Constants.API.googleBooksBaseURL)/volumes"
    private let apiKey = Constants.API.googleBooksAPIKey

    // Ağ isteği zaman aşımı ve geçici hatalarda basit yeniden deneme ayarları
    private let requestTimeout: TimeInterval = 15
    private let maxRetries = 2

    func searchBooks(query: String, completion: @escaping (Result<[BookClass], Error>) -> Void) {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            completion(.success([]))
            return
        }
        performRequest(url: searchURL(query: trimmed, maxResults: 40), completion: completion)
    }

    /// Google `langRestrict`i yalnızca ipucu sayar; düz sorguda Türkçe kitaplar geriye düşer.
    /// Başlık ve yazar ayrı ayrı arandığında öne çıkarlar.
    func searchBooks(query: String, inLanguage code: String, completion: @escaping (Result<[BookClass], Error>) -> Void) {
        let cleaned = query.replacingOccurrences(of: "\"", with: "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else {
            completion(.success([]))
            return
        }
        let title = code == "tr" ? Self.turkishSpelling(of: cleaned) : cleaned
        var byTitle: Result<[BookClass], Error> = .success([])
        var byAuthor = byTitle
        let group = DispatchGroup()
        group.enter()
        performRequest(url: searchURL(query: "intitle:\(title)", maxResults: 40, language: code)) {
            byTitle = $0
            group.leave()
        }
        group.enter()
        performRequest(url: searchURL(query: "inauthor:\"\(cleaned)\"", maxResults: 40, language: code)) {
            byAuthor = $0
            group.leave()
        }
        group.notify(queue: .main) {
            if case .failure(let error) = byTitle, case .failure = byAuthor {
                completion(.failure(error))
            } else {
                completion(.success(((try? byTitle.get()) ?? []) + ((try? byAuthor.get()) ?? [])))
            }
        }
    }

    /// "Veronica" → "Veronika": Türkçe baskılarda kalın "c" çoğunlukla "k" yazılır
    static func turkishSpelling(of query: String) -> String {
        query
            .replacingOccurrences(of: "c(?=[aoulrt])", with: "k", options: .regularExpression)
            .replacingOccurrences(of: "C(?=[aoulrtAOULRT])", with: "K", options: .regularExpression)
    }

    func searchEditions(of book: BookClass, completion: @escaping (Result<[BookClass], Error>) -> Void) {
        func quoted(_ text: String) -> String { "\"\(text.replacingOccurrences(of: "\"", with: ""))\"" }
        let query = "intitle:\(quoted(book.mainTitle))" + (book.authorSurname.map { " inauthor:\(quoted($0))" } ?? "")
        performRequest(url: searchURL(query: query, maxResults: 40), completion: completion)
    }

    /// Yazarın kitaplarını ara
    func searchBooksByAuthor(author: String, excludeBookId: String?, limit: Int, completion: @escaping (Result<[BookClass], Error>) -> Void) {
        searchField("inauthor", value: author, excludeBookId: excludeBookId, limit: limit, completion: completion)
    }

    /// Aynı kategorideki kitapları ara
    func searchBooksByCategory(category: String, excludeBookId: String?, limit: Int, completion: @escaping (Result<[BookClass], Error>) -> Void) {
        searchField("subject", value: category, excludeBookId: excludeBookId, limit: limit, completion: completion)
    }

    private func searchField(
        _ field: String,
        value: String,
        excludeBookId: String?,
        limit: Int,
        completion: @escaping (Result<[BookClass], Error>) -> Void
    ) {
        let cleaned = value.replacingOccurrences(of: "\"", with: "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else {
            completion(.success([]))
            return
        }
        performRequest(url: searchURL(query: "\(field):\"\(cleaned)\"", maxResults: limit + 2)) { result in
            completion(result.map { Array($0.filter { $0.id != excludeBookId }.prefix(limit)) })
        }
    }

    func searchURL(query: String, maxResults: Int, language: String? = nil) -> URL? {
        var components = URLComponents(string: baseURL)
        var items = [
            URLQueryItem(name: "q", value: query),
            URLQueryItem(name: "maxResults", value: String(maxResults)),
            URLQueryItem(name: "orderBy", value: "relevance"),
            URLQueryItem(name: "printType", value: "books")
        ]
        if let language { items.append(URLQueryItem(name: "langRestrict", value: language)) }
        if let keyItem { items.append(keyItem) }
        components?.queryItems = items
        // URLComponents "+" karakterini kodlamaz; sunucu onu boşluk sayar ("C++" → "C")
        let encodedQuery = components?.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        components?.percentEncodedQuery = encodedQuery
        return components?.url
    }

    /// Tek kitabın tam kaydı; paylaşılan kitaplarda bulunmayan açıklama için kullanılır
    func fetchBook(id: String, completion: @escaping (Result<BookClass, Error>) -> Void) {
        guard let encodedId = id.addingPercentEncoding(withAllowedCharacters: .alphanumerics.union(CharacterSet(charactersIn: "-_"))),
              var components = URLComponents(string: "\(baseURL)/\(encodedId)") else {
            completion(.failure(NSError(domain: "URLError", code: -1)))
            return
        }
        if let keyItem { components.queryItems = [keyItem] }
        fetchData(url: components.url) { result in
            completion(result.flatMap { data in
                Result { Self.book(from: try JSONDecoder().decode(GoogleBooksItem.self, from: data)) }
            })
        }
    }

    private var keyItem: URLQueryItem? {
        let key = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty, !key.contains("YOUR") else { return nil }
        return URLQueryItem(name: "key", value: key)
    }

    /// HTTP isteği gerçekleştir
    private func performRequest(url: URL?, completion: @escaping (Result<[BookClass], Error>) -> Void) {
        fetchData(url: url) { result in
            completion(result.flatMap { data in
                Result { (try JSONDecoder().decode(GoogleBooksResponse.self, from: data).items ?? []).map(Self.book) }
            })
        }
    }

    private func fetchData(url: URL?, completion: @escaping (Result<Data, Error>) -> Void) {
        guard let url else {
            completion(.failure(NSError(domain: "URLError", code: -1, userInfo: nil)))
            return
        }

        var request = URLRequest(url: url)
        request.timeoutInterval = requestTimeout
        // API anahtarındaki iOS uygulama kısıtlaması bu başlıkla doğrulanır; URLSession kendisi eklemez
        request.setValue(Bundle.main.bundleIdentifier, forHTTPHeaderField: "X-Ios-Bundle-Identifier")
        runDataTask(request, attempt: 0, completion: completion)
    }

    private static func book(from item: GoogleBooksItem) -> BookClass {
        let info = item.volumeInfo
        return BookClass(
            id: item.id,
            title: info.fullTitle,
            authors: info.authors ?? [],
            description: info.description ?? "",
            imageLinks: info.imageLinks,
            averageRating: info.averageRating,
            language: info.language ?? "",
            publishedDate: info.publishedDate ?? "",
            publisher: info.publisher,
            categories: info.categories,
            pageCount: info.pageCount,
            isbn: info.isbn,
            industryIdentifiers: info.industryIdentifiers,
            userRating: nil,
            userReview: nil,
            ratingsAverage: nil,
            firstPublishYear: nil,
            editionCount: nil,
            authorKey: nil
        )
    }

    /// Zaman aşımı + geçici hatalarda üstel gerilemeli (exponential backoff)
    /// yeniden deneme uygulayan veri isteği yürütücüsü.
    private func runDataTask(_ request: URLRequest, attempt: Int, completion: @escaping (Result<Data, Error>) -> Void) {
        URLSession.shared.dataTask(with: request) { [weak self] data, response, error in
            guard let self = self else { return }

            if Self.isTransientFailure(error: error, response: response), attempt < self.maxRetries {
                let delay = pow(2.0, Double(attempt)) * 0.5
                DispatchQueue.global().asyncAfter(deadline: .now() + delay) {
                    self.runDataTask(request, attempt: attempt + 1, completion: completion)
                }
                return
            }

            if let error = error {
                completion(.failure(error))
                return
            }

            if let httpResponse = response as? HTTPURLResponse, !(200...299).contains(httpResponse.statusCode) {
                let message = HTTPURLResponse.localizedString(forStatusCode: httpResponse.statusCode)
                completion(.failure(NSError(domain: "HTTPError", code: httpResponse.statusCode, userInfo: [NSLocalizedDescriptionKey: message])))
                return
            }

            guard let data = data else {
                completion(.failure(NSError(domain: "DataError", code: -1, userInfo: nil)))
                return
            }

            completion(.success(data))
        }.resume()
    }

    /// Yeniden denemeye değer geçici hata mı? (ağ hataları veya 408/429/5xx)
    private static func isTransientFailure(error: Error?, response: URLResponse?) -> Bool {
        if let urlError = error as? URLError {
            switch urlError.code {
            case .timedOut, .networkConnectionLost, .cannotConnectToHost, .notConnectedToInternet, .dnsLookupFailed:
                return true
            default:
                return false
            }
        }
        if let http = response as? HTTPURLResponse {
            return http.statusCode == 408 || http.statusCode == 429 || (500...599).contains(http.statusCode)
        }
        return false
    }
}

// MARK: - Google Books Response Models
struct GoogleBooksResponse: Decodable {
    let items: [GoogleBooksItem]?
}

struct GoogleBooksItem: Decodable {
    let id: String
    let volumeInfo: VolumeInfo
}

struct VolumeInfo: Decodable {
    let title: String?
    let subtitle: String?
    let authors: [String]?
    let description: String?
    let imageLinks: ImageLinks?
    let averageRating: Double?
    let language: String?
    let publishedDate: String?
    let publisher: String?
    let categories: [String]?
    let pageCount: Int?
    let industryIdentifiers: [IndustryIdentifier]?

    /// API ISBN'i ayrı alanda değil kimlik listesinde verir
    var isbn: String? {
        let identifiers = industryIdentifiers ?? []
        return (identifiers.first { $0.type == "ISBN_13" } ?? identifiers.first { $0.type == "ISBN_10" })?.identifier
    }

    var fullTitle: String {
        guard let title, !title.isEmpty else { return "Bilinmiyor" }
        guard let subtitle, !subtitle.isEmpty else { return title }
        return "\(title): \(subtitle)"
    }
}
