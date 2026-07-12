import Foundation
import FirebaseAuth
import FirebaseFirestore

class FirestoreService {
    static let shared = FirestoreService()
    
    private let db = Firestore.firestore()
    private let auth = Auth.auth()
    
    private enum CollectionType {
        case read
        case wantToRead
        case currentlyReading
        
        var name: String {
            switch self {
            case .read:
                return Constants.Firestore.booksCollection
            case .wantToRead:
                return Constants.Firestore.wantToReadCollection
            case .currentlyReading:
                return "currentlyReading"
            }
        }
    }
    
    // MARK: - Public API
    func addBook(_ book: BookClass, completion: @escaping (Result<Void, Error>) -> Void) {
        add(book, to: .read, completion: completion)
    }
    
    func addBookToWantToRead(_ book: BookClass, completion: @escaping (Result<Void, Error>) -> Void) {
        add(book, to: .wantToRead, completion: completion)
    }
    
    func removeBook(_ bookId: String, completion: @escaping (Result<Void, Error>) -> Void) {
        remove(bookId, from: .read, completion: completion)
    }
    
    func removeBookFromWantToRead(_ bookId: String, completion: @escaping (Result<Void, Error>) -> Void) {
        remove(bookId, from: .wantToRead, completion: completion)
    }
    
    func loadBooks(completion: @escaping (Result<[BookClass], Error>) -> Void) {
        load(from: .read, completion: completion)
    }
    
    func loadWantToReadBooks(completion: @escaping (Result<[BookClass], Error>) -> Void) {
        load(from: .wantToRead, completion: completion)
    }
    
    func loadUserProfile(completion: @escaping (Result<UserProfile, Error>) -> Void) {
        guard let uid = auth.currentUser?.uid else {
            completion(.failure(NSError(domain: "Auth", code: -1, userInfo: [NSLocalizedDescriptionKey: "Kullanıcı oturumu yok"])))
            return
        }
        
        let emptyProfile = UserProfile(id: uid, userName: "", email: "", bio: nil, profileImageURL: nil, createdAt: Date(), updatedAt: Date())
        completion(.success(emptyProfile))
    }
    
    func getBooksCount(completion: @escaping (Int) -> Void) {
        countDocuments(in: .read, completion: completion)
    }
    
    func getWantToReadCount(completion: @escaping (Int) -> Void) {
        countDocuments(in: .wantToRead, completion: completion)
    }
    
    // MARK: - Şu An Okunuyor
    
    func addToCurrentlyReading(_ book: BookClass, completion: @escaping (Result<Void, Error>) -> Void) {
        var bookWithStatus = book
        bookWithStatus.readingStatus = .reading
        bookWithStatus.startedReadingDate = Date()
        bookWithStatus.currentPage = 0
        add(bookWithStatus, to: .currentlyReading, completion: completion)
    }
    
    func removeFromCurrentlyReading(_ bookId: String, completion: @escaping (Result<Void, Error>) -> Void) {
        remove(bookId, from: .currentlyReading, completion: completion)
    }
    
    func loadCurrentlyReading(completion: @escaping (Result<[BookClass], Error>) -> Void) {
        load(from: .currentlyReading, completion: completion)
    }
    
    func getCurrentlyReadingCount(completion: @escaping (Int) -> Void) {
        countDocuments(in: .currentlyReading, completion: completion)
    }
    
    /// Okuma ilerlemesi güncelle
    func updateReadingProgress(
        for book: BookClass,
        currentPage: Int,
        completion: @escaping (Result<Void, Error>) -> Void
    ) {
        guard let userDoc = userDocument() else {
            completion(.failure(NSError(domain: "Auth", code: -1, userInfo: [NSLocalizedDescriptionKey: "Kullanıcı oturumu yok"])))
            return
        }
        
        var updatedBook = book
        updatedBook.currentPage = currentPage
        
        let data = bookData(from: updatedBook)
        let docRef = userDoc.collection(CollectionType.currentlyReading.name).document(book.firestoreId)
        docRef.setData(data, merge: true) { error in
            if let error {
                completion(.failure(error))
            } else {
                completion(.success(()))
            }
        }
    }
    
