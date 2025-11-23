import Foundation

class UserSessionManager: ObservableObject {
    @Published var isUserLoggedIn = false
    @Published var currentUser: CurrentUser?
    
    private let authService = FirebaseAuthService.shared
    private let authViewModel = AuthenticationViewModel()
    
    init() {
        checkUserStatus()
    }
    
    func checkUserStatus() {
        if let user = authService.getCurrentUser() {
            isUserLoggedIn = true
            currentUser = CurrentUser()
        } else {
            isUserLoggedIn = false
        }
    }
    
    func signInWithGoogle(completion: @escaping (Result<Void, Error>) -> Void) {
        authViewModel.signInWithGoogle { [weak self] result in
            switch result {
            case .success:
                self?.checkUserStatus()
                completion(.success(()))
            case .failure(let error):
                completion(.failure(error))
            }
        }
    }
    
    func logout() {
        do {
            try authService.signOut()
            isUserLoggedIn = false
            currentUser = nil
        } catch {
            print("Logout hatası: \(error.localizedDescription)")
        }
    }
}
