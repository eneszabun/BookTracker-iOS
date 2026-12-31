import SwiftUI

struct MainTabView: View {
    enum Tab: Hashable { case today, library, discover, friends, profile }

    @StateObject private var library = LibraryViewModel()
    @StateObject private var social = SocialViewModel()
    @State private var tab: Tab = .today
    @State private var librarySection: BookList = .currentlyReading

    var body: some View {
        TabView(selection: $tab) {
            TodayView(
                onDiscover: { tab = .discover },
                onOpenLibrary: { section in
                    librarySection = section
                    tab = .library
                }
            )
            .tabItem { Label("Bugün", systemImage: "sun.max.fill") }
            .tag(Tab.today)

            LibraryView(section: $librarySection, onDiscover: { tab = .discover })
                .tabItem { Label("Kütüphane", systemImage: "books.vertical.fill") }
                .tag(Tab.library)

            DiscoverView()
                .tabItem { Label("Keşfet", systemImage: "magnifyingglass") }
                .tag(Tab.discover)

            FriendsView()
                .tabItem { Label("Arkadaşlar", systemImage: "person.2.fill") }
                .badge(social.incoming.count)
                .tag(Tab.friends)

            ProfileView()
                .tabItem { Label("Profil", systemImage: "person.crop.circle.fill") }
                .tag(Tab.profile)
        }
        .environmentObject(library)
        .environmentObject(social)
        .overlay(alignment: .bottom) {
            if let message = library.actionErrorMessage ?? social.actionErrorMessage {
                ErrorBanner(message: message) {
                    library.actionErrorMessage = nil
                    social.actionErrorMessage = nil
                }
                    // Sekme çubuğunun üstünde durur; gezinme düğmelerini kapatmaz
                    .padding(.bottom, 72)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.spring(duration: 0.35), value: library.actionErrorMessage ?? social.actionErrorMessage)
        .onAppear {
            library.onChange = { [weak social] in social?.libraryDidChange($0) }
            social.start()
            library.start()
        }
    }
}
