import Charts
import SwiftUI

struct ProfileView: View {
    @EnvironmentObject private var session: UserSessionManager
    @EnvironmentObject private var library: LibraryViewModel
    @Environment(\.dynamicTypeSize) private var typeSize
    @AppStorage(Constants.Preferences.colorScheme) private var colorSchemeName = "system"
    @AppStorage(Telemetry.crashKey) private var sharesCrashes = true
    @AppStorage(Telemetry.usageKey) private var sharesUsage = false
    @ObservedObject private var reminder = ReminderManager.shared
    /// nil ise içinde bulunulan yıl
    @State private var selectedYear: Int?
    @State private var isShowingRecap = false
    @State private var searchLanguage = LanguagePreferenceManager.shared.preferredLanguage2
    @State private var isConfirmingLogout = false
    @State private var isConfirmingDeletion = false

    private var isGuest: Bool { session.account?.isGuest == true }

    var body: some View {
        NavigationStack {
            List {
                let stats = selectedYear.map(library.stats(for:)) ?? library.stats
                let currentYear = library.stats.year
                let goal = library.goal(for: stats.year)
                Group {
                    Section { accountRow }
                    Section {
                        YearSummary(stats: stats, goal: goal)
                        if !stats.booksThisYear.isEmpty || stats.pagesThisYear > 0 {
                            Button("Özeti paylaş", systemImage: "square.and.arrow.up") { isShowingRecap = true }
                                .accessibilityIdentifier("open-recap")
                        }
                    } header: {
                        if stats.availableYears.count > 1 {
                            Picker("Yıl", selection: Binding(get: { stats.year }, set: { selectedYear = $0 == currentYear ? nil : $0 })) {
                                ForEach(library.stats.availableYears, id: \.self) { Text("\(String($0)) özeti").tag($0) }
                            }
                            .pickerStyle(.menu)
                            .labelsHidden()
                            .textCase(nil)
                            .accessibilityIdentifier("year-picker")
                        } else {
                            header("\(String(stats.year)) özeti")
                        }
                    }
                    Section {
                        NavigationLink { NotesView() } label: { Label("Notlar ve alıntılar", systemImage: "quote.bubble") }
                            .accessibilityIdentifier("open-notes")
                        NavigationLink { ImportExportView() } label: { Label("İçe ve dışa aktar", systemImage: "arrow.up.arrow.down") }
                            .accessibilityIdentifier("open-import")
                    }
                    Section {
                        GoalEditor(goal: library.goal(for: currentYear)) { library.saveGoal($0, for: currentYear) }
                    } header: {
                        header("\(String(currentYear)) hedefi")
                    }
                    reminderSection
                    Section {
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
                        Toggle("Çökme raporlarını gönder", isOn: $sharesCrashes)
                        Toggle("Kullanım istatistiklerini gönder", isOn: $sharesUsage)
                            .accessibilityIdentifier("share-usage")
                        Link(destination: Constants.Web.privacy) { Label("Gizlilik politikası", systemImage: "hand.raised") }
                            .accessibilityIdentifier("privacy-policy")
                    } header: {
                        header("Gizlilik")
                    } footer: {
                        Text("Raporlarda kitapların, notların ve adın yer almaz.").foregroundStyle(Theme.textSecondary)
                    }
                    Section {
                        Link(destination: Constants.Web.support) { Label("Destek ve geri bildirim", systemImage: "envelope") }
                        LabeledContent("Sürüm", value: version)
                    }
                    Section {
                        if isGuest {
                            Button("Giriş yap ya da hesap aç", action: session.leaveGuestMode)
                                .accessibilityIdentifier("sign-in")
                        } else {
                            Button("Çıkış yap") { isConfirmingLogout = true }
                                .accessibilityIdentifier("logout")
                        }
                        Button(isGuest ? "Cihazdaki verileri sil" : "Hesabı sil", role: .destructive) { isConfirmingDeletion = true }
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
        .onChange(of: sharesCrashes) { Telemetry.applyPreferences() }
        .onChange(of: sharesUsage) { Telemetry.applyPreferences() }
        .sheet(isPresented: $isShowingRecap) { YearRecapView(stats: library.stats(for: selectedYear)) }
        .onChange(of: searchLanguage) { _, newValue in
            LanguagePreferenceManager.shared.preferredLanguage2 = newValue
        }
        .confirmationDialog("Çıkış yapılsın mı?", isPresented: $isConfirmingLogout, titleVisibility: .visible) {
            Button("Çıkış yap", role: .destructive, action: session.logout)
            Button("Vazgeç", role: .cancel) {}
        } message: {
            Text("Kitapların hesabında saklı kalır.")
        }
        .alert(isGuest ? "Cihazdaki veriler silinsin mi?" : "Hesabın silinsin mi?", isPresented: $isConfirmingDeletion) {
            Button(isGuest ? "Verileri sil" : "Hesabı sil", role: .destructive, action: session.deleteAccount)
            Button("Vazgeç", role: .cancel) {}
        } message: {
            Text(isGuest
                 ? "Bütün kitapların, notların ve puanların kalıcı olarak silinir."
                 : "Bütün kitapların, notların, puanların ve arkadaşların kalıcı olarak silinir. Devam etmek için yeniden giriş yapman istenir.")
        }
    }

    private func header(_ title: String) -> some View {
        Text(title)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Theme.textSecondary)
            .textCase(nil)
    }

    private var reminderSection: some View {
        Section {
            Toggle("Günlük hatırlatma", isOn: Binding(get: { reminder.isOn }, set: reminder.setOn))
                .accessibilityIdentifier("reminder-toggle")
            if reminder.isOn {
                DatePicker("Saat", selection: Binding(get: { reminder.time }, set: reminder.setTime), displayedComponents: .hourAndMinute)
            }
            if reminder.isDenied, let url = URL(string: UIApplication.openSettingsURLString) {
                Link("Bildirimlere Ayarlar'dan izin ver", destination: url)
            }
        } footer: {
            Text("Seçtiğin saatte tek bir bildirim gelir.").foregroundStyle(Theme.textSecondary)
        }
    }

    private var accountRow: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
            : AnyLayout(HStackLayout(spacing: 14))
        return layout {
            Avatar(name: displayName, url: session.account?.photoURL, size: 60)

            VStack(alignment: .leading, spacing: 2) {
                Text(displayName)
                    .font(.title3.weight(.bold))
                    .foregroundStyle(Theme.textPrimary)
                if isGuest {
                    Text("Kitapların yalnızca bu cihazda").font(.subheadline).foregroundStyle(Theme.textSecondary)
                }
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

    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
    }
}

private struct GoalEditor: View {
    let goal: ReadingGoal
    let onChange: (ReadingGoal) -> Void

    var body: some View {
        Picker("Neyi sayalım?", selection: Binding(get: { goal.kind }, set: { onChange(ReadingGoal(kind: $0, target: $0.defaultTarget)) })) {
            ForEach(ReadingGoal.Kind.allCases) { Text($0.title).tag($0) }
        }
        .accessibilityIdentifier("goal-kind")
        Stepper(
            value: Binding(get: { goal.target }, set: { onChange(ReadingGoal(kind: goal.kind, target: $0)) }),
            in: goal.kind.range,
            step: goal.kind.step
        ) {
            LabeledContent("Yıllık hedef", value: goal.text(for: goal.target))
        }
        .accessibilityIdentifier("goal-stepper")
    }
}

private struct YearSummary: View {
    let stats: ReadingStats
    let goal: ReadingGoal

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 16))
            : AnyLayout(HStackLayout(spacing: 20))

        VStack(alignment: .leading, spacing: 20) {
            layout {
                ring
                VStack(alignment: .leading, spacing: 10) {
                    figure("\(stats.totalBooks)", "kitap (tüm zamanlar)")
                    figure(stats.totalPages.formatted(.number.locale(Constants.locale)), "sayfa (tüm zamanlar)")
                    if stats.totalMinutes > 0 {
                        figure(stats.totalMinutes.formatted(.number.locale(Constants.locale)), "dakika dinleme")
                    }
                    if stats.rereadCount > 0 { figure("\(stats.rereadCount)", "tekrar okuma") }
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
                .trim(from: 0, to: min(Double(goal.done(in: stats)) / Double(max(goal.target, 1)), 1))
                .stroke(Theme.primary, style: StrokeStyle(lineWidth: 12, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: 0) {
                Text(goal.done(in: stats).formatted(.number.locale(Constants.locale)))
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
                    .font(.system(.largeTitle, design: .rounded).weight(.bold))
                    .foregroundStyle(Theme.textPrimary)
                Text("/ \(goal.text(for: goal.target))")
                    .font(.caption)
                    .foregroundStyle(Theme.textSecondary)
            }
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
        }
        .frame(width: 128, height: 128)
        .padding(6)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(String(stats.year)) hedefi \(goal.text(for: goal.target)), tamamlanan \(goal.text(for: goal.done(in: stats)))")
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
