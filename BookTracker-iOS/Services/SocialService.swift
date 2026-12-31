import Foundation

enum SocialServiceError: LocalizedError {
    case usernameTaken
    case invalidUsername
    case requestRejected
    case libraryUnavailable

    var errorDescription: String? {
        switch self {
        case .usernameTaken:
            return "Bu kullanıcı adı alınmış. Başka bir ad dene."
        case .invalidUsername:
            return "Kullanıcı adı 3-20 karakter olmalı; harf, rakam ve alt çizgi kullanabilirsin."
        case .requestRejected:
            return "İstek gönderilemedi. Bu kişiye şu an istek gönderemiyorsun."
        case .libraryUnavailable:
            return "Bu kütüphaneyi görme iznin yok. Artık arkadaş olmayabilirsiniz."
        }
    }
}

/// Profil, arkadaşlık ve paylaşılan kütüphanelerin saklandığı katman
protocol SocialService: AnyObject {
    var currentUserId: String? { get }

    func observeProfile(onChange: @escaping (Result<UserProfile?, Error>) -> Void) -> LibraryObservation
    func observeFriendships(onChange: @escaping (Result<[Friendship], Error>) -> Void) -> LibraryObservation

    func saveProfile(username: String, displayName: String, photoURL: URL?, sharesLibrary: Bool, completion: @escaping (Result<Void, Error>) -> Void)
    func fetchProfile(of uid: String, completion: @escaping (Result<UserProfile?, Error>) -> Void)
    func findProfile(username: String, completion: @escaping (Result<UserProfile?, Error>) -> Void)

    func sendRequest(to uid: String, completion: @escaping (Result<Void, Error>) -> Void)
    func accept(_ friendship: Friendship, completion: @escaping (Result<Void, Error>) -> Void)
    /// İsteği reddeder/geri alır, arkadaşlığı bitirir ya da engeli kaldırır
    func remove(_ friendship: Friendship, completion: @escaping (Result<Void, Error>) -> Void)
    func block(_ friendship: Friendship, completion: @escaping (Result<Void, Error>) -> Void)

    func publish(_ library: SharedLibrary, completion: @escaping (Result<Void, Error>) -> Void)
    /// Kullanıcı kütüphanesini paylaşmıyorsa nil
    func fetchLibrary(of uid: String, completion: @escaping (Result<SharedLibrary?, Error>) -> Void)

    func deleteAllSocialData(completion: @escaping (Result<Void, Error>) -> Void)
}
