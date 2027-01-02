import SwiftUI

struct FriendsView: View {
    let isSelected: Bool

    @EnvironmentObject private var social: SocialViewModel
    @State private var isAdding = false
    @State private var isEditingProfile = false
    @State private var removal: SocialViewModel.Person?
    @State private var invitedUsername = ""
    @EnvironmentObject private var session: UserSessionManager
    @EnvironmentObject private var router: AppRouter

    var body: some View {
        NavigationStack {
            ScrollView {
                content
                    .padding(.horizontal, Constants.UI.spacing)
                    .padding(.bottom, 24)
            }
            .screenBackground()
            .navigationTitle("Arkadaşlar")
            .navigationDestination(for: SocialViewModel.Person.self) { FriendLibraryView(person: $0) }
            .navigationDestination(for: FriendBook.self) { BookDetailView(book: $0.shared.book, friend: $0) }
            .navigationDestination(for: BookClass.self) { BookDetailView(book: $0) }
            .navigationDestination(for: BuddyReadLink.self) { BuddyReadView(id: $0.id) }
            .toolbar {
                if social.profile != nil {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Arkadaş ekle", systemImage: "person.badge.plus") { isAdding = true }
                            .accessibilityIdentifier("add-friend")
                    }
                }
            }
        }
        .sheet(isPresented: $isAdding, onDismiss: {
            social.resetSearch()
            invitedUsername = ""
        }) { AddFriendSheet(username: invitedUsername) }
        .onChange(of: router.destination, initial: true) { openInvite() }
        .onChange(of: social.profile) { openInvite() }
        .onChange(of: isSelected) { openInvite() }
        .sheet(isPresented: $isEditingProfile) { SocialProfileSheet() }
        .confirmationDialog(
            removal.map { "\($0.name) engeli kaldırılsın mı?" } ?? "",
            isPresented: Binding(get: { removal != nil }, set: { if !$0 { removal = nil } }),
            titleVisibility: .visible,
            presenting: removal
        ) { person in
            Button("Engeli kaldır") { social.remove(person) }
            Button("Vazgeç", role: .cancel) {}
        } message: { _ in
            Text("Yeniden arkadaşlık isteği gönderebilir.")
        }
    }

    /// Davet bağlantısı; profil henüz yoksa oluşturulana dek bekler
    private func openInvite() {
        // Gizli sekmeden açılan sayfa görünmez; önce sekmenin seçilmesi beklenir
        guard isSelected, case .invite(let username) = router.destination, social.profile != nil else { return }
        router.destination = nil
        invitedUsername = username
        isAdding = true
    }

    @ViewBuilder
    private var content: some View {
        if session.account?.isGuest == true {
            MessageState(
                title: "Arkadaşların için giriş yap",
                message: "Kütüphaneni paylaşmak ve birlikte okumak için hesap gerekir. Cihazdaki kitapların giriş yapınca hesabına aktarılabilir.",
                systemImage: "person.2.fill",
                actionTitle: "Giriş yap",
                action: session.leaveGuestMode
            )
        } else {
            accountContent
        }
    }

    @ViewBuilder
    private var accountContent: some View {
        if let message = social.errorMessage {
            MessageState(title: "Arkadaşların yüklenemedi", message: message, systemImage: "wifi.exclamationmark", actionTitle: "Tekrar dene", action: social.reload)
        } else if social.isLoading {
            ProgressView().controlSize(.large).frame(maxWidth: .infinity, minHeight: 280)
        } else if let profile = social.profile {
            // Kişi bölüm değiştirince aynı kimlikle taşınır; LazyVStack bu durumda satırı çizmeyebiliyor
            VStack(alignment: .leading, spacing: 10) {
                ownCard(profile)
                if !social.incoming.isEmpty {
                    title("Gelen istekler")
                    ForEach(social.incoming) { IncomingRequestRow(person: $0) }
                }
                if !social.buddyReads.isEmpty {
                    title("Birlikte okuma")
                    ForEach(social.buddyReads) { BuddyReadRow(read: $0) }
                }
                title("Arkadaşların")
                if social.friends.isEmpty {
                    MessageState(
                        title: "Henüz arkadaşın yok",
                        message: "Kullanıcı adıyla ekle; kabul edince birbirinizin kütüphanesini görürsünüz.",
                        systemImage: "person.2",
                        actionTitle: "Arkadaş ekle"
                    ) { isAdding = true }
                }
                ForEach(social.friends) { person in
                    NavigationLink(value: person) {
                        PersonRow(person: person) {
                            Image(systemName: "chevron.right")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(Theme.textSecondary)
                                .accessibilityHidden(true)
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("friend-\(person.uid)")
                }
                if !social.outgoing.isEmpty {
                    title("Yanıt bekleyenler")
                    ForEach(social.outgoing) { person in
                        PersonRow(person: person) {
                            Button("Geri al") { social.remove(person) }
                                .font(.subheadline.weight(.semibold))
                                .frame(minHeight: 44)
                                .accessibilityIdentifier("cancel-\(person.uid)")
                        }
                    }
                }
                if !social.blocked.isEmpty {
                    title("Engellediklerin")
                    ForEach(social.blocked) { person in
                        PersonRow(person: person) {
                            Button("Kaldır") { removal = person }
                                .font(.subheadline.weight(.semibold))
                                .frame(minHeight: 44)
                                .accessibilityIdentifier("unblock-\(person.uid)")
                        }
                    }
                }
            }
        } else {
            MessageState(
                title: "Arkadaşlarınla birlikte oku",
                message: "Bir kullanıcı adı seç, arkadaşlarını ekle ve birbirinizin kütüphanesine göz at.",
                systemImage: "person.2.fill",
                actionTitle: "Profil oluştur"
            ) { isEditingProfile = true }
        }
    }

    private func title(_ text: String) -> some View {
        SectionHeader(title: text).padding(.top, 14)
    }

    private func ownCard(_ profile: UserProfile) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 14) {
                Avatar(name: profile.displayName, url: profile.photoURL, size: 52)
                VStack(alignment: .leading, spacing: 2) {
                    Text(profile.displayName).font(.headline).foregroundStyle(Theme.textPrimary)
                    Text("@\(profile.username)").font(.subheadline).foregroundStyle(Theme.textSecondary)
                }
                .accessibilityElement(children: .combine)
                Spacer(minLength: 0)
            }
            if !profile.sharesLibrary {
                Label("Kütüphaneni arkadaşların göremiyor", systemImage: "eye.slash")
                    .font(.subheadline)
                    .foregroundStyle(Theme.textSecondary)
            }
            if profile.sharesLibrary, social.publishFailed {
                VStack(alignment: .leading, spacing: 4) {
                    Label("Son değişikliklerin arkadaşlarına ulaşmadı. Yeniden denenecek.", systemImage: "exclamationmark.icloud")
                        .font(.subheadline)
                        .foregroundStyle(Theme.textSecondary)
                    Button("Şimdi dene", action: social.retryPublish)
                        .font(.subheadline.weight(.semibold))
                        .frame(minHeight: 44)
                }
            }
            HStack(spacing: 10) {
                Button("Düzenle") { isEditingProfile = true }
                    .buttonStyle(FilledButtonStyle(kind: .secondary))
                    .accessibilityIdentifier("edit-social-profile")
                ShareLink(item: Constants.Web.invite(username: profile.username), message: Text("BookTracker'da beni ekle: @\(profile.username)")) { Text("Davet et") }
                    .buttonStyle(FilledButtonStyle(kind: .secondary))
            }
        }
        .cardStyle()
    }
}

