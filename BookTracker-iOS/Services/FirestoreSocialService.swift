import FirebaseAuth
import FirebaseFirestore
import Foundation

/// Erişim kuralları `firestore.rules` içindedir; alan adları orayla aynı kalmalı
final class FirestoreSocialService: SocialService {
    private let db = FirestoreService.configuredFirestore

    var currentUserId: String? { Auth.auth().currentUser?.uid }

    private var profiles: CollectionReference { db.collection(Constants.Firestore.profilesCollection) }
    private var usernames: CollectionReference { db.collection(Constants.Firestore.usernamesCollection) }
    private var friendships: CollectionReference { db.collection(Constants.Firestore.friendshipsCollection) }
    private var sharedLibraries: CollectionReference { db.collection(Constants.Firestore.sharedLibrariesCollection) }

    private var reports: CollectionReference { db.collection(Constants.Firestore.reportsCollection) }
    private var buddyReads: CollectionReference { db.collection(Constants.Firestore.buddyReadsCollection) }

    private func parts(of uid: String) -> CollectionReference { sharedLibraries.document(uid).collection("parts") }

    /// Sunucudaki son hâl; yalnızca değişen parçalar yazılsın diye tutulur
    private var published: (uid: String, head: SharedLibrary, parts: [String: [SharedBook]])?

    // MARK: - Dinleme

    func observeProfile(onChange: @escaping (Result<UserProfile?, Error>) -> Void) -> LibraryObservation {
        guard let uid = currentUserId else {
            onChange(.failure(FirestoreService.missingSessionError))
            return LibraryObservation {}
        }
        let registration = profiles.document(uid).addSnapshotListener { snapshot, error in
            if let error {
                onChange(.failure(error))
                return
            }
            onChange(.success(snapshot?.data().flatMap { Self.profile(from: $0, uid: uid) }))
        }
        return LibraryObservation { registration.remove() }
    }

    func observeFriendships(onChange: @escaping (Result<[Friendship], Error>) -> Void) -> LibraryObservation {
        guard let uid = currentUserId else {
            onChange(.failure(FirestoreService.missingSessionError))
            return LibraryObservation {}
        }
        let registration = friendships.whereField("members", arrayContains: uid).addSnapshotListener { snapshot, error in
            if let error {
                onChange(.failure(error))
                return
            }
            onChange(.success((snapshot?.documents ?? []).compactMap { Self.friendship(from: $0.data()) }))
        }
        return LibraryObservation { registration.remove() }
    }

    // MARK: - Profil

    /// Kullanıcı adı, `usernames/{ad}` dokümanı aynı transaction'da alınarak benzersiz tutulur
    func saveProfile(username: String, displayName: String, photoURL: URL?, sharesLibrary: Bool, completion: @escaping (Result<Void, Error>) -> Void) {
        guard let uid = currentUserId else {
            completion(.failure(FirestoreService.missingSessionError))
            return
        }
        guard Username.isValid(username) else {
            completion(.failure(SocialServiceError.invalidUsername))
            return
        }
        guard Username.isAllowedName(username), Username.isAllowedName(displayName) else {
            completion(.failure(SocialServiceError.forbiddenName))
            return
        }

        let profileRef = profiles.document(uid)
        let usernameRef = usernames.document(username)
        let libraryRef = sharedLibraries.document(uid)
        let usernames = self.usernames
        var data: [String: Any] = ["username": username, "displayName": displayName, "sharesLibrary": sharesLibrary]
        if let photoURL = UserProfile.allowedPhotoURL(photoURL) { data["photoURL"] = photoURL.absoluteString }

        // Hata, Objective-C köprüsünden geçerken Swift türünü yitirdiği için ayrıca saklanır
        var isTaken = false
        db.runTransaction({ transaction, errorPointer -> Any? in
            do {
                let previous = try transaction.getDocument(profileRef).data()?["username"] as? String
                let owner = try transaction.getDocument(usernameRef).data()?["uid"] as? String
                isTaken = owner != nil && owner != uid
                if isTaken { throw SocialServiceError.usernameTaken }

                if owner == nil { transaction.setData(["uid": uid], forDocument: usernameRef) }
                transaction.setData(data, forDocument: profileRef)
                if let previous, previous != username {
                    transaction.deleteDocument(usernames.document(previous))
                }
                if !sharesLibrary { transaction.deleteDocument(libraryRef) }
            } catch {
                errorPointer?.pointee = error as NSError
            }
            return nil
        }) { [weak self] _, error in
            if isTaken {
                completion(.failure(SocialServiceError.usernameTaken))
            } else if error == nil, !sharesLibrary, let self {
                // Özet silindiği için parçalar zaten kapalıdır; temizlik başarısız olsa da kayıt geçerlidir
                self.published = nil
                self.deleteAll(in: self.parts(of: uid)) { _ in completion(.success(())) }
            } else {
                completion(FirestoreService.result(from: error))
            }
        }
    }

