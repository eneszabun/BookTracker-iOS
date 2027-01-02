import XCTest
@testable import BookTracker_iOS

final class ReadingEntryInputTests: XCTestCase {
    private func validate(_ text: String, _ mode: ReadingEntryInput.Mode, page: Int = 40, total: Int? = 100) -> ReadingEntryInput.Validation {
        ReadingEntryInput(mode: mode, text: text).validate(currentPage: page, pageCount: total)
    }

    func testCurrentPageIsConvertedToPagesRead() {
        XCTAssertEqual(validate("65", .currentPage), .valid(pagesRead: 25, finishesBook: false))
        XCTAssertEqual(validate("100", .currentPage), .valid(pagesRead: 60, finishesBook: true))
    }

    func testPagesRead() {
        XCTAssertEqual(validate("25", .pagesRead), .valid(pagesRead: 25, finishesBook: false))
        XCTAssertEqual(validate("60", .pagesRead), .valid(pagesRead: 60, finishesBook: true))
    }

    func testUnknownPageCountNeverFinishes() {
        XCTAssertEqual(validate("500", .currentPage, total: nil), .valid(pagesRead: 460, finishesBook: false))
    }

    func testPercentIsConvertedAndNeedsTotal() {
        XCTAssertEqual(validate("50", .percent, total: 301), .valid(pagesRead: 111, finishesBook: false))
        XCTAssertEqual(validate("100", .percent), .valid(pagesRead: 60, finishesBook: true))
        for text in ["101", "40", "0"] {
            guard case .invalid = validate(text, .percent) else { return XCTFail("%\(text) kabul edilmemeliydi") }
        }
        guard case .invalid = validate("50", .percent, total: nil) else { return XCTFail("Toplam bilinmeden yüzde girilemez") }
    }

    func testLongerEditionIsOfferedACorrection() {
        XCTAssertTrue(ReadingEntryInput(mode: .currentPage, text: "320").exceedsTotal(currentPage: 40, total: 300))
        XCTAssertTrue(ReadingEntryInput(mode: .pagesRead, text: "270").exceedsTotal(currentPage: 40, total: 300))
        XCTAssertFalse(ReadingEntryInput(mode: .currentPage, text: "300").exceedsTotal(currentPage: 40, total: 300))
        XCTAssertFalse(ReadingEntryInput(mode: .currentPage, text: "320").exceedsTotal(currentPage: 40, total: nil))
    }

    func testRejectsImpossibleValues() {
        for (text, mode) in [("40", ReadingEntryInput.Mode.currentPage), ("12", .currentPage), ("101", .currentPage), ("61", .pagesRead), ("0", .pagesRead), ("-5", .pagesRead), ("abc", .pagesRead), ("99999999999999999999", .pagesRead)] {
            guard case .invalid = validate(text, mode) else { return XCTFail("\(text) kabul edilmemeliydi") }
        }
        XCTAssertEqual(validate("  ", .currentPage), .empty)
    }
}