    /// Okuma günlüğüne giriş ekle
    func addReadingEntry(
        for book: BookClass,
        pagesRead: Int,
        note: String? = nil,
        completion: @escaping (Result<BookClass, Error>) -> Void
    ) {
        guard let userDoc = userDocument() else {
            completion(.failure(NSError(domain: "Auth", code: -1, userInfo: [NSLocalizedDescriptionKey: "Kullanıcı oturumu yok"])))
            return
        }
        
        let entry = ReadingEntry(pagesRead: pagesRead, note: note)
        let updatedBook = book.addingReadingEntry(entry)

        // Okunan sayfa toplam sayfaya ulaştıysa kullanıcıdan ayrıca "Okundu" işaretlemesi istemeden
        // otomatik olarak okundu listesine taşı
        if let total = updatedBook.pageCount, total > 0, let current = updatedBook.currentPage, current >= total {
            markAsRead(updatedBook, readDate: Date()) { result in
                switch result {
                case .success:
                    var finishedBook = updatedBook
                    finishedBook.readingStatus = .read
                    finishedBook.readDate = Date()
                    finishedBook.currentPage = total
                    completion(.success(finishedBook))
                case .failure(let error):
                    completion(.failure(error))
                }
            }
            return
        }

        let data = bookData(from: updatedBook)
        let docRef = userDoc.collection(CollectionType.currentlyReading.name).document(book.firestoreId)
        docRef.setData(data, merge: true) { error in
            if let error {
                completion(.failure(error))
            } else {
                completion(.success(updatedBook))
            }
        }
    }
    
    /// Kitabı "Okundu" olarak işaretle ve okuma tarihini kaydet
    func markAsRead(
        _ book: BookClass,
        readDate: Date,
        completion: @escaping (Result<Void, Error>) -> Void
    ) {
        guard let userDoc = userDocument() else {
            completion(.failure(NSError(domain: "Auth", code: -1, userInfo: [NSLocalizedDescriptionKey: "Kullanıcı oturumu yok"])))
            return
        }
        
        var updatedBook = book
        updatedBook.readingStatus = .read
        updatedBook.readDate = readDate
        updatedBook.currentPage = book.pageCount ?? book.currentPage
        
        // Okundu listesine ekle
        add(updatedBook, to: .read) { [weak self] result in
            switch result {
            case .success:
                // Şu an okunuyor listesinden kaldır
                self?.remove(book.id, from: .currentlyReading) { _ in
                    completion(.success(()))
                }
            case .failure(let error):
                completion(.failure(error))
            }
        }
    }
    
    func updateReadMeta(
        for book: BookClass,
        rating: Int?,
        updateRating: Bool,
        review: String?,
        updateReview: Bool,
        completion: @escaping (Result<Void, Error>) -> Void
    ) {
        guard let userDoc = userDocument() else {
            completion(.failure(NSError(domain: "Auth", code: -1, userInfo: [NSLocalizedDescriptionKey: "Kullanıcı oturumu yok"])))
            return
        }
        
        var data = bookData(from: book)
        
        if updateRating {
            if let rating {
                data["userRating"] = rating
            } else {
                data["userRating"] = FieldValue.delete()
            }
        } else {
            data.removeValue(forKey: "userRating")
        }
        
        if updateReview {
            let trimmed = review?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            if trimmed.isEmpty {
                data["userReview"] = FieldValue.delete()
            } else {
                data["userReview"] = trimmed
            }
        } else {
            data.removeValue(forKey: "userReview")
        }
        
        let docRef = userDoc.collection(CollectionType.read.name).document(book.firestoreId)
        docRef.setData(data, merge: true) { error in
            if let error {
                completion(.failure(error))
            } else {
                completion(.success(()))
            }
        }
    }
    
    // MARK: - Private helpers
    private func add(_ book: BookClass, to collection: CollectionType, completion: @escaping (Result<Void, Error>) -> Void) {
        guard let userDoc = userDocument() else {
            completion(.failure(NSError(domain: "Auth", code: -1, userInfo: [NSLocalizedDescriptionKey: "Kullanıcı oturumu yok"])))
            return
        }
        
        let data = bookData(from: book)
        userDoc.collection(collection.name).document(book.firestoreId).setData(data) { error in
            if let error = error {
                completion(.failure(error))
            } else {
                completion(.success(()))
            }
        }
    }
    
