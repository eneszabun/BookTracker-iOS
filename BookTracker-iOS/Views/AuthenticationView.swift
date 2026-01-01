import SwiftUI
import AuthenticationServices
import CryptoKit
import FirebaseAuth
import Security

struct OnboardingPage: Hashable {
    let title: String
    let subtitle: String
    let imageURL: URL?
}

struct AuthenticationView: View {
    @EnvironmentObject var sessionManager: UserSessionManager
    @State private var currentIndex = 0
    @State private var isSigningIn = false
    @State private var authErrorMessage: String?
    @State private var currentNonce: String?
    
    private let pages: [OnboardingPage] = [
        OnboardingPage(
            title: "Track Your Journey",
            subtitle: "Okuduğun ve okumak istediğin tüm kitapları tek yerden takip et.",
            imageURL: URL(string: "https://lh3.googleusercontent.com/aida-public/AB6AXuA7C6Oq_WlPMCURlDFxSE_gPxx7uy6Mb2EI-j_IYs0HOT3aSzgM114OMG7s4oS213pMkCqFJGhEvOYrVV3hxOCFMkFufxQFRc9QjDpM1NqBH5GLsmIKfKo6e4l3OiSARd_v10EVC0eEPoLvBQ3bMjA9dIb_al0h_A5LjSSSpP-xJr8W-5uvpvJ6h7S-NLWQwpplu7YKgkqzDlarQ-IOZ6qpT3bjDAFHD8eCQfgi5KN787C4AcyCN8vss--vz2SsAtGLiftgGyoDoa8")
        ),
        OnboardingPage(
            title: "Scan in Seconds",
            subtitle: "ISBN barkodunu tarayıp kitap detaylarını saniyeler içinde doldur.",
            imageURL: URL(string: "https://lh3.googleusercontent.com/aida-public/AB6AXuDXXZX4ID8lVWqEdupF8q3loadDOZlQDGiDosp43unIa7RMR2YmtWj8YMmAEiecTpr2mBmOkmlOfipkiSGweCaheaIPFHudK9hQS6P-KCRNVbDK0_x2mZv1YQzc4Ssayb8N6D1QN-jmsqa-mzF1Y5aLaKcmMeBy387f95hau526QpOMOnCW26wIkV4Y802jj-gA_aX_Y4uhTm6nxmwYt3bBJDsjC9pIhJCidadbbI_eSRMtHYipirMxArxUzXCDV8kHvshV7-l9q1I")
        ),
        OnboardingPage(
            title: "Visualize Your Goals",
            subtitle: "Okuma hedefleri koy, ilerlemeni istatistiklerle görselleştir.",
            imageURL: URL(string: "https://lh3.googleusercontent.com/aida-public/AB6AXuAhi35XdH9EaBm_v5kckCblF0HNKi54jgYoUbp5oj033CZysq41cOfzpi35VT0x01z5k05Jckb7Q7IlD67zf0rhFYFICENWpDff7XauRLvqA1bbBKmDf2cw7tDspEqwUmsIti6kn0H6hyGY0EYgLcPo1DBsyR_ENvtpuE-vSn1WB4q2j6BT-uOqrN-tDfGLh8pRP_lyFHcfwSoQMRmBQjYspP6OEKeiY4AsMlqCe9tmPzc_P-SLq9k8vx4uGfz6Ybq_HKgT7-nJuWA")
        )
    ]
    
    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                HStack {
                    Spacer()
                    Button("Geç") {
                        sessionManager.isUserLoggedIn = true
                    }
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(Theme.primaryColor)
                }
                .padding(.horizontal, 24)
                .padding(.top, 28)
                
