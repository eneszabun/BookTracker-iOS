import AuthenticationServices
import Foundation

/// Oturum açmış kullanıcının ekranda gösterilen bilgileri
struct UserAccount: Equatable {
    let uid: String
    let name: String
    let email: String
    let photoURL: URL?

    var firstName: String? {
        name.split(separator: " ").first.map(String.init)
    }
}

protocol AuthService: AnyObject {
    var currentAccount: UserAccount? { get }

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
