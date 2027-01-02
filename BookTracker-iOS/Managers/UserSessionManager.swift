import AuthenticationServices
import Foundation

final class UserSessionManager: ObservableObject {
    @Published private(set) var account: UserAccount?
    @Published private(set) var isWorking = false
    @Published var errorMessage: String?

    private let authService: AuthService
    private let libraryService: LibraryService
    private let socialService: SocialService

    init(
        authService: AuthService = AppServices.shared.auth,
        libraryService: LibraryService = AppServices.shared.library,
        socialService: SocialService = AppServices.shared.social
    ) {
        self.authService = authService
        self.libraryService = libraryService
        self.socialService = socialService
        account = authService.currentAccount
    }

    func signInWithGoogle() {
        begin()
        authService.signInWithGoogle { [weak self] in self?.finish($0) }
    }

    func prepareAppleRequest(_ request: ASAuthorizationAppleIDRequest) {
        authService.prepareAppleRequest(request)
    }

    func signInWithApple(_ result: Result<ASAuthorization, Error>) {
        begin()
        authService.signInWithApple(result) { [weak self] in self?.finish($0) }
    }

    func logout() {
        do {
            try authService.signOut()
            errorMessage = nil
            account = nil
        } catch {
            errorMessage = "Çıkış yapılamadı. Tekrar dene."
        }
    }

    func deleteAccount() {
        let uid = account?.uid
        begin()
        authService.deleteAccount(
            cleanup: { [libraryService, socialService] completion in
                socialService.deleteAllSocialData { result in
                    switch result {
                    case .success: libraryService.deleteAllUserData(completion: completion)
                    case .failure: completion(result)
                    }
                }
            },
            completion: { [weak self] result in
                if case .success = result, let uid {
                    UserDefaults.standard.removeObject(forKey: SearchViewModel.recentsKey(uid: uid))
                }
                self?.finish(result)
            }
        )
    }

    private func begin() {
        isWorking = true
        errorMessage = nil
    }

    private func finish(_ result: Result<Void, Error>) {
        DispatchQueue.main.async {
            self.isWorking = false
            switch result {
            case .success:
                self.account = self.authService.currentAccount
            case .failure(let error):
                self.errorMessage = error.isUserCancellation ? nil : error.userFacingMessage
            }
        }
    }
}
