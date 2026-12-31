import XCTest
@testable import BookTracker_iOS

final class BookClassTests: XCTestCase {

    // MARK: - Yardımcılar

    /// Testler için temel bir kitap üretir. İlgili alanlar test içinde ezilir.
    private func makeBook(
        pageCount: Int? = nil,
        currentPage: Int? = nil,
        readingEntries: [ReadingEntry]? = nil
    ) -> BookClass {
        BookClass(
            id: "OL123W",
            title: "Test Kitabı",
            authors: ["Yazar"],
            description: "Açıklama",
            imageLinks: nil,
            averageRating: nil,
            language: "tr",
            publishedDate: "2020",
            publisher: nil,
            categories: nil,
            pageCount: pageCount,
            isbn: nil,
            industryIdentifiers: nil,
            userRating: nil,
            userReview: nil,
            ratingsAverage: nil,
            firstPublishYear: nil,
            editionCount: nil,
            authorKey: nil,
            readingStatus: nil,
            currentPage: currentPage,
            readDate: nil,
            startedReadingDate: nil,
            readingEntries: readingEntries
        )
    }

    // MARK: - addingReadingEntry

    func testAddingReadingEntryToEmptyLog() {
        let book = makeBook(pageCount: 300)
        let entry = ReadingEntry(pagesRead: 40, note: "İlk oturum")

        let updated = book.addingReadingEntry(entry)

        XCTAssertEqual(updated.readingEntries?.count, 1)
        XCTAssertEqual(updated.readingEntries?.first?.id, entry.id)
        // currentPage tüm girişlerin toplamından türetilir
        XCTAssertEqual(updated.currentPage, 40)
    }

    func testAddingReadingEntryAccumulatesCurrentPage() {
        var book = makeBook(pageCount: 300)
        book = book.addingReadingEntry(ReadingEntry(pagesRead: 40))
        book = book.addingReadingEntry(ReadingEntry(pagesRead: 35))
        book = book.addingReadingEntry(ReadingEntry(pagesRead: 25))

        XCTAssertEqual(book.readingEntries?.count, 3)
        // currentPage her zaman toplam (tek kaynak): 40 + 35 + 25
        XCTAssertEqual(book.currentPage, 100)
    }

    func testAddingReadingEntryDoesNotMutateOriginal() {
        let book = makeBook(pageCount: 300, currentPage: 0, readingEntries: [])
        _ = book.addingReadingEntry(ReadingEntry(pagesRead: 10))

        // Immutable-copy: orijinal değişmez
        XCTAssertEqual(book.readingEntries?.count, 0)
        XCTAssertEqual(book.currentPage, 0)
    }

    // MARK: - updatingUserMeta

    func testUpdatingUserMetaSetsRatingAndReview() {
        let book = makeBook()
        let updated = book.updatingUserMeta(userRating: 4, userReview: "Beğendim")

        XCTAssertEqual(updated.userRating, 4)
        XCTAssertEqual(updated.userReview, "Beğendim")
        // Diğer alanlar korunur
        XCTAssertEqual(updated.id, book.id)
        XCTAssertEqual(updated.title, book.title)
    }

    func testUpdatingUserMetaCanClearValues() {
        let book = makeBook().updatingUserMeta(userRating: 5, userReview: "eski")
        let cleared = book.updatingUserMeta(userRating: nil, userReview: nil)

        XCTAssertNil(cleared.userRating)
        XCTAssertNil(cleared.userReview)
    }

    // MARK: - updatingReadingProgress

    func testUpdatingReadingProgressUpdatesOnlyProvidedFields() {
        let started = Date(timeIntervalSince1970: 1_600_000_000)
        let book = makeBook(pageCount: 300, currentPage: 10)

        let updated = book.updatingReadingProgress(
            status: .reading,
            currentPage: 120,
            startedReadingDate: started
        )

        XCTAssertEqual(updated.readingStatus, .reading)
        XCTAssertEqual(updated.currentPage, 120)
        XCTAssertEqual(updated.startedReadingDate, started)
        // Geçilmeyen alanlar (readDate) nil kalır
        XCTAssertNil(updated.readDate)
    }

    func testUpdatingReadingProgressWithNilLeavesFieldsUnchanged() {
        let book = makeBook(pageCount: 300, currentPage: 55)
            .updatingReadingProgress(status: .reading)

        // Hiçbir alan verilmezse mevcut değerler korunur
        let unchanged = book.updatingReadingProgress()

        XCTAssertEqual(unchanged.currentPage, 55)
        XCTAssertEqual(unchanged.readingStatus, .reading)
    }

    // MARK: - readingProgressPercentage

