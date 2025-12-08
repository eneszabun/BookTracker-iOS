import Foundation

class OpenLibraryService {
    private let baseURL = "https://openlibrary.org/search.json"
    
    func searchBooks(query: String, completion: @escaping (Result<[BookClass], Error>) -> Void) {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let encodedQuery = trimmed.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        guard !encodedQuery.isEmpty else {
            completion(.success([]))
            return
        }
        
        let urlString = "\(baseURL)?q=\(encodedQuery)&limit=40"
        guard let url = URL(string: urlString) else {
            completion(.failure(NSError(domain: "URLError", code: -1)))
            return
        }
        
        URLSession.shared.dataTask(with: url) { data, response, error in
            if let error = error {
                completion(.failure(error))
                return
            }
            
            guard let data = data else {
                completion(.failure(NSError(domain: "DataError", code: -1)))
                return
            }
            
            do {
                let decoder = JSONDecoder()
                let response = try decoder.decode(OpenLibraryResponse.self, from: data)
                let books = response.docs.map { doc -> BookClass in
                    let coverURL: String? = {
                        guard let coverId = doc.cover_i else { return nil }
                        return "https://covers.openlibrary.org/b/id/\(coverId)-M.jpg"
                    }()
                    
                    let imageLinks: ImageLinks? = coverURL.map { url in
                        ImageLinks(smallThumbnail: url, thumbnail: url)
                    }
                    
                    let authors = doc.author_name ?? []
                    let language = doc.language?.first ?? "en"
                    let publisher = doc.publisher?.first
                    let publishedDate = doc.first_publish_year.map { String($0) } ?? ""
                    
                    return BookClass(
                        id: doc.key,
                        title: doc.title,
                        authors: authors,
                        description: doc.subtitle ?? "",
                        imageLinks: imageLinks,
                        averageRating: nil,
                        language: language,
                        publishedDate: publishedDate,
                        publisher: publisher,
                        categories: doc.subject,
                        pageCount: doc.number_of_pages_median,
                        isbn: doc.isbn?.first,
                        industryIdentifiers: nil
                    )
                }
                completion(.success(books))
            } catch {
                completion(.failure(error))
            }
        }.resume()
    }
}

// MARK: - Open Library Models
private struct OpenLibraryResponse: Decodable {
    let docs: [OpenLibraryDoc]
}

private struct OpenLibraryDoc: Decodable {
    let key: String
    let title: String
    let subtitle: String?
    let author_name: [String]?
    let cover_i: Int?
    let language: [String]?
    let publisher: [String]?
    let first_publish_year: Int?
    let subject: [String]?
    let number_of_pages_median: Int?
    let isbn: [String]?
}
