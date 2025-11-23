import SwiftUI

struct RootView: View {
    @EnvironmentObject var sessionManager: UserSessionManager
    
    var body: some View {
        if sessionManager.isUserLoggedIn {
            HomeView()
        } else {
            AuthenticationView()
        }
    }
}

#Preview {
    RootView()
        .environmentObject(UserSessionManager())
}
