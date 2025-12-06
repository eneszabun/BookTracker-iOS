import Foundation

class FirestoreService {
    static let shared = FirestoreService()
    
    func addBook(_ book: BookClass, completion: @escaping (Result<Void, Error>) -> Void) {
        completion(.success(()))
    }
    
    func loadBooks(completion: @escaping (Result<[BookClass], Error>) -> Void) {
        completion(.success([]))
    }
    
    func loadWantToReadBooks(completion: @escaping (Result<[BookClass], Error>) -> Void) {
        completion(.success([]))
    }
    
    func loadUserProfile(completion: @escaping (Result<UserProfile, Error>) -> Void) {
        let emptyProfile = UserProfile(id: "", userName: "", email: "", bio: nil, profileImageURL: nil, createdAt: Date(), updatedAt: Date())
        completion(.success(emptyProfile))
    }
    
    func getBooksCount(completion: @escaping (Int) -> Void) {
        completion(0)
    }
    
    func getWantToReadCount(completion: @escaping (Int) -> Void) {
        completion(0)
    }
}
