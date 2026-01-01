import SwiftUI

struct ErrorStateView: View {
    let title: String
    let message: String
    var actionTitle: String = "Tekrar Dene"
    var action: (() -> Void)?
    
    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 34))
                .foregroundColor(Theme.accentColor)
            
            Text(title)
                .font(Theme.headline())
                .foregroundColor(Theme.textPrimary)
            
            Text(message)
                .font(Theme.body())
                .foregroundColor(Theme.textSecondary)
                .multilineTextAlignment(.center)
            
            if let action {
                Button(actionTitle) {
                    action()
                }
                .font(.system(size: 15, weight: .semibold))
                .padding(.horizontal, 18)
                .padding(.vertical, 10)
                .background(Theme.primaryColor)
                .foregroundColor(.white)
                .cornerRadius(10)
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity)
        .background(Theme.cardBackground)
        .cornerRadius(16)
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(Theme.buttonBorder, lineWidth: 1)
        )
        .shadow(color: Theme.buttonBorder.opacity(0.35), radius: 8, x: 0, y: 4)
        .padding(.horizontal, 24)
    }
}

#Preview {
    ErrorStateView(
        title: "Bağlantı Hatası",
        message: "İnternet bağlantısı yok. Lütfen tekrar deneyin."
    )
}
