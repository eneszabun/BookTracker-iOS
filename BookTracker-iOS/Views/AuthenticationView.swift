import SwiftUI

struct AuthenticationView: View {
    @State private var showLoginView = false
    
    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                Image(systemName: "books.vertical.fill")
                    .font(.system(size: 60))
                    .foregroundColor(.accentColor)
                
                Text("BookTracker")
                    .font(.largeTitle)
                    .fontWeight(.bold)
                
                Text("Kitap kütüphanenizi yönetin")
                    .font(.body)
                    .foregroundColor(.gray)
                
                Spacer()
                
                NavigationLink(destination: LoginView()) {
                    Text("Giriş Yap")
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color.accentColor)
                        .foregroundColor(.white)
                        .cornerRadius(8)
                }
            }
            .padding()
        }
    }
}

#Preview {
    AuthenticationView()
}
