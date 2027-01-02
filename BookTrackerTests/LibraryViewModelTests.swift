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

    func testAbandonedBookKeepsLogAndCanContinue() {
        let viewModel = makeViewModel(InMemoryLibraryService())
        let book = makeBook()
        viewModel.startReading(book)
        settle()
        viewModel.addReadingEntry(for: book, pagesRead: 30, note: "not")
        settle()
        viewModel.abandon(book)
        settle()
        XCTAssertEqual(viewModel.status(of: book.id), .abandoned)
        XCTAssertEqual(viewModel.stats.totalPages, 30)
        XCTAssertEqual(viewModel.stats.notes.count, 1)
        viewModel.startReading(book)
        settle()
        XCTAssertEqual(viewModel.status(of: book.id), .reading)
        XCTAssertEqual(viewModel.storedVersion(of: book).currentPage, 30)
    }

    func testEditingEntryStartPageAndNotes() throws {
        let viewModel = makeViewModel(InMemoryLibraryService())
        let book = makeBook()
        viewModel.startReading(book)
        settle()
        viewModel.setStartPage(20, for: book)
        settle()
        viewModel.addReadingEntry(for: book, pagesRead: 30, note: nil)
        settle()
        viewModel.addNote("söz", isQuote: true, to: book)
        settle()
        XCTAssertEqual(viewModel.storedVersion(of: book).currentPage, 50)
        XCTAssertEqual(viewModel.stats.pagesToday, 30, "Başlangıç sayfası bugünün okuması sayılmaz")
        XCTAssertEqual(viewModel.stats.notes.first?.isQuote, true)

        var entry = try XCTUnwrap(viewModel.storedVersion(of: book).readingEntries?.first)
        entry.pagesRead = 10
        entry.date = Date(timeIntervalSince1970: 1_700_000_000)
        viewModel.updateReadingEntry(entry, in: book)
        settle()
        XCTAssertEqual(viewModel.storedVersion(of: book).currentPage, 30)
        XCTAssertEqual(viewModel.stats.pagesToday, 0)
    }

    func testFinishingWithUnknownDateAndCorrectingIt() {
        let viewModel = makeViewModel(InMemoryLibraryService())
        let book = makeBook()
        viewModel.markAsRead(book, readDate: nil)
        settle()
        XCTAssertEqual(viewModel.status(of: book.id), .read)
        XCTAssertTrue(viewModel.stats.booksThisYear.isEmpty)
        viewModel.update(book, .dates(started: nil, finished: Date()))
        settle()
        XCTAssertEqual(viewModel.stats.booksThisYear.count, 1)
    }

    func testQueueOrderAndTurkishSorting() {
        let titles = ["Zaman", "Çile", "İnce Memed", "Cemile"]
        let viewModel = makeViewModel(InMemoryLibraryService(lists: [.wantToRead: titles.map { makeBook(id: $0, title: $0) }]))
        XCTAssertEqual(viewModel.wantToReadBooks.map(\.title), ["Cemile", "Çile", "İnce Memed", "Zaman"])

        viewModel.saveQueue(viewModel.wantToReadBooks.reversed())
        settle()
        viewModel.addToWantToRead(makeBook(id: "yeni", title: "Aylak Adam"))
        settle()
        XCTAssertEqual(viewModel.wantToReadBooks.map(\.title), ["Zaman", "İnce Memed", "Çile", "Cemile", "Aylak Adam"])
    }

    func testOtherEditionOfSavedWorkIsRecognised() {
        let viewModel = makeViewModel(InMemoryLibraryService(lists: [.read: [makeBook(id: "eski", title: "Huzur")]]))
        XCTAssertEqual(viewModel.savedEdition(of: makeBook(id: "yeni", title: "Huzur: Roman"))?.id, "eski")
    }

    func testHiddenBooksAreNotShared() {
        let service = InMemoryLibraryService(lists: [.read: [makeBook(id: "a"), makeBook(id: "b")]])
        let viewModel = makeViewModel(service)
        var shared: SharedLibrary?
        viewModel.onChange = { shared = $0 }
        viewModel.update(makeBook(id: "a"), .hidden(true))
        settle()
        XCTAssertEqual(shared?.read.map(\.id), ["b"])
        XCTAssertEqual(shared?.readCount, 1)
        XCTAssertEqual(viewModel.readBooks.count, 2)
    }

    func testGoalFallsBackToEarlierYear() {
        let viewModel = makeViewModel(InMemoryLibraryService())
        viewModel.saveGoal(ReadingGoal(kind: .pages, target: 4000), for: 2025)
        settle()
        XCTAssertEqual(viewModel.goal(for: 2026), ReadingGoal(kind: .pages, target: 4000))
        viewModel.saveGoal(ReadingGoal(kind: .books, target: 10), for: 2026)
        settle()
        XCTAssertEqual(viewModel.goal(for: 2025).kind, .pages)
    }

    func testGuestLibraryMovesToAccountWithoutLosingRereads() {
        let finished = makeBook(title: "Huzur").finishingReading(at: Date(), previousRead: nil)
        let guest = LocalLibraryService(fileURL: nil, books: [
            ListedBook(list: .read, book: finished), ListedBook(list: .currentlyReading, book: finished.startingReading(at: Date())),
            ListedBook(list: .wantToRead, book: makeBook(id: "b2", title: "Dune"))
        ])
        let service = InMemoryLibraryService(lists: [.read: [makeBook(id: "bulut", title: "Dune")]])
        let viewModel = makeViewModel(service)
        viewModel.importGuestLibrary(guest)
        let moved = expectation(for: NSPredicate { _, _ in guest.allBooks.isEmpty }, evaluatedWith: nil)
        wait(for: [moved], timeout: 5)
        XCTAssertEqual(service.books(in: .read).count, 2)
        XCTAssertEqual(service.books(in: .currentlyReading).map(\.title), ["Huzur"])
        XCTAssertTrue(service.books(in: .wantToRead).isEmpty, "Hesapta olan eser yinelenmemeli")
    }

    func testLocalLibrarySurvivesRestart() throws {
        let url = URL.temporaryDirectory.appending(path: "\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        LocalLibraryService(fileURL: url).add(makeBook(), to: .read) { _ in }
        XCTAssertEqual(LocalLibraryService(fileURL: url).books(in: .read), [makeBook()])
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
