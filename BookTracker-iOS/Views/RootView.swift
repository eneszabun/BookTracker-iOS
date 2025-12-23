import SwiftUI

struct RootView: View {
    @EnvironmentObject var sessionManager: UserSessionManager
    @AppStorage("appColorScheme") private var appColorScheme: String = "system"
    
    var body: some View {
        if sessionManager.isUserLoggedIn {
            HomeView()
                .preferredColorScheme(colorScheme)
        } else {
            AuthenticationView()
                .preferredColorScheme(colorScheme)
        }
    }
    
    private var colorScheme: ColorScheme? {
        switch appColorScheme {
        case "light": return .light
        case "dark": return .dark
        default: return nil
        }
    }
}

#Preview {
    RootView()
        .environmentObject(UserSessionManager())
}
