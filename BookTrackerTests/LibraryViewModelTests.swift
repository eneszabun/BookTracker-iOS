import XCTest
@testable import BookTracker_iOS

final class LibraryViewModelTests: XCTestCase {

    private func makeBook(id: String = "b1", title: String = "Kitap", pageCount: Int? = 100) -> BookClass {
        BookClass(
            id: id, title: title, authors: ["Yazar"], description: "", imageLinks: nil, averageRating: nil,
            language: "tr", publishedDate: "2020", publisher: nil, categories: nil, pageCount: pageCount,
            isbn: nil, industryIdentifiers: nil, userRating: nil, userReview: nil, ratingsAverage: nil,
            firstPublishYear: nil, editionCount: nil, authorKey: nil
        )
    }

    private func makeViewModel(_ service: InMemoryLibraryService) -> LibraryViewModel {
        let viewModel = LibraryViewModel(service: service)
        viewModel.start()
        settle()
        return viewModel
    }

    /// ViewModel sonuçları ana kuyruğa aktarır; kuyruk boşalana kadar bekler
    private func settle() {
        for _ in 0..<3 {
            let done = expectation(description: "ana kuyruk")
            DispatchQueue.main.async { done.fulfill() }
            wait(for: [done], timeout: 2)
        }
    }

    func testLoadsAllListsAndFinishesLoading() {
        let service = InMemoryLibraryService(lists: [.wantToRead: [makeBook()]])
        let viewModel = LibraryViewModel(service: service)
        XCTAssertTrue(viewModel.isLoading)

        viewModel.start()
        settle()

        XCTAssertFalse(viewModel.isLoading)
        XCTAssertEqual(viewModel.wantToReadBooks.map { $0.id }, ["b1"])
        XCTAssertEqual(viewModel.status(of: "b1"), .wantToRead)
    }

    func testFullReadingJourneyKeepsEverythingConsistent() {
        let service = InMemoryLibraryService()
        let viewModel = makeViewModel(service)
        let book = makeBook()

        viewModel.addToWantToRead(book)
        settle()
        XCTAssertEqual(viewModel.status(of: book.id), .wantToRead)

        viewModel.startReading(book)
        settle()
        XCTAssertEqual(viewModel.status(of: book.id), .reading)
        XCTAssertTrue(viewModel.wantToReadBooks.isEmpty)

        viewModel.addReadingEntry(for: book, pagesRead: 40, note: "ilk")
        settle()
        XCTAssertEqual(viewModel.storedVersion(of: book).currentPage, 40)

        viewModel.addReadingEntry(for: book, pagesRead: 60, note: nil)
        settle()
        XCTAssertEqual(viewModel.status(of: book.id), .read)
        XCTAssertTrue(viewModel.currentlyReadingBooks.isEmpty)
        XCTAssertEqual(viewModel.storedVersion(of: book).readingEntries?.count, 2)

        viewModel.updateRating(for: book, rating: 5)
        viewModel.updateReview(for: book, review: "  Çok iyi ")
        settle()
        let stored = viewModel.storedVersion(of: book)
        XCTAssertEqual(stored.userRating, 5)
        XCTAssertEqual(stored.userReview, "Çok iyi")
        XCTAssertEqual(stored.readingEntries?.count, 2, "Puan ve yorum günlüğü değiştirmemeli")
    }

    func testStartingAlreadyReadingBookKeepsProgress() {
        let reading = makeBook().startingReading(at: Date()).addingReadingEntry(ReadingEntry(pagesRead: 30))
        let viewModel = makeViewModel(InMemoryLibraryService(lists: [.currentlyReading: [reading]]))

        viewModel.startReading(makeBook())
        settle()

        XCTAssertEqual(viewModel.storedVersion(of: makeBook()).currentPage, 30)
    }

    func testRemovingMistakenEntryRestoresProgress() throws {
        let viewModel = makeViewModel(InMemoryLibraryService())
        let book = makeBook()
        viewModel.startReading(book)
        settle()
        viewModel.addReadingEntry(for: book, pagesRead: 10, note: nil)
        settle()
        viewModel.addReadingEntry(for: book, pagesRead: 50, note: nil)
        settle()

        let mistake = try XCTUnwrap(viewModel.storedVersion(of: book).readingEntries?.last)
        viewModel.removeReadingEntry(mistake.id, from: book)
        settle()

        XCTAssertEqual(viewModel.storedVersion(of: book).currentPage, 10)
        XCTAssertEqual(viewModel.storedVersion(of: book).readingEntries?.count, 1)
    }

    func testDoubleTapWritesSingleEntry() {
        let viewModel = makeViewModel(InMemoryLibraryService())
        let book = makeBook()
        viewModel.startReading(book)
        settle()

        viewModel.addReadingEntry(for: book, pagesRead: 10, note: nil)
        viewModel.addReadingEntry(for: book, pagesRead: 10, note: nil)
        XCTAssertTrue(viewModel.isBusy(book.id))
        settle()

        XCTAssertFalse(viewModel.isBusy(book.id))
        XCTAssertEqual(viewModel.storedVersion(of: book).currentPage, 10)
    }

