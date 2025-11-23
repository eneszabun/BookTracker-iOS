import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var sessionManager: UserSessionManager
    @Environment(\.dismiss) var dismiss
    @State private var showLogoutAlert = false
    
    var body: some View {
        NavigationStack {
            VStack {
                List {
                    Section("Uygulama Ayarları") {
                        HStack {
                            Text("Versiyon")
                            Spacer()
                            Text("1.0.0")
                                .foregroundColor(.gray)
                        }
                    }
                    
                    Section("Hesap") {
                        Button(role: .destructive) {
                            showLogoutAlert = true
                        } label: {
                            Text("Çıkış Yap")
                        }
                    }
                }
            }
            .navigationTitle("Ayarlar")
            .alert("Çıkış Yap", isPresented: $showLogoutAlert) {
                Button("Çıkış Yap", role: .destructive) {
                    sessionManager.logout()
                }
                Button("İptal", role: .cancel) { }
            } message: {
                Text("Emin misiniz?")
            }
        }
    }
}

#Preview {
    SettingsView()
        .environmentObject(UserSessionManager())
}
