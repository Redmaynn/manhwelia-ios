import XCTest

final class NavigationSmokeTests: XCTestCase {
    override func setUpWithError() throws { continueAfterFailure = false }

    private func capture(_ app: XCUIApplication, name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    func testTabsSearchAndLocalSettings() throws {
        let app = XCUIApplication()
        app.launch()
        let tabs = app.tabBars.firstMatch
        XCTAssertTrue(tabs.waitForExistence(timeout: 15))
        let search = app.buttons["Seri ara"]
        XCTAssertTrue(search.waitForExistence(timeout: 10))
        XCTAssertGreaterThan(search.frame.minY, 18)
        capture(app, name: "Home safe area")
        XCTAssertFalse(app.buttons["Vitrini düzenle"].exists)
        // The native tab bar's accessibility container can include the system
        // bottom inset. Evaluate the actual interactive tab targets.
        for name in ["Ana sayfa", "Keşfet", "Kütüphane", "Hesap"] {
            let tab = tabs.buttons[name]
            XCTAssertTrue(tab.isHittable, name)
            XCTAssertTrue(app.frame.contains(CGPoint(x: tab.frame.midX, y: tab.frame.midY)), name)
        }
        tabs.buttons["Keşfet"].tap()
        let field = app.textFields["Seri veya tür ara"]
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.tap()
        field.typeText("Solo\n")
        XCTAssertTrue(tabs.buttons["Kütüphane"].waitForExistence(timeout: 10))
        capture(app, name: "Discovery search")
        tabs.buttons["Kütüphane"].tap()
        XCTAssertTrue(app.navigationBars["Kütüphane"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.textFields["Kütüphanede ara"].exists)
        capture(app, name: "Library")
        tabs.buttons["Hesap"].tap()
        XCTAssertTrue(app.navigationBars["Hesap"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["Manhwelia Studio"].exists)
        app.buttons["Ayarlar"].tap()
        let settings = app.buttons["Okuma tercihleri"]
        for _ in 0..<6 where !settings.isHittable { app.swipeUp() }
        XCTAssertTrue(settings.isHittable)
        settings.tap()
        XCTAssertTrue(app.navigationBars["Okuyucu ayarları"].waitForExistence(timeout: 10))
        capture(app, name: "Reader settings")
        app.buttons["Bitti"].tap()
    }

    func testLiveCatalogToReader() throws {
        let app = XCUIApplication()
        app.launch()
        let tabs = app.tabBars.firstMatch
        XCTAssertTrue(tabs.waitForExistence(timeout: 15))
        tabs.buttons["Keşfet"].tap()
        let card = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "catalog-series-")).firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 30), "Live catalog must load real series")
        card.tap()
        let read = app.buttons["series-read"]
        XCTAssertTrue(read.waitForExistence(timeout: 30), "Published chapters must load")
        capture(app, name: "Series detail")
        read.tap()
        let page = app.images.matching(NSPredicate(format: "identifier BEGINSWITH %@", "reader-page-")).firstMatch
        let loaded = page.waitForExistence(timeout: 40)
        capture(app, name: "Reader")
        XCTAssertTrue(loaded, "Live reader must render a real page")
        let viewport=app.scrollViews["chapter-viewport"].firstMatch
        XCTAssertTrue(viewport.waitForExistence(timeout:5))
        let center=viewport.coordinate(withNormalizedOffset:CGVector(dx:0.5,dy:0.35))
        func checkWidth(_ enlarged:Bool) {
            let expected=XCTNSPredicateExpectation(predicate:NSPredicate { object,_ in
                guard let image=object as? XCUIElement,image.exists else{return false}
                let width=image.frame.width
                return enlarged ? width>viewport.frame.width*1.2 : abs(width-viewport.frame.width)<2
            },object:page)
            wait(for:[expected],timeout:6)
        }
        checkWidth(false)
        center.doubleTap()
        checkWidth(true)
        capture(app,name:"Reader zoom")
        center.doubleTap()
        checkWidth(false)
        viewport.pinch(withScale:2,velocity:2)
        checkWidth(true)
        viewport.pinch(withScale:0.4,velocity:-2)
        checkWidth(false)
        viewport.swipeUp()
        XCTAssertTrue(app.buttons["Yer imi"].exists)
        capture(app,name:"Reader after pinch")
    }

    func testContinuousLiveChapterTransition() throws {
        let app=XCUIApplication()
        app.launchArguments += ["-mw-reader-auto-next","YES","-mw-reader-auto-scroll","NO","-mw_reader_layout","vertical","-mw-inline-comments","YES","-mw-reader-immersive","NO"]
        app.launch()
        let tabs=app.tabBars.firstMatch
        XCTAssertTrue(tabs.waitForExistence(timeout:15))
        tabs.buttons["Keşfet"].tap()
        let card=app.buttons["catalog-series-26"]
        XCTAssertTrue(card.waitForExistence(timeout:30))
        card.tap()
        let read=app.buttons["series-read"]
        XCTAssertTrue(read.waitForExistence(timeout:30))
        read.tap()
        let heading=app.buttons.matching(NSPredicate(format:"identifier BEGINSWITH %@","active-chapter-")).firstMatch
        XCTAssertTrue(heading.waitForExistence(timeout:30))
        if !app.buttons["active-chapter-667"].exists {
            heading.tap()
            let search=app.searchFields.firstMatch
            XCTAssertTrue(search.waitForExistence(timeout:10))
            search.tap()
            search.typeText("1")
            let chapter=app.buttons["reader-chapter-667"]
            XCTAssertTrue(chapter.waitForExistence(timeout:15))
            chapter.tap()
            XCTAssertTrue(app.buttons["active-chapter-667"].waitForExistence(timeout:20))
        }
        let viewer=app.scrollViews["chapter-viewport"].firstMatch
        XCTAssertTrue(viewer.waitForExistence(timeout:30))
        let slider=app.sliders["Sayfaya git"]
        XCTAssertTrue(slider.waitForExistence(timeout:15))
        slider.adjust(toNormalizedSliderPosition:1)
        let comments=app.staticTexts.matching(NSPredicate(format:"label BEGINSWITH %@","Yorumlar ·")).firstMatch
        for _ in 0..<24 where !comments.isHittable {viewer.swipeUp()}
        XCTAssertTrue(comments.isHittable)
        capture(app,name:"Continuous chapter comments")
        XCTAssertTrue(app.buttons["active-chapter-667"].exists)
        for _ in 0..<12 where app.buttons["active-chapter-667"].exists {viewer.swipeUp()}
        XCTAssertFalse(app.buttons["active-chapter-667"].exists)
        XCTAssertTrue(app.buttons["active-chapter-668"].exists)
        capture(app,name:"Continuous next chapter")
        for _ in 0..<24 where !app.buttons["active-chapter-667"].exists {viewer.swipeDown()}
        XCTAssertTrue(app.buttons["active-chapter-667"].exists)
    }

    func testLibraryAfterChapterOpen() throws {
        let app = XCUIApplication()
        app.launch()
        let tabs = app.tabBars.firstMatch
        XCTAssertTrue(tabs.waitForExistence(timeout:15))
        tabs.buttons["Keşfet"].tap()
        let field = app.textFields["Seri veya tür ara"]
        XCTAssertTrue(field.waitForExistence(timeout:10))
        field.tap()
        field.typeText("Solo Leveling\n")
        let card = app.buttons.matching(NSPredicate(format:"identifier BEGINSWITH %@ AND label CONTAINS[c] %@", "catalog-series-", "Solo Leveling")).firstMatch
        XCTAssertTrue(card.waitForExistence(timeout:25))
        card.tap()
        XCTAssertTrue(app.buttons["series-read"].waitForExistence(timeout:25))
        app.buttons["series-read"].tap()
        XCTAssertTrue(app.buttons["Yer imi"].waitForExistence(timeout:20))
        capture(app, name:"Reader controls")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(tabs.buttons["Kütüphane"].waitForExistence(timeout:10))
        tabs.buttons["Kütüphane"].tap()
        XCTAssertTrue(app.buttons["Okuma Geçmişi"].waitForExistence(timeout:10))
        capture(app, name: "Library with progress")
        let historyTab = app.buttons["Okuma Geçmişi"]
        for _ in 0..<4 where !historyTab.isHittable { app.buttons["Favoriler"].swipeLeft() }
        historyTab.tap()
        XCTAssertTrue(app.staticTexts["Bugün"].waitForExistence(timeout:10))
        capture(app, name: "History")
    }

    func testGuestAndRecovery() throws {
        let app = XCUIApplication()
        app.launch()
        let tabs = app.tabBars.firstMatch
        XCTAssertTrue(tabs.waitForExistence(timeout:15))
        tabs.buttons["Hesap"].tap()
        let help = app.buttons["Şifremi unuttum"]
        XCTAssertTrue(help.waitForExistence(timeout:10))
        help.tap()
        XCTAssertTrue(app.staticTexts["contact@manhwelia.com"].waitForExistence(timeout:5))
        capture(app,name:"Recovery")
        app.buttons["Girişe dön"].tap()
        let guest = app.buttons["Misafir olarak devam et"]
        for _ in 0..<3 where !guest.isHittable { app.swipeUp() }
        guest.tap()
        XCTAssertTrue(app.textFields["Seri veya tür ara"].waitForExistence(timeout:10))
        capture(app,name:"Guest")
    }

    func testLoginFormRejectsInvalidCredentialsAndRegistrationRequiresTerms() throws {
        let app=XCUIApplication()
        app.launch()
        let tabs=app.tabBars.firstMatch
        XCTAssertTrue(tabs.waitForExistence(timeout:15))
        tabs.buttons["Hesap"].tap()
        let identifier=app.textFields["E-posta veya kullanıcı adı"]
        let password=app.secureTextFields["Şifre"]
        XCTAssertTrue(identifier.waitForExistence(timeout:10))
        capture(app,name:"Account")
        identifier.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout:5))
        capture(app,name:"Keyboard")
        identifier.typeText("manhwelia-ci-nonexistent-4c2f")
        password.tap()
        password.typeText("invalid-ci-password")
        let login=app.buttons["Giriş yap"]
        let visible = XCTNSPredicateExpectation(predicate:NSPredicate { element, _ in (element as? XCUIElement)?.isHittable == true },object:login)
        wait(for:[visible],timeout:5)
        capture(app,name:"Password keyboard")
        XCTAssertTrue(login.isHittable)
        login.tap()
        XCTAssertTrue(app.staticTexts["Kullanıcı adı veya şifre hatalı."].waitForExistence(timeout:35))
        capture(app,name:"Login error")
        let register=app.buttons["Hesap oluştur"]
        for _ in 0..<4 where !register.isHittable{app.swipeUp()}
        XCTAssertTrue(register.isHittable)
        register.tap()
        XCTAssertTrue(app.switches["Kullanım koşullarını kabul ediyorum"].waitForExistence(timeout:10))
        app.swipeDown()
        capture(app,name:"Registration")
        let repeatField = app.secureTextFields["Şifreyi tekrar gir"]
        XCTAssertTrue(repeatField.exists)
        for _ in 0..<3 where !repeatField.isHittable { app.swipeUp() }
        repeatField.tap()
        repeatField.typeText("test")
        XCTAssertTrue(app.staticTexts["Şifreler eşleşmiyor."].waitForExistence(timeout:5))
        XCTAssertFalse(app.buttons["Hesap oluştur"].isEnabled)
        capture(app,name:"Mismatch")
    }
}
