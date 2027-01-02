import AuthenticationServices
import Foundation

final class UserSessionManager: ObservableObject {
    @Published private(set) var account: UserAccount? {
        // Ana ekranda önceki hesabın kitabı kalmasın
        didSet { if account?.uid != oldValue?.uid { WidgetUpdater.clear() } }
    }
    @Published private(set) var isWorking = false
    @Published var errorMessage: String?

    static let guestKey = "usesGuestMode"

    private let authService: AuthService
    private let libraryService: LibraryService
    private let socialService: SocialService
    private let guestLibrary: LocalLibraryService
    private let defaults: UserDefaults

    init(
        authService: AuthService = AppServices.shared.auth,
        libraryService: LibraryService = AppServices.shared.library,
        socialService: SocialService = AppServices.shared.social,
        guestLibrary: LocalLibraryService = AppServices.shared.guestLibrary,
        defaults: UserDefaults = .standard
    ) {
        self.authService = authService
        self.libraryService = libraryService
        self.socialService = socialService
        self.guestLibrary = guestLibrary
        self.defaults = defaults
        account = authService.currentAccount ?? (defaults.bool(forKey: Self.guestKey) ? .guest : nil)
        authService.onSessionEnd = { [weak self] in
            DispatchQueue.main.async { self?.sessionEnded() }
        }
    }

    private func sessionEnded() {
        guard let account, !account.isGuest, !isWorking, authService.currentAccount == nil else { return }
        self.account = nil
        errorMessage = "Oturumun sona erdi. Devam etmek için yeniden giriş yap."
    }

    // MARK: - Hesapsız kullanım

    func continueAsGuest() {
        errorMessage = nil
        defaults.set(true, forKey: Self.guestKey)
        account = .guest
        Telemetry.log(.guestStarted)
    }

    /// Giriş ekranına döner; cihazdaki kitaplar silinmez
    func leaveGuestMode() {
        defaults.set(false, forKey: Self.guestKey)
        account = nil
    }

    private func deleteGuestData() {
        guestLibrary.deleteAllUserData { [weak self] result in
            if case .failure(let error) = result {
                self?.errorMessage = error.userFacingMessage
            } else {
                self?.leaveGuestMode()
            }
        }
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
        if account?.isGuest == true {
            deleteGuestData()
            return
        }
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