    private func remove(_ bookId: String, from collection: CollectionType, completion: @escaping (Result<Void, Error>) -> Void) {
        guard let userDoc = userDocument() else {
            completion(.failure(NSError(domain: "Auth", code: -1, userInfo: [NSLocalizedDescriptionKey: "Kullanıcı oturumu yok"])))
            return
        }
        
        let safeId = bookId.replacingOccurrences(of: "/", with: "_")
        userDoc.collection(collection.name).document(safeId).delete { error in
            if let error = error {
                completion(.failure(error))
            } else {
                completion(.success(()))
            }
        }
    }
    
    private func load(from collection: CollectionType, completion: @escaping (Result<[BookClass], Error>) -> Void) {
        guard let userDoc = userDocument() else {
            completion(.failure(NSError(domain: "Auth", code: -1, userInfo: [NSLocalizedDescriptionKey: "Kullanıcı oturumu yok"])))
            return
        }
        
        userDoc.collection(collection.name).getDocuments { snapshot, error in
            if let error = error {
                completion(.failure(error))
                return
            }
            
            guard let documents = snapshot?.documents else {
                completion(.success([]))
                return
            }
            
            let books = documents.compactMap { doc -> BookClass? in
                return self.book(from: doc)
            }
            completion(.success(books))
        }
    }
    
    private func countDocuments(in collection: CollectionType, completion: @escaping (Int) -> Void) {
        guard let userDoc = userDocument() else {
            completion(0)
            return
        }
        
        userDoc.collection(collection.name).getDocuments { snapshot, _ in
            completion(snapshot?.documents.count ?? 0)
        }
    }
    
    private func userDocument() -> DocumentReference? {
        guard let uid = auth.currentUser?.uid else { return nil }
        return db.collection(Constants.Firestore.usersCollection).document(uid)
    }
    
    private func bookData(from book: BookClass) -> [String: Any] {
        var data: [String: Any] = [
            "id": book.id,
            "firestoreId": book.firestoreId,
            "title": book.title,
            "authors": book.authors,
            "description": book.description,
            "language": book.language,
            "publishedDate": book.publishedDate
        ]
        
        if let avg = book.averageRating {
            data["averageRating"] = avg
        }
        
        if let page = book.pageCount {
            data["pageCount"] = page
        }
        
        if let publisher = book.publisher {
            data["publisher"] = publisher
        }
        
        if let categories = book.categories {
            data["categories"] = categories
        }
        
        if let isbn = book.isbn {
            data["isbn"] = isbn
        }
        
        if let links = book.imageLinks {
            var linksDict: [String: Any] = [:]
            if let small = links.smallThumbnail { linksDict["smallThumbnail"] = small }
            if let thumb = links.thumbnail { linksDict["thumbnail"] = thumb }
            data["imageLinks"] = linksDict
        }
        
        if let identifiers = book.industryIdentifiers {
            let mapped = identifiers.map { ["type": $0.type, "identifier": $0.identifier] }
            data["industryIdentifiers"] = mapped
        }
        
        if let userRating = book.userRating {
            data["userRating"] = userRating
        }
        
        if let userReview = book.userReview, !userReview.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            data["userReview"] = userReview
        }
        
        // Okuma ilerlemesi alanları
        if let status = book.readingStatus {
            data["readingStatus"] = status.rawValue
        }
        
        if let currentPage = book.currentPage {
            data["currentPage"] = currentPage
        }
        
        if let readDate = book.readDate {
            data["readDate"] = Timestamp(date: readDate)
        }
        
        if let startedDate = book.startedReadingDate {
            data["startedReadingDate"] = Timestamp(date: startedDate)
        }
        
        if let entries = book.readingEntries, !entries.isEmpty {
            let entriesData = entries.map { entry -> [String: Any] in
                var entryData: [String: Any] = [
                    "id": entry.id,
                    "date": Timestamp(date: entry.date),
                    "pagesRead": entry.pagesRead
                ]
                if let note = entry.note {
                    entryData["note"] = note
                }
                return entryData
            }
            data["readingEntries"] = entriesData
        }
        
