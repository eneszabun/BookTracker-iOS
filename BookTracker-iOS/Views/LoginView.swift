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
                        Image("GoogleLogo")
                            .resizable()
                            .frame(width: 22, height: 22)
                        Text("Google ile Giriş Yap")
                            .foregroundColor(Theme.buttonText)
                    }
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Theme.buttonBackground)
                    .cornerRadius(8)
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(Theme.buttonBorder, lineWidth: 1)
                    )
                    .font(Theme.headline())
                }
                .disabled(isLoading)
            }
            
            if let error = errorMessage {
                VStack(spacing: 8) {
                    Text(error)
                        .foregroundColor(Theme.accentColor)
                        .font(Theme.caption())
                        .multilineTextAlignment(.center)
                    
                    Button("Tekrar Dene") {
                        signInWithGoogle()
                    }
                    .font(.system(size: 14, weight: .semibold))
                    .disabled(isLoading)
                }
            }
            
            Spacer()
        }
        .padding()
        .background(Theme.backgroundColor.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
    }
    
    private func signInWithGoogle() {
        isLoading = true
        errorMessage = nil
        sessionManager.signInWithGoogle { result in
            isLoading = false
            switch result {
            case .success:
                dismiss()
            case .failure(let error):
                errorMessage = error.userFacingMessage
            }
        }
    }
}

#Preview {
    LoginView()
        .environmentObject(UserSessionManager())
}
