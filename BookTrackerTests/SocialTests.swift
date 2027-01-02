import XCTest
@testable import BookTracker_iOS

final class SocialTests: XCTestCase {
    private func profile(_ uid: String, shares: Bool = true) -> UserProfile {
        UserProfile(uid: uid, username: uid, displayName: uid.capitalized, photoURL: nil, sharesLibrary: shares)
    }

    private func book(_ id: String, note: String? = nil) -> BookClass {
        var book = BookClass(
            id: id, title: "Kitap \(id)", authors: ["Yazar"], description: "Uzun açıklama", imageLinks: nil,
            averageRating: 4, language: "tr", publishedDate: "2020", publisher: nil, categories: ["Roman"],
            pageCount: 200, isbn: nil, industryIdentifiers: nil, userRating: 5, userReview: "gizli yorum",
            ratingsAverage: nil, firstPublishYear: nil, editionCount: nil, authorKey: nil
        )
        if let note { book = book.addingReadingEntry(ReadingEntry(pagesRead: 30, note: note)) }
        return book
    }

    private func drain(_ seconds: TimeInterval = 0.05) {
        RunLoop.main.run(until: Date().addingTimeInterval(seconds))
    }

    private func makeViewModel(_ service: InMemorySocialService) -> SocialViewModel {
        let viewModel = SocialViewModel(service: service, publishDelay: 0.02)
        viewModel.start()
        drain()
        return viewModel
    }

    // MARK: - Kullanıcı adı

    func testUsernameNormalization() {
        XCTAssertEqual(Username.normalized(" @Ayşe Işık "), "ayseisik")
        XCTAssertEqual(Username.normalized("İBRAHİM_ÇĞÖÜ"), "ibrahim_cgou")
        XCTAssertTrue(Username.isValid("ali_42"))
        XCTAssertFalse(Username.isValid("al"))
        XCTAssertFalse(Username.isValid("ayşe"))
        XCTAssertFalse(Username.isValid(String(repeating: "a", count: 21)))
    }

    func testFriendshipIdDoesNotDependOnWhoAsks() {
        XCTAssertEqual(
            Friendship(members: ["b", "a"], requestedBy: "b", status: .pending).id,
            Friendship(members: ["a", "b"], requestedBy: "a", status: .pending).id
        )
    }

    // MARK: - Paylaşılan veri

    func testSharedLibraryNeverContainsNotesOrReviews() throws {
        let library = SharedLibrary(reading: [book("1", note: "gizli not")], wantToRead: [], read: [book("2")])
        let text = try XCTUnwrap(String(data: JSONEncoder().encode(library), encoding: .utf8))
        XCTAssertFalse(text.contains("gizli"))
        XCTAssertEqual(library.reading.first?.currentPage, 30)
        XCTAssertEqual(library.read.first?.rating, 5)
    }

    func testAddingFriendsBookDoesNotCarryTheirProgress() {
        let shared = SharedBook(book("1", note: "x"))
        XCTAssertNil(shared.book.currentPage)
        XCTAssertNil(shared.book.userRating)
        XCTAssertEqual(shared.friendsCopy.currentPage, 30)
        XCTAssertEqual(shared.book.pageCount, 200)
    }

    func testLongListsAreCappedButCounted() {
        let books = (0..<2_050).map { book("\($0)") }
        let library = SharedLibrary(reading: [], wantToRead: [], read: books)
        XCTAssertEqual(library.books(in: .read).count, SharedLibrary.listLimit)
        XCTAssertEqual(library.count(in: .read), 2_050)
    }

    // MARK: - Arkadaşlık akışı

