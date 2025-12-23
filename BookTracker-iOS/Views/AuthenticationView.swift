import SwiftUI

struct OnboardingPage: Hashable {
    let title: String
    let subtitle: String
    let imageURL: URL?
}

struct AuthenticationView: View {
    @EnvironmentObject var sessionManager: UserSessionManager
    @State private var currentIndex = 0
    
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
                    
                    Button(action: { /* Apple sign in placeholder */ }) {
                        HStack(spacing: 10) {
                            Image(systemName: "applelogo")
                            Text("Apple ile Giriş Yap")
                        }
                        .font(.system(size: 17, weight: .semibold))
                        .frame(maxWidth: .infinity, minHeight: 54)
                        .foregroundColor(.white)
                        .background(Theme.textPrimary)
                        .cornerRadius(14)
                    }
                    
                    NavigationLink(destination: LoginView()) {
                        HStack(spacing: 10) {
                            Image(systemName: "envelope.fill")
                            Text("E-posta ile Üye Ol")
                        }
                        .font(.system(size: 17, weight: .semibold))
                        .frame(maxWidth: .infinity, minHeight: 54)
                        .foregroundColor(.white)
                        .background(Theme.primaryColor)
                        .cornerRadius(14)
                        .shadow(color: Theme.primaryColor.opacity(0.25), radius: 12, x: 0, y: 6)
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
                    
                    HStack(spacing: 6) {
                        Text("Zaten hesabın var mı?")
                            .foregroundColor(Theme.textSecondary)
                            .font(.system(size: 15, weight: .medium))
                        NavigationLink(destination: LoginView()) {
                            Text("Giriş Yap")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundColor(Theme.textPrimary)
                                .underline()
                        }
                    }
                    .padding(.top, 2)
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
