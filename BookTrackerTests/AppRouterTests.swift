import XCTest
@testable import BookTracker_iOS

final class AppRouterTests: XCTestCase {
    private func destination(_ text: String) -> AppRouter.Destination? {
        URL(string: text).flatMap(AppRouter.destination)
    }

    func testLinks() {
        XCTAssertEqual(destination("booktracker://u/ayse_k"), .invite(username: "ayse_k"))
        XCTAssertEqual(destination(Constants.Web.invite(username: "ayse").absoluteString), .invite(username: "ayse"))
        XCTAssertEqual(destination("booktracker://okuma-ekle"), .addEntry)
        for text in ["https://baska.site/u/ayse", "booktracker://u/a", "booktracker://u/ayse/x", "booktracker://silme", "mailto:a@b.c"] {
            XCTAssertNil(destination(text), text)
        }
    }

    func testGuestSessionAndExpiredSession() {
        let defaults = UserDefaults(suiteName: "misafir-test")!
        defaults.removePersistentDomain(forName: "misafir-test")
        let auth = StubAuthService(isSignedIn: false)
        func makeSession() -> UserSessionManager {
            UserSessionManager(authService: auth, libraryService: InMemoryLibraryService(), socialService: InMemorySocialService(), guestLibrary: LocalLibraryService(fileURL: nil), defaults: defaults)
        }
        let session = makeSession()
        XCTAssertNil(session.account)
        session.continueAsGuest()
        XCTAssertEqual(session.account?.isGuest, true)
        XCTAssertEqual(makeSession().account?.isGuest, true, "Misafir modu yeniden açılışta sürmeli")
        session.leaveGuestMode()
        XCTAssertNil(makeSession().account)
    }
}
