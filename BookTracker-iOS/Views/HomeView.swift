import SwiftUI

struct HomeView: View {
    @EnvironmentObject var sessionManager: UserSessionManager
    @State private var selectedTab = 0
    
    var body: some View {
        TabView(selection: $selectedTab) {
            DashboardView(
                onOpenLibrary: { selectedTab = 1 },
                onOpenWantToRead: { selectedTab = 3 },
                onOpenProfile: { selectedTab = 4 }
            )
                .tabItem {
                    Label("Ana Sayfa", systemImage: "house.fill")
                }
                .tag(0)
            
            LibraryView()
                .tabItem {
                    Label("Kütüphanem", systemImage: "books.vertical.fill")
                }
                .tag(1)
            
            BooksView()
                .tabItem {
                    Label("Keşfet", systemImage: "safari.fill")
                }
                .tag(2)
            
            WantToReadView()
                .tabItem {
                    Label("Okunacak", systemImage: "bookmark.fill")
                }
                .tag(3)
            
            ProfileView()
                .tabItem {
                    Label("Profil", systemImage: "person.fill")
                }
                .tag(4)
        }
        .background(Theme.backgroundColor.ignoresSafeArea())
        .tint(Theme.accentColor)
    }
}

#Preview {
    HomeView()
        .environmentObject(UserSessionManager())
}
