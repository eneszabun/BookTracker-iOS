import Foundation
import FirebaseAuth
import FirebaseFirestore

enum FirestoreServiceError: LocalizedError {
    case invalidBook
    case invalidInput(String)

    var errorDescription: String? {
        switch self {
        case .invalidBook:
            return "Geçersiz kitap bilgisi."
        case .invalidInput(let message):
            return message
        }
    }
}

class FirestoreService {
    static let shared = FirestoreService()

    /// Firestore offline persistence yalnızca bir kez, ilk işlemden önce
    /// yapılandırılmalı. Birden fazla FirestoreService örneği oluşturulabildiği
    /// için (ViewModel'ler kendi örneğini yaratıyor) tek seferlik static ile
    /// yarış durumu önlenir.
    private static let configureOnce: Void = {
        let firestore = Firestore.firestore()
        let settings = firestore.settings
        settings.cacheSettings = PersistentCacheSettings(
            sizeBytes: NSNumber(value: FirestoreCacheSizeUnlimited)
        )
        firestore.settings = settings
    }()

    private let db: Firestore = {
        _ = FirestoreService.configureOnce
        return Firestore.firestore()
    }()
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
                return Constants.Firestore.currentlyReadingCollection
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
    
    /// Kullanıcı profilini yükler. Temel bilgiler (ad, e-posta, foto) Firebase
    /// Auth oturumundan gelir; `users/{uid}` dokümanında profil alanları (bio,
    /// özel kullanıcı adı vb.) varsa onlar önceliklidir. Profil dokümanı hiç
    /// yoksa yalnızca Auth verisiyle profil döndürülür.
    func loadUserProfile(completion: @escaping (Result<UserProfile, Error>) -> Void) {
        guard let currentUser = auth.currentUser else {
            completion(.failure(NSError(domain: "Auth", code: -1, userInfo: [NSLocalizedDescriptionKey: "Kullanıcı oturumu yok"])))
            return
        }

        let uid = currentUser.uid
        let authName = currentUser.displayName ?? ""
        let authEmail = currentUser.email ?? ""
        let authPhotoURL = currentUser.photoURL?.absoluteString

        db.collection(Constants.Firestore.usersCollection).document(uid).getDocument { snapshot, error in
            if let error = error {
                completion(.failure(error))
                return
            }

            let data = snapshot?.data() ?? [:]

            let userName = (data["userName"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? authName
            let email = (data["email"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? authEmail
            let bio = data["bio"] as? String
            let profileImageURL = (data["profileImageURL"] as? String) ?? authPhotoURL
            let createdAt = (data["createdAt"] as? Timestamp)?.dateValue() ?? currentUser.metadata.creationDate ?? Date()
            let updatedAt = (data["updatedAt"] as? Timestamp)?.dateValue() ?? createdAt

            let profile = UserProfile(
                id: uid,
                userName: userName,
                email: email,
                bio: bio,
                profileImageURL: profileImageURL,
                createdAt: createdAt,
                updatedAt: updatedAt
            )
            completion(.success(profile))
        }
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
    
    /// Okuma günlüğüne giriş ekle.
    /// Çoklu-cihaz güvenliği için transaction kullanılır: sunucudaki güncel
    /// girişler okunur, yeni giriş eklenir ve `currentPage` her zaman girişlerin
    /// toplamından (tek kaynak) türetilir. Toplam sayfaya ulaşılırsa kitap aynı
    /// transaction içinde atomik olarak "Okundu" listesine taşınır.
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
        guard !book.firestoreId.isEmpty else {
            completion(.failure(FirestoreServiceError.invalidBook))
            return
        }
        guard pagesRead > 0 else {
            completion(.failure(FirestoreServiceError.invalidInput("Okunan sayfa sayısı 0'dan büyük olmalı.")))
            return
        }

        let readingRef = userDoc.collection(CollectionType.currentlyReading.name).document(book.firestoreId)
        let readRef = userDoc.collection(CollectionType.read.name).document(book.firestoreId)
        let now = Date()

        db.runTransaction({ [weak self] transaction, errorPointer -> Any? in
            guard let self = self else { return nil }

            let snapshot: DocumentSnapshot
            do {
                snapshot = try transaction.getDocument(readingRef)
            } catch let fetchError as NSError {
                errorPointer?.pointee = fetchError
                return nil
            }

            // Sunucudaki güncel girişler (başka cihazdan gelmiş olabilir) baz alınır
            let serverBook = snapshot.exists ? self.book(from: snapshot) : nil
            var entries = serverBook?.readingEntries ?? book.readingEntries ?? []
            entries.append(ReadingEntry(date: now, pagesRead: pagesRead, note: note))

            // Tek kaynak: currentPage = tüm girişlerin toplamı
            let newPage = entries.reduce(0) { $0 + $1.pagesRead }
            let startedDate = serverBook?.startedReadingDate ?? book.startedReadingDate ?? now

            var updatedBook = book.updatingReadingProgress(
                status: .reading,
                currentPage: newPage,
                startedReadingDate: startedDate,
                readingEntries: entries
            )

            if let total = book.pageCount, total > 0, newPage >= total {
                // Otomatik bitirme — aynı transaction'da atomik taşıma
                updatedBook.readingStatus = .read
                updatedBook.readDate = now
                updatedBook.currentPage = total
                transaction.setData(Self.bookData(from: updatedBook), forDocument: readRef, merge: true)
                transaction.deleteDocument(readingRef)
            } else {
                transaction.setData(Self.bookData(from: updatedBook), forDocument: readingRef, merge: true)
            }

            return updatedBook
        }) { object, error in
            if let error = error {
                completion(.failure(error))
                return
            }
            guard let updatedBook = object as? BookClass else {
                completion(.failure(FirestoreServiceError.invalidBook))
                return
            }
            completion(.success(updatedBook))
        }
    }

    /// Kitabı "Okundu" olarak işaretle ve okuma tarihini kaydet.
    /// Okundu'ya ekleme ve "şu an okunuyor"dan silme tek WriteBatch içinde
    /// atomik yapılır; silme hatası yutulmaz.
    func markAsRead(
        _ book: BookClass,
        readDate: Date,
        completion: @escaping (Result<Void, Error>) -> Void
    ) {
        guard let userDoc = userDocument() else {
            completion(.failure(NSError(domain: "Auth", code: -1, userInfo: [NSLocalizedDescriptionKey: "Kullanıcı oturumu yok"])))
            return
        }
        guard !book.firestoreId.isEmpty else {
            completion(.failure(FirestoreServiceError.invalidBook))
            return
        }

        var updatedBook = book
        updatedBook.readingStatus = .read
        updatedBook.readDate = readDate
        updatedBook.currentPage = book.pageCount ?? book.currentPage

        let batch = db.batch()
        let readRef = userDoc.collection(CollectionType.read.name).document(book.firestoreId)
        let readingRef = userDoc.collection(CollectionType.currentlyReading.name).document(book.firestoreId)
        batch.setData(Self.bookData(from: updatedBook), forDocument: readRef, merge: true)
        batch.deleteDocument(readingRef)

        batch.commit { error in
            if let error = error {
                completion(.failure(error))
            } else {
                completion(.success(()))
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
        
        var data = Self.bookData(from: book)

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
        guard !book.firestoreId.isEmpty else {
            completion(.failure(FirestoreServiceError.invalidBook))
            return
        }

        let data = Self.bookData(from: book)
        // merge:true — mevcut dokümandaki (ör. kullanıcı puanı/incelemesi) alanlar,
        // yeni payload'da yer almıyorsa korunur; tam üzerine yazma yapılmaz.
        userDoc.collection(collection.name).document(book.firestoreId).setData(data, merge: true) { error in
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
        guard !safeId.isEmpty else {
            completion(.failure(FirestoreServiceError.invalidBook))
            return
        }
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
    
    // Saf dönüşüm (instance/Firebase durumundan bağımsız): birim testlerinden
    // canlı Firestore olmadan çağrılabilsin diye `static`.
    static func bookData(from book: BookClass) -> [String: Any] {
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

        // Ek metadata alanları (book(from:) bunları okuyor; yazımı da eksiksiz olmalı)
        if let ratingsAverage = book.ratingsAverage {
            data["ratingsAverage"] = ratingsAverage
        }

        if let firstPublishYear = book.firstPublishYear {
            data["firstPublishYear"] = firstPublishYear
        }

        if let editionCount = book.editionCount {
            data["editionCount"] = editionCount
        }

        if let authorKey = book.authorKey {
            data["authorKey"] = authorKey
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
        Self.book(from: document.data() ?? [:], documentID: document.documentID)
    }

    // Saf ayrıştırma (instance/Firebase durumundan bağımsız): birim testlerinden
    // canlı Firestore olmadan çağrılabilsin diye `static` ve sözlük tabanlı.
    static func book(from data: [String: Any], documentID: String) -> BookClass? {
        let id = data["id"] as? String ?? data["firestoreId"] as? String ?? documentID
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
