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

        let profileRef = profiles.document(uid)
        let usernameRef = usernames.document(username)
        let libraryRef = sharedLibraries.document(uid)
        let usernames = self.usernames
        var data: [String: Any] = ["username": username, "displayName": displayName, "sharesLibrary": sharesLibrary]
        if let photoURL { data["photoURL"] = photoURL.absoluteString }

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
        }) { _, error in
            if isTaken {
                completion(.failure(SocialServiceError.usernameTaken))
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
        do {
            let data = try Firestore.Encoder().encode(library)
            sharedLibraries.document(uid).setData(data) { completion(FirestoreService.result(from: $0)) }
        } catch {
            completion(.failure(error))
        }
    }

    func fetchLibrary(of uid: String, completion: @escaping (Result<SharedLibrary?, Error>) -> Void) {
        sharedLibraries.document(uid).getDocument { snapshot, error in
            if let error {
                completion(.failure(error))
                return
            }
            guard let data = snapshot?.data() else {
                completion(.success(nil))
                return
            }
            completion(Result { try Firestore.Decoder().decode(SharedLibrary.self, from: data) })
        }
    }

    // MARK: - Hesap silme

    func deleteAllSocialData(completion: @escaping (Result<Void, Error>) -> Void) {
        guard let uid = currentUserId else {
            completion(.failure(FirestoreService.missingSessionError))
            return
        }
        friendships.whereField("members", arrayContains: uid).getDocuments(source: .server) { [weak self] snapshot, error in
            guard let self else { return }
            if let error {
                completion(.failure(error))
                return
            }
            // Karşı tarafın koyduğu engeli yalnızca engelleyen kaldırabilir
            let removable = (snapshot?.documents ?? [])
                .filter { ($0.data()["blockedBy"] as? String ?? uid) == uid }
                .map(\.reference)
            self.delete(removable[...]) { result in
                if case .failure(let error) = result {
                    completion(.failure(error))
                    return
                }
                self.deleteProfile(of: uid, completion: completion)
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

    private static func friendship(from data: [String: Any]) -> Friendship? {
        guard let members = data["members"] as? [String], members.count == 2,
              let requestedBy = data["requestedBy"] as? String,
              let status = (data["status"] as? String).flatMap(Friendship.Status.init) else { return nil }
        return Friendship(members: members, requestedBy: requestedBy, status: status, blockedBy: data["blockedBy"] as? String)
    }
}
