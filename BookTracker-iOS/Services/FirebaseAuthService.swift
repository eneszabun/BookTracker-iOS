import AuthenticationServices
import CryptoKit
import FirebaseAuth
import FirebaseCore
import Foundation
import GoogleSignIn
import UIKit

final class FirebaseAuthService: AuthService {
    private var currentNonce: String?
    private var appleReauthentication: AppleReauthentication?
    private var stateListener: AuthStateDidChangeListenerHandle?

    var onSessionEnd: (() -> Void)? {
        didSet {
            guard stateListener == nil else { return }
            stateListener = Auth.auth().addStateDidChangeListener { [weak self] _, user in
                if user == nil { self?.onSessionEnd?() }
            }
        }
    }

    var currentAccount: UserAccount? {
        guard let user = Auth.auth().currentUser else { return nil }
        return UserAccount(
            uid: user.uid,
            name: user.displayName ?? "",
            email: user.email ?? "",
            photoURL: user.photoURL
        )
    }

    // MARK: - Google

    func signInWithGoogle(completion: @escaping (Result<Void, Error>) -> Void) {
        googleCredential { result in
            switch result {
            case .success(let credential):
                Self.signIn(with: credential, completion: completion)
            case .failure(let error):
                completion(.failure(error))
            }
        }
    }

    private func googleCredential(completion: @escaping (Result<AuthCredential, Error>) -> Void) {
        guard let clientID = FirebaseApp.app()?.options.clientID else {
            completion(.failure(Self.error("Google girişi yapılandırılmamış.")))
            return
        }
        guard let presenter = Self.topViewController else {
            completion(.failure(Self.error("Giriş ekranı açılamadı. Tekrar dene.")))
            return
        }

        GIDSignIn.sharedInstance.configuration = GIDConfiguration(clientID: clientID)
        GIDSignIn.sharedInstance.signIn(withPresenting: presenter) { result, error in
            if let error {
                completion(.failure(error))
                return
            }
            guard let user = result?.user, let idToken = user.idToken?.tokenString else {
                completion(.failure(Self.error("Google hesap bilgisi alınamadı.")))
                return
            }
            completion(.success(GoogleAuthProvider.credential(
                withIDToken: idToken,
                accessToken: user.accessToken.tokenString
            )))
        }
    }

    // MARK: - Apple

    func prepareAppleRequest(_ request: ASAuthorizationAppleIDRequest) {
        guard let nonce = Self.randomNonce() else {
            currentNonce = nil
            return
        }
        currentNonce = nonce
        request.requestedScopes = [.fullName, .email]
        request.nonce = SHA256.hash(data: Data(nonce.utf8)).map { String(format: "%02x", $0) }.joined()
    }

    func signInWithApple(_ result: Result<ASAuthorization, Error>, completion: @escaping (Result<Void, Error>) -> Void) {
        do {
            let credential = try appleCredential(from: result.get())
            Self.signIn(with: credential, completion: completion)
        } catch {
            completion(.failure(error))
        }
    }

    private func appleCredential(from authorization: ASAuthorization) throws -> AuthCredential {
        guard let appleID = authorization.credential as? ASAuthorizationAppleIDCredential,
              let nonce = currentNonce,
              let tokenData = appleID.identityToken,
              let token = String(data: tokenData, encoding: .utf8) else {
            throw Self.error("Apple giriş bilgileri doğrulanamadı. Tekrar dene.")
        }
        currentNonce = nil
        return OAuthProvider.appleCredential(withIDToken: token, rawNonce: nonce, fullName: appleID.fullName)
    }