    func testProgressPercentageNormal() {
        let book = makeBook(pageCount: 200, currentPage: 50)
        XCTAssertEqual(book.readingProgressPercentage, 25.0, accuracy: 0.0001)
    }

    func testProgressPercentageNilPageCountReturnsZero() {
        let book = makeBook(pageCount: nil, currentPage: 50)
        XCTAssertEqual(book.readingProgressPercentage, 0)
    }

    func testProgressPercentageZeroPageCountReturnsZero() {
        let book = makeBook(pageCount: 0, currentPage: 50)
        XCTAssertEqual(book.readingProgressPercentage, 0)
    }

    func testProgressPercentageNilCurrentPageReturnsZero() {
        let book = makeBook(pageCount: 200, currentPage: nil)
        XCTAssertEqual(book.readingProgressPercentage, 0)
    }

    func testProgressPercentageIsCappedAtHundred() {
        // currentPage toplam sayfayı aşsa bile %100 ile sınırlanır
        let book = makeBook(pageCount: 200, currentPage: 250)
        XCTAssertEqual(book.readingProgressPercentage, 100.0, accuracy: 0.0001)
    }

    func testProgressPercentageExactlyComplete() {
        let book = makeBook(pageCount: 200, currentPage: 200)
        XCTAssertEqual(book.readingProgressPercentage, 100.0, accuracy: 0.0001)
    }

    // MARK: - remainingPages

    func testRemainingPagesNormal() {
        let book = makeBook(pageCount: 200, currentPage: 50)
        XCTAssertEqual(book.remainingPages, 150)
    }

    func testRemainingPagesNilPageCountReturnsNil() {
        let book = makeBook(pageCount: nil, currentPage: 50)
        XCTAssertNil(book.remainingPages)
    }

    func testRemainingPagesNilCurrentPageReturnsNil() {
        let book = makeBook(pageCount: 200, currentPage: nil)
        XCTAssertNil(book.remainingPages)
    }

    func testRemainingPagesNeverNegative() {
        // currentPage toplam sayfayı aşsa bile kalan sayfa 0'ın altına inmez
        let book = makeBook(pageCount: 200, currentPage: 250)
        XCTAssertEqual(book.remainingPages, 0)
    }

    func testRemainingPagesExactlyComplete() {
        let book = makeBook(pageCount: 200, currentPage: 200)
        XCTAssertEqual(book.remainingPages, 0)
    }

    // MARK: - startingReading / finishingReading

    func testStartingReadingClearsPreviousReadingLog() {
        var finished = makeBook(pageCount: 100, currentPage: 100, readingEntries: [ReadingEntry(pagesRead: 100)])
        finished.readDate = Date(timeIntervalSince1970: 1_000)
        let start = Date(timeIntervalSince1970: 2_000)

        let restarted = finished.startingReading(at: start)

        XCTAssertEqual(restarted.readingStatus, .reading)
        XCTAssertEqual(restarted.startedReadingDate, start)
        XCTAssertEqual(restarted.currentPage, 0)
        XCTAssertNil(restarted.readDate)
        XCTAssertNil(restarted.readingEntries)
        // İlk yeni giriş kitabı bitirmemeli
        XCTAssertEqual(restarted.addingReadingEntry(ReadingEntry(pagesRead: 10)).currentPage, 10)
    }

    func testFinishingReadingKeepsEntriesOfBothReadings() {
        let old = ReadingEntry(id: "old", pagesRead: 100, note: "ilk okuma")
        let shared = ReadingEntry(id: "shared", pagesRead: 5)
        let new = ReadingEntry(id: "new", pagesRead: 100)
        let previous = makeBook(pageCount: 100, readingEntries: [old, shared])
            .updatingUserMeta(userRating: 4, userReview: "Güzel")
        let reading = makeBook(pageCount: 100, currentPage: 100, readingEntries: [shared, new])
            .updatingUserMeta(userRating: 1, userReview: nil)

        let finished = reading.finishingReading(at: Date(), previousRead: previous)

        XCTAssertEqual(finished.readingEntries?.map { $0.id }, ["old", "shared", "new"])
        XCTAssertEqual(finished.readingStatus, .read)
        XCTAssertEqual(finished.userRating, 4)
        XCTAssertEqual(finished.userReview, "Güzel")
    }

    func testFinishingReadingForFirstTimeKeepsLog() {
        let entry = ReadingEntry(pagesRead: 40, note: "not")
        let finished = makeBook(pageCount: 100, currentPage: 40, readingEntries: [entry])
            .finishingReading(at: Date(), previousRead: nil)

        XCTAssertEqual(finished.readingEntries, [entry])
        XCTAssertEqual(finished.currentPage, 100)
    }
}
