import Foundation

class GoogleBooksService {
    private let baseURL = "\(Constants.API.googleBooksBaseURL)/volumes"
    private let apiKey = Constants.API.googleBooksAPIKey
    
    /// Kullanıcının tercih ettiği dil kodunu döndürür
    private var preferredLanguage: String {
        LanguagePreferenceManager.shared.preferredLanguage2
    }
    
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
        
        let urlString = "\(baseURL)?q=\(encodedQuery)\(apiKeyQuery)&maxResults=40&langRestrict=\(preferredLanguage)&orderBy=relevance&printType=books"
        
        performRequest(urlString: urlString, completion: completion)
    }
    
    /// Benzer kitapları ara (başlık bazlı, kullanıcı dilinde)
    func searchSimilarBooks(title: String, excludeBookId: String?, limit: Int = 8, completion: @escaping (Result<[BookClass], Error>) -> Void) {
        let keywords = extractKeywords(from: title)
        guard !keywords.isEmpty else {
            completion(.success([]))
            return
        }
        
        let encodedQuery = keywords.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        let urlString = "\(baseURL)?q=\(encodedQuery)\(apiKeyQuery)&maxResults=\(limit + 2)&langRestrict=\(preferredLanguage)&orderBy=relevance&printType=books"
        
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
    
    /// Yazarın kitaplarını ara (kullanıcı dilinde)
    func searchBooksByAuthor(author: String, excludeBookId: String?, limit: Int = 8, completion: @escaping (Result<[BookClass], Error>) -> Void) {
        let trimmedAuthor = author.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedAuthor.isEmpty else {
            completion(.success([]))
            return
        }
        
        let encodedQuery = "inauthor:\"\(trimmedAuthor)\"".addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        let urlString = "\(baseURL)?q=\(encodedQuery)\(apiKeyQuery)&maxResults=\(limit + 2)&langRestrict=\(preferredLanguage)&orderBy=relevance&printType=books"
        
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
        
        URLSession.shared.dataTask(with: url) { data, response, error in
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
                        language: item.volumeInfo.language ?? "tr",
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
        }.resume()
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