private struct PersonRow<Accessory: View>: View {
    let person: SocialViewModel.Person
    @ViewBuilder let accessory: Accessory

    var body: some View {
        HStack(spacing: 12) {
            PersonLabel(name: person.name, username: person.profile?.username, photoURL: person.profile?.photoURL)
            Spacer(minLength: 0)
            accessory
        }
        .cardStyle(padding: 12)
        .contentShape(Rectangle())
    }
}

private struct PersonLabel: View {
    let name: String
    let username: String?
    let photoURL: URL?

    var body: some View {
        HStack(spacing: 12) {
            Avatar(name: name, url: photoURL, size: 44)
            VStack(alignment: .leading, spacing: 2) {
                Text(name).font(.headline).foregroundStyle(Theme.textPrimary)
                if let username {
                    Text("@\(username)").font(.subheadline).foregroundStyle(Theme.textSecondary)
                }
            }
            .multilineTextAlignment(.leading)
        }
        .accessibilityElement(children: .combine)
    }
}

private struct IncomingRequestRow: View {
    let person: SocialViewModel.Person
    @EnvironmentObject private var social: SocialViewModel
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 10)) : AnyLayout(HStackLayout(spacing: 10))
        VStack(alignment: .leading, spacing: 12) {
            PersonLabel(name: person.name, username: person.profile?.username, photoURL: person.profile?.photoURL)
            layout {
                Button("Kabul et") { social.accept(person) }
                    .buttonStyle(FilledButtonStyle())
                    .accessibilityIdentifier("accept-\(person.uid)")
                Button("Reddet") { social.decline(person) }
                    .buttonStyle(FilledButtonStyle(kind: .secondary))
                    .accessibilityIdentifier("decline-\(person.uid)")
            }
            SafetyMenu(person: person) {
                Label("Engelle ya da şikâyet et", systemImage: "exclamationmark.shield")
                    .font(.subheadline)
                    .foregroundStyle(Theme.textSecondary)
                    .frame(minHeight: 44)
            }
        }
        .cardStyle()
    }
}

