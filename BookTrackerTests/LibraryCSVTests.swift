import XCTest
@testable import BookTracker_iOS

final class LibraryCSVTests: XCTestCase {
    private let goodreads = #"""
    Book Id,Title,Author,Additional Authors,ISBN,ISBN13,My Rating,Publisher,Number of Pages,Year Published,Original Publication Year,Date Read,Date Added,Bookshelves,Exclusive Shelf,My Review,Private Notes,Read Count
    1,"Huzur, ""Roman""",Ahmet Hamdi Tanpınar,,"=""9753630123""","=""9789753630122""",5,YKY,391,2000,1949,2024/03/05,2023/01/02,"klasik, ödünç",read,"Çok iyi.
    İkinci satır",,1
    2,Dune,Frank Herbert,,"=""""","=""""",0,,,,1965,,2024/01/01,to-read,to-read,,,0
    3,1984,George Orwell,,,,0,Can,352,,,,2024/01/01,currently-reading,currently-reading,,,1
    """#

    func testImportsGoodreadsExport() throws {
        let books = try LibraryCSV.books(from: Data(goodreads.utf8))
        XCTAssertEqual(books.map(\.list), [.read, .wantToRead, .currentlyReading])
        let first = books[0].book
        XCTAssertEqual(first.title, "Huzur, \"Roman\"")
        XCTAssertEqual(first.isbn, "9789753630122")
        XCTAssertEqual(first.userRating, 5)
        XCTAssertEqual(first.userReview, "Çok iyi.\nİkinci satır")
        XCTAssertEqual(first.tags, ["klasik", "ödünç"])
        XCTAssertEqual(first.readDate.map { Calendar.current.component(.year, from: $0) }, 2024)
        XCTAssertEqual(first.currentPage, 391)
        XCTAssertNil(books[1].book.userRating)
        XCTAssertNil(books[1].book.tags)
        XCTAssertEqual(books[2].book.readingStatus, .reading)
        XCTAssertEqual(Set(books.map(\.book.id)).count, 3)
    }

    func testExportCanBeImportedBack() throws {
        var original = try LibraryCSV.books(from: Data(goodreads.utf8))
        var formula = original[1].book
        formula.title = "=HYPERLINK(1)"
        original[1] = ListedBook(list: .wantToRead, book: formula)
        let text = LibraryCSV.export(original)
        XCTAssertFalse(text.contains(",=HYPERLINK"), "Başlık tablo uygulamasında formül olarak çalışmamalı")
        let copy = try LibraryCSV.books(from: Data(text.utf8))
        XCTAssertEqual(copy.map(\.list), original.map(\.list))
        XCTAssertEqual(copy.map(\.book.title), original.map(\.book.title))
        XCTAssertEqual(copy.map(\.book.userReview), original.map(\.book.userReview))
        XCTAssertEqual(copy.map(\.book.readDate), original.map(\.book.readDate))
        XCTAssertEqual(copy.map(\.book.tags), original.map(\.book.tags))
    }

    func testRejectsOtherFilesAndHandlesWindowsLineEndings() throws {
        XCTAssertThrowsError(try LibraryCSV.books(from: Data("a,b\n1,2".utf8)))
        XCTAssertThrowsError(try LibraryCSV.books(from: Data()))
        XCTAssertEqual(try LibraryCSV.books(from: Data("Title,Author\r\nDune,Frank\r\nEmma,Jane\r\n".utf8)).count, 2)
    }

    func testSkipsBooksAlreadyInLibrary() throws {
        let books = try LibraryCSV.books(from: Data(goodreads.utf8))
        let existing = books[1].book
        XCTAssertEqual(ListedBook.new(in: books + books, comparedTo: [existing]).map(\.book.title), [books[0].book.title, "1984"])
    }
}
