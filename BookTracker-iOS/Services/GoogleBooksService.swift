import Foundation

class GoogleBooksService {
    private let baseURL = "\(Constants.API.googleBooksBaseURL)/volumes"
    private let apiKey = Constants.API.googleBooksAPIKey

    // Ağ isteği zaman aşımı ve geçici hatalarda basit yeniden deneme ayarları
    private let requestTimeout: TimeInterval = 15
    private let maxRetries = 2

    /// API key query string
    private var apiKeyQuery: String {
        let key = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        if key.isEmpty || key.contains("YOUR") {
            return ""
        }
        return "&key=\(key)"
    }
    
    func searchBooks(query: String, completion: @escaping (Result<[BookClass], Error>) -> Void) {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let encodedQuery = trimmed.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        guard !encodedQuery.isEmpty else {
            completion(.success([]))
            return
        }
        
        let urlString = "\(baseURL)?q=\(encodedQuery)\(apiKeyQuery)&maxResults=40&orderBy=relevance&printType=books"

        performRequest(urlString: urlString, completion: completion)
    }

    /// Benzer kitapları ara (başlık bazlı)
    func searchSimilarBooks(title: String, excludeBookId: String?, limit: Int = 8, completion: @escaping (Result<[BookClass], Error>) -> Void) {
        let keywords = extractKeywords(from: title)
        guard !keywords.isEmpty else {
            completion(.success([]))
            return
        }
        
        let encodedQuery = keywords.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        let urlString = "\(baseURL)?q=\(encodedQuery)\(apiKeyQuery)&maxResults=\(limit + 2)&orderBy=relevance&printType=books"

        performRequest(urlString: urlString) { result in
            switch result {
            case .success(let books):
                let filtered = books.filter { $0.id != excludeBookId }.prefix(limit).map { $0 }
                completion(.success(filtered))
            case .failure(let error):
                completion(.failure(error))
            }
        }
    }

    /// Yazarın kitaplarını ara
    func searchBooksByAuthor(author: String, excludeBookId: String?, limit: Int = 8, completion: @escaping (Result<[BookClass], Error>) -> Void) {
        let trimmedAuthor = author.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedAuthor.isEmpty else {
            completion(.success([]))
            return
        }
        
        let encodedQuery = "inauthor:\"\(trimmedAuthor)\"".addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        let urlString = "\(baseURL)?q=\(encodedQuery)\(apiKeyQuery)&maxResults=\(limit + 2)&orderBy=relevance&printType=books"

        performRequest(urlString: urlString) { result in
            switch result {
            case .success(let books):
                let filtered = books.filter { $0.id != excludeBookId }.prefix(limit).map { $0 }
                completion(.success(filtered))
            case .failure(let error):
                completion(.failure(error))
            }
        }
    }

    /// Kitap başlığından anahtar kelimeleri çıkar
    private func extractKeywords(from title: String) -> String {
        let stopWords = Set(["the", "a", "an", "and", "or", "of", "in", "to", "for", "with", "on", "at", "by", "from", 
                             "vol", "volume", "book", "part", "edition", "series",
                             "kitap", "cilt", "bölüm", "seri", "ve", "ile", "bir", "için"])
        
        let words = title
            .lowercased()
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty && $0.count > 2 && !stopWords.contains($0) }
        
        return words.prefix(3).joined(separator: " ")
    }
    
    /// HTTP isteği gerçekleştir
    private func performRequest(urlString: String, completion: @escaping (Result<[BookClass], Error>) -> Void) {
        guard let url = URL(string: urlString) else {
            completion(.failure(NSError(domain: "URLError", code: -1, userInfo: nil)))
            return
        }

        var request = URLRequest(url: url)
        request.timeoutInterval = requestTimeout
        // API anahtarındaki iOS uygulama kısıtlaması bu başlıkla doğrulanır; URLSession kendisi eklemez
        request.setValue(Bundle.main.bundleIdentifier, forHTTPHeaderField: "X-Ios-Bundle-Identifier")

        runDataTask(request, attempt: 0) { result in
            switch result {
            case .success(let data):
                do {
                    let decoder = JSONDecoder()
                    let response = try decoder.decode(GoogleBooksResponse.self, from: data)
                    let books = response.items?.compactMap { item -> BookClass? in
                        return BookClass(
                            id: item.id,
                            title: item.volumeInfo.title ?? "Bilinmiyor",
                            authors: item.volumeInfo.authors ?? [],
                            description: item.volumeInfo.description ?? "",
                            imageLinks: item.volumeInfo.imageLinks,
                            averageRating: item.volumeInfo.averageRating,
                            language: item.volumeInfo.language ?? "en",
                            publishedDate: item.volumeInfo.publishedDate ?? "",
                            publisher: item.volumeInfo.publisher,
                            categories: item.volumeInfo.categories,
                            pageCount: item.volumeInfo.pageCount,
                            isbn: item.volumeInfo.isbn,
                            industryIdentifiers: item.volumeInfo.industryIdentifiers,
                            userRating: nil,
                            userReview: nil,
                            ratingsAverage: nil,
                            firstPublishYear: nil,
                            editionCount: nil,
                            authorKey: nil
                        )
                    } ?? []
                    completion(.success(books))
                } catch {
                    completion(.failure(error))
                }
            case .failure(let error):
                completion(.failure(error))
            }
        }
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
    let authors: [String]?
    let description: String?
    let imageLinks: ImageLinks?
    let averageRating: Double?
    let language: String?
    let publishedDate: String?
    let publisher: String?
    let categories: [String]?
    let pageCount: Int?
    let isbn: String?
    let industryIdentifiers: [IndustryIdentifier]?
}
