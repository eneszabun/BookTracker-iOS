import SwiftUI

struct RootView: View {
    @EnvironmentObject private var session: UserSessionManager
    @AppStorage(Constants.Preferences.colorScheme) private var colorSchemeName = "system"

    var body: some View {
        Group {
            if let account = session.account {
                // Hesap değiştiğinde önceki kullanıcının listeleri bellekte kalmasın
                MainTabView(account: account).id(account.uid)
            } else {
                WelcomeView()
            }
        }
        .environment(\.locale, Constants.locale)
        .tint(Theme.primary)
        .preferredColorScheme(colorScheme)
    }

    private var colorScheme: ColorScheme? {
        switch colorSchemeName {
        case "light": return .light
        case "dark": return .dark
        default: return nil
        }
    }
}
