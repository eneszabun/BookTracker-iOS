import XCTest
@testable import BookTracker_iOS

final class ReadingStatsTests: XCTestCase {
    private var calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Istanbul")!
        return calendar
    }()

    private func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
    }

    private func makeBook(_ id: String, readDate: Date? = nil, entries: [ReadingEntry]? = nil) -> BookClass {
        BookClass(
            id: id, title: id, authors: [], description: "", imageLinks: nil, averageRating: nil,
            language: "tr", publishedDate: "", publisher: nil, categories: nil, pageCount: nil,
            isbn: nil, industryIdentifiers: nil, userRating: nil, userReview: nil, ratingsAverage: nil,
            firstPublishYear: nil, editionCount: nil, authorKey: nil, readDate: readDate, readingEntries: entries
        )
    }

    private func stats(read: [BookClass] = [], reading: [BookClass] = [], now: Date) -> ReadingStats {
        ReadingStats(read: read, reading: reading, now: now, calendar: calendar)
    }

    func testOnlyBooksFinishedThisYearCountTowardsGoal() {
        let result = stats(
            read: [
                makeBook("ocak", readDate: date(2026, 1, 1, 0)), makeBook("aralık", readDate: date(2026, 12, 31, 23)),
                makeBook("geçen yıl", readDate: date(2025, 12, 31, 23)), makeBook("tarihsiz")
            ],
            now: date(2026, 12, 31, 23)
        )
        XCTAssertEqual(result.booksThisYear.map { $0.id }, ["ocak", "aralık"])
        XCTAssertEqual(result.totalBooks, 4)
        XCTAssertEqual(result.booksByMonth.first?.count, 1)
        XCTAssertEqual(result.booksByMonth.last?.count, 1)
        XCTAssertEqual(result.booksByMonth.count, 12)
    }

    func testWeekAndStreakAcrossMonthBoundary() {
        let entries = [
            ReadingEntry(date: date(2026, 2, 27), pagesRead: 5),
            ReadingEntry(date: date(2026, 2, 28), pagesRead: 10),
            ReadingEntry(date: date(2026, 3, 1, 1), pagesRead: 20),
            ReadingEntry(date: date(2026, 3, 1, 23), pagesRead: 7),
            ReadingEntry(date: date(2026, 1, 1), pagesRead: 100)
        ]
        let result = stats(reading: [makeBook("a", entries: entries)], now: date(2026, 3, 2))

        XCTAssertEqual(result.lastSevenDays.map { $0.pages }, [0, 0, 0, 5, 10, 27, 0])
        XCTAssertEqual(result.pagesThisWeek, 42)
        XCTAssertEqual(result.totalPages, 142)
        XCTAssertEqual(result.streak, 3, "Bugün henüz okunmadıysa seri dünden sayılır")
    }

    func testStreakIsZeroAfterMissedDay() {
        let result = stats(reading: [makeBook("a", entries: [ReadingEntry(date: date(2026, 3, 1), pagesRead: 5)])], now: date(2026, 3, 3))
        XCTAssertEqual(result.streak, 0)
    }

    func testSameEntryInTwoListsIsCountedOnce() {
        let entry = ReadingEntry(id: "e", date: date(2026, 3, 1), pagesRead: 12, note: " not ")
        let result = stats(read: [makeBook("a", entries: [entry])], reading: [makeBook("a", entries: [entry])], now: date(2026, 3, 1))
        XCTAssertEqual(result.totalPages, 12)
        XCTAssertEqual(result.recentNotes.map { $0.text }, ["not"])
    }

    func testEmptyLibrary() {
        let result = stats(now: date(2026, 1, 1))
        XCTAssertEqual(result.streak, 0)
        XCTAssertEqual(result.lastSevenDays.count, 7)
        XCTAssertTrue(result.recentNotes.isEmpty)
    }
}
