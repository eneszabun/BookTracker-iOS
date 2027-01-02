import FirebaseAuth
import XCTest
@testable import BookTracker_iOS

/// Arkadaşlık akışını gerçek güvenlik kurallarıyla Firestore emülatöründe dener
final class SocialIntegrationTests: XCTestCase {
    private let service = FirestoreSocialService()
    private let run = String(UUID().uuidString.prefix(8)).lowercased()

    override func setUpWithError() throws {
        try super.setUpWithError()
        try XCTSkipUnless(ProcessInfo.processInfo.environment["FIRESTORE_EMULATOR_HOST"] != nil, "Firebase emülatörü çalışmıyor")
        AuthEmulator.configure()
    }

    private func wait<T>(_ operation: (@escaping (Result<T, Error>) -> Void) -> Void) throws -> T {
        let finished = expectation(description: "işlem")
        var outcome: Result<T, Error>?
        operation {
            outcome = $0
            finished.fulfill()
        }
        wait(for: [finished], timeout: 40)
        return try XCTUnwrap(outcome).get()
    }

    @discardableResult
    private func signIn(_ name: String, creating: Bool = false) throws -> String {
        try? Auth.auth().signOut()
        return try wait { done in
            let handler: (AuthDataResult?, Error?) -> Void = { result, error in
                if let error { done(.failure(error)) } else { done(.success(result?.user.uid ?? "")) }
            }
            let email = "\(name)-\(run)@example.com"
            if creating {
                Auth.auth().createUser(withEmail: email, password: "emulator-only", completion: handler)
            } else {
                Auth.auth().signIn(withEmail: email, password: "emulator-only", completion: handler)
            }
        }
    }

    private func firstValue<T>(
        of observe: (@escaping (Result<T, Error>) -> Void) -> LibraryObservation, where condition: @escaping (T) -> Bool
    ) -> T? {
        var value: T?
        let arrived = expectation(description: "değer")
        arrived.assertForOverFulfill = false
        let observation = observe {
            guard case .success(let new) = $0, condition(new) else { return }
            value = new
            arrived.fulfill()
        }
        wait(for: [arrived], timeout: 20)
        return withExtendedLifetime(observation) { value }
    }

    private func saveProfile(_ username: String, shares: Bool = true) throws {
        let _: Void = try wait {
            service.saveProfile(username: username, displayName: "Deneme", photoURL: URL(string: "https://lh3.googleusercontent.com/a/b"), sharesLibrary: shares, completion: $0)
        }
    }

    func testFriendshipJourneyAgainstRealRules() throws {
        let first = "a_\(run)", second = "b_\(run)"
        let ayse = try signIn("ayse", creating: true)
        try saveProfile(first)
        let book = BookClass(
            id: "/works/OL1W", title: "Huzur", authors: ["Tanpınar"], description: "", imageLinks: nil, averageRating: nil,
            language: "tr", publishedDate: "1949", publisher: nil, categories: nil, pageCount: 391, isbn: nil,
            industryIdentifiers: nil, userRating: 5, userReview: "gizli", ratingsAverage: nil, firstPublishYear: nil,
            editionCount: nil, authorKey: nil
        )
        var copies = (0..<180).map { index -> BookClass in
            var copy = book
            copy.title = "Kitap \(index)"
            return copy
        }
        let _: Void = try wait { service.publish(SharedLibrary(reading: [book], wantToRead: [], read: copies), completion: $0) }
        copies.removeLast(60)
        let library = SharedLibrary(reading: [book], wantToRead: [], read: copies)
        let _: Void = try wait { service.publish(library, completion: $0) }

        let mert = try signIn("mert", creating: true)
        XCTAssertThrowsError(try saveProfile(first)) { XCTAssertEqual($0 as? SocialServiceError, .usernameTaken) }
        try saveProfile(second)
        try saveProfile("\(second)x")
        try saveProfile(second)
        XCTAssertThrowsError(try wait { service.fetchLibrary(of: ayse, completion: $0) } as SharedLibrary?) {
            XCTAssertTrue($0.isPermissionDenied, "\($0)")
        }
        let found: UserProfile? = try wait { service.findProfile(username: first, completion: $0) }
        XCTAssertEqual(found?.uid, ayse)
        let missing: UserProfile? = try wait { service.findProfile(username: "\(second)x", completion: $0) }
        XCTAssertNil(missing, "Bırakılan kullanıcı adı serbest kalmalı")
        let _: Void = try wait { service.sendRequest(to: ayse, completion: $0) }

        try signIn("ayse")
        let friendship = Friendship(members: [ayse, mert], requestedBy: mert, status: .pending)
        var received: [Friendship] = []
        let arrived = expectation(description: "istek")
        arrived.assertForOverFulfill = false
        let observation = service.observeFriendships {
            if case .success(let list) = $0, !list.isEmpty {
                received = list
                arrived.fulfill()
            }
        }
        wait(for: [arrived], timeout: 20)
        XCTAssertEqual(received, [friendship])
        let _: Void = try wait { service.accept(friendship, completion: $0) }

        try signIn("mert")
        let shared: SharedLibrary? = try wait { service.fetchLibrary(of: ayse, completion: $0) }
        XCTAssertEqual(shared, library)

        // Birlikte okuma: davet, kabul, ilerleme, not
        let _: Void = try wait { service.startBuddyRead(with: ayse, book: SharedBook(book), percent: 10, completion: $0) }
        try signIn("ayse")
        let read = try XCTUnwrap(firstValue(of: service.observeBuddyReads) { !$0.isEmpty }?.first)
        XCTAssertEqual(read.progress, [mert: 10])
        let _: Void = try wait { service.acceptBuddyRead(read, percent: 40, completion: $0) }
        let _: Void = try wait { service.addBuddyNote("not", percent: 40, to: read, completion: $0) }
        let notes = try XCTUnwrap(firstValue(of: { self.service.observeBuddyNotes(of: read, onChange: $0) }) { !$0.isEmpty })
        XCTAssertEqual(notes.map(\.percent), [40])
        let _: Void = try wait { service.report(mert, profile: nil, reason: .other, completion: $0) }
        let _: Void = try wait { service.report(mert, profile: nil, reason: .other, completion: $0) }

        let _: Void = try wait { service.block(friendship, completion: $0) }
        try signIn("mert")
        XCTAssertThrowsError(try wait { service.sendRequest(to: ayse, completion: $0) } as Void)
        // Engellenen kişi de hesabını silebilmeli
        let _: Void = try wait { service.deleteAllSocialData(completion: $0) }
        try signIn("ayse")
        let _: Void = try wait { service.deleteAllSocialData(completion: $0) }
        let removed: UserProfile? = try wait { service.findProfile(username: first, completion: $0) }
        XCTAssertNil(removed)
        withExtendedLifetime(observation) {}
    }
}

enum AuthEmulator {
    /// Emülatör ayarı süreç boyunca yalnızca bir kez, ilk Auth işleminden önce yapılabilir
    private static let once: Void = Auth.auth().useEmulator(withHost: "127.0.0.1", port: 9099)

    static func configure() { once }
}
