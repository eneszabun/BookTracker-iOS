import Foundation

class OpenLibraryService {
    private let baseURL = "https://openlibrary.org/search.json"
    private let worksBaseURL = "https://openlibrary.org"
    
    func searchBooks(query: String, completion: @escaping (Result<[BookClass], Error>) -> Void) {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let encodedQuery = trimmed.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        guard !encodedQuery.isEmpty else {
            completion(.success([]))
            return
        }
        
        let preferredLang: String = {
            if #available(iOS 16.0, *) {
                return Locale.current.language.languageCode?.identifier ?? Locale.current.languageCode ?? "en"
            } else {
                return Locale.current.languageCode ?? "en"
            }
        }()
        
        let urlString = "\(baseURL)?q=\(encodedQuery)&limit=40&language=\(preferredLang)"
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
                let prioritized = self.prioritizeByLanguage(books, preferred: preferredLang)
                completion(.success(prioritized))
            } catch {
                completion(.failure(error))
            }
        }.resume()
    }
    
    private func prioritizeByLanguage(_ books: [BookClass], preferred: String) -> [BookClass] {
        let lowerPref = preferred.lowercased()
        return books.sorted { lhs, rhs in
            let lhsScore = lhs.language.lowercased() == lowerPref ? 0 : 1
            let rhsScore = rhs.language.lowercased() == lowerPref ? 0 : 1
            if lhsScore == rhsScore {
                return lhs.title.localizedCaseInsensitiveCompare(rhs.title) == .orderedAscending
            }
            return lhsScore < rhsScore
        }
    }
    
    func fetchWorkDetails(workKey: String, completion: @escaping (Result<OpenLibraryWorkDetail, Error>) -> Void) {
        let trimmed = workKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            completion(.failure(NSError(domain: "OpenLibrary", code: -1, userInfo: [NSLocalizedDescriptionKey: "Geçersiz work id"])))
            return
        }
        
        let normalizedKey: String = {
            if trimmed.hasPrefix("/works/") {
                return trimmed
            } else if trimmed.hasPrefix("works/") {
                return "/\(trimmed)"
            } else {
                return "/works/\(trimmed)"
            }
        }()
        
        let urlString = "\(worksBaseURL)\(normalizedKey).json"
        guard let url = URL(string: urlString) else {
            completion(.failure(NSError(domain: "OpenLibrary", code: -1, userInfo: [NSLocalizedDescriptionKey: "Geçersiz URL"])))
            return
        }
        
        URLSession.shared.dataTask(with: url) { data, response, error in
            if let error = error {
                completion(.failure(error))
                return
            }
            
            guard let data = data else {
                completion(.failure(NSError(domain: "OpenLibrary", code: -1, userInfo: [NSLocalizedDescriptionKey: "Veri yok"])))
                return
            }
            
            do {
                let decoder = JSONDecoder()
                let detail = try decoder.decode(OpenLibraryWorkDetail.self, from: data)
                completion(.success(detail))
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

struct OpenLibraryWorkDetail: Decodable {
    let key: String
    let description: DescriptionValue?
    let subjects: [String]?
    let covers: [Int]?
    
    enum DescriptionValue: Decodable {
        case string(String)
        case object(ObjectDescription)
        
        init(from decoder: Decoder) throws {
            let container = try decoder.singleValueContainer()
            if let str = try? container.decode(String.self) {
                self = .string(str)
            } else if let obj = try? container.decode(ObjectDescription.self) {
                self = .object(obj)
            } else {
                self = .string("")
            }
        }
        
        struct ObjectDescription: Decodable {
            let value: String?
        }
        
        var text: String? {
            switch self {
            case .string(let str):
                return str
            case .object(let obj):
                return obj.value
            }
        }
    }
}
