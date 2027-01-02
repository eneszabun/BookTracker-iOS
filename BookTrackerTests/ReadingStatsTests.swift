import XCTest
@testable import BookTracker_iOS

final class ReadingStatsTests: XCTestCase {
    func testWidgetSnapshotAgesWithoutTheApp() throws {
        let day: TimeInterval = 86_400, now = Date()
        let snapshot = WidgetSnapshot(goalText: "1 / 12 kitap", goalProgress: 0.1, streak: 3, pagesToday: 20, hasReadToday: true, date: now)
        XCTAssertEqual(snapshot.asOf(now), snapshot)
        XCTAssertEqual(snapshot.asOf(now + day).streak, 3, "Dün okundu, seri bugün hâlâ sürdürülebilir")
        XCTAssertEqual(snapshot.asOf(now + day).pagesToday, 0)
        XCTAssertEqual(snapshot.asOf(now + 2 * day).streak, 0)

        let defaults = try XCTUnwrap(UserDefaults(suiteName: "widget-test"))
        WidgetSnapshot.save(snapshot, to: defaults)
        XCTAssertEqual(WidgetSnapshot.load(from: defaults)?.goalText, "1 / 12 kitap")
        WidgetSnapshot.save(nil, to: defaults)
        XCTAssertNil(WidgetSnapshot.load(from: defaults))
    }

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

    func testRereadingKeepsEarlierYearsCount() {
        var book = makeBook("a")
        book.pageCount = 200
        let first = book.finishingReading(at: date(2025, 5, 1), previousRead: nil)
        let second = book.startingReading(at: date(2026, 2, 1)).finishingReading(at: date(2026, 3, 1), previousRead: first)

        XCTAssertEqual(ReadingStats(read: [second], reading: [], year: 2025, now: date(2026, 4, 1), calendar: calendar).booksThisYear.count, 1)
        let current = stats(read: [second], now: date(2026, 4, 1))
        XCTAssertEqual(current.booksThisYear.count, 1)
        XCTAssertEqual(current.rereadCount, 1)
        XCTAssertEqual(current.totalBooks, 1)
        XCTAssertEqual(current.totalPages, 400)
        XCTAssertEqual(current.availableYears, [2026, 2025])
    }

    func testUnloggedPagesCountInYearButNotInStreak() {
        var book = makeBook("a", entries: [ReadingEntry(date: date(2026, 2, 1), pagesRead: 40)])
        book.pageCount = 160
        let result = stats(read: [book.finishingReading(at: date(2026, 2, 3), previousRead: nil)], now: date(2026, 2, 3))
        XCTAssertEqual(result.pagesThisYear, 160)
        XCTAssertEqual(result.totalPages, 160)
        XCTAssertEqual(result.pagesThisWeek, 40)
        XCTAssertEqual(result.daysReadThisYear, 1)
    }

    func testAbandonedBookKeepsPagesAndMinutesStaySeparate() {
        let abandoned = makeBook("a", entries: [ReadingEntry(date: date(2026, 3, 1), pagesRead: 30)])
        var audio = makeBook("b", entries: [ReadingEntry(date: date(2026, 3, 2), pagesRead: 45, unit: .minutes)])
        audio.unit = .minutes
        let result = ReadingStats(read: [], reading: [audio], abandoned: [abandoned], now: date(2026, 3, 2), calendar: calendar)
        XCTAssertEqual(result.totalPages, 30)
        XCTAssertEqual(result.minutesThisWeek, 45)
        XCTAssertEqual(result.streak, 2)
    }

    func testGoalKinds() {
        let result = stats(reading: [makeBook("a", entries: [ReadingEntry(date: date(2026, 3, 1), pagesRead: 30)])], now: date(2026, 3, 1))
        XCTAssertEqual(ReadingGoal.Kind.allCases.map { ReadingGoal(kind: $0, target: 1).done(in: result) }.sorted(), [0, 1, 30])
    }

    func testEmptyLibrary() {
        let result = stats(now: date(2026, 1, 1))
        XCTAssertEqual(result.streak, 0)
        XCTAssertEqual(result.lastSevenDays.count, 7)
        XCTAssertTrue(result.recentNotes.isEmpty)
    }
}
