import SwiftUI

struct HomeView: View {
    @EnvironmentObject var sessionManager: UserSessionManager
    @State private var selectedTab = 0
    
    var body: some View {
        TabView(selection: $selectedTab) {
            BooksView()
                .tabItem {
                    Label("Kitaplar", systemImage: "books.vertical.fill")
                }
                .tag(0)
            
            WantToReadView()
                .tabItem {
                    Label("Okunacak", systemImage: "bookmark.fill")
                }
                .tag(1)
            
            ProfileView()
                .tabItem {
                    Label("Profil", systemImage: "person.fill")
                }
                .tag(2)
            
            SettingsView()
                .tabItem {
                    Label("Ayarlar", systemImage: "gear")
                }
                .tag(3)
        }
        .background(Theme.backgroundColor.ignoresSafeArea())
        .tint(Theme.accentColor)
    }
}

#Preview {
    HomeView()
        .environmentObject(UserSessionManager())
}
