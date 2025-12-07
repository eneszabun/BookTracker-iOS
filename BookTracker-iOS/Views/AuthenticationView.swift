import SwiftUI

struct AuthenticationView: View {
    @State private var showLoginView = false
    
    var body: some View {
        NavigationView {
            VStack(spacing: 20) {
                ZStack {
                    Circle()
                        .fill(Theme.accentColor.opacity(0.12))
                        .frame(width: 150, height: 150)
                        .shadow(color: Theme.accentColor.opacity(0.15), radius: 10, x: 0, y: 8)
                    
                    Image("AppLogo")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 120, height: 120)
                        .clipShape(Circle())
                        .overlay(
                            Circle()
                                .stroke(Theme.accentColor.opacity(0.35), lineWidth: 4)
                        )
                }
                
                Text("BookTracker")
                    .font(.system(size: 36, weight: .bold))
                    .foregroundColor(Theme.textPrimary)
                
                Text("Kitap kütüphanenizi yönetin")
                    .font(Theme.body())
                    .foregroundColor(Theme.textSecondary)
                
                Spacer()
                
                NavigationLink(destination: LoginView()) {
                    Text("Giriş Yap")
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Theme.buttonBackground)
                        .foregroundColor(Theme.buttonText)
                        .cornerRadius(8)
                        .overlay(
                            RoundedRectangle(cornerRadius: 8)
                                .stroke(Theme.buttonBorder, lineWidth: 1)
                        )
                        .font(Theme.headline())
                }
            }
            .padding()
            .background(Theme.backgroundColor.ignoresSafeArea())
        }
    }
}

#Preview {
    AuthenticationView()
}
