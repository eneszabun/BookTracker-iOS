import Charts
import SwiftUI

struct ProfileView: View {
    @EnvironmentObject private var session: UserSessionManager
    @EnvironmentObject private var library: LibraryViewModel
    @Environment(\.openURL) private var openURL
    @AppStorage(Constants.Preferences.colorScheme) private var colorSchemeName = "system"
    @AppStorage(Constants.Preferences.readingGoal) private var goal = Constants.Preferences.defaultReadingGoal
    @State private var searchLanguage = LanguagePreferenceManager.shared.preferredLanguage2
    @State private var isConfirmingLogout = false
    @State private var isConfirmingDeletion = false

    var body: some View {
        NavigationStack {
            List {
                let stats = ReadingStats(read: library.readBooks, reading: library.currentlyReadingBooks)
                Group {
                    Section { accountRow }
                    Section {
                        YearSummary(stats: stats, goal: goal)
                    } header: {
                        header("\(String(stats.year)) özeti")
                    }
                    Section {
                        Stepper(value: $goal, in: 1...365) {
                            LabeledContent("Yıllık hedef", value: "\(goal) kitap")
                        }
                        .accessibilityIdentifier("goal-stepper")
                        Picker("Görünüm", selection: $colorSchemeName) {
                            Text("Sistem").tag("system")
                            Text("Açık").tag("light")
                            Text("Koyu").tag("dark")
                        }
                        Picker("Aramada öncelikli dil", selection: $searchLanguage) {
                            ForEach(LanguagePreferenceManager.shared.availableLanguageOptions) { Text($0.label).tag($0.code2) }
                        }
                    } header: {
                        header("Tercihler")
                    } footer: {
                        Text("Arama sonuçlarında bu dildeki kitaplar önce gösterilir.")
                            .foregroundStyle(Theme.textSecondary)
                    }
                    Section {
                        Button("Geri bildirim gönder", systemImage: "envelope", action: sendFeedback)
                        LabeledContent("Sürüm", value: version)
                    }
                    Section {
                        Button("Çıkış yap") { isConfirmingLogout = true }
                            .accessibilityIdentifier("logout")
                        Button("Hesabı sil", role: .destructive) { isConfirmingDeletion = true }
                            .foregroundStyle(Theme.destructive)
                            .accessibilityIdentifier("delete-account")
                    } footer: {
                        if let message = session.errorMessage {
                            Text(message).foregroundStyle(Theme.destructive)
                        }
                    }
                }
                .listRowBackground(Theme.card)
            }
            .scrollContentBackground(.hidden)
            .screenBackground()
            .navigationTitle("Profil")
            .disabled(session.isWorking)
            .overlay {
                if session.isWorking { ProgressView().controlSize(.large) }
            }
        }
        .onChange(of: searchLanguage) { _, newValue in
            LanguagePreferenceManager.shared.preferredLanguage2 = newValue
        }
        .confirmationDialog("Çıkış yapılsın mı?", isPresented: $isConfirmingLogout, titleVisibility: .visible) {
            Button("Çıkış yap", role: .destructive, action: session.logout)
            Button("Vazgeç", role: .cancel) {}
        } message: {
            Text("Kitapların hesabında saklı kalır.")
        }
        .alert("Hesabın silinsin mi?", isPresented: $isConfirmingDeletion) {
            Button("Hesabı sil", role: .destructive, action: session.deleteAccount)
            Button("Vazgeç", role: .cancel) {}
        } message: {
            Text("Bütün kitapların, notların ve puanların kalıcı olarak silinir. Devam etmek için yeniden giriş yapman istenir.")
        }
    }