/// Engelleme ve şikâyet; gelen istekte de arkadaşın sayfasında da aynıdır
struct SafetyMenu<Content: View>: View {
    let person: SocialViewModel.Person
    var onBlock: () -> Void = {}
    @ViewBuilder let label: Content

    @EnvironmentObject private var social: SocialViewModel
    @State private var isConfirmingBlock = false
    @State private var isReported = false

    var body: some View {
        Menu {
            Menu("Şikâyet et", systemImage: "flag") {
                ForEach(Friendship.ReportReason.allCases) { reason in
                    Button(reason.title) { social.report(person.uid, profile: person.profile, reason: reason) { isReported = $0 } }
                }
            }
            Button("Engelle", systemImage: "nosign", role: .destructive) { isConfirmingBlock = true }
        } label: {
            label
        }
        .accessibilityIdentifier("safety-\(person.uid)")
        .alert("\(person.name) engellensin mi?", isPresented: $isConfirmingBlock) {
            Button("Engelle", role: .destructive) {
                social.block(person)
                onBlock()
            }
            Button("Vazgeç", role: .cancel) {}
        } message: {
            Text("Kütüphaneni göremez ve sana yeni istek gönderemez.")
        }
        .alert("Şikâyetin alındı", isPresented: $isReported) {
            Button("Tamam", role: .cancel) {}
        } message: {
            Text("İnceleyeceğiz. Bu kişiyi ayrıca engelleyebilirsin.")
        }
    }
}

// MARK: - Arkadaş ekleme

private struct AddFriendSheet: View {
    @EnvironmentObject private var social: SocialViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var username: String
    @State private var isReported = false
    @FocusState private var isFocused: Bool