    func testRequestAcceptAndViewLibrary() {
        let service = InMemorySocialService(
            currentUserId: "ayse",
            profiles: [profile("ayse"), profile("mert")],
            libraries: ["mert": SharedLibrary(reading: [], wantToRead: [book("1")], read: [])]
        )
        let ayse = makeViewModel(service)
        ayse.search("@Mert")
        drain()
        XCTAssertEqual(ayse.searchState, .found(profile("mert")))
        XCTAssertEqual(ayse.relation(to: "mert"), .none)

        ayse.search("mert")
        ayse.searchTextChanged(to: "mert")
        drain()
        XCTAssertEqual(ayse.searchState, .found(profile("mert")), "Geç gelen bildirim aramayı silmemeli")
        ayse.searchTextChanged(to: "mer")
        XCTAssertEqual(ayse.searchState, .idle)

        ayse.sendRequest(to: "mert")
        drain()
        XCTAssertEqual(ayse.relation(to: "mert"), .requested)
        XCTAssertEqual(ayse.outgoing.map(\.name), ["Mert"])

        let early = FriendLibraryViewModel(uid: "mert", service: service)
        early.load()
        drain()
        XCTAssertNil(early.library)
        XCTAssertEqual(early.errorMessage, SocialServiceError.libraryUnavailable.errorDescription)

        service.currentUserId = "mert"
        let mert = makeViewModel(service)
        XCTAssertEqual(mert.incoming.map(\.uid), ["ayse"])
        // İki taraf da istek göndermeye kalkarsa mevcut istek kabul edilir
        mert.sendRequest(to: "ayse")
        drain()
        XCTAssertEqual(mert.friends.map(\.uid), ["ayse"])

        service.currentUserId = "ayse"
        let friend = FriendLibraryViewModel(uid: "mert", service: service)
        friend.load()
        drain()
        XCTAssertEqual(friend.library?.wantToRead.map(\.id), ["1"])
    }

    func testBlockedPersonSeesNothingAndCannotAskAgain() throws {
        let service = InMemorySocialService(
            currentUserId: "ayse",
            profiles: [profile("ayse"), profile("mert")],
            friendships: [Friendship(members: ["ayse", "mert"], requestedBy: "mert", status: .accepted)]
        )
        let ayse = makeViewModel(service)
        ayse.block(try XCTUnwrap(ayse.friends.first))
        drain()
        XCTAssertTrue(ayse.friends.isEmpty)
        XCTAssertEqual(ayse.blocked.map(\.uid), ["mert"])

        service.currentUserId = "mert"
        let mert = makeViewModel(service)
        XCTAssertTrue(mert.friends.isEmpty && mert.blocked.isEmpty)
        mert.sendRequest(to: "ayse")
        drain()
        XCTAssertEqual(mert.actionErrorMessage, SocialServiceError.requestRejected.errorDescription)
    }

    func testCannotAddYourself() {
        let viewModel = makeViewModel(InMemorySocialService(currentUserId: "ayse", profiles: [profile("ayse")]))
        XCTAssertEqual(viewModel.relation(to: "ayse"), .myself)
    }

    // MARK: - Profil

    func testProfileValidationAndTakenUsername() {
        let viewModel = makeViewModel(InMemorySocialService(currentUserId: "ayse", profiles: [profile("mert")]))
        XCTAssertNil(viewModel.profile)
        XCTAssertFalse(viewModel.isLoading)

        viewModel.saveProfile(username: "a", displayName: "Ayşe", photoURL: nil, sharesLibrary: true)
        XCTAssertEqual(viewModel.profileErrorMessage, SocialServiceError.invalidUsername.errorDescription)
        viewModel.saveProfile(username: "ayse", displayName: "  ", photoURL: nil, sharesLibrary: true)
        XCTAssertNotNil(viewModel.profileErrorMessage)
        viewModel.saveProfile(username: "mert", displayName: "Ayşe", photoURL: nil, sharesLibrary: true)
        drain()
        XCTAssertEqual(viewModel.profileErrorMessage, SocialServiceError.usernameTaken.errorDescription)

        viewModel.saveProfile(username: "Ayşe", displayName: "Ayşe", photoURL: nil, sharesLibrary: true)
        drain()
        XCTAssertNil(viewModel.profileErrorMessage)
        XCTAssertEqual(viewModel.profile?.username, "ayse")
    }

    func testReservedAndOffensiveNamesAreRejected() {
        for name in ["BookTracker Destek", "ADMIN", "Yönetici", "admin_1", "Siktir"] { XCTAssertFalse(Username.isAllowedName(name), name) }
        for name in ["Badminton", "Desteksiz", "Ayşe Işık", "resmiye"] { XCTAssertTrue(Username.isAllowedName(name), name) }
        let viewModel = makeViewModel(InMemorySocialService(currentUserId: "ayse"))
        viewModel.saveProfile(username: "ayse", displayName: "Destek", photoURL: nil, sharesLibrary: false)
        XCTAssertEqual(viewModel.profileErrorMessage, SocialServiceError.forbiddenName.errorDescription)
    }

