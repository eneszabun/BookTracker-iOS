import FirebaseAuth
import XCTest
@testable import BookTracker_iOS

/// Gerçek Firestore ve Auth emülatörüne karşı çalışır; güvenlik kuralları da etkindir.
/// `FIRESTORE_EMULATOR_HOST` tanımlı değilse atlanır (CI'da her zaman tanımlıdır).
final class FirestoreIntegrationTests: XCTestCase {
    private let service = FirestoreService()
    private var observations: [BookList: LibraryObservation] = [:]
    private var latest: [BookList: Result<[BookClass], Error>] = [:]

    override func setUpWithError() throws {
        try super.setUpWithError()
        try XCTSkipUnless(
            ProcessInfo.processInfo.environment["FIRESTORE_EMULATOR_HOST"] != nil,
            "Firebase emülatörü çalışmıyor"
        )
        AuthEmulator.configure()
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
        wait(for: [finished], timeout: 40)
        return try XCTUnwrap(outcome).get()
    }

    /// Uygulamadaki gibi listeleri test boyunca dinler ve beklenen duruma gelmesini bekler
    @discardableResult
    private func waitForBooks(
        in list: BookList,
        _ expected: String,
        file: StaticString = #filePath,
        line: UInt = #line,
        where condition: @escaping ([BookClass]) -> Bool
    ) -> [BookClass] {
        if observations[list] == nil {
            observations[list] = service.observe(list) { [weak self] in self?.latest[list] = $0 }
        }
        let deadline = Date().addingTimeInterval(20)
        while Date() < deadline {
            if case .success(let books)? = latest[list], condition(books) { return books }
            RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        }
        XCTFail("\(expected) — son durum: \(String(describing: latest[list]))", file: file, line: line)
        return []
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
        waitForBooks(in: .wantToRead, "Kitap okunacaklara eklenmeli") { $0.map(\.id) == [book.id] }

        let started = try wait { service.startReading(book, completion: $0) }
        XCTAssertEqual(started.currentPage, 0)
        waitForBooks(in: .wantToRead, "Başlanan kitap okunacaklardan çıkmalı") { $0.isEmpty }

        _ = try wait { service.addReadingEntry(for: book, pagesRead: 30, note: "ilk not", completion: $0) }
        // Eski, ilerlemesiz kopyayla yapılan ikinci giriş önceki girişi ezmemeli
        let second = try wait { service.addReadingEntry(for: book, pagesRead: 20, note: nil, completion: $0) }
        XCTAssertEqual(second.currentPage, 50)

        let mistake = try XCTUnwrap(second.readingEntries?.last)
        let corrected = try wait { service.removeReadingEntry(mistake.id, from: book, completion: $0) }
        XCTAssertEqual(corrected.currentPage, 30)
        waitForBooks(in: .currentlyReading, "Yalnızca ilk giriş kalmalı") { $0.first?.readingEntries?.map(\.note) == ["ilk not"] }

        let finished = try wait { service.addReadingEntry(for: book, pagesRead: 70, note: nil, completion: $0) }
        XCTAssertEqual(finished.readingStatus, .read)
        waitForBooks(in: .currentlyReading, "Biten kitap okunuyordan çıkmalı") { $0.isEmpty }

        let _: Void = try wait {
            service.updateReadMeta(for: book, rating: 5, updateRating: true, review: "Çok iyi", updateReview: true, completion: $0)
        }
        let stored = try XCTUnwrap(waitForBooks(in: .read, "Puan ve yorum günlüğü silmeden kaydedilmeli") {
            $0.first?.userRating == 5 && $0.first?.userReview == "Çok iyi" && $0.first?.readingEntries?.count == 2
        }.first)

        // Tekrar okuma: eski kayıt durur, bitince günlükler birleşir
        _ = try wait { service.startReading(stored, completion: $0) }
        waitForBooks(in: .currentlyReading, "Tekrar okuma başlamalı") { $0.count == 1 }
        waitForBooks(in: .read, "Eski kayıt durmalı") { $0.count == 1 }
        let reread = try wait { service.markAsRead(stored, readDate: Date(), completion: $0) }
        XCTAssertEqual(reread.userRating, 5)
        waitForBooks(in: .currentlyReading, "Tekrar okuma bitmeli") { $0.isEmpty }
        waitForBooks(in: .read, "Önceki günlük korunmalı") { $0.first?.readingEntries?.count == 2 }
    }

    func testRemovingLastEntryEmptiesLog() throws {
        let book = makeBook()
        _ = try wait { service.startReading(book, completion: $0) }
        let updated = try wait { service.addReadingEntry(for: book, pagesRead: 10, note: nil, completion: $0) }
        let entry = try XCTUnwrap(updated.readingEntries?.first)
        _ = try wait { service.removeReadingEntry(entry.id, from: book, completion: $0) }

        waitForBooks(in: .currentlyReading, "Günlük boşalmalı") {
            $0.count == 1 && $0[0].readingEntries?.isEmpty ?? true && $0[0].currentPage ?? 0 == 0
        }
    }

    func testCoverUpdate() throws {
        let book = makeBook(pageCount: 100)
        let _: Void = try wait { service.add(book, to: .wantToRead, completion: $0) }
        let links = ImageLinks(smallThumbnail: nil, thumbnail: "https://kapak.invalid/1.jpg")
        let _: Void = try wait { service.updateCover(for: book.id, in: [.wantToRead], imageLinks: links, completion: $0) }
        waitForBooks(in: .wantToRead, "Kapak kaydedilmeli") { $0.first?.imageLinks?.thumbnail == links.thumbnail }
    }

    func testPageCountUpdateAndRemoval() throws {
        let book = makeBook(pageCount: nil)
        _ = try wait { service.startReading(book, completion: $0) }
        let _: Void = try wait { service.updatePageCount(for: book.id, pageCount: 250, completion: $0) }
        waitForBooks(in: .currentlyReading, "Sayfa sayısı kaydedilmeli") { $0.first?.pageCount == 250 }

        let _: Void = try wait { service.remove(book.id, from: .currentlyReading, completion: $0) }
        waitForBooks(in: .currentlyReading, "Kitap kaldırılmalı") { $0.isEmpty }
    }

    func testDeletingAccountDataEmptiesEveryList() throws {
        for (index, list) in BookList.allCases.enumerated() {
            let _: Void = try wait { service.add(makeBook(id: "kitap\(index)"), to: list, completion: $0) }
            waitForBooks(in: list, "Kitap eklenmeli") { $0.count == 1 }
        }
        let _: Void = try wait { service.deleteAllUserData(completion: $0) }
        for list in BookList.allCases {
            waitForBooks(in: list, "Liste boşalmalı") { $0.isEmpty }
        }
    }

    func testSignedOutUserGetsError() throws {
        try Auth.auth().signOut()
        var result: Result<[BookClass], Error>?
        _ = service.observe(.read) { result = $0 }
        XCTAssertThrowsError(try XCTUnwrap(result).get())
        XCTAssertThrowsError(try wait { service.startReading(makeBook(), completion: $0) })
    }
}