    init(username: String) {
        _username = State(initialValue: username)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    TextField("Kullanıcı adı", text: $username)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .submitLabel(.search)
                        .focused($isFocused)
                        .onSubmit(search)
                        .onChange(of: username) {
                            isReported = false
                            social.searchTextChanged(to: username)
                        }
                        .accessibilityIdentifier("friend-username")
                        .cardStyle()
                    Button("Ara", action: search)
                        .buttonStyle(FilledButtonStyle())
                        .disabled(username.isEmpty || social.searchState == .searching)
                        .accessibilityIdentifier("find-friend")
                    result
                    if let message = social.actionErrorMessage {
                        Text(message).font(.subheadline).foregroundStyle(Theme.destructive)
                    }
                }
                .padding(20)
            }
            .screenBackground()
            .navigationTitle("Arkadaş ekle")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Kapat") { dismiss() } }
            }
        }
        .onAppear { username.isEmpty ? isFocused = true : search() }
    }

    private func search() {
        isFocused = false
        social.search(username)
    }

    @ViewBuilder
    private var result: some View {
        switch social.searchState {
        case .idle:
            Text("Arkadaşının kullanıcı adını tam olarak yaz.")
                .font(.subheadline)
                .foregroundStyle(Theme.textSecondary)
        case .searching:
            ProgressView().frame(maxWidth: .infinity)
        case .notFound:
            Text("Bu kullanıcı adında biri yok.").font(.subheadline).foregroundStyle(Theme.textSecondary)
        case .failed(let message):
            Text(message).font(.subheadline).foregroundStyle(Theme.destructive)
        case .found(let profile):
            VStack(alignment: .leading, spacing: 14) {
                PersonLabel(name: profile.displayName, username: profile.username, photoURL: profile.photoURL)
                relationView(for: profile)
                if social.relation(to: profile.uid) != .myself {
                    Menu {
                        ForEach(Friendship.ReportReason.allCases) { reason in
                            Button(reason.title) { social.report(profile.uid, profile: profile, reason: reason) { isReported = $0 } }
                        }
                    } label: {
                        Label(isReported ? "Şikâyetin alındı" : "Şikâyet et", systemImage: "flag")
                            .font(.subheadline)
                            .foregroundStyle(Theme.textSecondary)
                            .frame(minHeight: 44)
                    }
                    .disabled(isReported)
                }
            }
            .cardStyle()
        }
    }

    @ViewBuilder
    private func relationView(for profile: UserProfile) -> some View {
        switch social.relation(to: profile.uid) {
        case .none:
            Button("İstek gönder") { social.sendRequest(to: profile.uid) }
                .buttonStyle(FilledButtonStyle())
                .accessibilityIdentifier("send-request")
        case .incoming:
            Button("İsteğini kabul et") { social.sendRequest(to: profile.uid) }
                .buttonStyle(FilledButtonStyle())
        case .requested: note("İstek gönderildi", "paperplane.fill")
        case .friend: note("Zaten arkadaşsınız", "checkmark.circle.fill")
        case .blocked: note("Bu kişiyi engelledin", "nosign")
        case .myself: note("Bu senin kullanıcı adın", "person.fill")
        }
    }

    private func note(_ text: String, _ image: String) -> some View {
        Label(text, systemImage: image)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Theme.textSecondary)
    }
}

// MARK: - Profil

private struct SocialProfileSheet: View {
    @EnvironmentObject private var social: SocialViewModel
    @EnvironmentObject private var session: UserSessionManager
    @Environment(\.dismiss) private var dismiss
    @State private var username = ""
    @State private var displayName = ""
    @State private var sharesLibrary = false

    var body: some View {
        NavigationStack {
            Form {
                Group {
                    Section {
                        TextField("Görünen ad", text: $displayName)
                            .textContentType(.name)
                            .accessibilityIdentifier("social-display-name")
                        TextField("Kullanıcı adı", text: $username)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            // Türkçe harf ve boşluklar yazılırken dönüştürülür; kaydedilecek ad ekranda görünür
                            .onChange(of: username) { username = Username.normalized(username) }
                            .accessibilityIdentifier("social-username")
                    } footer: {
                        VStack(alignment: .leading, spacing: 6) {
                            if let message = social.profileErrorMessage {
                                Text(message)
                                    .foregroundStyle(Theme.destructive)
                                    .accessibilityIdentifier("social-profile-error")
                            }
                            Text("Kullanıcı adını bilen herkes adını ve profil fotoğrafını görebilir.")
                                .foregroundStyle(Theme.textSecondary)
                        }
                    }
                    Section {
                        Toggle("Kütüphanemi arkadaşlarımla paylaş", isOn: $sharesLibrary)
                            .accessibilityIdentifier("share-library")
                    } footer: {
                        Text("Arkadaşların kitap listelerini, kaldığın sayfayı ve puanlarını görür. Okuma notların, yorumların ve gizlediğin kitaplar sana özel kalır. İstediğin zaman kapatabilirsin.")
                            .foregroundStyle(Theme.textSecondary)
                    }
                }
                .listRowBackground(Theme.card)
            }
            .scrollContentBackground(.hidden)
            .screenBackground()
            .navigationTitle("Arkadaş profili")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Vazgeç") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Kaydet", action: save)
                        .disabled(social.isSavingProfile || username.isEmpty)
                        .accessibilityIdentifier("save-social-profile")
                }
            }
        }
        .interactiveDismissDisabled(social.isSavingProfile)
        .onAppear(perform: fill)
    }

    private func fill() {
        social.profileErrorMessage = nil
        username = social.profile?.username ?? ""
        displayName = social.profile?.displayName ?? session.account?.name ?? ""
        sharesLibrary = social.profile?.sharesLibrary ?? false
    }

    private func save() {
        social.saveProfile(
            username: username,
            displayName: displayName,
            photoURL: session.account?.photoURL,
            sharesLibrary: sharesLibrary
        ) { if $0 { dismiss() } }
    }
}
