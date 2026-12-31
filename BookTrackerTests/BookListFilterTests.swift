import XCTest
@testable import BookTracker_iOS

final class BookListFilterTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_780_000_000) // Mayıs 2026

    private func makeBook(
        _ title: String, author: String = "Yazar", year: String = "2020",
        category: String = "Roman", rating: Double? = nil, userRating: Int? = nil
    ) -> BookClass {
        BookClass(
            id: title, title: title, authors: [author], description: "", imageLinks: nil, averageRating: rating,
            language: "tr", publishedDate: year, publisher: nil, categories: [category], pageCount: nil,
            isbn: nil, industryIdentifiers: nil, userRating: userRating, userReview: nil, ratingsAverage: nil,
            firstPublishYear: nil, editionCount: nil, authorKey: nil
        )
    }

    private func titles(_ filter: BookListFilter, _ books: [BookClass], search: String = "") -> [String] {
        filter.apply(to: books, searchText: search, now: now).map { $0.title }
    }

    func testRelevanceKeepsSourceOrder() {
        XCTAssertEqual(titles(BookListFilter(), [makeBook("B"), makeBook("A")]), ["B", "A"])
    }

    func testSearchIgnoresTurkishCasingAndAccents() {
        let books = [makeBook("İnsan Neyle Yaşar"), makeBook("Işık Bahçeleri"), makeBook("Dune")]
        XCTAssertEqual(titles(BookListFilter(), books, search: "insan"), ["İnsan Neyle Yaşar"])
        XCTAssertEqual(titles(BookListFilter(), books, search: "INSAN yasar"), ["İnsan Neyle Yaşar"])
        XCTAssertEqual(titles(BookListFilter(), books, search: "ışık"), ["Işık Bahçeleri"])
        XCTAssertEqual(titles(BookListFilter(), books, search: "isik"), ["Işık Bahçeleri"])
    }

    func testTitleSortUsesTurkishAlphabet() {
        let books = ["Zaman", "Çalıkuşu", "Cesur", "Şeker", "Sis", "Işık", "İnce"].map { makeBook($0) }
        XCTAssertEqual(
            titles(BookListFilter(sort: .titleAZ), books),
            ["Cesur", "Çalıkuşu", "Işık", "İnce", "Sis", "Şeker", "Zaman"]
        )
    }

    func testUnknownYearsStayLastInBothDirections() {
        let books = [makeBook("bilinmiyor", year: ""), makeBook("yeni", year: "2024"), makeBook("eski", year: "1950")]
        XCTAssertEqual(titles(BookListFilter(sort: .newest), books), ["yeni", "eski", "bilinmiyor"])
        XCTAssertEqual(titles(BookListFilter(sort: .oldest), books), ["eski", "yeni", "bilinmiyor"])
    }

    func testRatingSortUsesFractionsAndPrefersUserRating() {
        let books = [makeBook("4.1", rating: 4.1), makeBook("4.8", rating: 4.8), makeBook("kendi", rating: 1, userRating: 5), makeBook("yok")]
        XCTAssertEqual(titles(BookListFilter(sort: .ratingHigh), books), ["kendi", "4.8", "4.1", "yok"])
    }

    func testYearAuthorAndCategoryFiltersCombine() {
        let books = [
            makeBook("a", author: "Ali", year: "2022", category: "Şiir"),
            makeBook("b", author: "Ali", year: "2021", category: "Şiir"),
            makeBook("c", author: "Veli", year: "2024", category: "Şiir"),
            makeBook("d", author: "Ali", year: "2024", category: "Roman")
        ]
        var filter = BookListFilter(year: .last5, author: "Ali", category: "Şiir")
        XCTAssertTrue(filter.isFiltering)
        XCTAssertEqual(titles(filter, books), ["a"], "Son 5 yıl: 2022–2026")

        filter.clearFilters()
        XCTAssertFalse(filter.isFiltering)
        XCTAssertEqual(titles(filter, books).count, 4)
    }

    func testTopValuesAreRankedByFrequency() {
        XCTAssertEqual(BookListFilter.topValues(["b", "a", " a ", "", "c"], limit: 2), ["a", "b"])
    }
}