    func testRereadingBookShowsReadingStatusWithRatingFromReadRecord() {
        var finished = makeBook().finishingReading(at: Date(), previousRead: nil)
        finished.userRating = 4
        let viewModel = makeViewModel(InMemoryLibraryService(lists: [.read: [finished]]))

        viewModel.startReading(finished)
        settle()

        XCTAssertEqual(viewModel.status(of: finished.id), .reading)
        XCTAssertEqual(viewModel.readBooks.count, 1, "Tekrar okuma eski kaydı silmemeli")
        XCTAssertEqual(viewModel.storedVersion(of: finished).userRating, 4)
        XCTAssertEqual(viewModel.storedVersion(of: finished).currentPage, 0)
    }

    func testFailedWriteReportsErrorAndChangesNothing() {
        let service = InMemoryLibraryService(lists: [.wantToRead: [makeBook()]], failsWrites: true)
        let viewModel = makeViewModel(service)

        var result: BookClass? = makeBook()
        viewModel.startReading(makeBook()) { result = $0 }
        settle()

        XCTAssertNil(result)
        XCTAssertEqual(viewModel.status(of: "b1"), .wantToRead)
        XCTAssertFalse(viewModel.isBusy("b1"))
        XCTAssertEqual(viewModel.actionErrorMessage?.contains("internet bağlantısı"), true)
    }

    func testLoadingErrorIsShownAndReloadRecovers() {
        let service = InMemoryLibraryService(lists: [.read: [makeBook()]], failsLoading: true)
        let viewModel = makeViewModel(service)
        XCTAssertNotNil(viewModel.errorMessage)
        XCTAssertFalse(viewModel.isLoading)

        viewModel.reload()
        settle()

        XCTAssertNil(viewModel.errorMessage)
        XCTAssertEqual(viewModel.readBooks.count, 1)
    }

    func testMissingPageCountCanBeAdded() {
        let viewModel = makeViewModel(InMemoryLibraryService())
        let book = makeBook(pageCount: nil)
        viewModel.startReading(book)
        settle()
        viewModel.addReadingEntry(for: book, pagesRead: 50, note: nil)
        settle()
        XCTAssertEqual(viewModel.status(of: book.id), .reading, "Sayfa sayısı bilinmiyorsa otomatik bitmemeli")

        viewModel.updatePageCount(for: book, pageCount: 200)
        settle()

        XCTAssertEqual(viewModel.storedVersion(of: book).readingProgressPercentage, 25)
    }

    func testCoverChangesInEveryListAndSavedEditionIsFound() {
        let saved = makeBook()
        let service = InMemoryLibraryService(lists: [.read: [saved], .currentlyReading: [saved]])
        let viewModel = makeViewModel(service)
        settle()
        viewModel.updateCover(for: saved, imageLinks: ImageLinks(smallThumbnail: nil, thumbnail: "https://kapak.invalid/1.jpg"))
        settle()
        XCTAssertEqual(viewModel.readBooks.first?.displayImageURL?.lastPathComponent, "1.jpg")
        XCTAssertEqual(viewModel.currentlyReadingBooks.first?.displayImageURL?.lastPathComponent, "1.jpg")
        XCTAssertTrue(service.books(in: .wantToRead).isEmpty)

        var result = SampleBooks.searchResults[3]
        XCTAssertNil(viewModel.savedEdition(of: result))
        result.otherEditions = [saved]
        XCTAssertEqual(viewModel.savedEdition(of: result)?.id, saved.id)
    }

    func testPageCountCannotDropBelowProgress() {
        let viewModel = makeViewModel(InMemoryLibraryService())
        let book = makeBook(pageCount: 200)
        viewModel.startReading(book)
        settle()
        viewModel.addReadingEntry(for: book, pagesRead: 142, note: nil)
        settle()

        viewModel.updatePageCount(for: book, pageCount: 100)
        settle()
        XCTAssertEqual(viewModel.storedVersion(of: book).pageCount, 200)
        XCTAssertNotNil(viewModel.actionErrorMessage)

        viewModel.updatePageCount(for: book, pageCount: 142)
        settle()
        XCTAssertEqual(viewModel.storedVersion(of: book).pageCount, 142)
        XCTAssertNil(viewModel.actionErrorMessage)
    }

    func testRejectedReviewTextIsKept() {
        let finished = makeBook().finishingReading(at: Date(), previousRead: nil)
        let viewModel = makeViewModel(InMemoryLibraryService(lists: [.read: [finished]], failsWrites: true))

        viewModel.updateReview(for: finished, review: "Uzun yorum")
        settle()

        XCTAssertEqual(viewModel.unsavedReviews[finished.id], "Uzun yorum")
        XCTAssertNotNil(viewModel.actionErrorMessage)
    }

    func testObservationStopsWhenViewModelIsReleased() {
        let service = InMemoryLibraryService()
        weak var released: LibraryViewModel?
        autoreleasepool {
            let viewModel = LibraryViewModel(service: service)
            viewModel.start()
            released = viewModel
        }
        settle()
        XCTAssertNil(released, "Dinleme ViewModel'i bellekte tutmamalı")
    }
}
