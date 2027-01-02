import SwiftUI

struct MainTabView: View {
    enum Tab: Hashable { case today, library, discover, friends, profile }

    let account: UserAccount

    @StateObject private var library: LibraryViewModel
    @StateObject private var social = SocialViewModel()
    @EnvironmentObject private var router: AppRouter
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var tab: Tab = .today
    @State private var librarySection: BookList = .currentlyReading
    @State private var opensEntry = false
    @State private var offersGuestImport = false

    private let guestLibrary = AppServices.shared.guestLibrary

    init(account: UserAccount) {
        self.account = account
        _library = StateObject(wrappedValue: LibraryViewModel(
            service: account.isGuest ? AppServices.shared.guestLibrary : AppServices.shared.library
        ))
    }

    var body: some View {
        TabView(selection: $tab) {
            TodayView(
                onDiscover: { tab = .discover },
                onOpenLibrary: { section in
                    librarySection = section
                    tab = .library
                },
                opensEntry: $opensEntry
            )
            .tabItem { Label("Bugün", systemImage: "sun.max.fill") }
            .tag(Tab.today)

            LibraryView(section: $librarySection, onDiscover: { tab = .discover })
                .tabItem { Label("Kütüphane", systemImage: "books.vertical.fill") }
                .tag(Tab.library)

            DiscoverView()
                .tabItem { Label("Keşfet", systemImage: "magnifyingglass") }
                .tag(Tab.discover)

            FriendsView(isSelected: tab == .friends)
                .tabItem { Label("Arkadaşlar", systemImage: "person.2.fill") }
                .badge(social.incoming.count)
                .tag(Tab.friends)

            ProfileView()
                .tabItem { Label("Profil", systemImage: "person.crop.circle.fill") }
                .tag(Tab.profile)
        }
        .environmentObject(library)
        .environmentObject(social)
        .overlay(alignment: typeSize.isAccessibilitySize ? .top : .bottom) {
            if let message = library.actionErrorMessage ?? social.actionErrorMessage {
                ErrorBanner(message: message) {
                    library.actionErrorMessage = nil
                    social.actionErrorMessage = nil
                }
                    // Gezinme düğmelerini kapatmaz; büyük yazıda uzayınca işlem düğmelerini örtmesin diye üstte durur
                    .padding(typeSize.isAccessibilitySize ? .top : .bottom, typeSize.isAccessibilitySize ? 52 : 72)
                    .transition(.move(edge: typeSize.isAccessibilitySize ? .top : .bottom).combined(with: .opacity))
            }
        }
        .animation(.spring(duration: 0.35), value: library.actionErrorMessage ?? social.actionErrorMessage)
        .onAppear {
            library.onChange = { [social] in social.libraryDidChange($0) }
            if !account.isGuest { social.start() }
            library.start()
        }
        .onChange(of: library.currentlyReadingBooks + library.readBooks) { _, books in social.ownBooksDidChange(books) }
        .onChange(of: scenePhase) { if scenePhase == .active { library.refreshStats() } }
        .onChange(of: router.destination, initial: true) { _, destination in follow(destination) }
        .onChange(of: library.isLoading) {
            offersGuestImport = !account.isGuest && !library.isLoading && library.errorMessage == nil && !guestLibrary.allBooks.isEmpty
        }
        .alert("Cihazdaki kitapların aktarılsın mı?", isPresented: $offersGuestImport) {
            Button("Aktar") { library.importGuestLibrary(guestLibrary) }
            Button("Şimdi değil", role: .cancel) {}
        } message: {
            Text("Giriş yapmadan eklediğin \(guestLibrary.allBooks.count) kitap hesabına eklenir ve cihazdaki kopya silinir. Hesabında zaten olanlar atlanır.")
        }
    }

    private func follow(_ destination: AppRouter.Destination?) {
        switch destination {
        case .invite: tab = .friends
        case .addEntry:
            tab = .today
            opensEntry = true
            router.destination = nil
        case .today:
            tab = .today
            router.destination = nil
        case nil: break
        }
    }
}
