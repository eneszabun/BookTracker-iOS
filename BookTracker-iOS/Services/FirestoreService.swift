import Foundation
import FirebaseAuth
import FirebaseFirestore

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
    /// Firestore'un 500 işlemlik toplu yazma sınırının altı
    private static let batchLimit = 400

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

    /// Kitap birden çok listedeyse değişiklik hepsinde birlikte yapılır
    func update(_ bookId: String, in lists: [BookList], change: BookChange, completion: @escaping (Result<Void, Error>) -> Void) {
        let safeId = bookId.replacingOccurrences(of: "/", with: "_")
        let batch = db.batch()
        for list in lists {
            guard let ref = reference(for: safeId, in: list, completion: completion) else { return }
            batch.updateData(Self.fields(for: change, in: list), forDocument: ref)
        }
        batch.commit { completion(Self.result(from: $0)) }
    }

    func updateQueue(_ orders: [String: Double], completion: @escaping (Result<Void, Error>) -> Void) {
        writeQueue(orders.sorted { $0.value < $1.value }[...], completion: completion)
    }

    private func writeQueue(_ orders: ArraySlice<(key: String, value: Double)>, completion: @escaping (Result<Void, Error>) -> Void) {
        guard !orders.isEmpty else {
            completion(.success(()))
            return
        }
        let batch = db.batch()
        for (bookId, order) in orders.prefix(Self.batchLimit) {
            let safeId = bookId.replacingOccurrences(of: "/", with: "_")
            guard let ref = reference(for: safeId, in: .wantToRead, completion: completion) else { return }
            batch.updateData(["queueOrder": order], forDocument: ref)
        }
        batch.commit { error in
            if let error {
                completion(.failure(error))
            } else {
                self.writeQueue(orders.dropFirst(Self.batchLimit), completion: completion)
            }
        }
    }

    func importBooks(_ books: [ListedBook], completion: @escaping (Result<Void, Error>) -> Void) {
        write(books[...], completion: completion)
    }

    private func write(_ books: ArraySlice<ListedBook>, completion: @escaping (Result<Void, Error>) -> Void) {
        guard !books.isEmpty else {
            completion(.success(()))
            return
        }
        let batch = db.batch()
        for item in books.prefix(Self.batchLimit) {
            guard let ref = reference(for: item.book.firestoreId, in: item.list, completion: completion) else { return }
            batch.setData(Self.bookData(from: item.book), forDocument: ref, merge: true)
        }
        batch.commit { error in
            if let error {
                completion(.failure(error))
            } else {
                self.write(books.dropFirst(Self.batchLimit), completion: completion)
            }
        }
    }

    // MARK: - Hedefler

    func observeGoals(onChange: @escaping (Result<[Int: ReadingGoal], Error>) -> Void) -> LibraryObservation {
        guard let userDoc = userDocument() else {
            onChange(.failure(Self.missingSessionError))
            return LibraryObservation {}
        }
        let registration = userDoc.addSnapshotListener { snapshot, error in
            if let error {
                onChange(.failure(error))
                return
            }
            onChange(.success(Self.goals(from: snapshot?.data() ?? [:])))
        }
        return LibraryObservation { registration.remove() }
    }

    func saveGoal(_ goal: ReadingGoal, for year: Int, completion: @escaping (Result<Void, Error>) -> Void) {
        guard let userDoc = userDocument() else {
            completion(.failure(Self.missingSessionError))
            return
        }
        userDoc.setData(["goals": [String(year): ["kind": goal.kind.rawValue, "target": goal.target]]], merge: true) {
            completion(Self.result(from: $0))
        }
    }

    static func goals(from data: [String: Any]) -> [Int: ReadingGoal] {
        var goals: [Int: ReadingGoal] = [:]
        for (key, value) in data["goals"] as? [String: [String: Any]] ?? [:] {
            guard let year = Int(key), let target = value["target"] as? Int,
                  let kind = (value["kind"] as? String).flatMap(ReadingGoal.Kind.init) else { continue }
            goals[year] = ReadingGoal(kind: kind, target: target)
        }
        return goals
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

        userDoc.collection(list.collectionName).limit(to: Self.batchLimit).getDocuments(source: .server) { snapshot, error in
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

    // MARK: - Liste kuralları

    /// Bağlantı varken transaction kullanılır: sunucudaki güncel kayıt okunur, başka cihazın girişleri ezilmez.
    /// Bağlantı yokken aynı kural önbellekteki kayda uygulanır; Firestore yazmayı bağlanınca gönderir.
    func perform(_ operation: LibraryOperation, on book: BookClass, completion: @escaping (Result<BookPlacement, Error>) -> Void) {
        guard let userDoc = userDocument() else {
            completion(.failure(Self.missingSessionError))
            return
        }
        guard !book.firestoreId.isEmpty else {
            completion(.failure(LibraryError.invalidBook))
            return
        }
        let refs = BookList.allCases.map { ($0, userDoc.collection($0.collectionName).document(book.firestoreId)) }

        guard NetworkStatus.shared.isOnline else {
            performOffline(operation, refs: refs, completion: completion)
            return
        }

        // Hata, Objective-C köprüsünden geçerken Swift türünü yitirdiği için ayrıca saklanır
        var ruleError: LibraryError?
        db.runTransaction({ transaction, errorPointer -> Any? in
            do {
                var stored: LibraryOperation.Stored = [:]
                for (list, ref) in refs {
                    let snapshot = try transaction.getDocument(ref)
                    stored[list] = snapshot.data().flatMap { Self.book(from: $0, documentID: snapshot.documentID) }
                }
                let placement = try operation.run(stored)
                for (list, ref) in refs {
                    if list == placement.list {
                        transaction.setData(Self.bookData(from: placement.book), forDocument: ref)
                    } else if placement.removedFrom.contains(list) {
                        transaction.deleteDocument(ref)
                    }
                }
                return placement
            } catch {
                ruleError = error as? LibraryError
                errorPointer?.pointee = error as NSError
                return nil
            }
        }) { [weak self] object, error in
            if let ruleError {
                completion(.failure(ruleError))
            } else if let error, (error as NSError).code == FirestoreErrorCode.unavailable.rawValue {
                self?.performOffline(operation, refs: refs, completion: completion)
            } else if let error {
                completion(.failure(error))
            } else if let placement = object as? BookPlacement {
                completion(.success(placement))
            } else {
                completion(.failure(LibraryError.invalidBook))
            }
        }
    }

    private func performOffline(
        _ operation: LibraryOperation,
        refs: [(BookList, DocumentReference)],
        completion: @escaping (Result<BookPlacement, Error>) -> Void
    ) {
        var stored: LibraryOperation.Stored = [:]
        let group = DispatchGroup()
        for (list, ref) in refs {
            group.enter()
            // Önbellekte olmayan kayıt hata döner; listeler sürekli dinlendiği için bu, kaydın bulunmadığını gösterir
            ref.getDocument(source: .cache) { snapshot, _ in
                stored[list] = snapshot?.data().flatMap { Self.book(from: $0, documentID: ref.documentID) }
                group.leave()
            }
        }
        group.notify(queue: .main) { [db] in
            do {
                let placement = try operation.run(stored)
                let batch = db.batch()
                for (list, ref) in refs {
                    if list == placement.list {
                        if let previous = stored[list], let changes = Self.appendedEntryFields(from: previous, to: placement.book) {
                            batch.updateData(changes, forDocument: ref)
                        } else {
                            batch.setData(Self.bookData(from: placement.book), forDocument: ref)
                        }
                    } else if placement.removedFrom.contains(list) {
                        batch.deleteDocument(ref)
                    }
                }
                // Sunucu onayı bağlantı gelene dek dönmez; kayıt cihazda güvende olduğundan beklenmez
                batch.commit()
                completion(.success(placement))
            } catch {
                completion(.failure(error))
            }
        }
    }

    /// Yalnızca giriş eklendiyse günlüğün tamamı yerine ekleme yazılır; bu arada başka cihazda
    /// eklenen girişler bağlantı gelince silinmez
    private static func appendedEntryFields(from old: BookClass, to new: BookClass) -> [String: Any]? {
        let oldEntries = old.readingEntries ?? [], newEntries = new.readingEntries ?? []
        guard newEntries.count > oldEntries.count, Array(newEntries.prefix(oldEntries.count)) == oldEntries else { return nil }
        var fields: [String: Any] = [
            "readingEntries": FieldValue.arrayUnion(newEntries.dropFirst(oldEntries.count).map(entryData)),
            "currentPage": FieldValue.increment(Int64((new.currentPage ?? 0) - (old.currentPage ?? 0)))
        ]
        if let status = new.readingStatus { fields["readingStatus"] = status.rawValue }
        if let started = new.startedReadingDate { fields["startedReadingDate"] = Timestamp(date: started) }
        return fields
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
            completion(.failure(LibraryError.invalidBook))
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
            data["readingEntries"] = entries.map(entryData)
        }
        if let startPage = book.startPage { data["startPage"] = startPage }
        if let past = book.pastReadings, !past.isEmpty {
            data["pastReadings"] = past.map(pastReadingData)
        }
        if let unit = book.unit { data["unit"] = unit.rawValue }
        if let minutes = book.durationMinutes { data["durationMinutes"] = minutes }
        if let added = book.addedDate { data["addedDate"] = Timestamp(date: added) }
        if let tags = book.tags, !tags.isEmpty { data["tags"] = tags }
        if let isHidden = book.isHidden { data["isHidden"] = isHidden }
        if let order = book.queueOrder { data["queueOrder"] = order }

        return data
    }
    
    private static func entryData(from entry: ReadingEntry) -> [String: Any] {
        var data: [String: Any] = ["id": entry.id, "date": Timestamp(date: entry.date), "pagesRead": entry.pagesRead]
        if let note = entry.note { data["note"] = note }
        if let isQuote = entry.isQuote { data["isQuote"] = isQuote }
        if let unit = entry.unit { data["unit"] = unit.rawValue }
        return data
    }

    private static func pastReadingData(from reading: PastReading) -> [String: Any] {
        var data: [String: Any] = ["id": reading.id]
        if let started = reading.startedDate { data["startedDate"] = Timestamp(date: started) }
        if let finished = reading.finishedDate { data["finishedDate"] = Timestamp(date: finished) }
        if let amount = reading.amount { data["amount"] = amount }
        if let unit = reading.unit { data["unit"] = unit.rawValue }
        if let rating = reading.rating { data["rating"] = rating }
        return data
    }

    static func fields(for change: BookChange, in list: BookList) -> [String: Any] {
        func orDelete(_ value: Any?) -> Any { value ?? FieldValue.delete() }
        switch change {
        case .pageCount(let count):
            // Bitmiş kitabın ilerlemesi her zaman kitabın sonudur
            return list == .read ? ["pageCount": count, "currentPage": count] : ["pageCount": count]
        case .duration(let minutes): return ["durationMinutes": minutes]
        case .unit(let unit): return ["unit": unit.rawValue]
        case .cover(let links): return ["imageLinks": imageLinksData(from: links)]
        case .tags(let tags): return ["tags": orDelete(tags.isEmpty ? nil : tags)]
        case .hidden(let isHidden): return ["isHidden": isHidden]
        case .queueOrder(let order): return ["queueOrder": order]
        case .dates(let started, let finished):
            return [
                "startedReadingDate": orDelete(started.map(Timestamp.init(date:))),
                "readDate": orDelete(finished.map(Timestamp.init(date:)))
            ]
        case .details(let title, let authors, let publisher, let isbn, let pageCount):
            var data: [String: Any] = [
                "title": title, "authors": authors, "publisher": orDelete(publisher), "isbn": orDelete(isbn)
            ]
            if let pageCount { data.merge(fields(for: .pageCount(pageCount), in: list)) { $1 } }
            return data
        }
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
        for key in ["currentPage", "readDate", "startedReadingDate", "readingEntries", "startPage", "pastReadings", "userRating", "userReview"] {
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
                return ReadingEntry(
                    id: id, date: timestamp.dateValue(), pagesRead: pagesRead, note: note,
                    isQuote: dict["isQuote"] as? Bool, unit: (dict["unit"] as? String).flatMap(ReadingUnit.init)
                )
            }
        }
        
        let pastReadings = (data["pastReadings"] as? [[String: Any]])?.compactMap { dict -> PastReading? in
            guard let id = dict["id"] as? String else { return nil }
            return PastReading(
                id: id,
                startedDate: (dict["startedDate"] as? Timestamp)?.dateValue(),
                finishedDate: (dict["finishedDate"] as? Timestamp)?.dateValue(),
                amount: dict["amount"] as? Int,
                unit: (dict["unit"] as? String).flatMap(ReadingUnit.init),
                rating: dict["rating"] as? Int
            )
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
            readingEntries: readingEntries,
            startPage: data["startPage"] as? Int,
            pastReadings: pastReadings,
            unit: (data["unit"] as? String).flatMap(ReadingUnit.init),
            durationMinutes: data["durationMinutes"] as? Int,
            addedDate: (data["addedDate"] as? Timestamp)?.dateValue(),
            tags: data["tags"] as? [String],
            isHidden: data["isHidden"] as? Bool,
            queueOrder: data["queueOrder"] as? Double
        )
    }
}
