import Foundation

class ProfileViewModel: ObservableObject {
    @Published var userName: String = ""
    @Published var email: String = ""
    @Published var profileImageURL: URL?
    @Published var booksCount: Int = 0
    @Published var wantToReadCount: Int = 0
    @Published var isLoading = false
    @Published var errorMessage: String?
    
    private let firestoreService = FirestoreService()
    
    func loadProfile() {
        isLoading = true
        errorMessage = nil
        firestoreService.loadUserProfile { [weak self] result in
            DispatchQueue.main.async {
                self?.isLoading = false
                switch result {
                case .success(let profile):
                    self?.userName = profile.userName
                    self?.email = profile.email
                    if let imageURLString = profile.profileImageURL {
                        self?.profileImageURL = URL(string: imageURLString)
                    }
                case .failure(let error):
                    self?.errorMessage = error.userFacingMessage
                }
            }
        }
        
        firestoreService.getBooksCount { [weak self] count in
            DispatchQueue.main.async {
                self?.booksCount = count
            }
        }
        
        firestoreService.getWantToReadCount { [weak self] count in
            DispatchQueue.main.async {
                self?.wantToReadCount = count
            }
        }
    }
}
