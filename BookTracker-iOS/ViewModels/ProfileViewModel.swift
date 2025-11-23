import Foundation

class ProfileViewModel: ObservableObject {
    @Published var userName: String = ""
    @Published var email: String = ""
    @Published var profileImageURL: URL?
    @Published var booksCount: Int = 0
    @Published var wantToReadCount: Int = 0
    @Published var isLoading = false
    
    private let firestoreService = FirestoreService()
    
    func loadProfile() {
        isLoading = true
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
                    print("Profil yükleme hatası: \(error.localizedDescription)")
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
