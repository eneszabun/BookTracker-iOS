import GoogleSignIn
import SwiftUI

@main
struct BookTrackerApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @StateObject private var sessionManager = UserSessionManager()
    
    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(sessionManager)
                .environmentObject(AppRouter.shared)
                .onOpenURL { url in
                    if !GIDSignIn.sharedInstance.handle(url) { AppRouter.shared.open(url) }
                }
        }
    }
}
