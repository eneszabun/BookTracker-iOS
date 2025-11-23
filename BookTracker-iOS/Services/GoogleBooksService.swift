import Foundation

class GoogleBooksService {
    private let baseURL = "https://www.googleapis.com/books/v1/volumes"
    private let apiKey = "YOUR_GOOGLE_BOOKS_API_KEY" // Config'den al
    
    func searchBooks(query: String, completion: @escaping (Result<[BookClass], Error>) -> Void) {
        let encodedQuery = query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        let urlString = "\(baseURL)?q=\(encodedQuery)&key=\(apiKey)&maxResults=40"
        
        guard let url = URL(string: urlString) else {
            completion(.failure(NSError(domain: "URLError", code: -1, userInfo: nil)))
            return
        }
        
        URLSession.shared.dataTask(with: url) { data, response, error in
            if let error = error {
                completion(.failure(error))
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
                        pageCount: item.volumeInfo.pageCount,
                        isbn: item.volumeInfo.isbn,
                        industryIdentifiers: item.volumeInfo.industryIdentifiers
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
    let pageCount: Int?
    let isbn: String?
    let industryIdentifiers: [IndustryIdentifier]?
}