    func fetchProfile(of uid: String, completion: @escaping (Result<UserProfile?, Error>) -> Void) {
        profiles.document(uid).getDocument { snapshot, error in
            if let error {
                completion(.failure(error))
                return
            }
            completion(.success(snapshot?.data().flatMap { Self.profile(from: $0, uid: uid) }))
        }
    }

    func findProfile(username: String, completion: @escaping (Result<UserProfile?, Error>) -> Void) {
        guard Username.isValid(username) else {
            completion(.success(nil))
            return
        }
        usernames.document(username).getDocument(source: .server) { [weak self] snapshot, error in
            if let error {
                completion(.failure(error))
                return
            }
            guard let self, let uid = snapshot?.data()?["uid"] as? String else {
                completion(.success(nil))
                return
            }
            self.fetchProfile(of: uid, completion: completion)
        }
    }

    // MARK: - Arkadaşlık

    func sendRequest(to uid: String, completion: @escaping (Result<Void, Error>) -> Void) {
        guard let me = currentUserId else {
            completion(.failure(FirestoreService.missingSessionError))
            return
        }
        let friendship = Friendship(members: [me, uid], requestedBy: me, status: .pending)
        friendships.document(friendship.id).setData([
            "members": friendship.members,
            "requestedBy": me,
            "status": friendship.status.rawValue,
            "createdAt": FieldValue.serverTimestamp()
        ]) { completion(FirestoreService.result(from: $0)) }
    }

    func accept(_ friendship: Friendship, completion: @escaping (Result<Void, Error>) -> Void) {
        friendships.document(friendship.id).updateData(["status": Friendship.Status.accepted.rawValue]) {
            completion(FirestoreService.result(from: $0))
        }
    }

    func decline(_ friendship: Friendship, completion: @escaping (Result<Void, Error>) -> Void) {
        friendships.document(friendship.id).updateData([
            "status": Friendship.Status.declined.rawValue, "declinedAt": FieldValue.serverTimestamp()
        ]) { completion(FirestoreService.result(from: $0)) }
    }

    /// Kişi başına tek şikâyet tutulur; yinelenen şikâyet kurallarca reddedilir ve başarılı sayılır
    func report(_ uid: String, profile: UserProfile?, reason: Friendship.ReportReason, completion: @escaping (Result<Void, Error>) -> Void) {
        guard let me = currentUserId else {
            completion(.failure(FirestoreService.missingSessionError))
            return
        }
        reports.document("\(me)_\(uid)").setData([
            "reporter": me, "reported": uid, "reason": reason.rawValue,
            "username": profile?.username ?? "", "displayName": profile?.displayName ?? "",
            "createdAt": FieldValue.serverTimestamp()
        ]) { error in
            completion(error?.isPermissionDenied == true ? .success(()) : FirestoreService.result(from: error))
        }
    }

    func remove(_ friendship: Friendship, completion: @escaping (Result<Void, Error>) -> Void) {
        friendships.document(friendship.id).delete { completion(FirestoreService.result(from: $0)) }
    }

    func block(_ friendship: Friendship, completion: @escaping (Result<Void, Error>) -> Void) {
        guard let me = currentUserId else {
            completion(.failure(FirestoreService.missingSessionError))
            return
        }
        friendships.document(friendship.id).updateData(["status": Friendship.Status.blocked.rawValue, "blockedBy": me]) {
            completion(FirestoreService.result(from: $0))
        }
    }

