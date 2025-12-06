import Foundation
import FirebaseAuth
import GoogleSignIn

class AuthenticationViewModel: ObservableObject {
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var isAuthenticated = false
    
    func signInWithGoogle(completion: @escaping (Result<Void, Error>) -> Void) {
        isLoading = true
        
        // Google Sign-In configuration - read from GoogleService-Info.plist
        guard let googleServicePlist = Bundle.main.path(forResource: "GoogleService-Info", ofType: "plist"),
              let googleServiceDict = NSDictionary(contentsOfFile: googleServicePlist) as? [String: Any],
              let clientID = googleServiceDict["CLIENT_ID"] as? String else {
            isLoading = false
            errorMessage = "GoogleService-Info.plist dosyası bulunamadı veya CLIENT_ID eksik"
            completion(.failure(NSError(domain: "Auth", code: -1, userInfo: [NSLocalizedDescriptionKey: errorMessage ?? ""])))
            return
        }
        
        let config = GIDConfiguration(clientID: clientID)
        GIDSignIn.sharedInstance.configuration = config
        
        // ViewController almak için
        guard let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let rootViewController = windowScene.windows.first?.rootViewController else {
            isLoading = false
            completion(.failure(NSError(domain: "Auth", code: -1, userInfo: nil)))
            return
        }
        
        GIDSignIn.sharedInstance.signIn(withPresenting: rootViewController) { result, error in
            if let error = error {
                self.errorMessage = error.localizedDescription
                self.isLoading = false
                completion(.failure(error))
                return
            }
            
            guard let user = result?.user,
                  let idToken = user.idToken?.tokenString else {
                self.errorMessage = "Kullanıcı bilgisi alınamadı"
                self.isLoading = false
                completion(.failure(NSError(domain: "Auth", code: -1, userInfo: nil)))
                return
            }
            
            let credential = GoogleAuthProvider.credential(withIDToken: idToken,
                                                          accessToken: user.accessToken.tokenString)
            
            Auth.auth().signIn(with: credential) { authResult, error in
                self.isLoading = false
                
                if let error = error {
                    self.errorMessage = error.localizedDescription
                    completion(.failure(error))
                    return
                }
                
                self.isAuthenticated = true
                completion(.success(()))
            }
        }
    }
}
