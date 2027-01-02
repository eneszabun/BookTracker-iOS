import XCTest
@testable import BookTracker_iOS

/// FirestoreService.bookData(from:) → book(from:documentID:) round-trip simetrisi.
/// Saf (static) dönüşüm fonksiyonları test edildiği için canlı Firestore/Firebase
/// yapılandırması gerekmez.
final class FirestoreServiceRoundTripTests: XCTestCase {

    /// Tüm alanları dolu bir kitap üretir; round-trip'te hiçbir alan düşmemeli.
    private func makeFullBook() -> BookClass {
        BookClass(
            id: "/works/OL123W",
            title: "Simetri Testi",
            authors: ["Yazar Bir", "Yazar İki"],
            description: "Ayrıntılı açıklama metni.",
            imageLinks: ImageLinks(
                smallThumbnail: "https://example.com/s.jpg",
                thumbnail: "https://example.com/t.jpg"
            ),
            averageRating: 4.3,
            language: "tr",
            publishedDate: "2019-05-01",
            publisher: "Yayınevi",
            categories: ["Roman", "Kurgu"],
            pageCount: 320,
            isbn: "9781234567890",
            industryIdentifiers: [
                IndustryIdentifier(type: "ISBN_13", identifier: "9781234567890"),
                IndustryIdentifier(type: "ISBN_10", identifier: "1234567890")
            ],
            userRating: 5,
            userReview: "Harika bir kitaptı.",
            ratingsAverage: 4.12,
            firstPublishYear: 2015,
            editionCount: 7,
            authorKey: "OL456A",
            openLibraryWorkKey: "/works/OL123W",
            readingStatus: .reading,
            currentPage: 100,
            readDate: Date(timeIntervalSince1970: 1_700_000_000),
            startedReadingDate: Date(timeIntervalSince1970: 1_690_000_000),
            readingEntries: [
                ReadingEntry(id: "e1", date: Date(timeIntervalSince1970: 1_690_100_000), pagesRead: 40, note: "başlangıç"),
                ReadingEntry(id: "e2", date: Date(timeIntervalSince1970: 1_695_000_000), pagesRead: 60, note: nil),
                ReadingEntry(id: "e3", date: Date(timeIntervalSince1970: 1_695_100_000), pagesRead: 0, note: "alıntı", isQuote: true, unit: .minutes)
            ],
            startPage: 12,
            pastReadings: [PastReading(
                id: "p1", startedDate: Date(timeIntervalSince1970: 1_500_000_000), finishedDate: Date(timeIntervalSince1970: 1_510_000_000),
                amount: 320, unit: .pages, rating: 4
            )],
            unit: .minutes,
            durationMinutes: 700,
            addedDate: Date(timeIntervalSince1970: 1_400_000_000),
            tags: ["ödünç"],
            isHidden: true,
            queueOrder: 3
        )
    }

    private func roundTrip(_ book: BookClass) -> BookClass? {
        let data = FirestoreService.bookData(from: book)
        return FirestoreService.book(from: data, documentID: book.firestoreId)
    }

    func testFullBookRoundTripPreservesAllFields() throws {
        let original = makeFullBook()
        let result = try XCTUnwrap(roundTrip(original))

        XCTAssertEqual(result, original, "Hiçbir alan kaybolmamalı")
        XCTAssertEqual(result.id, original.id)
        XCTAssertEqual(result.title, original.title)
        XCTAssertEqual(result.authors, original.authors)
        XCTAssertEqual(result.description, original.description)
        XCTAssertEqual(result.imageLinks?.smallThumbnail, original.imageLinks?.smallThumbnail)
        XCTAssertEqual(result.imageLinks?.thumbnail, original.imageLinks?.thumbnail)
        XCTAssertEqual(result.averageRating, original.averageRating)
        XCTAssertEqual(result.language, original.language)
        XCTAssertEqual(result.publishedDate, original.publishedDate)
        XCTAssertEqual(result.publisher, original.publisher)
        XCTAssertEqual(result.categories, original.categories)
        XCTAssertEqual(result.pageCount, original.pageCount)
        XCTAssertEqual(result.isbn, original.isbn)
        XCTAssertEqual(result.userRating, original.userRating)
        XCTAssertEqual(result.userReview, original.userReview)
    }

    /// Görev odağı: kolayca kaybolabilen ek metadata alanlarının korunması.
    func testExtraMetadataFieldsPreserved() throws {
        let original = makeFullBook()
        let result = try XCTUnwrap(roundTrip(original))

        XCTAssertEqual(result.ratingsAverage, original.ratingsAverage)
        XCTAssertEqual(result.firstPublishYear, original.firstPublishYear)
        XCTAssertEqual(result.editionCount, original.editionCount)
        XCTAssertEqual(result.authorKey, original.authorKey)
        XCTAssertEqual(result.openLibraryWorkKey, original.openLibraryWorkKey)
    }

