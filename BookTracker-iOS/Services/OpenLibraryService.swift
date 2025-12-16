import Foundation

class OpenLibraryService {
    private let baseURL = "https://openlibrary.org/search.json"
    private let worksBaseURL = "https://openlibrary.org"
    
    func searchBooks(query: String, completion: @escaping (Result<[BookClass], Error>) -> Void) {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            completion(.success([]))
            return
        }
        
        // 1) Minimal parametreler, 2) geniş parametreler, 3) başlık parametresi
        performSearch(rawQuery: trimmed, useTitleParam: false, compactParams: true) { [weak self] result in
            switch result {
            case .success(let books) where !books.isEmpty:
                completion(.success(books))
            default:
                self?.performSearch(rawQuery: trimmed, useTitleParam: false, compactParams: false) { [weak self] result in
                    switch result {
                    case .success(let books) where !books.isEmpty:
                        completion(.success(books))
                    default:
                        self?.performSearch(rawQuery: trimmed, useTitleParam: true, compactParams: false, completion: completion)
                    }
                }
            }
        }
    }
    
    private func performSearch(rawQuery: String, useTitleParam: Bool, compactParams: Bool, completion: @escaping (Result<[BookClass], Error>) -> Void) {
        var components = URLComponents(string: baseURL)
        let lang3 = Self.language2To3(Self.preferredLanguageCode()).lowercased()
        // Open Library q param supports inline filters, so we append language constraint to the user query
        let queryWithLanguage = "\(rawQuery) language:\(lang3)"
        var items: [URLQueryItem] = [
            URLQueryItem(name: "q", value: queryWithLanguage),
            URLQueryItem(name: "limit", value: "40"),
            URLQueryItem(name: "fields", value: "key,title,author_name,editions,publish_date,publisher,description,cover_i")
        ]
        if !compactParams {
            items.append(contentsOf: [
                URLQueryItem(name: "mode", value: "everything")
            ])
        }
        if useTitleParam {
            items.append(URLQueryItem(name: "title", value: rawQuery))
        }
        components?.queryItems = items
        
        guard let url = components?.url else {
            completion(.failure(NSError(domain: "URLError", code: -1)))
            return
        }
        
        print("[OpenLibrary] GET \(url.absoluteString)")
        
        URLSession.shared.dataTask(with: url) { data, response, error in
            if let error = error {
                completion(.failure(error))
                return
            }
            
            if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                let message = HTTPURLResponse.localizedString(forStatusCode: http.statusCode)
                completion(.failure(NSError(domain: "HTTPError", code: http.statusCode, userInfo: [NSLocalizedDescriptionKey: message])))
                return
            }
            
            guard let data = data else {
                completion(.failure(NSError(domain: "DataError", code: -1)))
                return
            }
            
            do {
                let decoder = JSONDecoder()
                let response = try decoder.decode(OpenLibraryResponse.self, from: data)
                let (userLang2, userLang3) = Self.preferredLanguageCodes()
                
                let books = response.docs.map { doc -> BookClass in
                    let edition = doc.editions?.docs.first
                    let coverURL: String? = {
                        let coverId = edition?.cover_i ?? doc.cover_i
                        guard let coverId else { return nil }
                        return "https://covers.openlibrary.org/b/id/\(coverId)-M.jpg"
                    }()
                    
                    let imageLinks: ImageLinks? = coverURL.map { url in
                        ImageLinks(smallThumbnail: url, thumbnail: url)
                    }
                    
                    let authors = doc.author_name ?? []
                    let language = doc.language?.first ?? "en"
                    let publisher = edition?.publisher?.first ?? doc.publisher?.first
                    let publishedDate = edition?.publish_date?.first ?? doc.publish_date?.first ?? ""
                    let descriptionRaw = edition?.description?.text ?? doc.description?.text ?? ""
                    let description = Self.sanitizeDescription(descriptionRaw)
                    
                    return BookClass(
                        id: edition?.key ?? doc.key,
                        title: edition?.title ?? doc.title,
                        authors: authors,
                        description: description,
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
                
                let prioritized = books.sorted { lhs, rhs in
                    let lhsNorm = Self.normalizeLanguage(lhs.language)
                    let rhsNorm = Self.normalizeLanguage(rhs.language)
                    let lhsScore = (lhsNorm.lang3 == userLang3 || lhsNorm.lang2 == userLang2) ? 0 : 1
                    let rhsScore = (rhsNorm.lang3 == userLang3 || rhsNorm.lang2 == userLang2) ? 0 : 1
                    if lhsScore == rhsScore {
                        return lhs.title.localizedCaseInsensitiveCompare(rhs.title) == .orderedAscending
                    }
                    return lhsScore < rhsScore
                }
                
                completion(.success(prioritized))
            } catch {
                completion(.failure(error))
            }
        }.resume()
    }
    
    // Detay ihtiyaçları için gerektiğinde Works endpoint kullanılabilir.
    
    private static func preferredLanguageCode() -> String {
        if #available(iOS 16.0, *) {
            return Locale.current.language.languageCode?.identifier ?? Locale.current.languageCode ?? "en"
        } else {
            return Locale.current.languageCode ?? "en"
        }
    }
    
    private static func preferredLanguageCodes() -> (lang2: String, lang3: String) {
        let lang2 = preferredLanguageCode().lowercased()
        let lang3 = language2To3(lang2).lowercased()
        return (lang2, lang3)
    }
    
    private static func normalizeLanguage(_ code: String) -> (lang2: String, lang3: String) {
        let lower = code.lowercased()
        if lower.count == 2 {
            return (lower, language2To3(lower).lowercased())
        }
        let prefix2 = String(lower.prefix(2))
        return (prefix2, lower)
    }
    
    private static func sanitizeDescription(_ text: String) -> String {
        let separator = "-----"
        if let range = text.range(of: separator) {
            let trimmed = text[..<range.lowerBound].trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty { return trimmed }
        }
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }
    
    private static func language2To3(_ code: String) -> String {
        let lower = code.lowercased()
        let map: [String: String] = [
            "en": "eng",
            "tr": "tur",
            "es": "spa",
            "fr": "fre",
            "de": "ger",
            "it": "ita",
            "pt": "por",
            "ru": "rus",
            "ar": "ara",
            "zh": "chi",
            "ja": "jpn",
            "ko": "kor",
            "nl": "dut",
            "sv": "swe",
            "no": "nor",
            "da": "dan",
            "fi": "fin",
            "pl": "pol"
        ]
        return map[lower] ?? lower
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
    let author_name: [String]?
    let cover_i: Int?
    let language: [String]?
    let publisher: [String]?
    let publish_date: [String]?
    let description: OpenLibraryDescription?
    let subject: [String]?
    let number_of_pages_median: Int?
    let isbn: [String]?
    let editions: OpenLibraryEditionContainer?
}

private struct OpenLibraryDescription: Decodable {
    let text: String?
    
    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let str = try? container.decode(String.self) {
            text = str
        } else if let obj = try? container.decode([String: String].self) {
            text = obj["value"]
        } else {
            text = nil
        }
    }
}

private struct OpenLibraryEditionContainer: Decodable {
    let docs: [OpenLibraryEditionDoc]
}

private struct OpenLibraryEditionDoc: Decodable {
    let key: String
    let title: String?
    let cover_i: Int?
    let publisher: [String]?
    let publish_date: [String]?
    let description: OpenLibraryDescription?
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
