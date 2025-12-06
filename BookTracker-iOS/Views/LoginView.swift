import SwiftUI
import GoogleSignIn

struct LoginView: View {
    @EnvironmentObject var sessionManager: UserSessionManager
    @State private var isLoading = false
    @State private var errorMessage: String?
    @Environment(\.dismiss) var dismiss
    
    var body: some View {
        VStack(spacing: 20) {
            Text("Giriş Yap")
                .font(Theme.title())
                .foregroundColor(Theme.textPrimary)
            
            Spacer()
            
            VStack(spacing: 12) {
                Button(action: signInWithGoogle) {
                    HStack {
                        Image(systemName: "globe")
                        Text("Google ile Giriş Yap")
                    }
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Theme.accentColor)
                    .foregroundColor(Theme.textPrimary)
                    .cornerRadius(8)
                    .font(Theme.headline())
                }
                .disabled(isLoading)
            }
            
            if let error = errorMessage {
                Text(error)
                    .foregroundColor(Theme.accentColor)
                    .font(Theme.caption())
            }
            
            Spacer()
        }
        .padding()
        .background(Theme.backgroundColor.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
    }
    
    private func signInWithGoogle() {
        isLoading = true
        sessionManager.signInWithGoogle { result in
            isLoading = false
            switch result {
            case .success:
                dismiss()
            case .failure(let error):
                errorMessage = error.localizedDescription
            }
        }
    }
}

#Preview {
    LoginView()
        .environmentObject(UserSessionManager())
}
