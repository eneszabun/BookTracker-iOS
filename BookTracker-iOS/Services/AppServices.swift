import Foundation

/// Uygulamanın kullandığı servislerin tek kurulum noktası
struct AppServices {
    let auth: AuthService
    let library: LibraryService
    let guestLibrary: LocalLibraryService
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
            guestLibrary: .guest,
            social: FirestoreSocialService(),
            googleBooks: CachedBookSearchService(base: GoogleBooksService()),
            openLibrary: CachedBookDetailService(base: OpenLibraryService())
        )
    }()
}
