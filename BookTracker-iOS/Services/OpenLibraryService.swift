import Foundation

class OpenLibraryService {
    private let baseURL = "https://openlibrary.org/search.json"
    private let worksBaseURL = "https://openlibrary.org"
    
    // Open Library API rate limit için User-Agent header (dokümantasyon gereği)
    private let userAgent = "BookTracker-iOS/1.0 (contact@booktracker.app)"
    
    private func createRequest(url: URL) -> URLRequest {
        var request = URLRequest(url: url)
        request.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        return request
    }
    
    func searchBooks(query: String, offset: Int = 0, limit: Int = 40, completion: @escaping (Result<SearchResult, Error>) -> Void) {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            completion(.success(SearchResult(books: [], totalCount: 0, offset: 0)))
            return
        }
        
        let userLangCodes = Self.preferredLanguageCodes()
        let preferredLang3 = userLangCodes.lang3
        
        // Önce tercih edilen dilde ara; sonuç boşsa dil filtresiz ara; o da boşsa İngilizce fallback
        searchSequence(rawQuery: trimmed, lang3: preferredLang3, userLangCodes: userLangCodes, offset: offset, limit: limit) { [weak self] firstResult in
            switch firstResult {
            case .success(let firstSearchResult) where firstSearchResult.books.isEmpty:
                self?.searchSequence(rawQuery: trimmed, lang3: nil, userLangCodes: userLangCodes, offset: offset, limit: limit) { [weak self] secondResult in
                    switch secondResult {
                    case .success(let secondSearchResult) where secondSearchResult.books.isEmpty:
                        self?.searchSequence(rawQuery: trimmed, lang3: "eng", userLangCodes: userLangCodes, offset: offset, limit: limit, completion: completion)
                    default:
                        completion(secondResult)
                    }
                }
            default:
                completion(firstResult)
            }
        }
    }
    
    private func searchSequence(rawQuery: String, lang3: String?, userLangCodes: (String, String), offset: Int = 0, limit: Int = 40, completion: @escaping (Result<SearchResult, Error>) -> Void) {
        performSearch(rawQuery: rawQuery, lang3: lang3, userLangCodes: userLangCodes, useTitleParam: false, compactParams: true, offset: offset, limit: limit) { [weak self] result in
            switch result {
            case .success(let searchResult) where !searchResult.books.isEmpty:
                completion(.success(searchResult))
            case .success:
                self?.performSearch(rawQuery: rawQuery, lang3: lang3, userLangCodes: userLangCodes, useTitleParam: false, compactParams: false, offset: offset, limit: limit) { [weak self] result in
                    switch result {
                    case .success(let searchResult) where !searchResult.books.isEmpty:
                        completion(.success(searchResult))
                    case .success:
                        self?.performSearch(rawQuery: rawQuery, lang3: lang3, userLangCodes: userLangCodes, useTitleParam: true, compactParams: false, offset: offset, limit: limit, completion: completion)
                    case .failure(let error):
                        completion(.failure(error))
                    }
                }
            case .failure(let error):
                completion(.failure(error))
            }
        }
    }
    
    private func performSearch(rawQuery: String, lang3: String?, userLangCodes: (String, String), useTitleParam: Bool, compactParams: Bool, offset: Int = 0, limit: Int = 40, completion: @escaping (Result<SearchResult, Error>) -> Void) {
        var components = URLComponents(string: baseURL)
        // Open Library q param supports inline filters, so we append language constraint when provided
        let queryWithLanguage: String = {
            if let lang3, !lang3.isEmpty {
                return "\(rawQuery) language:\(lang3)"
            }
            return rawQuery
        }()
        var items: [URLQueryItem] = [
            URLQueryItem(name: "q", value: queryWithLanguage),
            URLQueryItem(name: "limit", value: String(limit)),
            URLQueryItem(name: "offset", value: String(offset)),
            URLQueryItem(name: "fields", value: "key,title,author_name,author_key,editions,publish_date,publisher,description,cover_i,language,subject,number_of_pages_median,isbn,ratings_average,first_publish_year,edition_count")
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
        
        let request = createRequest(url: url)
        URLSession.shared.dataTask(with: request) { data, response, error in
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
                let (userLang2, userLang3) = userLangCodes
                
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
                        averageRating: doc.ratings_average,
                        language: language,
                        publishedDate: publishedDate,
                        publisher: publisher,
                        categories: doc.subject,
                        pageCount: doc.number_of_pages_median,
                        isbn: doc.isbn?.first,
                        industryIdentifiers: nil,
                        userRating: nil,
                        userReview: nil,
                        ratingsAverage: doc.ratings_average,
                        firstPublishYear: doc.first_publish_year,
                        editionCount: doc.edition_count,
                        authorKey: doc.author_key?.first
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
                
                let searchResult = SearchResult(
                    books: prioritized,
                    totalCount: response.numFound,
                    offset: offset
                )
                completion(.success(searchResult))
            } catch {
                completion(.failure(error))
            }
        }.resume()
    }
    
    // Detay ihtiyaçları için gerektiğinde Works endpoint kullanılabilir.
    
    private static func preferredLanguageCodes() -> (lang2: String, lang3: String) {
        let manager = LanguagePreferenceManager.shared
        let lang2 = manager.preferredLanguage2.lowercased()
        let lang3 = manager.preferredLanguage3.lowercased()
        return (lang2, lang3)
    }
    
    private static func normalizeLanguage(_ code: String) -> (lang2: String, lang3: String) {
        let lower = code.lowercased()
        if lower.count == 2 {
            return (lower, LanguagePreferenceManager.language2To3(lower).lowercased())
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
    
    // MARK: - Madde 11: Authors API - Yazarın diğer kitapları
    func fetchAuthorWorks(authorKey: String, limit: Int = 8, completion: @escaping (Result<[BookClass], Error>) -> Void) {
        let trimmed = authorKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            completion(.success([]))
            return
        }
        
        let normalizedKey: String = {
            if trimmed.hasPrefix("/authors/") {
                return trimmed
            } else if trimmed.hasPrefix("authors/") {
                return "/\(trimmed)"
            } else {
                return "/authors/\(trimmed)"
            }
        }()
        
        let urlString = "\(worksBaseURL)\(normalizedKey)/works.json?limit=\(limit)"
        guard let url = URL(string: urlString) else {
            completion(.failure(NSError(domain: "OpenLibrary", code: -1, userInfo: [NSLocalizedDescriptionKey: "Geçersiz URL"])))
            return
        }
        
        print("[OpenLibrary] GET Author Works: \(url.absoluteString)")
        
        let request = createRequest(url: url)
        URLSession.shared.dataTask(with: request) { data, response, error in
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
                let response = try decoder.decode(AuthorWorksResponse.self, from: data)
                let books = response.entries.compactMap { entry -> BookClass? in
                    guard let title = entry.title else { return nil }
                    let coverURL: String? = entry.covers?.first.map { "https://covers.openlibrary.org/b/id/\($0)-M.jpg" }
                    let imageLinks = coverURL.map { ImageLinks(smallThumbnail: $0, thumbnail: $0) }
                    
                    return BookClass(
                        id: entry.key,
                        title: title,
                        authors: [],
                        description: entry.description?.text ?? "",
                        imageLinks: imageLinks,
                        averageRating: nil,
                        language: "en",
                        publishedDate: entry.first_publish_date ?? "",
                        publisher: nil,
                        categories: entry.subjects,
                        pageCount: nil,
                        isbn: nil,
                        industryIdentifiers: nil,
                        userRating: nil,
                        userReview: nil,
                        ratingsAverage: nil,
                        firstPublishYear: nil,
                        editionCount: nil,
                        authorKey: nil
                    )
                }
                completion(.success(books))
            } catch {
                completion(.failure(error))
            }
        }.resume()
    }
    
    // MARK: - Madde 12: ISBN API - ISBN ile kitap çekme
    func fetchBookByISBN(isbn: String, completion: @escaping (Result<BookClass?, Error>) -> Void) {
        let cleanISBN = isbn.replacingOccurrences(of: "-", with: "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanISBN.isEmpty else {
            completion(.success(nil))
            return
        }
        
        let urlString = "\(worksBaseURL)/isbn/\(cleanISBN).json"
        guard let url = URL(string: urlString) else {
            completion(.failure(NSError(domain: "OpenLibrary", code: -1, userInfo: [NSLocalizedDescriptionKey: "Geçersiz URL"])))
            return
        }
        
        print("[OpenLibrary] GET ISBN: \(url.absoluteString)")
        
        let request = createRequest(url: url)
        URLSession.shared.dataTask(with: request) { [weak self] data, response, error in
            if let error = error {
                completion(.failure(error))
                return
            }
            
            if let http = response as? HTTPURLResponse, http.statusCode == 404 {
                completion(.success(nil))
                return
            }
            
            guard let data = data else {
                completion(.failure(NSError(domain: "OpenLibrary", code: -1, userInfo: [NSLocalizedDescriptionKey: "Veri yok"])))
                return
            }
            
            do {
                let decoder = JSONDecoder()
                let edition = try decoder.decode(ISBNEditionResponse.self, from: data)
                
                let coverURL: String? = edition.covers?.first.map { "https://covers.openlibrary.org/b/id/\($0)-M.jpg" }
                let imageLinks = coverURL.map { ImageLinks(smallThumbnail: $0, thumbnail: $0) }
                
                let book = BookClass(
                    id: edition.key,
                    title: edition.title,
                    authors: edition.authors?.compactMap { $0.key } ?? [],
                    description: edition.description?.text ?? "",
                    imageLinks: imageLinks,
                    averageRating: nil,
                    language: edition.languages?.first?.key?.replacingOccurrences(of: "/languages/", with: "") ?? "en",
                    publishedDate: edition.publish_date ?? "",
                    publisher: edition.publishers?.first,
                    categories: edition.subjects,
                    pageCount: edition.number_of_pages,
                    isbn: cleanISBN,
                    industryIdentifiers: nil,
                    userRating: nil,
                    userReview: nil,
                    ratingsAverage: nil,
                    firstPublishYear: nil,
                    editionCount: nil,
                    authorKey: nil
                )
                completion(.success(book))
            } catch {
                completion(.failure(error))
            }
        }.resume()
    }
    
    // MARK: - Benzer kitaplar için Subject bazlı arama
    func fetchBooksBySubject(subject: String, limit: Int = 8, completion: @escaping (Result<[BookClass], Error>) -> Void) {
        let cleanSubject = subject.lowercased()
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: " ", with: "_")
        
        guard !cleanSubject.isEmpty else {
            completion(.success([]))
            return
        }
        
        let urlString = "\(worksBaseURL)/subjects/\(cleanSubject).json?limit=\(limit)"
        guard let url = URL(string: urlString) else {
            completion(.failure(NSError(domain: "OpenLibrary", code: -1, userInfo: [NSLocalizedDescriptionKey: "Geçersiz URL"])))
            return
        }
        
        print("[OpenLibrary] GET Subject: \(url.absoluteString)")
        
        let request = createRequest(url: url)
        URLSession.shared.dataTask(with: request) { data, response, error in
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
                let response = try decoder.decode(SubjectResponse.self, from: data)
                let books = response.works.map { work -> BookClass in
                    let coverURL: String? = work.cover_id.map { "https://covers.openlibrary.org/b/id/\($0)-M.jpg" }
                    let imageLinks = coverURL.map { ImageLinks(smallThumbnail: $0, thumbnail: $0) }
                    
                    return BookClass(
                        id: work.key,
                        title: work.title,
                        authors: work.authors?.map { $0.name } ?? [],
                        description: "",
                        imageLinks: imageLinks,
                        averageRating: nil,
                        language: "en",
                        publishedDate: work.first_publish_year.map { String($0) } ?? "",
                        publisher: nil,
                        categories: [subject],
                        pageCount: nil,
                        isbn: nil,
                        industryIdentifiers: nil,
                        userRating: nil,
                        userReview: nil,
                        ratingsAverage: nil,
                        firstPublishYear: work.first_publish_year,
                        editionCount: work.edition_count,
                        authorKey: work.authors?.first?.key
                    )
                }
                completion(.success(books))
            } catch {
                completion(.failure(error))
            }
        }.resume()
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
        
        let request = createRequest(url: url)
        URLSession.shared.dataTask(with: request) { data, response, error in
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

// MARK: - Search Result
struct SearchResult {
    let books: [BookClass]
    let totalCount: Int
    let offset: Int
    
    var hasMore: Bool {
        offset + books.count < totalCount
    }
}

// MARK: - Open Library Models
private struct OpenLibraryResponse: Decodable {
    let docs: [OpenLibraryDoc]
    let numFound: Int
}

private struct OpenLibraryDoc: Decodable {
    let key: String
    let title: String
    let author_name: [String]?
    let author_key: [String]?
    let cover_i: Int?
    let language: [String]?
    let publisher: [String]?
    let publish_date: [String]?
    let description: OpenLibraryDescription?
    let subject: [String]?
    let number_of_pages_median: Int?
    let isbn: [String]?
    let editions: OpenLibraryEditionContainer?
    let ratings_average: Double?
    let first_publish_year: Int?
    let edition_count: Int?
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

// MARK: - Author Works Response (Madde 11)
private struct AuthorWorksResponse: Decodable {
    let entries: [AuthorWorkEntry]
}

private struct AuthorWorkEntry: Decodable {
    let key: String
    let title: String?
    let covers: [Int]?
    let first_publish_date: String?
    let subjects: [String]?
    let description: OpenLibraryDescription?
}

// MARK: - ISBN Edition Response (Madde 12)
private struct ISBNEditionResponse: Decodable {
    let key: String
    let title: String
    let authors: [ISBNAuthorRef]?
    let publishers: [String]?
    let publish_date: String?
    let number_of_pages: Int?
    let covers: [Int]?
    let languages: [ISBNLanguageRef]?
    let subjects: [String]?
    let description: OpenLibraryDescription?
}

private struct ISBNAuthorRef: Decodable {
    let key: String?
}

private struct ISBNLanguageRef: Decodable {
    let key: String?
}

// MARK: - Subject Response (Benzer kitaplar)
private struct SubjectResponse: Decodable {
    let works: [SubjectWork]
}

private struct SubjectWork: Decodable {
    let key: String
    let title: String
    let cover_id: Int?
    let first_publish_year: Int?
    let edition_count: Int?
    let authors: [SubjectAuthor]?
}

private struct SubjectAuthor: Decodable {
    let key: String?
    let name: String
}

// MARK: - Work Detail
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
