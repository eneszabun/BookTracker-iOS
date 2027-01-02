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

final class FirestoreService: LibraryService {
    /// Firestore ayarları yalnızca bir kez, ilk işlemden önce yapılandırılmalı
    static let configuredFirestore: Firestore = {
        let firestore = Firestore.firestore()
        let settings = firestore.settings
        #if DEBUG
        if let host = ProcessInfo.processInfo.environment["FIRESTORE_EMULATOR_HOST"] {
            settings.host = host
            settings.isSSLEnabled = false
            settings.cacheSettings = MemoryCacheSettings()
            firestore.settings = settings
            return firestore
        }
        #endif
        settings.cacheSettings = PersistentCacheSettings(
            sizeBytes: NSNumber(value: FirestoreCacheSizeUnlimited)
        )
        firestore.settings = settings
        return firestore
    }()

    private let db = FirestoreService.configuredFirestore

    // MARK: - Dinleme

    func observe(
        _ list: BookList,
        onChange: @escaping (Result<[BookClass], Error>) -> Void
    ) -> LibraryObservation {
        guard let userDoc = userDocument() else {
            onChange(.failure(Self.missingSessionError))
            return LibraryObservation {}
        }

        let registration = userDoc.collection(list.collectionName).addSnapshotListener { snapshot, error in
            if let error {
                onChange(.failure(error))
                return
            }
            let books = (snapshot?.documents ?? []).compactMap {
                Self.book(from: $0.data(), documentID: $0.documentID)
            }
            onChange(.success(books))
        }
        return LibraryObservation { registration.remove() }
    }

    // MARK: - Liste işlemleri

    func add(_ book: BookClass, to list: BookList, completion: @escaping (Result<Void, Error>) -> Void) {
        guard let ref = reference(for: book.firestoreId, in: list, completion: completion) else { return }
        // merge:true — mevcut dokümandaki alanlar yeni payload'da yoksa korunur
        ref.setData(Self.bookData(from: book), merge: true) { completion(Self.result(from: $0)) }
    }

    func remove(_ bookId: String, from list: BookList, completion: @escaping (Result<Void, Error>) -> Void) {
        let safeId = bookId.replacingOccurrences(of: "/", with: "_")
        guard let ref = reference(for: safeId, in: list, completion: completion) else { return }
        ref.delete { completion(Self.result(from: $0)) }
    }

    /// Kaynak API sayfa sayısını vermediğinde kullanıcının girdiği değeri kaydeder
    func updatePageCount(for bookId: String, pageCount: Int, completion: @escaping (Result<Void, Error>) -> Void) {
        guard pageCount > 0 else {
            completion(.failure(FirestoreServiceError.invalidInput("Sayfa sayısı 0'dan büyük olmalı.")))
            return
        }
        let safeId = bookId.replacingOccurrences(of: "/", with: "_")
        guard let ref = reference(for: safeId, in: .currentlyReading, completion: completion) else { return }
        ref.updateData(["pageCount": pageCount]) { completion(Self.result(from: $0)) }
    }

    /// Kitap birden çok listedeyse kapağı hepsinde birlikte değişir
    func updateCover(for bookId: String, in lists: [BookList], imageLinks: ImageLinks, completion: @escaping (Result<Void, Error>) -> Void) {
        let safeId = bookId.replacingOccurrences(of: "/", with: "_")
        let batch = db.batch()
        for list in lists {
            guard let ref = reference(for: safeId, in: list, completion: completion) else { return }
            batch.updateData(["imageLinks": Self.imageLinksData(from: imageLinks)], forDocument: ref)
        }
        batch.commit { completion(Self.result(from: $0)) }
    }

    /// Hesap silinmeden önce kullanıcının tüm kitap kayıtlarını siler
    func deleteAllUserData(completion: @escaping (Result<Void, Error>) -> Void) {
        guard let userDoc = userDocument() else {
            completion(.failure(Self.missingSessionError))
            return
        }
        deleteDocuments(in: BookList.allCases[...], of: userDoc, completion: completion)
    }

    /// Koleksiyonları sırayla, Firestore'un 500 işlemlik toplu yazma sınırının altında parçalarla boşaltır
    private func deleteDocuments(
        in lists: ArraySlice<BookList>,
        of userDoc: DocumentReference,
        completion: @escaping (Result<Void, Error>) -> Void
    ) {
        guard let list = lists.first else {
            userDoc.delete { completion(Self.result(from: $0)) }
            return
        }

        userDoc.collection(list.collectionName).limit(to: 400).getDocuments(source: .server) { snapshot, error in
            if let error {
                completion(.failure(error))
                return
            }
            let documents = snapshot?.documents ?? []
            guard !documents.isEmpty else {
                self.deleteDocuments(in: lists.dropFirst(), of: userDoc, completion: completion)
                return
            }

            let batch = self.db.batch()
            documents.forEach { batch.deleteDocument($0.reference) }
            batch.commit { error in
                if let error {
                    completion(.failure(error))
                } else {
                    self.deleteDocuments(in: lists, of: userDoc, completion: completion)
                }
            }
        }
    }