    func testIndustryIdentifiersPreserved() throws {
        let original = makeFullBook()
        let result = try XCTUnwrap(roundTrip(original))

        XCTAssertEqual(result.industryIdentifiers?.count, original.industryIdentifiers?.count)
        XCTAssertEqual(result.industryIdentifiers?.first?.type, "ISBN_13")
        XCTAssertEqual(result.industryIdentifiers?.first?.identifier, "9781234567890")
    }

    func testReadingProgressFieldsPreserved() throws {
        let original = makeFullBook()
        let result = try XCTUnwrap(roundTrip(original))

        XCTAssertEqual(result.readingStatus, original.readingStatus)
        XCTAssertEqual(result.currentPage, original.currentPage)
        XCTAssertEqual(
            result.readDate?.timeIntervalSince1970 ?? -1,
            original.readDate?.timeIntervalSince1970 ?? -2,
            accuracy: 0.001
        )
        XCTAssertEqual(
            result.startedReadingDate?.timeIntervalSince1970 ?? -1,
            original.startedReadingDate?.timeIntervalSince1970 ?? -2,
            accuracy: 0.001
        )
    }

    func testReadingEntriesPreserved() throws {
        let original = makeFullBook()
        let result = try XCTUnwrap(roundTrip(original))
        let entries = try XCTUnwrap(result.readingEntries)

        XCTAssertEqual(entries.count, 3)
        XCTAssertEqual(entries[0].id, "e1")
        XCTAssertEqual(entries[0].pagesRead, 40)
        XCTAssertEqual(entries[0].note, "başlangıç")
        XCTAssertEqual(entries[1].id, "e2")
        XCTAssertEqual(entries[1].pagesRead, 60)
        XCTAssertNil(entries[1].note)
        XCTAssertEqual(
            entries[0].date.timeIntervalSince1970,
            1_690_100_000,
            accuracy: 0.001
        )
    }

    /// Yalnızca zorunlu alanları olan kitap: opsiyoneller nil olarak korunmalı,
    /// firestoreId "/" karakterini "_" ile değiştirmeli.
    func testMinimalBookRoundTrip() throws {
        let minimal = BookClass(
            id: "/works/OL999W",
            title: "Minimal",
            authors: [],
            description: "",
            imageLinks: nil,
            averageRating: nil,
            language: "en",
            publishedDate: "",
            publisher: nil,
            categories: nil,
            pageCount: nil,
            isbn: nil,
            industryIdentifiers: nil,
            userRating: nil,
            userReview: nil,
            ratingsAverage: nil,
            firstPublishYear: nil,
            editionCount: nil,
            authorKey: nil,
            readingStatus: nil,
            currentPage: nil,
            readDate: nil,
            startedReadingDate: nil,
            readingEntries: nil
        )

        let result = try XCTUnwrap(roundTrip(minimal))

        XCTAssertEqual(result.id, "/works/OL999W")
        XCTAssertEqual(result.title, "Minimal")
        XCTAssertNil(result.averageRating)
        XCTAssertNil(result.pageCount)
        XCTAssertNil(result.ratingsAverage)
        XCTAssertNil(result.readingStatus)
        XCTAssertNil(result.readingEntries)
        // firestoreId dönüşümü
        XCTAssertEqual(minimal.firestoreId, "_works_OL999W")
    }

    /// Boş/whitespace userReview yazımda atlanır → okumada nil döner.
    func testWhitespaceReviewIsDropped() throws {
        var book = makeFullBook()
        book = book.updatingUserMeta(userRating: 3, userReview: "   ")
        let result = try XCTUnwrap(roundTrip(book))

        XCTAssertNil(result.userReview)
        XCTAssertEqual(result.userRating, 3)
    }

    // MARK: - readMetaData

    func testReadMetaDataDoesNotContainProgressFields() {
        let data = FirestoreService.readMetaData(
            for: makeFullBook(), rating: 3, updateRating: true, review: nil, updateReview: false
        )

        for key in ["currentPage", "readDate", "startedReadingDate", "readingEntries"] {
            XCTAssertNil(data[key], "\(key) puan güncellemesinde yazılmamalı")
        }
        XCTAssertEqual(data["userRating"] as? Int, 3)
        XCTAssertNil(data["userReview"], "Güncellenmeyen yorum payload'da olmamalı")
        XCTAssertEqual(data["readingStatus"] as? String, "read")
    }

    func testReadMetaDataTrimsReviewAndLeavesRatingOut() {
        let data = FirestoreService.readMetaData(
            for: makeFullBook(), rating: nil, updateRating: false, review: "  Yeni yorum \n", updateReview: true
        )

        XCTAssertEqual(data["userReview"] as? String, "Yeni yorum")
        XCTAssertNil(data["userRating"])
    }
}
