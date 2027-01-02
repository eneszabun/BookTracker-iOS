import AuthenticationServices
import Foundation

/// Oturum açmış kullanıcının ekranda gösterilen bilgileri
struct UserAccount: Equatable {
    let uid: String
    let name: String
    let email: String
    let photoURL: URL?

    /// Hesap açmadan, yalnızca bu cihazda kullanım
    static let guest = UserAccount(uid: "guest", name: "", email: "", photoURL: nil)
    var isGuest: Bool { uid == Self.guest.uid }

    var firstName: String? {
        name.split(separator: " ").first.map(String.init)
    }
}

protocol AuthService: AnyObject {
    var currentAccount: UserAccount? { get }
    /// Oturum bu uygulamanın dışında da sona erebilir (hesap silme, parola değişikliği)
    var onSessionEnd: (() -> Void)? { get set }

    func signInWithGoogle(completion: @escaping (Result<Void, Error>) -> Void)
    /// "Apple ile Giriş" isteğine tek kullanımlık nonce ekler
    func prepareAppleRequest(_ request: ASAuthorizationAppleIDRequest)
    func signInWithApple(_ result: Result<ASAuthorization, Error>, completion: @escaping (Result<Void, Error>) -> Void)
    func signOut() throws
    /// Kullanıcıyı yeniden doğrular, `cleanup` ile verilerini siler, ardından hesabı kaldırır
    func deleteAccount(
        cleanup: @escaping (@escaping (Result<Void, Error>) -> Void) -> Void,
        completion: @escaping (Result<Void, Error>) -> Void
    )
}
