import Foundation
import FirebaseAuth

class CurrentUser: ObservableObject {
    @Published var uid: String = ""
    @Published var userName: String = ""
    @Published var email: String = ""
    @Published var profileImageURL: URL?
    @Published var isLoggedIn: Bool = false
    @Published var booksCount: Int = 0
    @Published var wantToReadCount: Int = 0
    
    init() {
        self.uid = Auth.auth().currentUser?.uid ?? ""
        self.userName = Auth.auth().currentUser?.displayName ?? "Kullanıcı"
        self.email = Auth.auth().currentUser?.email ?? ""
        self.isLoggedIn = Auth.auth().currentUser != nil
    }
    
    func updateProfile(name: String, imageURL: URL?) {
        self.userName = name
        self.profileImageURL = imageURL
    }
    
    func logout() {
        self.uid = ""
        self.userName = ""
        self.email = ""
        self.profileImageURL = nil
        self.isLoggedIn = false
        self.booksCount = 0
        self.wantToReadCount = 0
    }
}
