import SwiftUI

struct AuthenticationView: View {
    @State private var showLoginView = false
    
    var body: some View {
        NavigationView {
            VStack(spacing: 20) {
                Image(systemName: "books.vertical.fill")
                    .font(.system(size: 60))
                    .foregroundColor(Theme.accentColor)
                
                Text("BookTracker")
                    .font(Theme.largeTitle())
                    .foregroundColor(Theme.textPrimary)
                
                Text("Kitap kütüphanenizi yönetin")
                    .font(Theme.body())
                    .foregroundColor(Theme.textSecondary)
                
                Spacer()
                
                NavigationLink(destination: LoginView()) {
                    Text("Giriş Yap")
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Theme.accentColor)
                        .foregroundColor(.white)
                        .cornerRadius(8)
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