    private static func randomNonce() -> String? {
        var bytes = [UInt8](repeating: 0, count: 32)
        guard SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes) == errSecSuccess else { return nil }
        return bytes.map { String(format: "%02x", $0) }.joined()
    }

    // MARK: - Oturum

    private static func signIn(with credential: AuthCredential, completion: @escaping (Result<Void, Error>) -> Void) {
        Auth.auth().signIn(with: credential) { _, error in
            if let error {
                completion(.failure(error))
            } else {
                completion(.success(()))
            }
        }
    }

    func signOut() throws {
        try Auth.auth().signOut()
        GIDSignIn.sharedInstance.signOut()
    }

    // MARK: - Hesap silme

    func deleteAccount(
        cleanup: @escaping (@escaping (Result<Void, Error>) -> Void) -> Void,
        completion: @escaping (Result<Void, Error>) -> Void
    ) {
        guard let user = Auth.auth().currentUser else {
            completion(.failure(Self.error("Kullanıcı oturumu yok")))
            return
        }

        // Firebase eski oturumlarda silmeyi reddeder. Veriler silindikten sonra hesabın
        // ortada kalmaması için doğrulama en başta yapılır.
        reauthenticate(user) { result in
            if case .failure(let error) = result {
                completion(.failure(error))
                return
            }
            cleanup { result in
                if case .failure(let error) = result {
                    completion(.failure(error))
                    return
                }
                user.delete { error in
                    if let error {
                        completion(.failure(error))
                        return
                    }
                    GIDSignIn.sharedInstance.signOut()
                    completion(.success(()))
                }
            }
        }
    }

    private func reauthenticate(_ user: User, completion: @escaping (Result<Void, Error>) -> Void) {
        let finish: (Result<AuthCredential, Error>, String?) -> Void = { result, appleAuthorizationCode in
            switch result {
            case .failure(let error):
                completion(.failure(error))
            case .success(let credential):
                user.reauthenticate(with: credential) { _, error in
                    if let error {
                        completion(.failure(error))
                        return
                    }
                    guard let appleAuthorizationCode else {
                        completion(.success(()))
                        return
                    }
                    // Apple, hesap silinirken uygulamaya verilen iznin de kaldırılmasını ister. Firebase'de
                    // Apple anahtarı tanımlı değilse bu başarısız olur; kullanıcının verisini silmesini engellemez.
                    Auth.auth().revokeToken(withAuthorizationCode: appleAuthorizationCode) { _ in
                        completion(.success(()))
                    }
                }
            }
        }

        if user.providerData.contains(where: { $0.providerID == "apple.com" }) {
            let request = ASAuthorizationAppleIDProvider().createRequest()
            prepareAppleRequest(request)
            let reauthentication = AppleReauthentication { [weak self] result in
                guard let self else { return }
                self.appleReauthentication = nil
                do {
                    let authorization = try result.get()
                    let code = (authorization.credential as? ASAuthorizationAppleIDCredential)?.authorizationCode
                    finish(.success(try self.appleCredential(from: authorization)), code.flatMap { String(data: $0, encoding: .utf8) })
                } catch {
                    finish(.failure(error), nil)
                }
            }
            appleReauthentication = reauthentication
            reauthentication.start(request, anchor: Self.keyWindow)
        } else {
            googleCredential { finish($0, nil) }
        }
    }

    // MARK: - Yardımcılar

    private static func error(_ message: String) -> NSError {
        NSError(domain: "Auth", code: -1, userInfo: [NSLocalizedDescriptionKey: message])
    }

    private static var keyWindow: UIWindow? {
        let windows = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap { $0.windows }
        return windows.first { $0.isKeyWindow } ?? windows.first
    }

    private static var topViewController: UIViewController? {
        var controller = keyWindow?.rootViewController
        while let presented = controller?.presentedViewController, !presented.isBeingDismissed {
            controller = presented
        }
        return controller
    }
}

/// Hesap silme öncesi Apple doğrulama penceresini yönetir
private final class AppleReauthentication: NSObject, ASAuthorizationControllerDelegate, ASAuthorizationControllerPresentationContextProviding {
    private let completion: (Result<ASAuthorization, Error>) -> Void
    private var anchor: UIWindow?

    init(completion: @escaping (Result<ASAuthorization, Error>) -> Void) {
        self.completion = completion
    }

    func start(_ request: ASAuthorizationAppleIDRequest, anchor: UIWindow?) {
        self.anchor = anchor
        let controller = ASAuthorizationController(authorizationRequests: [request])
        controller.delegate = self
        controller.presentationContextProvider = self
        controller.performRequests()
    }

    func presentationAnchor(for controller: ASAuthorizationController) -> ASPresentationAnchor {
        anchor ?? ASPresentationAnchor()
    }

    func authorizationController(controller: ASAuthorizationController, didCompleteWithAuthorization authorization: ASAuthorization) {
        completion(.success(authorization))
    }

    func authorizationController(controller: ASAuthorizationController, didCompleteWithError error: Error) {
        completion(.failure(error))
    }
}