    // MARK: - Okuma

    /// Kitabı "Şu an okunuyor"a ekler ve "Okunacak"tan çıkarır. Kitap zaten
    /// okunuyorsa sunucudaki ilerleme korunur; her durumda güncel kayıt döner.
    func startReading(_ book: BookClass, completion: @escaping (Result<BookClass, Error>) -> Void) {
        runBookTransaction(for: book, completion: completion) { transaction, refs in
            let existing = try Self.storedBook(at: refs.reading, in: transaction)
            transaction.deleteDocument(refs.wantToRead)
            if let existing { return existing }

            let started = book.startingReading(at: Date())
            transaction.setData(Self.bookData(from: started), forDocument: refs.reading)
            return started
        }
    }
    
    /// Hatalı girilmiş bir okuma kaydını siler
    func removeReadingEntry(
        _ entryId: String,
        from book: BookClass,
        completion: @escaping (Result<BookClass, Error>) -> Void
    ) {
        runBookTransaction(for: book, completion: completion) { transaction, refs in
            guard let stored = try Self.storedBook(at: refs.reading, in: transaction) else {
                throw FirestoreServiceError.invalidInput("Bu kitap artık okunuyor listesinde değil.")
            }
            let updated = stored.removingReadingEntry(id: entryId)
            // Boşalan günlük `bookData`da yer almadığı için merge yerine tam yazım yapılır
            transaction.setData(Self.bookData(from: updated), forDocument: refs.reading)
            return updated
        }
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
        guard pagesRead > 0 else {
            completion(.failure(FirestoreServiceError.invalidInput("Okunan sayfa sayısı 0'dan büyük olmalı.")))
            return
        }

        let now = Date()
        // Transaction çakışmada yeniden çalışabilir; giriş id'si sabit kalmalı
        let entry = ReadingEntry(date: now, pagesRead: pagesRead, note: note)

        runBookTransaction(for: book, completion: completion) { transaction, refs in
            // Sunucudaki güncel kayıt (başka cihazdan gelmiş olabilir) baz alınır
            let base = try Self.storedBook(at: refs.reading, in: transaction) ?? book
            let updatedBook = base
                .updatingReadingProgress(status: .reading, startedReadingDate: base.startedReadingDate ?? now)
                .addingReadingEntry(entry)

            if let total = updatedBook.pageCount, total > 0, (updatedBook.currentPage ?? 0) >= total {
                return try Self.moveToRead(updatedBook, readDate: now, refs: refs, transaction: transaction)
            }

            transaction.setData(Self.bookData(from: updatedBook), forDocument: refs.reading, merge: true)
            return updatedBook
        }
    }

    /// Kitabı "Okundu" olarak işaretle ve okuma tarihini kaydet.
    /// Okuma günlüğü çağıranın elindeki kopyadan değil sunucudaki kayıttan alınır;
    /// ekrandaki kopya eskiyse yeni girişler kaybolmaz.
    func markAsRead(
        _ book: BookClass,
        readDate: Date,
        completion: @escaping (Result<BookClass, Error>) -> Void
    ) {
        runBookTransaction(for: book, completion: completion) { transaction, refs in
            let base = try Self.storedBook(at: refs.reading, in: transaction) ?? book
            return try Self.moveToRead(base, readDate: readDate, refs: refs, transaction: transaction)
        }
    }
    
    /// Yalnızca puan/yorum yazar; okuma ilerlemesine dokunmaz.
    func updateReadMeta(
        for book: BookClass,
        rating: Int?,
        updateRating: Bool,
        review: String?,
        updateReview: Bool,
        completion: @escaping (Result<Void, Error>) -> Void
    ) {
        guard let ref = reference(for: book.firestoreId, in: .read, completion: completion) else { return }
        let data = Self.readMetaData(
            for: book,
            rating: rating,
            updateRating: updateRating,
            review: review,
            updateReview: updateReview
        )
        ref.setData(data, merge: true) { completion(Self.result(from: $0)) }
    }
    
    // MARK: - Private helpers

    private struct BookRefs {
        let read: DocumentReference
        let wantToRead: DocumentReference
        let reading: DocumentReference
    }