    func testOnlyGooglePhotosArePublished() {
        XCTAssertNotNil(UserProfile.allowedPhotoURL(URL(string: "https://lh3.googleusercontent.com/a/b")))
        for text in ["https://x.y/a.jpg", "http://lh3.googleusercontent.com/a", "https://googleusercontent.com.x.y/a"] {
            XCTAssertNil(UserProfile.allowedPhotoURL(URL(string: text)), text)
        }
    }

    func testDeclinedPersonCannotAskAgain() throws {
        let service = InMemorySocialService(currentUserId: "ayse", profiles: [profile("ayse"), profile("mert")], friendships: [
            Friendship(members: ["ayse", "mert"], requestedBy: "mert", status: .pending)
        ])
        let ayse = makeViewModel(service)
        let person = try XCTUnwrap(ayse.incoming.first)
        ayse.report(person.uid, profile: person.profile, reason: .name) { XCTAssertTrue($0) }
        ayse.decline(person)
        drain()
        XCTAssertTrue(ayse.incoming.isEmpty)
        XCTAssertEqual(service.reportedUsers, ["mert"])

        service.currentUserId = "mert"
        let mert = makeViewModel(service)
        mert.sendRequest(to: "ayse")
        drain()
        XCTAssertEqual(mert.actionErrorMessage, SocialServiceError.requestRejected.errorDescription)
    }

    // MARK: - Birlikte okuma

    func testBuddyReadSharesProgressAndHidesNotesAhead() throws {
        let service = InMemorySocialService(currentUserId: "ayse", profiles: [profile("ayse"), profile("mert")], friendships: [
            Friendship(members: ["ayse", "mert"], requestedBy: "mert", status: .accepted)
        ])
        let ayse = makeViewModel(service)
        let reading = book("1").startingReading(at: Date()).addingReadingEntry(ReadingEntry(pagesRead: 100))
        ayse.ownBooksDidChange([reading])
        ayse.startBuddyRead(reading, with: try XCTUnwrap(ayse.friends.first)) { XCTAssertTrue($0) }
        drain()

        service.currentUserId = "mert"
        let mert = makeViewModel(service)
        let invited = try XCTUnwrap(mert.buddyReads.first)
        XCTAssertEqual(invited.progress, ["ayse": 50])
        mert.acceptBuddyRead(invited)
        drain()
        // Başka baskı, başka sayfa sayısı; karşılaştırma yüzdeyle yapılır
        var other = book("2")
        other.title = book("1").title
        other.pageCount = 400
        mert.ownBooksDidChange([other.startingReading(at: Date()).addingReadingEntry(ReadingEntry(pagesRead: 40))])
        drain()
        XCTAssertEqual(service.buddyReads.first?.progress, ["ayse": 50, "mert": 10])

        service.currentUserId = "ayse"
        ayse.addBuddyNote("ileride", to: try XCTUnwrap(service.buddyReads.first)) { XCTAssertTrue($0) }
        drain()
        let notes = try XCTUnwrap(service.buddyNotes[invited.id])
        XCTAssertEqual(BuddyRead.visibleNotes(notes, for: "mert", percent: 10).hidden.map(\.percent), [50])
        XCTAssertEqual(BuddyRead.visibleNotes(notes, for: "mert", percent: 50).shown.count, 1)
        XCTAssertEqual(BuddyRead.visibleNotes(notes, for: "ayse", percent: 0).shown.count, 1)

        ayse.block(try XCTUnwrap(ayse.friends.first))
        drain()
        XCTAssertTrue(service.buddyReads.isEmpty && service.buddyNotes.isEmpty)
    }

    // MARK: - Yayımlama

