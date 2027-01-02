import Foundation

/// Uygulamanın kullandığı servislerin tek kurulum noktası
struct AppServices {
    let auth: AuthService
    let library: LibraryService
    let social: SocialService
    let googleBooks: BookSearchService
    let openLibrary: BookDetailProviding

    static let shared: AppServices = {
        #if DEBUG
        if let configuration = UITestConfiguration.current {
            return configuration.makeServices()
        }
        #endif
        return AppServices(
            auth: FirebaseAuthService(),
            library: FirestoreService(),
            social: FirestoreSocialService(),
            googleBooks: GoogleBooksService(),
            openLibrary: OpenLibraryService()
        )
    }()
}
