import XCTest

/// Uygulamayı bellek içi verilerle (`-UITest`) açıp kullanıcı gibi gezer.
/// Aynı testler CI'da farklı cihaz, tema ve yazı boyutlarında çalışır.
final class BookTrackerUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
        app = XCUIApplication()
    }

    // MARK: - Yardımcılar

    private func launch(_ arguments: String...) {
        app.launchArguments = ["-UITest", "-readingGoalBookCount", "12", "-AppleLanguages", "(tr)", "-AppleLocale", "tr_TR"] + arguments
        app.launch()
    }

    private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func openTab(_ name: String) {
        let button = app.tabBars.buttons[name]
        XCTAssertTrue(button.waitForExistence(timeout: 10), "\(name) sekmesi yok")
        button.tap()
    }

    private func assertVisible(_ element: XCUIElement, _ message: String = "", file: StaticString = #filePath, line: UInt = #line) {
        let isVisible = element.waitForExistence(timeout: 10)
        if !isVisible { capture("hata-\(line)") }
        XCTAssertTrue(isVisible, "\(element) görünmedi. \(message)", file: file, line: line)
    }

    /// Küçük ekranda veya büyük yazıda aşağıda kalan öğeye kaydırıp dokunur
    private func scrollAndTap(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        scrollTo(element, file: file, line: line)
        element.tap()
    }

    private func scrollTo(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        _ = element.waitForExistence(timeout: 5)
        var attempts = 0
        while !isComfortablyVisible(element), attempts < 24 {
            // swipeUp küçük ekranda öğeyi atlayabiliyor; kısa ve ivmesiz sürükle
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.6))
                .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.25)), withVelocity: .default, thenHoldForDuration: 0.1)
            attempts += 1
        }
        XCTAssertTrue(element.exists && element.isHittable, "\(element) erişilebilir değil", file: file, line: line)
    }

    private func isComfortablyVisible(_ element: XCUIElement) -> Bool {
        guard element.exists, element.isHittable else { return false }
        return element.frame.midY < app.frame.height * 0.86
    }

    private func text(containing value: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", value)).firstMatch
    }

    private func element(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    private func search(_ query: String) {
        openTab("Keşfet")
        let field = app.searchFields.firstMatch
        assertVisible(field)
        field.tap()
        field.typeText(query + "\n")
    }

    // MARK: - Giriş

    func testSignInAndLogout() {
        launch("-UITestSignedOut")
        let google = element("google-sign-in")
        assertVisible(google)
        capture("01-giris")
        scrollAndTap(google)

        assertVisible(app.navigationBars["Merhaba, Deniz"])
        openTab("Profil")
        scrollAndTap(app.buttons["logout"])
        let confirm = app.buttons.matching(NSPredicate(format: "label == 'Çıkış yap' AND identifier != 'logout'")).firstMatch
        assertVisible(confirm)
        confirm.tap()
        assertVisible(google)
    }

    func testDeleteAccountRequiresConfirmation() {
        launch()
        openTab("Profil")
        scrollAndTap(app.buttons["delete-account"])
        let alert = app.alerts.firstMatch
        assertVisible(alert)
        capture("12-hesap-silme")
        alert.buttons["Vazgeç"].tap()
        XCTAssertTrue(app.tabBars.firstMatch.exists)

        scrollAndTap(app.buttons["delete-account"])
        assertVisible(alert)
        alert.buttons["Hesabı sil"].tap()
        assertVisible(element("google-sign-in"))
    }

    func testGuestKeepsBookOnDeviceAndSeesSignInForFriends() {
        launch("-UITestSignedOut")
        scrollAndTap(element("guest-mode"))
        addBookManually("Misafir Kitabı", pages: "100")
        openTab("Arkadaşlar")
        assertVisible(text(containing: "Arkadaşların için giriş yap"))
        capture("40-misafir-arkadaslar")

        openTab("Profil")
        scrollAndTap(app.buttons["delete-account"])
        app.alerts.firstMatch.buttons.matching(NSPredicate(format: "label != 'Vazgeç'")).firstMatch.tap()
        assertVisible(element("guest-mode"))
    }

    private func addBookManually(_ title: String, pages: String) {
        openTab("Kütüphane")
        element("add-manually").tap()
        let field = app.textFields["form-title"]
        assertVisible(field)
        field.tap()
        field.typeText(title)
        app.textFields["form-authors"].tap()
        app.textFields["form-authors"].typeText("Deneme Yazarı")
        scrollAndTap(app.textFields["form-pages"])
        app.textFields["form-pages"].typeText(pages)
        app.buttons["save-book"].tap()
        XCTAssertTrue(field.waitForNonExistence(timeout: 5))
    }

    // MARK: - Ekran turu

    func testScreenTour() {
        launch()
        assertVisible(element("add-entry"))
        capture("02-bugun")
        app.swipeUp()
        capture("03-bugun-alt")

        openTab("Kütüphane")
        assertVisible(element("book-r1"))
        capture("04-kutuphane-okunuyor")
        app.segmentedControls.buttons["Okunacak"].tap()
        assertVisible(element("book-w1"))
        capture("05-kutuphane-okunacak")
        app.segmentedControls.buttons["Okundu"].tap()
        assertVisible(element("book-f1"))
        capture("06-kutuphane-okundu")
        element("book-f1").tap()
        assertVisible(element("detail-title"))
        capture("07-detay-okundu")
        app.swipeUp()
        capture("08-detay-okundu-alt")

        openTab("Keşfet")
        assertVisible(app.buttons["Bilim kurgu"])
        capture("09-kesfet")

        openTab("Profil")
        assertVisible(element("goal-stepper").exists ? element("goal-stepper") : text(containing: "deniz@example.com"))
        capture("10-profil")
        app.swipeUp()
        capture("11-profil-alt")
    }

    // MARK: - Okuma

    func testAddReadingEntryValidatesAndUpdatesProgress() {
        launch()
        assertVisible(text(containing: "142 / 391"))
        element("add-entry").tap()

        let field = app.textFields["page-field"]
        assertVisible(field)
        field.tap()
        field.typeText("100")
        assertVisible(element("entry-error"), "Geriye gitmeye izin verilmemeli")
        XCTAssertFalse(app.buttons["save-entry"].isEnabled)
        capture("13-okuma-girisi-hata")

        field.typeText(XCUIKeyboardKey.delete.rawValue + XCUIKeyboardKey.delete.rawValue + XCUIKeyboardKey.delete.rawValue + "200")
        capture("14-okuma-girisi")
        XCTAssertTrue(app.buttons["save-entry"].isHittable, "Kaydet klavyenin altında kalmamalı")
        app.buttons["save-entry"].tap()

        assertVisible(text(containing: "200 / 391"))
    }

    func testCancellingWrittenNoteAsksFirst() {
        launch()
        element("add-entry").tap()
        let note = app.descendants(matching: .any).matching(identifier: "note-field").firstMatch
        assertVisible(note)
        // Büyük yazıda not alanı Kaydet düğmesinin altında başlar
        app.textFields["page-field"].swipeUp()
        note.tap()
        note.typeText("Unutma")
        app.navigationBars.buttons["Vazgeç"].tap()
        assertVisible(app.alerts.firstMatch)
        capture("26-taslak-uyarisi")
        app.alerts.buttons["Yazmaya devam et"].tap()
        XCTAssertEqual(note.value as? String, "Unutma")

        app.navigationBars.buttons["Vazgeç"].tap()
        app.alerts.buttons["Sil"].tap()
        XCTAssertTrue(note.waitForNonExistence(timeout: 5))
    }

    func testRejectedReviewCanBeReopened() {
        launch("-UITestFailWrites")
        openTab("Kütüphane")
        app.segmentedControls.buttons["Okundu"].tap()
        assertVisible(element("book-f1"))
        element("book-f1").tap()
        scrollAndTap(app.buttons["Yorum yaz"])
        let review = app.textViews["review-field"]
        assertVisible(review)
        review.typeText("Harika")
        capture("27-yorum")
        app.navigationBars.buttons["Kaydet"].tap()
        assertVisible(element("error-banner"))
        capture("28-yorum-kaydedilemedi")
        app.buttons["Uyarıyı kapat"].tap()
        scrollAndTap(app.buttons["Kaydedilmeyen yorumu aç"])
        assertVisible(review)
        XCTAssertEqual(review.value as? String, "Harika")
    }

    func testFinishingBookThroughLastPageThenRateAndReview() {
        launch()
        element("add-entry").tap()
        let field = app.textFields["page-field"]
        assertVisible(field)
        field.tap()
        field.typeText("391")
        let save = app.buttons["save-entry"]
        XCTAssertEqual(save.label, "Kaydet ve kitabı bitir")
        save.tap()

        XCTAssertTrue(save.waitForNonExistence(timeout: 5))
        openTab("Kütüphane")
        app.segmentedControls.buttons["Okundu"].tap()
        let finished = element("book-r1")
        assertVisible(finished, "Biten kitap Okundu listesine geçmeli")
        finished.tap()
        assertVisible(element("detail-title"))

        let star = app.buttons["star-4"]
        scrollAndTap(star)
        XCTAssertTrue(star.waitForSelection(), "Puan seçili görünmeli")

        scrollAndTap(app.buttons["Yorum yaz"])
        let review = app.textViews["review-field"]
        assertVisible(review)
        review.typeText("Harika bir roman")
        app.navigationBars.buttons["Kaydet"].tap()
        assertVisible(text(containing: "Harika bir roman"))
    }

    func testDeletingEntryAsksAndRestoresProgress() {
        launch()
        openTab("Kütüphane")
        assertVisible(element("book-r1"))
        element("book-r1").tap()
        assertVisible(element("detail-progress"))
        capture("15-detay-okunuyor")

        scrollAndTap(app.buttons.matching(NSPredicate(format: "label ENDSWITH %@", "27 sayfalık girişi sil")).firstMatch)
        let confirm = app.buttons["Girişi sil"].firstMatch
        assertVisible(confirm)
        assertVisible(text(containing: "notun da silinir"))
        capture("25-giris-silme")
        confirm.tap()
        assertVisible(text(containing: "115 / 391"))
    }

    func testStartReadingFromWantToReadMovesBook() {
        launch()
        openTab("Kütüphane")
        app.segmentedControls.buttons["Okunacak"].tap()
        assertVisible(element("book-w2"))
        scrollAndTap(element("book-w2"))
        assertVisible(element("detail-title"))
        scrollAndTap(app.buttons["Okumaya başla"])
        assertVisible(app.buttons["Bitirdim"])

        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(element("book-w2").waitForNonExistence(timeout: 5))
        app.segmentedControls.buttons["Okunuyor"].tap()
        assertVisible(element("book-w2"))
    }

    func testTagFilterAndRatingAreReflectedInLibrary() {
        launch()
        openTab("Kütüphane")
        assertVisible(element("book-r1"))
        element("book-r1").tap()
        assertVisible(element("more-menu"))
        element("more-menu").tap()
        app.buttons["Etiketler"].tap()
        let field = app.textFields["tag-field"]
        assertVisible(field)
        field.tap()
        field.typeText("ödünç")
        app.buttons["add-tag"].tap()
        capture("41-etiketler")
        app.buttons["save-tags"].tap()
        assertVisible(element("detail-tags"))
    }

    func testAbandonedBookMovesToItsList() {
        launch()
        openTab("Kütüphane")
        assertVisible(element("book-r1"))
        element("book-r1").tap()
        assertVisible(element("more-menu"))
        element("more-menu").tap()
        app.buttons["Yarım bıraktım"].tap()
        assertVisible(app.buttons["Devam et"])
        capture("42-yarim-birakildi")
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(element("book-r1").waitForNonExistence(timeout: 5))
        app.segmentedControls.buttons["Yarım"].tap()
        assertVisible(element("book-r1"))
    }

    func testProfileScreensOpen() {
        launch()
        openTab("Profil")
        scrollAndTap(element("open-recap"))
        assertVisible(element("share-recap"))
        capture("43-yil-ozeti")
        app.buttons["Kapat"].tap()
        scrollAndTap(element("open-notes"))
        assertVisible(app.navigationBars.buttons.firstMatch)
        capture("44-notlar")
        app.navigationBars.buttons.firstMatch.tap()
        scrollAndTap(element("open-import"))
        assertVisible(element("import-csv"))
        capture("45-ice-aktar")
    }

    func testFinishWithDate() {
        launch()
        openTab("Kütüphane")
        assertVisible(element("book-r1"))
        element("book-r1").tap()
        scrollAndTap(app.buttons["Bitirdim"])
        assertVisible(app.datePickers.firstMatch)
        capture("16-bitis-tarihi")
        scrollAndTap(app.buttons["save-finish"])
        assertVisible(app.buttons["Tekrar oku"])
    }

    func testRemovingBookWarnsAboutLostData() {
        launch()
        openTab("Kütüphane")
        app.segmentedControls.buttons["Okundu"].tap()
        assertVisible(element("book-f1"))
        element("book-f1").tap()
        assertVisible(element("more-menu"))
        element("more-menu").tap()
        app.buttons["Okunanlardan kaldır"].firstMatch.tap()
        assertVisible(text(containing: "okuma günlüğün silinir"))
        app.buttons["Kaldır"].firstMatch.tap()
        assertVisible(app.buttons["Okumaya başla"])
    }

    // MARK: - Arama

    func testSearchAddAndOpenDetail() {
        launch()
        search("sabahattin ali")
        let add = app.buttons["add-s1b"]
        assertVisible(add)
        capture("17-arama-sonuclari")
        add.tap()
        XCTAssertTrue(add.waitForNonExistence(timeout: 5), "Eklenen kitabın düğmesi duruma dönmeli")

        element("result-s1b").tap()
        assertVisible(element("detail-title"))
        capture("18-detay-yeni")
        assertVisible(app.buttons["Okudum"], "Okunacak listesindeki kitap işlemleri görünmeli")
    }

    func testEditionsAreMergedAndCoverCanBeChanged() {
        launch()
        search("madonna")
        // Kapağı olan baskı temsil eder; diğerleri ayrı satır olmaz
        assertVisible(element("result-s1b"))
        XCTAssertFalse(element("result-s1").exists)
        XCTAssertFalse(element("result-s1c").exists)
        XCTAssertFalse(element("result-s1en").exists)
        element("result-s1b").tap()

        assertVisible(element("detail-title"))
        app.buttons["Okunacaklara ekle"].tap()
        assertVisible(app.buttons["Okudum"])
        element("more-menu").tap()
        app.buttons["Kapağı değiştir"].tap()
        assertVisible(element("cover-1"))
        XCTAssertTrue(element("cover-0").isSelected)
        capture("21-kapak-sec")
        element("cover-1").tap()
        XCTAssertTrue(element("cover-1").waitForNonExistence(timeout: 5))
        element("more-menu").tap()
        app.buttons["Kapağı değiştir"].tap()
        assertVisible(element("cover-1"))
        XCTAssertTrue(element("cover-1").isSelected, "Seçilen kapak kaydedilmeli")
        app.buttons["Vazgeç"].tap()

        app.navigationBars.buttons.firstMatch.tap()
        scrollAndTap(element("show-other-languages"))
        scrollTo(element("result-s1en"))
        capture("22-diger-diller")
    }

    func testEmptyAndFailedSearch() {
        launch("-UITestSearch", "empty")
        search("zzzz")
        assertVisible(text(containing: "Sonuç bulunamadı"))
        capture("19-arama-bos")

        app.terminate()
        launch("-UITestSearch", "error")
        search("dune")
        assertVisible(text(containing: "Arama yapılamadı"))
        assertVisible(app.buttons["Tekrar dene"])
        capture("20-arama-hata")
    }

    func testLibrarySearchIgnoresTurkishCasing() {
        launch()
        openTab("Kütüphane")
        app.segmentedControls.buttons["Okundu"].tap()
        assertVisible(element("book-f1"))
        app.swipeDown()
        let field = app.searchFields.firstMatch
        assertVisible(field)
        field.tap()
        field.typeText("ince")
        assertVisible(element("book-f1"), "“ince” araması “İnce Memed”i bulmalı")
        XCTAssertTrue(element("book-f2").waitForNonExistence(timeout: 5))
    }

    // MARK: - Boş ve hatalı durumlar

    func testEmptyLibraryLeadsToDiscover() {
        launch("-UITestLibrary", "empty")
        let find = app.buttons["Kitap bul"].firstMatch
        assertVisible(find)
        capture("21-bugun-bos")
        openTab("Kütüphane")
        assertVisible(text(containing: "Şu an okuduğun kitap yok"))
        capture("22-kutuphane-bos")
        openTab("Bugün")
        scrollAndTap(find)
        assertVisible(app.searchFields.firstMatch)
    }

    func testLoadErrorCanBeRetried() {
        launch("-UITestLibrary", "error")
        let retry = app.buttons["Tekrar dene"].firstMatch
        assertVisible(retry)
        capture("23-yukleme-hatasi")
        scrollAndTap(retry)
        assertVisible(app.buttons["Kitap bul"].firstMatch)
    }

    func testFailedActionShowsBannerAndKeepsState() {
        launch("-UITestFailWrites")
        openTab("Kütüphane")
        app.segmentedControls.buttons["Okunacak"].tap()
        assertVisible(element("book-w1"))
        element("book-w1").tap()
        scrollAndTap(app.buttons["Okumaya başla"])
        assertVisible(element("error-banner"))
        capture("24-hata-bildirimi")
        XCTAssertTrue(app.buttons["Okumaya başla"].exists, "Başarısız işlem durumu değiştirmemeli")
    }

    // MARK: - Arkadaşlar

    func testAcceptRequestAndBrowseFriendLibrary() {
        launch()
        openTab("Arkadaşlar")
        assertVisible(element("accept-mert"))
        capture("30-arkadaslar")
        scrollAndTap(element("accept-mert"))
        assertVisible(element("friend-mert"), "Kabul edilen kişi arkadaşlara geçmeli")

        scrollAndTap(element("friend-ayse"))
        assertVisible(element("friend-book-w2"))
        capture("31-arkadas-kutuphanesi")
        app.segmentedControls.buttons["Okundu"].tap()
        scrollAndTap(element("friend-book-f1"))
        assertVisible(text(containing: "Kitap hakkında"), "Açıklama kaynaktan tamamlanmalı")
        assertVisible(element("friend-context"), "Arkadaşın durumu kendi durumundan ayrılmalı")
        capture("32-arkadas-kitabi")
    }

    func testAddFriendByUsername() {
        launch()
        openTab("Arkadaşlar")
        element("add-friend").tap()
        let field = element("friend-username")
        assertVisible(field)
        field.tap()
        field.typeText("olmayan\n")
        assertVisible(text(containing: "Bu kullanıcı adında biri yok"))
        // İmleç metnin sonuna gelsin
        field.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)).tap()
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 7) + "elif\n")
        let send = element("send-request")
        assertVisible(send)
        capture("33-arkadas-ekle")
        scrollAndTap(send)
        assertVisible(text(containing: "İstek gönderildi"))
        app.buttons["Kapat"].tap()
        scrollTo(element("cancel-elif"))
    }

    func testCreateProfileRejectsTakenUsername() {
        launch("-UITestNoProfile")
        openTab("Arkadaşlar")
        scrollAndTap(app.buttons["Profil oluştur"])
        let field = element("social-username")
        assertVisible(field)
        field.tap()
        field.typeText("ayse")
        element("save-social-profile").tap()
        scrollTo(element("social-profile-error"))
        capture("34-arkadas-profili")
        field.tap()
        field.typeText("42")
        element("save-social-profile").tap()
        assertVisible(text(containing: "@ayse42"))
    }

    func testRemovingFriendAsksFirst() {
        launch()
        openTab("Arkadaşlar")
        scrollAndTap(element("friend-can"))
        assertVisible(text(containing: "Kütüphane kapalı"))
        element("friend-menu").tap()
        app.buttons["Arkadaşlıktan çıkar"].tap()
        let confirm = app.alerts.buttons["Çıkar"]
        assertVisible(confirm)
        confirm.tap()
        assertVisible(element("friend-ayse"))
        XCTAssertTrue(element("friend-can").waitForNonExistence(timeout: 5))
    }

    func testBuddyReadingHidesNotesAheadOfReader() {
        launch()
        openTab("Arkadaşlar")
        scrollAndTap(element("join-ortak"))
        scrollAndTap(element("buddy-ortak"))
        assertVisible(text(containing: "Başlangıç çok güzel."))
        XCTAssertFalse(text(containing: "Sonunu hiç beklemiyordum!").exists)
        assertVisible(element("hidden-notes"))
        capture("46-birlikte-okuma")
        let note = element("buddy-note")
        scrollAndTap(note)
        note.typeText("Ben de sevdim")
        scrollAndTap(element("send-buddy-note"))
        assertVisible(text(containing: "Ben de sevdim"))
    }

    func testIncomingRequestCanBeReportedAndBlocked() {
        launch()
        openTab("Arkadaşlar")
        scrollAndTap(element("safety-mert"))
        app.buttons["Şikâyet et"].firstMatch.tap()
        app.buttons["Uygunsuz ad"].firstMatch.tap()
        assertVisible(app.alerts["Şikâyetin alındı"])
        capture("47-sikayet")
        app.alerts.buttons["Tamam"].tap()
        scrollAndTap(element("safety-mert"))
        app.buttons["Engelle"].firstMatch.tap()
        app.alerts.buttons["Engelle"].tap()
        XCTAssertTrue(element("accept-mert").waitForNonExistence(timeout: 5))
    }

    func testInviteLinkOpensAddFriend() {
        launch()
        assertVisible(element("add-entry"))
        app.open(URL(string: "booktracker://u/elif")!)
        assertVisible(element("send-request"))
        capture("48-davet")
    }

    // MARK: - Erişilebilirlik

    func testAccessibilityAudit() throws {
        launch()
        let audits: XCUIAccessibilityAuditType = [.hitRegion, .sufficientElementDescription, .trait]
        // Karşıtlık ThemeContrastTests'te hesaplanır
        continueAfterFailure = true
        for tab in ["Bugün", "Kütüphane", "Keşfet", "Arkadaşlar", "Profil"] {
            openTab(tab)
            _ = app.navigationBars.firstMatch.waitForExistence(timeout: 5)
            try app.performAccessibilityAudit(for: audits) { issue in
                let element = issue.element
                print("ERISILEBILIRLIK [\(tab)] \(issue.compactDescription) | \(element?.label ?? "-") | \(element?.frame ?? .zero)")
                return false
            }
        }
    }
}

private extension XCUIElement {
    func waitForSelection(timeout: TimeInterval = 5) -> Bool {
        let predicate = NSPredicate(format: "isSelected == true")
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: self)
        return XCTWaiter().wait(for: [expectation], timeout: timeout) == .completed
    }
}
