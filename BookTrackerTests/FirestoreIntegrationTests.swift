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

    private func perform(_ operation: LibraryOperation, on book: BookClass) throws -> BookClass {
        try wait { service.perform(operation, on: book, completion: $0) }.book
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

        let started = try perform(.start(book), on: book)
        XCTAssertEqual(started.currentPage, 0)
        waitForBooks(in: .wantToRead, "Başlanan kitap okunacaklardan çıkmalı") { $0.isEmpty }

        _ = try perform(.add(ReadingEntry(pagesRead: 30, note: "ilk not"), to: book), on: book)
        // Eski, ilerlemesiz kopyayla yapılan ikinci giriş önceki girişi ezmemeli
        let second = try perform(.add(ReadingEntry(pagesRead: 20, note: nil), to: book), on: book)
        XCTAssertEqual(second.currentPage, 50)

        let mistake = try XCTUnwrap(second.readingEntries?.last)
        let corrected = try perform(.edit(in: .currentlyReading) { $0.removingReadingEntry(id: mistake.id) }, on: book)
        XCTAssertEqual(corrected.currentPage, 30)
        waitForBooks(in: .currentlyReading, "Yalnızca ilk giriş kalmalı") { $0.first?.readingEntries?.map(\.note) == ["ilk not"] }

        let finished = try perform(.add(ReadingEntry(pagesRead: 70, note: nil), to: book), on: book)
        XCTAssertEqual(finished.readingStatus, .read)
        waitForBooks(in: .currentlyReading, "Biten kitap okunuyordan çıkmalı") { $0.isEmpty }

        let _: Void = try wait {
            service.updateReadMeta(for: book, rating: 5, updateRating: true, review: "Çok iyi", updateReview: true, completion: $0)
        }
        let stored = try XCTUnwrap(waitForBooks(in: .read, "Puan ve yorum günlüğü silmeden kaydedilmeli") {
            $0.first?.userRating == 5 && $0.first?.userReview == "Çok iyi" && $0.first?.readingEntries?.count == 2
        }.first)

        // Tekrar okuma: eski kayıt durur, bitince günlükler birleşir
        _ = try perform(.start(stored), on: stored)
        waitForBooks(in: .currentlyReading, "Tekrar okuma başlamalı") { $0.count == 1 }
        waitForBooks(in: .read, "Eski kayıt durmalı") { $0.count == 1 }
        let reread = try perform(.finish(stored, at: Date()), on: stored)
        XCTAssertEqual(reread.userRating, 5)
        waitForBooks(in: .currentlyReading, "Tekrar okuma bitmeli") { $0.isEmpty }
        waitForBooks(in: .read, "Önceki günlük korunmalı") { $0.first?.readingEntries?.count == 2 }
        XCTAssertEqual(reread.completedReadings.count, 2, "Her okuma ayrı kayıt olmalı")
    }

    func testAbandonKeepsLogAndResumes() throws {
        let book = makeBook()
        _ = try perform(.start(book), on: book)
        _ = try perform(.add(ReadingEntry(pagesRead: 30, note: "not"), to: book), on: book)
        _ = try perform(.abandon(book), on: book)
        waitForBooks(in: .abandoned, "Günlük korunmalı") { $0.first?.readingEntries?.first?.note == "not" && $0.first?.currentPage == 30 }
        waitForBooks(in: .currentlyReading, "Okunuyordan çıkmalı") { $0.isEmpty }
        XCTAssertEqual(try perform(.start(book), on: book).currentPage, 30)
        waitForBooks(in: .abandoned, "Devam edilen kitap yarımdan çıkmalı") { $0.isEmpty }
    }

    func testNewFieldsGoalsQueueAndImportAgainstRules() throws {
        var goals: [Int: ReadingGoal] = [:]
        let observation = service.observeGoals { if case .success(let value) = $0 { goals = value } }
        defer { withExtendedLifetime(observation) {} }
        let _: Void = try wait { service.saveGoal(ReadingGoal(kind: .pages, target: 5000), for: 2026, completion: $0) }
        let _: Void = try wait { service.saveGoal(ReadingGoal(kind: .days, target: 200), for: 2027, completion: $0) }
        let deadline = Date().addingTimeInterval(10)
        while goals.count < 2, Date() < deadline { RunLoop.main.run(until: Date().addingTimeInterval(0.05)) }
        XCTAssertEqual(goals[2026], ReadingGoal(kind: .pages, target: 5000))
        XCTAssertEqual(goals[2027]?.kind, .days)

        let first = makeBook(id: "a"), second = makeBook(id: "b")
        let _: Void = try wait { service.importBooks([first, second].map { ListedBook(list: .wantToRead, book: $0) }, completion: $0) }
        let _: Void = try wait { service.updateQueue(["a": 1, "b": 0], completion: $0) }
        let changes: [BookChange] = [
            .tags(["ödünç"]), .hidden(true), .unit(.minutes), .duration(600),
            .details(title: "Düzeltilmiş", authors: ["Yazar"], publisher: nil, isbn: "9789750719387", pageCount: 90)
        ]
        for change in changes {
            let _: Void = try wait { service.update("a", in: [.wantToRead], change: change, completion: $0) }
        }
        waitForBooks(in: .wantToRead, "Yeni alanlar yazılmalı") { books in
            guard let book = books.first(where: { $0.id == "a" }) else { return false }
            return book.queueOrder == 1 && book.tags == ["ödünç"] && book.isHidden == true && book.totalAmount == 600
                && book.title == "Düzeltilmiş" && book.publisher == nil && book.pageCount == 90
        }
    }

    func testRemovingLastEntryEmptiesLog() throws {
        let book = makeBook()
        _ = try perform(.start(book), on: book)
        let updated = try perform(.add(ReadingEntry(pagesRead: 10, note: nil), to: book), on: book)
        let entry = try XCTUnwrap(updated.readingEntries?.first)
        _ = try perform(.edit(in: .currentlyReading) { $0.removingReadingEntry(id: entry.id) }, on: book)

        waitForBooks(in: .currentlyReading, "Günlük boşalmalı") {
            $0.count == 1 && $0[0].readingEntries?.isEmpty ?? true && $0[0].currentPage ?? 0 == 0
        }
    }

    func testCoverUpdate() throws {
        let book = makeBook(pageCount: 100)
        let _: Void = try wait { service.add(book, to: .wantToRead, completion: $0) }
        let links = ImageLinks(smallThumbnail: nil, thumbnail: "https://kapak.invalid/1.jpg")
        let _: Void = try wait { service.update(book.id, in: [.wantToRead], change: .cover(links), completion: $0) }
        waitForBooks(in: .wantToRead, "Kapak kaydedilmeli") { $0.first?.imageLinks?.thumbnail == links.thumbnail }
    }

    func testPageCountUpdateAndRemoval() throws {
        let book = makeBook(pageCount: nil)
        _ = try perform(.start(book), on: book)
        let _: Void = try wait { service.update(book.id, in: [.currentlyReading], change: .pageCount(250), completion: $0) }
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
        XCTAssertThrowsError(try perform(.start(makeBook()), on: makeBook()))
    }
}