    // MARK: - Paylaşılan kütüphane

    func publish(_ library: SharedLibrary, completion: @escaping (Result<Void, Error>) -> Void) {
        guard let uid = currentUserId else {
            completion(.failure(FirestoreService.missingSessionError))
            return
        }
        if let published, published.uid == uid {
            write(library, over: (published.head, published.parts), uid: uid, completion: completion)
            return
        }
        load(uid) { [weak self] result in
            // Eski hâl okunamazsa parçaların hepsi yeniden yazılır
            self?.write(library, over: (try? result.get()).flatMap { $0 }, uid: uid, completion: completion)
        }
    }

    private func write(
        _ library: SharedLibrary,
        over previous: (head: SharedLibrary, parts: [String: [SharedBook]])?,
        uid: String,
        completion: @escaping (Result<Void, Error>) -> Void
    ) {
        let (head, parts) = library.split()
        let batch = db.batch()
        do {
            batch.setData(try Firestore.Encoder().encode(head), forDocument: sharedLibraries.document(uid))
            for (id, books) in parts where previous?.parts[id] != books {
                batch.setData(["books": try books.map { try Firestore.Encoder().encode($0) }], forDocument: self.parts(of: uid).document(id))
            }
            for id in (previous?.parts ?? [:]).keys where parts[id] == nil {
                batch.deleteDocument(self.parts(of: uid).document(id))
            }
        } catch {
            completion(.failure(error))
            return
        }
        batch.commit { [weak self] error in
            self?.published = error == nil ? (uid, head, parts) : nil
            completion(FirestoreService.result(from: error))
        }
    }

    private func load(_ uid: String, completion: @escaping (Result<(head: SharedLibrary, parts: [String: [SharedBook]])?, Error>) -> Void) {
        sharedLibraries.document(uid).getDocument { [weak self] snapshot, error in
            if let error {
                completion(.failure(error))
                return
            }
            guard let self, let data = snapshot?.data() else {
                completion(.success(nil))
                return
            }
            self.parts(of: uid).getDocuments { snapshot, error in
                if let error {
                    completion(.failure(error))
                    return
                }
                completion(Result {
                    let parts = try (snapshot?.documents ?? []).map { document in
                        (document.documentID, try (document.data()["books"] as? [[String: Any]] ?? []).map {
                            try Firestore.Decoder().decode(SharedBook.self, from: $0)
                        })
                    }
                    return (try Firestore.Decoder().decode(SharedLibrary.self, from: data), Dictionary(parts, uniquingKeysWith: { $1 }))
                })
            }
        }
    }

    func fetchLibrary(of uid: String, completion: @escaping (Result<SharedLibrary?, Error>) -> Void) {
        load(uid) { completion($0.map { $0.map { $0.head.joined(with: $0.parts) } }) }
    }

    // MARK: - Birlikte okuma

    func observeBuddyReads(onChange: @escaping (Result<[BuddyRead], Error>) -> Void) -> LibraryObservation {
        guard let uid = currentUserId else {
            onChange(.failure(FirestoreService.missingSessionError))
            return LibraryObservation {}
        }
        let registration = buddyReads.whereField("members", arrayContains: uid).addSnapshotListener { snapshot, error in
            if let error {
                onChange(.failure(error))
                return
            }
            onChange(.success((snapshot?.documents ?? []).compactMap { Self.buddyRead(from: $0.data(), id: $0.documentID) }))
        }
        return LibraryObservation { registration.remove() }
    }

    func observeBuddyNotes(of read: BuddyRead, onChange: @escaping (Result<[BuddyRead.Note], Error>) -> Void) -> LibraryObservation {
        let registration = notes(of: read).addSnapshotListener { snapshot, error in
            if let error {
                onChange(.failure(error))
                return
            }
            onChange(.success((snapshot?.documents ?? []).compactMap { document in
                let data = document.data(with: .estimate)
                guard let author = data["author"] as? String, let text = data["text"] as? String, let percent = data["percent"] as? Int else { return nil }
                return BuddyRead.Note(
                    id: document.documentID, author: author, text: text, percent: percent,
                    date: (data["createdAt"] as? Timestamp)?.dateValue() ?? Date()
                )
            }))
        }
        return LibraryObservation { registration.remove() }
    }

