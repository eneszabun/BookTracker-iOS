import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var sessionManager: UserSessionManager
    @Environment(\.dismiss) var dismiss
    @State private var showLogoutAlert = false
    @State private var selectedLanguage = LanguagePreferenceManager.shared.preferredLanguage2
    @AppStorage("appColorScheme") private var appColorScheme: String = "system"
    
    private let languageManager = LanguagePreferenceManager.shared
    
    var body: some View {
        NavigationView {
            VStack {
                Group {
                    if #available(iOS 16.0, *) {
                        listContent
                            .scrollContentBackground(.hidden)
                    } else {
                        listContent
                            .background(Theme.backgroundColor)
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
            .background(Theme.backgroundColor.ignoresSafeArea())
        }
        .tint(Theme.accentColor)
    }
    
    @ViewBuilder
    private var listContent: some View {
        List {
            Section("Uygulama Ayarları") {
                Picker("Tema", selection: $appColorScheme) {
                    Text("Sistem").tag("system")
                    Text("Açık").tag("light")
                    Text("Koyu").tag("dark")
                }
                .pickerStyle(.segmented)
                
                Picker("Tercih edilen dil", selection: $selectedLanguage) {
                    ForEach(languageManager.availableLanguageOptions) { option in
                        Text(option.label).tag(option.code2)
                    }
                }
                .pickerStyle(.navigationLink)
                
                Text("Aramalar seçilen dilin 3 harfli kodu ile yapılır; sonuç bulunamazsa otomatik İngilizce denenir.")
                    .foregroundColor(Theme.textSecondary)
                    .font(.caption)
                
                HStack {
                    Text("Versiyon")
                        .foregroundColor(Theme.textPrimary)
                    Spacer()
                    Text("1.0.0")
                        .foregroundColor(Theme.textSecondary)
                }
            }
            
            Section("Hesap") {
                Button(role: .destructive, action: {
                    showLogoutAlert = true
                }) {
                    Text("Çıkış Yap")
                }
            }
        }
        .listStyle(.insetGrouped)
        .listRowBackground(Theme.buttonBackground)
        .onChange(of: selectedLanguage) { newValue in
            languageManager.preferredLanguage2 = newValue
        }
        .onChange(of: appColorScheme) { _ in
            // stored via @AppStorage; RootView reacts
        }
    }
}

#Preview {
    SettingsView()
        .environmentObject(UserSessionManager())
}