        return data
    }
    
    private func book(from document: DocumentSnapshot) -> BookClass? {
        let data = document.data() ?? [:]
        
        let id = data["id"] as? String ?? data["firestoreId"] as? String ?? document.documentID
        let title = data["title"] as? String ?? "Bilinmiyor"
        let authors = data["authors"] as? [String] ?? []
        let description = data["description"] as? String ?? ""
        let language = data["language"] as? String ?? "tr"
        let publishedDate = data["publishedDate"] as? String ?? ""
        let pageCount = data["pageCount"] as? Int
        let isbn = data["isbn"] as? String
        let publisher = data["publisher"] as? String
        let categories = data["categories"] as? [String]
        
        var averageRating: Double?
        if let rating = data["averageRating"] as? Double {
            averageRating = rating
        } else if let ratingNum = data["averageRating"] as? NSNumber {
            averageRating = ratingNum.doubleValue
        }
        
        var imageLinks: ImageLinks?
        if let linksDict = data["imageLinks"] as? [String: Any] {
            let small = linksDict["smallThumbnail"] as? String
            let thumb = linksDict["thumbnail"] as? String
            imageLinks = ImageLinks(smallThumbnail: small, thumbnail: thumb)
        }
        
        var identifiers: [IndustryIdentifier]?
        if let ids = data["industryIdentifiers"] as? [[String: Any]] {
            identifiers = ids.compactMap { dict in
                guard let type = dict["type"] as? String,
                      let identifier = dict["identifier"] as? String else { return nil }
                return IndustryIdentifier(type: type, identifier: identifier)
            }
        }
        
        var userRating: Int?
        if let rating = data["userRating"] as? Int {
            userRating = rating
        } else if let ratingNum = data["userRating"] as? NSNumber {
            userRating = ratingNum.intValue
        }
        
        let userReview = data["userReview"] as? String
        
        // Yeni alanları da oku (varsa)
        var ratingsAverage: Double?
        if let rating = data["ratingsAverage"] as? Double {
            ratingsAverage = rating
        } else if let ratingNum = data["ratingsAverage"] as? NSNumber {
            ratingsAverage = ratingNum.doubleValue
        }
        
        let firstPublishYear = data["firstPublishYear"] as? Int
        let editionCount = data["editionCount"] as? Int
        let authorKey = data["authorKey"] as? String
        
        // Okuma ilerlemesi alanları
        var readingStatus: ReadingStatus?
        if let statusRaw = data["readingStatus"] as? String {
            readingStatus = ReadingStatus(rawValue: statusRaw)
        }
        
        let currentPage = data["currentPage"] as? Int
        
        var readDate: Date?
        if let timestamp = data["readDate"] as? Timestamp {
            readDate = timestamp.dateValue()
        }
        
        var startedReadingDate: Date?
        if let timestamp = data["startedReadingDate"] as? Timestamp {
            startedReadingDate = timestamp.dateValue()
        }
        
        var readingEntries: [ReadingEntry]?
        if let entriesData = data["readingEntries"] as? [[String: Any]] {
            readingEntries = entriesData.compactMap { dict -> ReadingEntry? in
                guard let id = dict["id"] as? String,
                      let timestamp = dict["date"] as? Timestamp,
                      let pagesRead = dict["pagesRead"] as? Int else { return nil }
                let note = dict["note"] as? String
                return ReadingEntry(id: id, date: timestamp.dateValue(), pagesRead: pagesRead, note: note)
            }
        }
        
        return BookClass(
            id: id,
            title: title,
            authors: authors,
            description: description,
            imageLinks: imageLinks,
            averageRating: averageRating,
            language: language,
            publishedDate: publishedDate,
            publisher: publisher,
            categories: categories,
            pageCount: pageCount,
            isbn: isbn,
            industryIdentifiers: identifiers,
            userRating: userRating,
            userReview: userReview,
            ratingsAverage: ratingsAverage,
            firstPublishYear: firstPublishYear,
            editionCount: editionCount,
            authorKey: authorKey,
            readingStatus: readingStatus,
            currentPage: currentPage,
            readDate: readDate,
            startedReadingDate: startedReadingDate,
            readingEntries: readingEntries
        )
    }
}
