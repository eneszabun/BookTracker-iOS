import Foundation

enum SocialServiceError: LocalizedError {
    case usernameTaken
    case invalidUsername
    case forbiddenName
    case requestRejected
    case libraryUnavailable

    var errorDescription: String? {
        switch self {
        case .usernameTaken:
            return "Bu kullanıcı adı alınmış. Başka bir ad dene."
        case .invalidUsername:
            return "Kullanıcı adı 3-20 karakter olmalı; harf, rakam ve alt çizgi kullanabilirsin."
        case .forbiddenName:
            return "Bu ad kullanılamıyor. Uygulama yetkilisi izlenimi veren ya da hakaret içeren adları seçme."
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
    /// Reddedilen kişi 30 gün yeni istek gönderemez
    func decline(_ friendship: Friendship, completion: @escaping (Result<Void, Error>) -> Void)
    /// Gönderilen isteği geri alır, arkadaşlığı bitirir ya da engeli kaldırır
    func remove(_ friendship: Friendship, completion: @escaping (Result<Void, Error>) -> Void)
    func block(_ friendship: Friendship, completion: @escaping (Result<Void, Error>) -> Void)

    func report(_ uid: String, profile: UserProfile?, reason: Friendship.ReportReason, completion: @escaping (Result<Void, Error>) -> Void)

    func publish(_ library: SharedLibrary, completion: @escaping (Result<Void, Error>) -> Void)
    /// Kullanıcı kütüphanesini paylaşmıyorsa nil
    func fetchLibrary(of uid: String, completion: @escaping (Result<SharedLibrary?, Error>) -> Void)

    func observeBuddyReads(onChange: @escaping (Result<[BuddyRead], Error>) -> Void) -> LibraryObservation
    func observeBuddyNotes(of read: BuddyRead, onChange: @escaping (Result<[BuddyRead.Note], Error>) -> Void) -> LibraryObservation
    func startBuddyRead(with uid: String, book: SharedBook, percent: Int, completion: @escaping (Result<Void, Error>) -> Void)
    func acceptBuddyRead(_ read: BuddyRead, percent: Int, completion: @escaping (Result<Void, Error>) -> Void)
    func updateBuddyProgress(_ read: BuddyRead, percent: Int, completion: @escaping (Result<Void, Error>) -> Void)
    func addBuddyNote(_ text: String, percent: Int, to read: BuddyRead, completion: @escaping (Result<Void, Error>) -> Void)
    /// Daveti reddeder ya da birlikte okumayı notlarıyla birlikte siler
    func endBuddyRead(_ read: BuddyRead, completion: @escaping (Result<Void, Error>) -> Void)

    func deleteAllSocialData(completion: @escaping (Result<Void, Error>) -> Void)
}
