import Foundation

class GoogleBooksService {
    private let baseURL = "\(Constants.API.googleBooksBaseURL)/volumes"
    private let apiKey = Constants.API.googleBooksAPIKey
    
    func searchBooks(query: String, completion: @escaping (Result<[BookClass], Error>) -> Void) {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let encodedQuery = trimmed.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        guard !encodedQuery.isEmpty else {
            completion(.success([]))
            return
        }
        
        let langRestrict: String = {
            if #available(iOS 16.0, *) {
                return Locale.current.language.languageCode?.identifier ?? Locale.current.languageCode ?? "en"
            } else {
                return Locale.current.languageCode ?? "en"
            }
        }()
        let apiKeyQuery: String = {
            let key = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
            // Google Books çalışsın diye placeholder/boş anahtarla gönderme
            if key.isEmpty || key.contains("YOUR") {
                return ""
            }
            return "&key=\(key)"
        }()
        
        let urlString = "\(baseURL)?q=\(encodedQuery)\(apiKeyQuery)&maxResults=40&langRestrict=\(langRestrict)&orderBy=relevance&printType=books"
        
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
