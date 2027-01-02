import XCTest
@testable import BookTracker_iOS

final class BookMetadataTests: XCTestCase {
    func testSeriesAndAuthorSuffixesAreSameWorkButSubtitlesAreNot() {
        func key(_ title: String) -> String {
            var book = makeBook(title: title)
            book.authors = ["Sabahattin Ali"]
            return book.titleKey
        }
        for title in ["Kürk Mantolu Madonna: Sabahattin Ali", "Kürk Mantolu Madonna - Resimli", "Kürk Mantolu Madonna: Türk Edebiyati Klasikleri", "Kürk Mantolu Madonna: Unutturmadiklarimiz Serisi"] {
            XCTAssertEqual(key(title), "kurk mantolu madonna", title)
        }
        for title in ["Dune: Butleryan Cihadı", "Yüzüklerin Efendisi: 3 Kitap Serisi", "Foucault Sarkacı - Notlar"] {
            XCTAssertNotEqual(key(title), key(String(title.split(whereSeparator: { ":-".contains($0) })[0])), title)
        }
    }

    func testMergedWorkShowsPlainTitleWithCoverOfAnotherEdition() {
        let plain = makeBook(id: "1", title: "Huzur")
        let series = makeBook(id: "2", title: "Huzur: Modern Türk Klasikleri", image: "https://x/y.jpg")
        let merged = BookClass.mergingEditions([plain, series].map { book in
            var book = book
            book.authors = ["Ahmet Hamdi Tanpınar"]
            return book
        }, preferred: "tur")
        XCTAssertEqual(merged.map(\.id), ["2"])
        XCTAssertEqual(merged.first?.title, "Huzur")
    }

    private func makeBook(
        id: String = "x", title: String = "T", date: String = "", firstYear: Int? = nil,
        image: String? = nil, workKey: String? = nil
    ) -> BookClass {
        BookClass(
            id: id, title: title, authors: [], description: "",
            imageLinks: image.map { ImageLinks(smallThumbnail: nil, thumbnail: $0) }, averageRating: nil,
            language: "tr", publishedDate: date, publisher: nil, categories: nil, pageCount: nil,
            isbn: nil, industryIdentifiers: nil, userRating: nil, userReview: nil, ratingsAverage: nil,
            firstPublishYear: firstYear, editionCount: nil, authorKey: nil, openLibraryWorkKey: workKey
        )
    }

    func testPublishedYearIsFoundInAnyFormat() {
        XCTAssertEqual(makeBook(date: "1998").publishedYear, 1998)
        XCTAssertEqual(makeBook(date: "2004-03-10").publishedYear, 2004)
        XCTAssertEqual(makeBook(date: "March 3, 2004").publishedYear, 2004)
        XCTAssertEqual(makeBook(date: "", firstYear: 1943).publishedYear, 1943)
        XCTAssertNil(makeBook(date: "bilinmiyor").publishedYear)
    }

    func testPublishedDateTextDoesNotInventMonth() {
        XCTAssertEqual(makeBook(date: "1998").publishedDateText, "1998")
        XCTAssertEqual(makeBook(date: "2024-03").publishedDateText, "Mart 2024")
        XCTAssertEqual(makeBook(date: "2024-12-31").publishedDateText, "Aralık 2024")
        XCTAssertEqual(makeBook(date: "2024-13").publishedDateText, "2024-13")
        XCTAssertNil(makeBook().publishedDateText)
    }

    func testOpenLibraryIdDetectionIsNotFooledByGoogleIds() {
        XCTAssertTrue(makeBook(id: "/works/OL45804W").isFromOpenLibrary)
        XCTAssertTrue(makeBook(id: "/books/OL7353617M").isFromOpenLibrary)
        XCTAssertTrue(makeBook(id: "OL45804W").isFromOpenLibrary)
        XCTAssertFalse(makeBook(id: "aOLxDwAAQBAJ").isFromOpenLibrary)
    }

    func testWorkPath() {
        XCTAssertEqual(OpenLibraryService.workPath(from: "OL1W"), "/works/OL1W")
        XCTAssertEqual(OpenLibraryService.workPath(from: "/works/OL1W"), "/works/OL1W")
        XCTAssertNil(OpenLibraryService.workPath(from: "/books/OL1M"), "Baskı kimliği eser yolu gibi kullanılmamalı")
    }

    func testCoverURLs() {
        let google = makeBook(image: "http://books.google.com/books/content?id=a&zoom=1&edge=curl&source=gbs_api")
        XCTAssertEqual(google.displayImageURL?.absoluteString, "https://books.google.com/books/content?id=a&zoom=1&source=gbs_api")
        let openLibrary = makeBook(image: "https://covers.openlibrary.org/b/id/12-M.jpg")
        XCTAssertEqual(openLibrary.largeImageURL?.absoluteString, "https://covers.openlibrary.org/b/id/12-L.jpg")
    }

    func testDescriptionCleaning() {
        XCTAssertEqual(BookClass.cleanedDescription("<p>Bir &amp; <b>iki</b></p><br/>üç"), "Bir & iki\n\nüç")
        XCTAssertEqual(BookClass.cleanedDescription("Metin\n----------\nKaynak: x"), "Metin")
        XCTAssertEqual(BookClass.cleanedDescription("3 < 5 ve 7 > 2"), "3 < 5 ve 7 > 2")
    }

    func testGoogleSearchURLEncodesReservedCharacters() throws {
        let url = try XCTUnwrap(GoogleBooksService().searchURL(query: "C++ & Suç=ceza", maxResults: 40))
        let query = try XCTUnwrap(url.query)
        XCTAssertTrue(url.absoluteString.contains("C%2B%2B%20%26%20Su%C3%A7%3Dceza"), url.absoluteString)
        XCTAssertTrue(query.contains("maxResults=40"))
    }

    func testPaletteIndexIsStableAndInRange() {
        let index = makeBook(title: "Tutunamayanlar").paletteIndex(count: 8)
        XCTAssertEqual(index, makeBook(id: "y", title: "Tutunamayanlar").paletteIndex(count: 8))
        XCTAssertTrue((0..<8).contains(index))
        XCTAssertEqual(makeBook().paletteIndex(count: 0), 0)
    }

    func testErrorMessagesAreTurkishAndHideTechnicalText() {
        XCTAssertTrue(URLError(.notConnectedToInternet).userFacingMessage.contains("İnternet"))
        XCTAssertTrue(NSError(domain: "FIRFirestoreErrorDomain", code: 14).userFacingMessage.contains("internet"))
        XCTAssertEqual(LibraryError.invalidInput("Özel").userFacingMessage, "Özel")
        let raw = NSError(domain: "x", code: 1, userInfo: [NSLocalizedDescriptionKey: "Raw technical failure"])
        XCTAssertFalse(raw.userFacingMessage.contains("Raw"))
    }
}
