import UIKit
import FirebaseCore

class AppDelegate: UIResponder, UIApplicationDelegate {
    
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool {
        #if DEBUG
        if UITestConfiguration.current != nil { return true }
        #endif
        FirebaseApp.configure()
        Telemetry.applyPreferences()
        return true
    }
}