    private func header(_ title: String) -> some View {
        Text(title)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Theme.textSecondary)
            .textCase(nil)
    }

    private var accountRow: some View {
        HStack(spacing: 14) {
            AsyncImage(url: session.account?.photoURL) { image in
                image.resizable().scaledToFill()
            } placeholder: {
                Text(initials)
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(Theme.onHero)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Theme.hero)
            }
            .frame(width: 60, height: 60)
            .clipShape(Circle())
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(displayName)
                    .font(.title3.weight(.bold))
                    .foregroundStyle(Theme.textPrimary)
                if let email = session.account?.email, !email.isEmpty {
                    Text(email)
                        .font(.subheadline)
                        .foregroundStyle(Theme.textSecondary)
                }
            }
            .accessibilityElement(children: .combine)
        }
        .padding(.vertical, 4)
    }

    private var displayName: String {
        guard let name = session.account?.name, !name.isEmpty else { return "Okur" }
        return name
    }

    private var initials: String {
        displayName.split(separator: " ").prefix(2).compactMap { $0.first.map(String.init) }.joined()
    }

    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
    }

    private func sendFeedback() {
        guard let url = URL(string: "mailto:destek@booktracker.app?subject=BookTracker%20Geri%20Bildirim") else { return }
        openURL(url)
    }
}

private struct YearSummary: View {
    let stats: ReadingStats
    let goal: Int

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 16))
            : AnyLayout(HStackLayout(spacing: 20))

        VStack(alignment: .leading, spacing: 20) {
            layout {
                ring
                VStack(alignment: .leading, spacing: 10) {
                    figure("\(stats.totalBooks)", "toplam kitap")
                    figure(stats.totalPages.formatted(.number.locale(Constants.locale)), "sayfa kaydettin")
                    figure("\(stats.streak)", "günlük seri")
                }
            }
            if !stats.booksThisYear.isEmpty {
                monthChart
            }
        }
        .padding(.vertical, 8)
    }

    private var ring: some View {
        ZStack {
            Circle().stroke(Theme.fill, lineWidth: 12)
            Circle()
                .trim(from: 0, to: min(Double(stats.booksThisYear.count) / Double(max(goal, 1)), 1))
                .stroke(Theme.primary, style: StrokeStyle(lineWidth: 12, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: 0) {
                Text("\(stats.booksThisYear.count)")
                    .font(.system(.largeTitle, design: .rounded).weight(.bold))
                    .foregroundStyle(Theme.textPrimary)
                Text("/ \(goal) kitap")
                    .font(.caption)
                    .foregroundStyle(Theme.textSecondary)
            }
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
        }
        .frame(width: 128, height: 128)
        .padding(6)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Bu yıl \(goal) kitaplık hedefin \(stats.booksThisYear.count) kitabı tamamlandı")
    }

    private func figure(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(value)
                .font(.title3.weight(.bold))
                .foregroundStyle(Theme.textPrimary)
            Text(label)
                .font(.caption)
                .foregroundStyle(Theme.textSecondary)
        }
        .accessibilityElement(children: .combine)
    }

    private var monthChart: some View {
        Chart(stats.booksByMonth) { month in
            BarMark(
                x: .value("Ay", String(BookClass.monthNames[month.month - 1].prefix(3))),
                y: .value("Kitap", month.count),
                width: .ratio(0.6)
            )
            .foregroundStyle(Theme.primary)
            .cornerRadius(4)
            .annotation(position: .top, spacing: 3) {
                if month.count > 0 {
                    Text("\(month.count)")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(Theme.textSecondary)
                }
            }
        }
        .chartYScale(domain: 0...Double(max(stats.booksByMonth.map { $0.count }.max() ?? 0, 2)) * 1.25)
        .chartYAxis(.hidden)
        .chartXAxis {
            AxisMarks { _ in
                AxisValueLabel().font(.caption2).foregroundStyle(Theme.textSecondary)
            }
        }
        .frame(height: 110)
        .dynamicTypeSize(...DynamicTypeSize.large)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Aylara göre bitirilen kitaplar")
        .accessibilityValue(
            stats.booksByMonth.filter { $0.count > 0 }
                .map { "\(BookClass.monthNames[$0.month - 1]) \($0.count)" }
                .joined(separator: ", ")
        )
    }
}
