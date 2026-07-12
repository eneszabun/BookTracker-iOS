import SwiftUI

struct ProfileView: View {
    @EnvironmentObject var sessionManager: UserSessionManager
    @StateObject private var viewModel = ProfileViewModel()
    
    @AppStorage("appColorScheme") private var appColorScheme: String = "system"
    @AppStorage("readingGoalBookCount") private var readingGoal: Int = 12
    @State private var selectedLanguage = LanguagePreferenceManager.shared.preferredLanguage2
    @State private var showLanguageDialog = false
    @State private var showThemeDialog = false
    @State private var showGoalEditor = false
    @State private var goalInputText: String = ""
    private let languageManager = LanguagePreferenceManager.shared
    @State private var autoSyncEnabled = true
    
    var body: some View {
        NavigationView {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    if viewModel.isLoading {
                        ProgressView()
                            .tint(Theme.accentColor)
                    }
                    
                    if let error = viewModel.errorMessage, !error.isEmpty {
                        ErrorStateView(
                            title: "Profil yüklenemedi",
                            message: error,
                            action: retryLoad
                        )
                    }
                    profileHeader
                    statsGrid
                    
                    sectionCard(title: "Görünüm") {
                        SettingRow(
                            icon: "moon.fill",
                            iconBackground: Color(red: 0.39, green: 0.38, blue: 0.98).opacity(0.16),
                            iconColor: Color(red: 0.39, green: 0.38, blue: 0.98),
                            title: "Karanlık Mod",
                            subtitle: themeSubtitle
                        ) {
                            Toggle("", isOn: themeToggleBinding)
                                .labelsHidden()
                        }
                        .contentShape(Rectangle())
                        .onTapGesture {
                            showThemeDialog = true
                        }
                        
                        Divider().background(Theme.buttonBorder)
                        
                        SettingRow(
                            icon: "globe",
                            iconBackground: Color(red: 0.23, green: 0.51, blue: 0.96).opacity(0.16),
                            iconColor: Color(red: 0.23, green: 0.51, blue: 0.96),
                            title: "Dil",
                            subtitle: "Uygulama dili"
                        ) {
                            HStack(spacing: 6) {
                                Text(languageLabel)
                                    .foregroundColor(Theme.textSecondary)
                                    .font(.subheadline)
                                Image(systemName: "chevron.right")
                                    .font(.caption)
                                    .foregroundColor(Theme.textSecondary)
                            }
                        }
                        .contentShape(Rectangle())
                        .onTapGesture {
                            showLanguageDialog = true
                        }
                    }
                    
                    sectionCard(title: "Veri ve Senkronizasyon") {
                        SettingRow(
                            icon: "arrow.triangle.2.circlepath",
                            iconBackground: Color(red: 0.13, green: 0.77, blue: 0.36).opacity(0.16),
                            iconColor: Color(red: 0.13, green: 0.77, blue: 0.36),
                            title: "Otomatik Senkronizasyon",
                            subtitle: "Veriler bulutta güvende"
                        ) {
                            Toggle("", isOn: $autoSyncEnabled)
                                .labelsHidden()
                        }
                        
                        Divider().background(Theme.buttonBorder)
                        
                        SettingRow(
                            icon: "icloud.and.arrow.up",
                            iconBackground: Color(red: 0.02, green: 0.71, blue: 0.83).opacity(0.16),
                            iconColor: Color(red: 0.02, green: 0.71, blue: 0.83),
                            title: "Yedekleme",
                            subtitle: "Son: \(lastBackupText)"
                        ) {
                            HStack(spacing: 6) {
                                Capsule()
                                    .fill(Theme.primaryColor.opacity(0.15))
                                    .overlay(
                                        Text("Synced")
                                            .font(.caption2.bold())
                                            .foregroundColor(Theme.primaryColor)
                                            .padding(.horizontal, 6)
                                    )
                                    .frame(height: 22)
                                
                                Image(systemName: "chevron.right")
                                    .font(.caption)
                                    .foregroundColor(Theme.textSecondary)
                            }
                        }
                        
                        Divider().background(Theme.buttonBorder)
                        
                        SettingRow(
                            icon: "square.and.arrow.up",
                            iconBackground: Color(red: 0.98, green: 0.57, blue: 0.26).opacity(0.16),
                            iconColor: Color(red: 0.98, green: 0.57, blue: 0.26),
                            title: "Verileri Dışa Aktar (CSV)",
                            subtitle: "Okuma geçmişini paylaş"
                        ) {
                            Image(systemName: "chevron.right")
                                .font(.caption)
                                .foregroundColor(Theme.textSecondary)
                        }
                    }
                    
                    sectionCard(title: "Hakkında") {
                        SettingRow(
                            icon: "info.circle",
                            iconBackground: Color.gray.opacity(0.12),
                            iconColor: .gray,
                            title: "Uygulama Sürümü"
                        ) {
                            Text(appVersionText)
                                .font(.subheadline)
                                .foregroundColor(Theme.textSecondary)
                        }
                        
                        Divider().background(Theme.buttonBorder)
                        
                        SettingRow(
                            icon: "envelope.fill",
                            iconBackground: Color.gray.opacity(0.12),
                            iconColor: .gray,
                            title: "Bize Ulaşın"
                        ) {
                            Image(systemName: "chevron.right")
                                .font(.caption)
                                .foregroundColor(Theme.textSecondary)
                        }
                    }
                    
                    Text("Son yedekleme \(lastBackupText) tarihinde alındı.")
                        .font(.caption)
                        .foregroundColor(Theme.textSecondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 6)
                    
                    logoutButton
                    
                    VStack(spacing: 4) {
                        Text("BookTracker iOS \(appVersionText)")
                        Text("Designed for Readers")
                    }
                    .font(.caption)
                    .foregroundColor(Theme.textSecondary.opacity(0.9))
                    .multilineTextAlignment(.center)
                    .padding(.bottom, 16)
                }
                .padding(.horizontal)
                .padding(.top, 12)
            }
            .navigationTitle("Profil ve Ayarlar")
            .navigationBarTitleDisplayMode(.inline)
            .background(Theme.backgroundColor.ignoresSafeArea())
        }
        .tint(Theme.accentColor)
        .onAppear {
            viewModel.loadProfile()
            selectedLanguage = languageManager.preferredLanguage2
        }
        .confirmationDialog("Dil seç", isPresented: $showLanguageDialog) {
            ForEach(languageManager.availableLanguageOptions) { option in
                Button(option.label) {
                    selectedLanguage = option.code2
                }
            }
        } message: {
            Text("Uygulama dili")
        }
        .onChange(of: selectedLanguage) { newValue in
            languageManager.preferredLanguage2 = newValue
        }
        .confirmationDialog("Tema seç", isPresented: $showThemeDialog) {
            Button("Sistem") { appColorScheme = "system" }
            Button("Açık") { appColorScheme = "light" }
            Button("Koyu") { appColorScheme = "dark" }
        } message: {
            Text("Tema seç")
        }
        .alert("Okuma Hedefi", isPresented: $showGoalEditor) {
            TextField("Kitap sayısı", text: $goalInputText)
                .keyboardType(.numberPad)
            Button("Kaydet") {
                if let value = Int(goalInputText), value > 0 {
                    readingGoal = value
                }
            }
            Button("İptal", role: .cancel) { }
        } message: {
            Text("Bu yıl kaç kitap okumayı hedefliyorsun?")
        }
    }
    
    private var profileHeader: some View {
        VStack(spacing: 12) {
            ZStack {
                Circle()
                    .stroke(Theme.buttonBorder.opacity(0.6), lineWidth: 5)
                    .frame(width: 120, height: 120)
                
                Circle()
                    .trim(from: 0, to: progressValue)
                    .stroke(Theme.accentColor, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .frame(width: 120, height: 120)
                    .animation(.easeInOut(duration: 0.8), value: progressValue)
                
                profileImage
                
                levelBadge
                    .offset(x: 42, y: 42)
            }
            
            VStack(spacing: 4) {
                Text(viewModel.userName.isEmpty ? "Okur" : viewModel.userName)
                    .font(.title3.weight(.bold))
                    .foregroundColor(Theme.textPrimary)
                
                Text(viewModel.email)
                    .font(.subheadline)
                    .foregroundColor(Theme.textSecondary)
            }
        }
        .padding(.horizontal, 12)
    }

    private func retryLoad() {
        viewModel.loadProfile()
    }
    
    private var profileImage: some View {
        Group {
            if let imageURL = viewModel.profileImageURL {
                AsyncImage(url: imageURL) { image in
                    image
                        .resizable()
                        .scaledToFill()
                } placeholder: {
                    placeholderAvatar
                }
            } else {
                placeholderAvatar
            }
        }
        .frame(width: 104, height: 104)
        .clipShape(Circle())
        .overlay(
            Circle()
                .stroke(Theme.cardBackground, lineWidth: 3)
        )
    }
    
    private var placeholderAvatar: some View {
        ZStack {
            Theme.buttonBackground
            Image(systemName: "person.fill")
                .font(.title2)
                .foregroundColor(Theme.textSecondary)
        }
    }
    
    private var levelBadge: some View {
        Text("Lvl \(levelNumber)")
            .font(.caption.bold())
            .foregroundColor(.white)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Theme.accentColor)
            .clipShape(Capsule())
            .shadow(color: Theme.accentColor.opacity(0.3), radius: 6, x: 0, y: 3)
    }
    
    private var statsGrid: some View {
        HStack(spacing: 12) {
            statCard(
                title: "Kitap (2024)",
                value: "\(viewModel.booksCount)",
                icon: "book.fill"
            )
            
            statCard(
                title: "Hedef İlerleme",
                value: goalProgressText,
                icon: "chart.pie.fill"
            )
            .onTapGesture {
                goalInputText = String(readingGoal)
                showGoalEditor = true
            }
        }
    }
    
    private func statCard(title: String, value: String, icon: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(title)
                    .font(.footnote.weight(.semibold))
                    .foregroundColor(Theme.textSecondary)
                Spacer()
                Image(systemName: icon)
                    .foregroundColor(Theme.accentColor)
                    .font(.subheadline)
            }
            Text(value)
                .font(.title3.weight(.bold))
                .foregroundColor(Theme.textPrimary)
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.cardBackground)
        .cornerRadius(16)
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(Theme.buttonBorder, lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.04), radius: 10, x: 0, y: 6)
    }
    
    private func sectionCard<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title.uppercased())
                .font(.caption.weight(.bold))
                .foregroundColor(Theme.textSecondary)
                .padding(.horizontal, 4)
                .padding(.bottom, 8)
            
            VStack(spacing: 0) {
                content()
            }
            .background(Theme.cardBackground)
            .cornerRadius(18)
            .overlay(
                RoundedRectangle(cornerRadius: 18)
                    .stroke(Theme.buttonBorder, lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.04), radius: 8, x: 0, y: 4)
        }
    }
    
    private struct SettingRow<Trailing: View>: View {
        let icon: String
        let iconBackground: Color
        let iconColor: Color
        let title: String
        var subtitle: String?
        @ViewBuilder var trailing: () -> Trailing
        
        var body: some View {
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(iconBackground)
                        .frame(width: 42, height: 42)
                    Image(systemName: icon)
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundColor(iconColor)
                }
                
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(Theme.textPrimary)
                    if let subtitle {
                        Text(subtitle)
                            .font(.caption)
                            .foregroundColor(Theme.textSecondary)
                    }
                }
                
                Spacer()
                trailing()
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
        }
    }
    
    private var logoutButton: some View {
        Button {
            sessionManager.logout()
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "arrowshape.turn.up.left.fill")
                Text("Çıkış Yap")
                    .fontWeight(.semibold)
            }
            .foregroundColor(.red)
            .frame(maxWidth: .infinity)
            .padding()
            .background(Color.red.opacity(0.08))
            .cornerRadius(14)
        }
        .padding(.top, 4)
    }
    
    private var goalProgressText: String {
        "\(viewModel.booksCount)/\(readingGoal)"
    }

    private var progressValue: CGFloat {
        guard readingGoal > 0 else { return 0 }
        let ratio = Double(viewModel.booksCount) / Double(readingGoal)
        return max(0.02, min(1.0, ratio))
    }
    
    private var levelNumber: Int {
        max(1, (viewModel.booksCount / 5) + 1)
    }
    
    private var appVersionText: String {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "-"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? ""
        return build.isEmpty ? "v\(version)" : "v\(version) (\(build))"
    }
    
    private var lastBackupText: String {
        "Bugün 09:42"
    }
    
    private var themeSubtitle: String {
        switch appColorScheme {
        case "light": return "Açık tema"
        case "dark": return "Koyu tema"
        default: return "Sistem temasını kullan"
        }
    }
    
    private var languageLabel: String {
        LanguagePreferenceManager.displayName(for: selectedLanguage)
    }
    
    private var themeToggleBinding: Binding<Bool> {
        Binding(
            get: { appColorScheme == "dark" },
            set: { newValue in
                appColorScheme = newValue ? "dark" : "light"
            }
        )
    }
}

#Preview {
    ProfileView()
        .environmentObject(UserSessionManager())
}
