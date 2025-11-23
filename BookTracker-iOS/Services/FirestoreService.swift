import Foundation
import FirebaseFirestore

class FirestoreService {
    private let db = Firestore.firestore()
    
    func addBook(_ book: BookClass, completion: @escaping (Result<Void, Error>) -> Void) {
        guard let userId = FirebaseAuthService.shared.getCurrentUser()?.uid else {
            completion(.failure(NSError(domain: "Auth", code: -1, userInfo: nil)))
            return
        }
        
        do {
            let data = try Firestore.Encoder().encode(book)
            db.collection("users").document(userId).collection("books").document(book.id).setData(data) { error in
                if let error = error {
                    completion(.failure(error))
                } else {
                    completion(.success(()))
                }
            }
        } catch {
            completion(.failure(error))
        }
    }
    
    func loadBooks(completion: @escaping (Result<[BookClass], Error>) -> Void) {
        guard let userId = FirebaseAuthService.shared.getCurrentUser()?.uid else {
            completion(.failure(NSError(domain: "Auth", code: -1, userInfo: nil)))
            return
        }
        
        db.collection("users").document(userId).collection("books").getDocuments { snapshot, error in
            if let error = error {
                completion(.failure(error))
                return
            }
            
            guard let documents = snapshot?.documents else {
                completion(.success([]))
                return
            }
            
            let books: [BookClass] = documents.compactMap { doc in
                try? doc.data(as: BookClass.self)
            }
            completion(.success(books))
        }
    }
    
    func loadWantToReadBooks(completion: @escaping (Result<[BookClass], Error>) -> Void) {
        guard let userId = FirebaseAuthService.shared.getCurrentUser()?.uid else {
            completion(.failure(NSError(domain: "Auth", code: -1, userInfo: nil)))
            return
        }
        
        db.collection("users").document(userId).collection("wantToRead").getDocuments { snapshot, error in
            if let error = error {
                completion(.failure(error))
                return
            }
            
            guard let documents = snapshot?.documents else {
                completion(.success([]))
                return
            }
            
            let books: [BookClass] = documents.compactMap { doc in
                try? doc.data(as: BookClass.self)
            }
            completion(.success(books))
        }
    }
    
    func loadUserProfile(completion: @escaping (Result<UserProfile, Error>) -> Void) {
        guard let userId = FirebaseAuthService.shared.getCurrentUser()?.uid else {
            completion(.failure(NSError(domain: "Auth", code: -1, userInfo: nil)))
            return
        }
        
        db.collection("users").document(userId).getDocument { document, error in
            if let error = error {
                completion(.failure(error))
                return
            }
            
            guard let document = document, document.exists else {
                completion(.failure(NSError(domain: "Firestore", code: -1, userInfo: nil)))
                return
            }
            
            do {
                let profile = try document.data(as: UserProfile.self)
                completion(.success(profile))
            } catch {
                completion(.failure(error))
            }
        }
    }
    
    func getBooksCount(completion: @escaping (Int) -> Void) {
        guard let userId = FirebaseAuthService.shared.getCurrentUser()?.uid else {
            completion(0)
            return
        }
        
        db.collection("users").document(userId).collection("books").getDocuments { snapshot, _ in
            completion(snapshot?.documents.count ?? 0)
        }
    }
    
    func getWantToReadCount(completion: @escaping (Int) -> Void) {
        guard let userId = FirebaseAuthService.shared.getCurrentUser()?.uid else {
            completion(0)
            return
        }
        
        db.collection("users").document(userId).collection("wantToRead").getDocuments { snapshot, _ in
            completion(snapshot?.documents.count ?? 0)
        }
    }
}