    private func notes(of read: BuddyRead) -> CollectionReference { buddyReads.document(read.id).collection("notes") }

    func startBuddyRead(with uid: String, book: SharedBook, percent: Int, completion: @escaping (Result<Void, Error>) -> Void) {
        guard let me = currentUserId else {
            completion(.failure(FirestoreService.missingSessionError))
            return
        }
        do {
            buddyReads.addDocument(data: [
                "members": [me, uid].sorted(), "createdBy": me, "status": BuddyRead.Status.pending.rawValue,
                "book": try Firestore.Encoder().encode(book), "progress": [me: percent], "createdAt": FieldValue.serverTimestamp()
            ]) { completion(FirestoreService.result(from: $0)) }
        } catch {
            completion(.failure(error))
        }
    }

    func acceptBuddyRead(_ read: BuddyRead, percent: Int, completion: @escaping (Result<Void, Error>) -> Void) {
        updateBuddyRead(read, ["status": BuddyRead.Status.active.rawValue], percent: percent, completion: completion)
    }

    func updateBuddyProgress(_ read: BuddyRead, percent: Int, completion: @escaping (Result<Void, Error>) -> Void) {
        updateBuddyRead(read, [:], percent: percent, completion: completion)
    }

    private func updateBuddyRead(_ read: BuddyRead, _ fields: [String: Any], percent: Int, completion: @escaping (Result<Void, Error>) -> Void) {
        guard let me = currentUserId else {
            completion(.failure(FirestoreService.missingSessionError))
            return
        }
        buddyReads.document(read.id).updateData(fields.merging(["progress.\(me)": percent]) { $1 }) {
            completion(FirestoreService.result(from: $0))
        }
    }

    func addBuddyNote(_ text: String, percent: Int, to read: BuddyRead, completion: @escaping (Result<Void, Error>) -> Void) {
        guard let me = currentUserId else {
            completion(.failure(FirestoreService.missingSessionError))
            return
        }
        notes(of: read).addDocument(data: [
            "author": me, "text": text, "percent": percent, "createdAt": FieldValue.serverTimestamp()
        ]) { completion(FirestoreService.result(from: $0)) }
    }

    func endBuddyRead(_ read: BuddyRead, completion: @escaping (Result<Void, Error>) -> Void) {
        endBuddyRead(buddyReads.document(read.id), completion: completion)
    }

    /// Arkadaşlık bitmişse notlar listelenemez; bu durumda yalnızca kayıt silinir ve notlar erişilemez kalır
    private func endBuddyRead(_ reference: DocumentReference, completion: @escaping (Result<Void, Error>) -> Void) {
        deleteAll(in: reference.collection("notes")) { result in
            if case .failure(let error) = result, !error.isPermissionDenied {
                completion(.failure(error))
                return
            }
            reference.delete { completion(FirestoreService.result(from: $0)) }
        }
    }

    private func deleteAll(in collection: CollectionReference, completion: @escaping (Result<Void, Error>) -> Void) {
        collection.getDocuments(source: .server) { [weak self] snapshot, error in
            if let error {
                completion(.failure(error))
                return
            }
            self?.delete((snapshot?.documents ?? []).map(\.reference)[...], completion: completion)
        }
    }

    // MARK: - Hesap silme

    func deleteAllSocialData(completion: @escaping (Result<Void, Error>) -> Void) {
        guard let uid = currentUserId else {
            completion(.failure(FirestoreService.missingSessionError))
            return
        }
        published = nil
        // Notlar arkadaşlık sürerken listelenebildiği için birlikte okumalar arkadaşlıklardan önce silinir
        buddyReads.whereField("members", arrayContains: uid).getDocuments(source: .server) { [weak self] snapshot, error in
            if let error {
                completion(.failure(error))
                return
            }
            self?.endBuddyReads((snapshot?.documents ?? []).map(\.reference)[...]) { result in
                if case .failure = result {
                    completion(result)
                } else {
                    self?.deleteFriendships(of: uid, completion: completion)
                }
            }
        }
    }