    /// Bir kitabın üç listedeki dokümanları üzerinde atomik işlem yürütür
    private func runBookTransaction(
        for book: BookClass,
        completion: @escaping (Result<BookClass, Error>) -> Void,
        body: @escaping (Transaction, BookRefs) throws -> BookClass
    ) {
        guard let userDoc = userDocument() else {
            completion(.failure(Self.missingSessionError))
            return
        }
        guard !book.firestoreId.isEmpty else {
            completion(.failure(FirestoreServiceError.invalidBook))
            return
        }

        let refs = BookRefs(
            read: userDoc.collection(BookList.read.collectionName).document(book.firestoreId),
            wantToRead: userDoc.collection(BookList.wantToRead.collectionName).document(book.firestoreId),
            reading: userDoc.collection(BookList.currentlyReading.collectionName).document(book.firestoreId)
        )

        db.runTransaction({ transaction, errorPointer -> Any? in
            do {
                return try body(transaction, refs)
            } catch {
                errorPointer?.pointee = error as NSError
                return nil
            }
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

    private static func storedBook(at ref: DocumentReference, in transaction: Transaction) throws -> BookClass? {
        let snapshot = try transaction.getDocument(ref)
        guard snapshot.exists, let data = snapshot.data() else { return nil }
        return book(from: data, documentID: snapshot.documentID)
    }

    /// Kitabı "Okundu"ya taşır, diğer iki listeden siler. Firestore transaction'ında
    /// okumalar yazmalardan önce gelmeli; bu yüzden çağırmadan önce yazma yapılmamalı.
    private static func moveToRead(
        _ book: BookClass,
        readDate: Date,
        refs: BookRefs,
        transaction: Transaction
    ) throws -> BookClass {
        let previousRead = try storedBook(at: refs.read, in: transaction)
        let finished = book.finishingReading(at: readDate, previousRead: previousRead)
        transaction.setData(bookData(from: finished), forDocument: refs.read, merge: true)
        transaction.deleteDocument(refs.reading)
        transaction.deleteDocument(refs.wantToRead)
        return finished
    }

    static let missingSessionError = NSError(
        domain: "Auth",
        code: -1,
        userInfo: [NSLocalizedDescriptionKey: "Kullanıcı oturumu yok"]
    )

    static func result(from error: Error?) -> Result<Void, Error> {
        if let error { return .failure(error) }
        return .success(())
    }

    private func userDocument() -> DocumentReference? {
        guard let uid = Auth.auth().currentUser?.uid else { return nil }
        return db.collection(Constants.Firestore.usersCollection).document(uid)
    }

    /// Yazma öncesi oturum ve kimlik denetimi; geçersizse hatayı bildirip nil döner
    private func reference(
        for documentId: String,
        in list: BookList,
        completion: (Result<Void, Error>) -> Void
    ) -> DocumentReference? {
        guard let userDoc = userDocument() else {
            completion(.failure(Self.missingSessionError))
            return nil
        }
        guard !documentId.isEmpty else {
            completion(.failure(FirestoreServiceError.invalidBook))
            return nil
        }
        return userDoc.collection(list.collectionName).document(documentId)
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
            data["imageLinks"] = imageLinksData(from: links)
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

        if let workKey = book.openLibraryWorkKey {
            data["openLibraryWorkKey"] = workKey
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
    
    private static func imageLinksData(from links: ImageLinks) -> [String: String] {
        var data: [String: String] = [:]
        if let small = links.smallThumbnail { data["smallThumbnail"] = small }
        if let thumb = links.thumbnail { data["thumbnail"] = thumb }
        return data
    }

    /// Puan/yorum güncellemesinin payload'ı. `book` ekranda açık kalmış eski bir kopya
    /// olabileceği için ilerleme alanları bilerek dışarıda bırakılır.
    static func readMetaData(
        for book: BookClass,
        rating: Int?,
        updateRating: Bool,
        review: String?,
        updateReview: Bool
    ) -> [String: Any] {
        var data = bookData(from: book)
        for key in ["currentPage", "readDate", "startedReadingDate", "readingEntries", "userRating", "userReview"] {
            data.removeValue(forKey: key)
        }
        data["readingStatus"] = ReadingStatus.read.rawValue

        if updateRating {
            if let rating {
                data["userRating"] = rating
            } else {
                data["userRating"] = FieldValue.delete()
            }
        }

        if updateReview {
            let trimmed = review?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            if trimmed.isEmpty {
                data["userReview"] = FieldValue.delete()
            } else {
                data["userReview"] = trimmed
            }
        }

        return data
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
        let openLibraryWorkKey = data["openLibraryWorkKey"] as? String
        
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
            openLibraryWorkKey: openLibraryWorkKey,
            readingStatus: readingStatus,
            currentPage: currentPage,
            readDate: readDate,
            startedReadingDate: startedReadingDate,
            readingEntries: readingEntries
        )
    }
}
