import FirebaseAuth
import XCTest
@testable import BookTracker_iOS

/// Gerçek Firestore ve Auth emülatörüne karşı çalışır; güvenlik kuralları da etkindir.
/// `FIRESTORE_EMULATOR_HOST` tanımlı değilse atlanır (CI'da her zaman tanımlıdır).
final class FirestoreIntegrationTests: XCTestCase {
    private static var isAuthEmulatorConfigured = false
    private let service = FirestoreService()

    override func setUpWithError() throws {
        try super.setUpWithError()
        try XCTSkipUnless(
            ProcessInfo.processInfo.environment["FIRESTORE_EMULATOR_HOST"] != nil,
            "Firebase emülatörü çalışmıyor"
        )
        if !Self.isAuthEmulatorConfigured {
            Auth.auth().useEmulator(withHost: "127.0.0.1", port: 9099)
            Self.isAuthEmulatorConfigured = true
        }
        try? Auth.auth().signOut()
        let _: Void = try wait { done in
            Auth.auth().signInAnonymously { _, error in
                if let error {
                    done(.failure(error))
                } else {
                    done(.success(()))
                }
            }
        }
    }

    private func wait<T>(_ operation: (@escaping (Result<T, Error>) -> Void) -> Void) throws -> T {
        let finished = expectation(description: "işlem")
        var outcome: Result<T, Error>?
        operation {
            outcome = $0
            finished.fulfill()
        }
        wait(for: [finished], timeout: 20)
        return try XCTUnwrap(outcome).get()
    }

    private func books(in list: BookList) throws -> [BookClass] {
        var observation: LibraryObservation?
        let finished = expectation(description: "liste")
        finished.assertForOverFulfill = false
        var outcome: Result<[BookClass], Error>?
        observation = service.observe(list) {
            if outcome == nil { outcome = $0 }
            finished.fulfill()
        }
        wait(for: [finished], timeout: 20)
        withExtendedLifetime(observation) {}
        return try XCTUnwrap(outcome).get()
    }

    private func makeBook(id: String = "/works/OL1W", pageCount: Int? = 100) -> BookClass {
        BookClass(
            id: id, title: "Huzur", authors: ["Ahmet Hamdi Tanpınar"], description: "Açıklama", imageLinks: nil,
            averageRating: 4.5, language: "tur", publishedDate: "1949", publisher: "Yayınevi", categories: ["Roman"],
            pageCount: pageCount, isbn: nil, industryIdentifiers: nil, userRating: nil, userReview: nil,
            ratingsAverage: nil, firstPublishYear: 1949, editionCount: nil, authorKey: nil
        )
    }

    func testWholeJourneyAgainstRealFirestore() throws {
        let book = makeBook()
        let _: Void = try wait { service.add(book, to: .wantToRead, completion: $0) }
        XCTAssertEqual(try books(in: .wantToRead).map { $0.id }, [book.id])

        let started = try wait { service.startReading(book, completion: $0) }
        XCTAssertEqual(started.currentPage, 0)
        XCTAssertTrue(try books(in: .wantToRead).isEmpty)

        _ = try wait { service.addReadingEntry(for: book, pagesRead: 30, note: "ilk not", completion: $0) }
        // Eski, ilerlemesiz kopyayla yapılan ikinci giriş önceki girişi ezmemeli
        let second = try wait { service.addReadingEntry(for: book, pagesRead: 20, note: nil, completion: $0) }
        XCTAssertEqual(second.currentPage, 50)

        let mistake = try XCTUnwrap(second.readingEntries?.last)
        let corrected = try wait { service.removeReadingEntry(mistake.id, from: book, completion: $0) }
        XCTAssertEqual(corrected.currentPage, 30)
        XCTAssertEqual(try books(in: .currentlyReading).first?.readingEntries?.map { $0.note }, ["ilk not"])

        let finished = try wait { service.addReadingEntry(for: book, pagesRead: 70, note: nil, completion: $0) }
        XCTAssertEqual(finished.readingStatus, .read)
        XCTAssertTrue(try books(in: .currentlyReading).isEmpty)

        let _: Void = try wait {
            service.updateReadMeta(for: book, rating: 5, updateRating: true, review: "Çok iyi", updateReview: true, completion: $0)
        }
        let stored = try XCTUnwrap(try books(in: .read).first)
        XCTAssertEqual(stored.userRating, 5)
        XCTAssertEqual(stored.userReview, "Çok iyi")
        XCTAssertEqual(stored.readingEntries?.count, 2, "Puanlama günlüğü silmemeli")

        // Tekrar okuma: eski kayıt durur, bitince günlükler birleşir
        _ = try wait { service.startReading(stored, completion: $0) }
        XCTAssertEqual(try books(in: .read).count, 1)
        let reread = try wait { service.markAsRead(stored, readDate: Date(), completion: $0) }
        XCTAssertEqual(reread.userRating, 5)
        XCTAssertEqual(try books(in: .read).first?.readingEntries?.count, 2)
    }

    func testRemovingLastEntryEmptiesLog() throws {
        let book = makeBook()
        _ = try wait { service.startReading(book, completion: $0) }
        let updated = try wait { service.addReadingEntry(for: book, pagesRead: 10, note: nil, completion: $0) }
        let entry = try XCTUnwrap(updated.readingEntries?.first)
        _ = try wait { service.removeReadingEntry(entry.id, from: book, completion: $0) }

        let stored = try XCTUnwrap(try books(in: .currentlyReading).first)
        XCTAssertTrue(stored.readingEntries?.isEmpty ?? true)
        XCTAssertEqual(stored.currentPage ?? 0, 0)
    }

    func testPageCountUpdateAndRemoval() throws {
        let book = makeBook(pageCount: nil)
        _ = try wait { service.startReading(book, completion: $0) }
        let _: Void = try wait { service.updatePageCount(for: book.id, pageCount: 250, completion: $0) }
        XCTAssertEqual(try books(in: .currentlyReading).first?.pageCount, 250)

        let _: Void = try wait { service.remove(book.id, from: .currentlyReading, completion: $0) }
        XCTAssertTrue(try books(in: .currentlyReading).isEmpty)
    }

    func testDeletingAccountDataEmptiesEveryList() throws {
        for (index, list) in BookList.allCases.enumerated() {
            let _: Void = try wait { service.add(makeBook(id: "kitap\(index)"), to: list, completion: $0) }
        }
        let _: Void = try wait { service.deleteAllUserData(completion: $0) }
        for list in BookList.allCases {
            XCTAssertTrue(try books(in: list).isEmpty)
        }
    }

    func testSignedOutUserGetsError() throws {
        try Auth.auth().signOut()
        XCTAssertThrowsError(try books(in: .read))
        XCTAssertThrowsError(try wait { service.startReading(makeBook(), completion: $0) })
    }
}