    private func endBuddyReads(_ references: ArraySlice<DocumentReference>, completion: @escaping (Result<Void, Error>) -> Void) {
        guard let first = references.first else {
            completion(.success(()))
            return
        }
        endBuddyRead(first) { [weak self] result in
            if case .failure = result { completion(result) } else { self?.endBuddyReads(references.dropFirst(), completion: completion) }
        }
    }

    private func deleteFriendships(of uid: String, completion: @escaping (Result<Void, Error>) -> Void) {
        friendships.whereField("members", arrayContains: uid).getDocuments(source: .server) { [weak self] snapshot, error in
            guard let self else { return }
            if let error {
                completion(.failure(error))
                return
            }
            // Karşı tarafın koyduğu engeli ve reddettiği isteği yalnızca o kaldırabilir
            let removable = (snapshot?.documents ?? [])
                .filter { ($0.data()["blockedBy"] as? String ?? uid) == uid }
                .filter { $0.data()["status"] as? String != Friendship.Status.declined.rawValue || $0.data()["requestedBy"] as? String != uid }
                .map(\.reference)
            self.delete(removable[...]) { result in
                if case .failure(let error) = result {
                    completion(.failure(error))
                    return
                }
                self.deleteAll(in: self.parts(of: uid)) { result in
                    if case .failure = result {
                        completion(result)
                    } else {
                        self.deleteProfile(of: uid, completion: completion)
                    }
                }
            }
        }
    }

    private func delete(_ references: ArraySlice<DocumentReference>, completion: @escaping (Result<Void, Error>) -> Void) {
        guard !references.isEmpty else {
            completion(.success(()))
            return
        }
        // Güvenlik kuralları doküman okuduğundan toplu yazma sınırının çok altında kalınır
        let batch = db.batch()
        references.prefix(100).forEach { batch.deleteDocument($0) }
        batch.commit { error in
            if let error {
                completion(.failure(error))
            } else {
                self.delete(references.dropFirst(100), completion: completion)
            }
        }
    }

    private func deleteProfile(of uid: String, completion: @escaping (Result<Void, Error>) -> Void) {
        profiles.document(uid).getDocument(source: .server) { snapshot, error in
            if let error {
                completion(.failure(error))
                return
            }
            let batch = self.db.batch()
            batch.deleteDocument(self.sharedLibraries.document(uid))
            batch.deleteDocument(self.profiles.document(uid))
            if let username = snapshot?.data()?["username"] as? String {
                batch.deleteDocument(self.usernames.document(username))
            }
            batch.commit { completion(FirestoreService.result(from: $0)) }
        }
    }

    // MARK: - Dönüşüm

    private static func profile(from data: [String: Any], uid: String) -> UserProfile? {
        guard let username = data["username"] as? String else { return nil }
        return UserProfile(
            uid: uid,
            username: username,
            displayName: data["displayName"] as? String ?? username,
            photoURL: (data["photoURL"] as? String).flatMap { URL(string: $0) },
            sharesLibrary: data["sharesLibrary"] as? Bool ?? false
        )
    }

    private static func buddyRead(from data: [String: Any], id: String) -> BuddyRead? {
        guard let members = data["members"] as? [String], members.count == 2, let createdBy = data["createdBy"] as? String,
              let status = (data["status"] as? String).flatMap(BuddyRead.Status.init),
              let book = (data["book"] as? [String: Any]).flatMap({ try? Firestore.Decoder().decode(SharedBook.self, from: $0) }) else { return nil }
        return BuddyRead(id: id, members: members, createdBy: createdBy, status: status, book: book, progress: data["progress"] as? [String: Int] ?? [:])
    }

    private static func friendship(from data: [String: Any]) -> Friendship? {
        guard let members = data["members"] as? [String], members.count == 2,
              let requestedBy = data["requestedBy"] as? String,
              let status = (data["status"] as? String).flatMap(Friendship.Status.init) else { return nil }
        return Friendship(members: members, requestedBy: requestedBy, status: status, blockedBy: data["blockedBy"] as? String)
    }
}