    func testLongLibraryIsSplitAndOnlyChangedPartDiffers() {
        let books = (0..<450).map { book("\($0)") }
        let library = SharedLibrary(reading: [], wantToRead: [], read: books)
        let (head, parts) = library.split()
        XCTAssertEqual(head.read.count, SharedLibrary.headSize)
        XCTAssertEqual(parts.count, 4)
        XCTAssertEqual(head.joined(with: parts), library)
        var changed = books
        changed[60].userRating = 1
        let other = SharedLibrary(reading: [], wantToRead: [], read: changed).split()
        XCTAssertEqual(parts.filter { other.parts[$0.key] != $0.value }.map(\.key), ["read-0"])
    }

    func testFailedPublishIsRetried() {
        let service = InMemorySocialService(currentUserId: "ayse", profiles: [profile("ayse")], failsWrites: true)
        let viewModel = SocialViewModel(service: service, publishDelay: 0.01, retryDelay: 0.05)
        viewModel.start()
        viewModel.libraryDidChange(SharedLibrary(reading: [book("1")], wantToRead: [], read: []))
        drain(0.04)
        XCTAssertTrue(viewModel.publishFailed)
        service.failsWrites = false
        drain(0.3)
        XCTAssertFalse(viewModel.publishFailed)
        XCTAssertEqual(service.publishCount, 1)
    }

    func testLibraryIsPublishedOnceForRapidChangesAndOnlyWhenShared() {
        let service = InMemorySocialService(currentUserId: "ayse", profiles: [profile("ayse", shares: false)])
        let viewModel = makeViewModel(service)
        let first = SharedLibrary(reading: [book("1")], wantToRead: [], read: [])
        let second = SharedLibrary(reading: [book("1")], wantToRead: [book("2")], read: [])

        viewModel.libraryDidChange(first)
        drain()
        XCTAssertEqual(service.publishCount, 0, "Paylaşım kapalıyken hiçbir şey gönderilmemeli")

        viewModel.saveProfile(username: "ayse", displayName: "Ayşe", photoURL: nil, sharesLibrary: true)
        drain()
        XCTAssertEqual(service.libraries["ayse"], first)

        viewModel.libraryDidChange(first)
        viewModel.libraryDidChange(second)
        viewModel.libraryDidChange(second)
        drain()
        XCTAssertEqual(service.publishCount, 2)
        XCTAssertEqual(service.libraries["ayse"], second)

        viewModel.saveProfile(username: "ayse", displayName: "Ayşe", photoURL: nil, sharesLibrary: false)
        drain()
        XCTAssertNil(service.libraries["ayse"])
    }

    func testLibraryIsNotPublishedBeforeListsLoad() {
        let library = LibraryViewModel(service: InMemoryLibraryService(failsLoading: true))
        var changes = 0
        library.onChange = { _ in changes += 1 }
        library.start()
        drain()
        XCTAssertEqual(changes, 0, "Yüklenemeyen liste arkadaşlara boş kütüphane olarak gitmemeli")
        library.reload()
        drain()
        XCTAssertGreaterThan(changes, 0)
    }

    // MARK: - Hesap

    func testDeletingAccountRemovesSocialDataFirst() {
        let social = InMemorySocialService(profiles: [profile("test"), profile("mert")], friendships: [
            Friendship(members: ["test", "mert"], requestedBy: "mert", status: .accepted)
        ])
        let library = InMemoryLibraryService(lists: [.read: [book("1")]])
        let session = UserSessionManager(authService: StubAuthService(isSignedIn: true), libraryService: library, socialService: social)

        social.failsWrites = true
        session.deleteAccount()
        drain()
        XCTAssertNotNil(session.account)
        XCTAssertEqual(library.books(in: .read).count, 1)

        social.failsWrites = false
        session.deleteAccount()
        drain()
        XCTAssertNil(session.account)
        XCTAssertTrue(library.books(in: .read).isEmpty)
        XCTAssertNil(social.profiles["test"])
        XCTAssertTrue(social.friendships.isEmpty)
    }

    func testSignInErrorsCarryACodeForSupport() {
        XCTAssertTrue(NSError(domain: "FIRAuthErrorDomain", code: 17006).userFacingMessage.contains("17006"))
        XCTAssertTrue(NSError(domain: "FIRAuthErrorDomain", code: 17004).userFacingMessage.contains("17004"))
    }
}