                TabView(selection: $currentIndex) {
                    ForEach(Array(pages.enumerated()), id: \.offset) { index, page in
                        OnboardingCard(page: page)
                            .tag(index)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .frame(height: 520)
                .padding(.horizontal, 24)
                
                HStack(spacing: 8) {
                    ForEach(pages.indices, id: \.self) { index in
                        Capsule()
                            .fill(index == currentIndex ? Theme.primaryColor : Theme.textSecondary.opacity(0.25))
                            .frame(width: index == currentIndex ? 26 : 10, height: 6)
                            .animation(.spring(response: 0.4, dampingFraction: 0.8), value: currentIndex)
                    }
                }
                .padding(.bottom, 12)
                
                VStack(spacing: 12) {
                    Text("Start Reading Today")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundColor(Theme.textPrimary)
                        .padding(.bottom, 6)
                    
                    SignInWithAppleButton(.signIn, onRequest: prepareAppleRequest, onCompletion: handleAppleResult)
                        .signInWithAppleButtonStyle(.black)
                        .frame(maxWidth: .infinity, minHeight: 54)
                        .cornerRadius(14)
                        .overlay(
                            RoundedRectangle(cornerRadius: 14)
                                .stroke(Color.black.opacity(0.2), lineWidth: 1)
                        )
                        .disabled(isSigningIn)
                    
                    Button(action: signInWithGoogle) {
                        HStack(spacing: 10) {
                            Image("GoogleLogo")
                                .resizable()
                                .frame(width: 22, height: 22)
                            Text("Google ile devam et")
                        }
                        .font(.system(size: 17, weight: .semibold))
                        .frame(maxWidth: .infinity, minHeight: 54)
                        .foregroundColor(Theme.buttonText)
                        .background(Theme.buttonBackground)
                        .cornerRadius(14)
                        .overlay(
                            RoundedRectangle(cornerRadius: 14)
                                .stroke(Theme.buttonBorder, lineWidth: 1)
                        )
                    }
                    .disabled(isSigningIn)
                    
                    if isSigningIn {
                        ProgressView()
                            .tint(Theme.accentColor)
                    }
                    
                    if let message = authErrorMessage, !message.isEmpty {
                        Text(message)
                            .foregroundColor(Theme.accentColor)
                            .font(.caption)
                            .multilineTextAlignment(.center)
                    }
                    
                    Button(action: { sessionManager.isUserLoggedIn = true }) {
                        Text("Misafir olarak devam et")
                            .font(.system(size: 17, weight: .semibold))
                            .frame(maxWidth: .infinity, minHeight: 52)
                            .foregroundColor(Theme.primaryColor)
                            .background(Color.clear)
                            .overlay(
                                RoundedRectangle(cornerRadius: 14)
                                    .stroke(Theme.primaryColor.opacity(0.25), lineWidth: 1)
                            )
                    }
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 22)
                .background(
                    Theme.cardBackground
                        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                        .shadow(color: .black.opacity(0.05), radius: 14, x: 0, y: 8)
                        .padding(.top, -10)
                )
                .padding(.horizontal, 12)
                .padding(.bottom, 16)
            }
            .background(Theme.backgroundColor.ignoresSafeArea())
        }
    }
    
    private func signInWithGoogle() {
        isSigningIn = true
        authErrorMessage = nil
        sessionManager.signInWithGoogle { result in
            DispatchQueue.main.async {
                isSigningIn = false
                switch result {
                case .success:
                    break
                case .failure(let error):
                    authErrorMessage = error.userFacingMessage
                }
            }
        }
    }
    
    private func prepareAppleRequest(_ request: ASAuthorizationAppleIDRequest) {
        let nonce = randomNonceString()
        currentNonce = nonce
        request.requestedScopes = [.fullName, .email]
        request.nonce = sha256(nonce)
    }
    
    private func handleAppleResult(_ result: Result<ASAuthorization, Error>) {
        switch result {
        case .success(let authorization):
            guard let credential = authorization.credential as? ASAuthorizationAppleIDCredential else {
                authErrorMessage = "Apple kimlik doğrulama bilgisi alınamadı."
                return
            }
            guard let nonce = currentNonce else {
                authErrorMessage = "Apple giriş bilgileri doğrulanamadı."
                return
            }
            guard let identityToken = credential.identityToken,
                  let tokenString = String(data: identityToken, encoding: .utf8) else {
                authErrorMessage = "Apple giriş token'ı alınamadı."
                return
            }
            
            isSigningIn = true
            authErrorMessage = nil
            let authCredential = OAuthProvider.appleCredential(withIDToken: tokenString, rawNonce: nonce, fullName: credential.fullName)
            Auth.auth().signIn(with: authCredential) { _, error in
                DispatchQueue.main.async {
                    isSigningIn = false
                    if let error {
                        authErrorMessage = error.userFacingMessage
                    } else {
                        sessionManager.checkUserStatus()
                    }
                }
            }
        case .failure(let error):
            authErrorMessage = error.userFacingMessage
        }
    }
    
    private func randomNonceString(length: Int = 32) -> String {
        precondition(length > 0)
        let charset = Array("0123456789ABCDEFGHIJKLMNOPQRSTUVXYZabcdefghijklmnopqrstuvwxyz-._")
        var result = ""
        var remainingLength = length
        
        while remainingLength > 0 {
            var randoms = [UInt8](repeating: 0, count: 16)
            let status = SecRandomCopyBytes(kSecRandomDefault, randoms.count, &randoms)
            if status != errSecSuccess {
                return ""
            }
            
            randoms.forEach { random in
                if remainingLength == 0 {
                    return
                }
                if random < UInt8(charset.count) {
                    result.append(charset[Int(random)])
                    remainingLength -= 1
                }
            }
        }
        return result
    }
    
    private func sha256(_ input: String) -> String {
        let inputData = Data(input.utf8)
        let hashed = SHA256.hash(data: inputData)
        return hashed.map { String(format: "%02x", $0) }.joined()
    }
}

private struct OnboardingCard: View {
    let page: OnboardingPage
    
    var body: some View {
        VStack(spacing: 20) {
            ZStack(alignment: .bottom) {
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(Theme.cardBackground)
                    .frame(height: 330)
                    .shadow(color: .black.opacity(0.08), radius: 16, x: 0, y: 10)
                    .overlay(
                        AsyncImage(url: page.imageURL) { phase in
                            switch phase {
                            case .success(let image):
                                image
                                    .resizable()
                                    .scaledToFill()
                            case .failure:
                                Color.gray.opacity(0.1)
                            case .empty:
                                ProgressView()
                            @unknown default:
                                Color.gray.opacity(0.1)
                            }
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .clipped()
                    )
                
                LinearGradient(
                    colors: [.black.opacity(0.08), .clear],
                    startPoint: .bottom,
                    endPoint: .top
                )
                .frame(height: 80)
                .clipShape(RoundedRectangle(cornerRadius: 24))
            }
            
            VStack(spacing: 10) {
                Text(page.title)
                    .font(.system(size: 24, weight: .bold))
                    .foregroundColor(Theme.textPrimary)
                    .multilineTextAlignment(.center)
                
                Text(page.subtitle)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(Theme.primaryColor)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 18)
            }
        }
    }
}

#Preview {
    AuthenticationView()
        .environmentObject(UserSessionManager())
}
