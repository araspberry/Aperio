import XCTest
import UIKit

final class AperioUITests: XCTestCase {
    /// A test that stops mid-rotation must not leave the next one in landscape.
    override func setUp() {
        super.setUp()
        XCUIDevice.shared.orientation = .portrait
    }

    func testIPadLandscapeStudySidebar() throws {
        try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .pad)
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .landscapeLeft
        defer { XCUIDevice.shared.orientation = .portrait }
        let app = XCUIApplication()
        app.launchEnvironment["APERIO_UI_TEST"] = "1"
        app.launchEnvironment["APERIO_UI_TEST_RESET"] = "1"
        app.launch()
        app.open(URL(string:"aperio://reader/#Psalm/23/1")!)
        let launch = app.buttons["reader.study"]
        XCTAssertTrue(launch.waitForExistence(timeout:20))
        launch.tap()
        let divider = app.otherElements["study.sidebarResize"]
        XCTAssertTrue(divider.waitForExistence(timeout:10))
        divider.doubleTap()
        let reader = app.scrollViews["reader.scroll"]
        let study = app.scrollViews["study.content"]
        XCTAssertGreaterThan(study.frame.minX,reader.frame.minX)
        XCTAssertLessThanOrEqual(reader.frame.maxX,study.frame.minX+1)
        XCTAssertTrue(app.buttons["verse.annotate.1"].isHittable)
        XCTAssertFalse(app.otherElements["study.resize"].exists)
        let picker = app.buttons["reader.passagePicker"]
        XCTAssertEqual(picker.frame.midX,reader.frame.midX,accuracy:2)
        let before = study.frame.width
        let start = divider.coordinate(withNormalizedOffset:CGVector(dx:0.5,dy:0.5))
        start.press(forDuration:0.1,thenDragTo:start.withOffset(CGVector(dx:-80,dy:0)))
        XCTAssertGreaterThan(study.frame.width,before+35)
        XCTAssertLessThanOrEqual(reader.frame.maxX,study.frame.minX+1)
        let resized = study.frame.width
        app.buttons["Close Study Center"].tap()
        XCTAssertTrue(launch.waitForExistence(timeout:5)); launch.tap()
        XCTAssertTrue(divider.waitForExistence(timeout:5))
        XCTAssertEqual(study.frame.width,resized,accuracy:2)
        app.buttons["study.Insight"].tap()
        XCTAssertTrue(app.staticTexts["study.overviewTitle"].waitForExistence(timeout:5))
        let landscape = XCTAttachment(screenshot:app.screenshot())
        landscape.name = "iPad landscape – Scripture and adjustable Study Center"; landscape.lifetime = .keepAlways; add(landscape)
        XCUIDevice.shared.orientation = .portrait
        XCTAssertTrue(app.otherElements["study.resize"].waitForExistence(timeout:10))
        XCTAssertFalse(divider.exists)
        XCTAssertTrue(app.buttons["study.Insight"].isSelected)
        XCUIDevice.shared.orientation = .landscapeRight
        XCTAssertTrue(divider.waitForExistence(timeout:10))
        XCTAssertTrue(app.buttons["study.Insight"].isSelected)
        XCTAssertTrue(app.buttons["verse.annotate.1"].isHittable)
        app.buttons["study.Commentary"].tap()
        app.buttons["verse.annotate.2"].tap()
        XCTAssertTrue(study.otherElements["verses.group.2"].waitForExistence(timeout:5))
        XCTAssertTrue(study.otherElements["verses.group.2"].isHittable)
        picker.tap()
        XCTAssertTrue(app.buttons["picker.close"].waitForExistence(timeout:5))
        app.buttons["picker.close"].tap()
        XCTAssertTrue(divider.waitForExistence(timeout:5))
        app.buttons["Close Study Center"].tap()
        XCTAssertTrue(launch.waitForExistence(timeout:5))
        XCTAssertGreaterThan(reader.frame.width,900)
        XCTAssertFalse(app.buttons["reader.audioToggle"].exists)
    }

    func testReaderWithoutNarration() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["APERIO_UI_TEST"] = "1"
        app.launch()
        app.open(URL(string:"aperio://reader/#Psalm/117/1")!)
        XCTAssertTrue(app.buttons["reader.passagePicker"].waitForExistence(timeout:20))
        XCTAssertFalse(app.buttons["reader.audioToggle"].exists)
        XCTAssertFalse(app.buttons["audio.play"].exists)
        XCTAssertTrue(app.buttons["reader.study"].exists)
        app.buttons["reader.study"].tap()
        XCTAssertTrue(app.buttons["Close Study Center"].waitForExistence(timeout:10))
        app.buttons["Close Study Center"].tap()
        app.open(URL(string:"aperio://reader/#John/14/1")!)
        XCTAssertTrue(app.buttons["reader.passagePicker"].waitForExistence(timeout:10))
        XCTAssertFalse(app.buttons["reader.audioToggle"].exists)
        let shot = XCTAttachment(screenshot:app.screenshot())
        shot.name = "Build 35 reader without narration"; shot.lifetime = .keepAlways; add(shot)
    }

    func testExpandedWordStudyPreview() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["APERIO_UI_TEST"] = "1"
        app.launchEnvironment["APERIO_UI_TEST_RESET"] = "1"
        app.launch()
        let content = app.scrollViews["study.content"]
        func reveal(_ element:XCUIElement) {
            for _ in 0..<18 {
                if element.isHittable { return }
                let up = !element.exists || element.frame.midY > content.frame.midY
                let start = content.coordinate(withNormalizedOffset:CGVector(dx:0.8,dy:up ? 0.75 : 0.3))
                let end = content.coordinate(withNormalizedOffset:CGVector(dx:0.8,dy:up ? 0.35 : 0.7))
                start.press(forDuration:0.05,thenDragTo:end,withVelocity:.slow,thenHoldForDuration:0.1)
            }
        }
        // Word study lives in Study Center › Words, on the verse being read.
        func openWord(_ reference:String,_ phrase:String) {
            app.open(URL(string:"aperio://reader/#\(reference)")!)
            XCTAssertTrue(app.buttons["reader.study"].waitForExistence(timeout:20)); app.buttons["reader.study"].tap()
            XCTAssertTrue(app.buttons["study.Lexicon"].waitForExistence(timeout:5)); sleep(1); app.buttons["study.Lexicon"].tap()
            let link = app.otherElements["words.verse"].links[phrase].exists ? app.otherElements["words.verse"].links[phrase] : app.links[phrase]
            XCTAssertTrue(link.waitForExistence(timeout:10),app.debugDescription); link.tap()
        }
        openWord("Acts/14/4","city")
        XCTAssertTrue(app.staticTexts["wordStudy.strong.G4172"].waitForExistence(timeout:5))
        let initial = XCTAttachment(screenshot:app.screenshot()); initial.name = "Word study – city"; initial.lifetime = .keepAlways; add(initial)
        // Every part of the entry stays reachable while the drawer is partly open.
        let usage = app.buttons.matching(NSPredicate(format:"label CONTAINS %@","Meaning & usage")).firstMatch
        reveal(usage); XCTAssertTrue(usage.isHittable,app.debugDescription); usage.tap()
        let example = app.buttons["wordStudy.example.G4172.0"]
        reveal(example); XCTAssertTrue(example.isHittable)
        example.tap()
        XCTAssertTrue(app.buttons["reader.passagePicker"].waitForExistence(timeout:5))
        XCTAssertTrue(app.buttons["reader.passagePicker"].label.contains("Matthew 2,"))
        if app.buttons["Close Study Center"].exists { app.buttons["Close Study Center"].tap() }
        openWord("Acts/14/4","people")
        XCTAssertTrue(app.staticTexts["wordStudy.strong.G4128"].waitForExistence(timeout:5))
        app.otherElements["study.resize"].doubleTap()
        let definition = app.staticTexts["wordStudy.definition.G4128"]
        reveal(definition); XCTAssertTrue(definition.label.contains("assembly"))
        let meaning = app.buttons.matching(NSPredicate(format:"label CONTAINS %@","Meaning & usage")).firstMatch
        reveal(meaning); meaning.tap()
        let first = app.buttons["wordStudy.example.G4128.0"]
        reveal(first); XCTAssertTrue(first.isHittable)
        let expanded = XCTAttachment(screenshot:app.screenshot()); expanded.name = "Expanded meanings – multitude"; expanded.lifetime = .keepAlways; add(expanded)
        let sources = app.buttons.matching(NSPredicate(format:"label == %@","Sources")).firstMatch
        reveal(sources); XCTAssertTrue(sources.isHittable)
        assertStudyCoversBottom(app.screenshot())
        app.buttons["Close Study Center"].tap()
    }

    func testInlineWordStudyPreview() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["APERIO_UI_TEST"] = "1"
        app.launchEnvironment["APERIO_UI_TEST_RESET"] = "1"
        app.launch()
        app.open(URL(string:"aperio://reader/#Romans/1/24")!)
        XCTAssertTrue(app.buttons["reader.study"].waitForExistence(timeout:20)); app.buttons["reader.study"].tap()
        XCTAssertTrue(app.buttons["study.Lexicon"].waitForExistence(timeout:5)); sleep(1); app.buttons["study.Lexicon"].tap()
        let link = app.links["dishonoring"]
        XCTAssertTrue(link.waitForExistence(timeout:10),app.debugDescription)
        link.tap()
        XCTAssertTrue(app.staticTexts["wordStudy.strong.G818"].waitForExistence(timeout:5))
        XCTAssertTrue(app.staticTexts["wordStudy.original"].label.contains("ἀτιμάζεσθαι"))
        XCTAssertFalse(app.textViews["note.editor"].exists)
        assertStudyCoversBottom(app.screenshot())
        let greek = XCTAttachment(screenshot:app.screenshot()); greek.name = "Greek word study"; greek.lifetime = .keepAlways; add(greek)
        let definition = app.staticTexts["wordStudy.definition.G818"]
        for _ in 0..<6 where !definition.isHittable { app.scrollViews["study.content"].swipeUp() }
        XCTAssertTrue(definition.exists)
        app.buttons["Close Study Center"].tap()
        XCTAssertTrue(app.buttons["verse.annotate.24"].waitForExistence(timeout:5),"Closing Study keeps the passage position")
        app.buttons["verse.annotate.24"].tap(); app.buttons["Note"].tap()
        XCTAssertTrue(app.textViews["note.editor"].waitForExistence(timeout:5))
        app.buttons["Cancel"].tap()
        app.open(URL(string:"aperio://reader/#Psalm/23/1")!)
        XCTAssertTrue(app.buttons["reader.study"].waitForExistence(timeout:10)); app.buttons["reader.study"].tap()
        XCTAssertTrue(app.buttons["study.Lexicon"].waitForExistence(timeout:5)); sleep(1); app.buttons["study.Lexicon"].tap()
        let hebrewLink = app.links["is my shepherd"]
        XCTAssertTrue(hebrewLink.waitForExistence(timeout:10)); hebrewLink.tap()
        XCTAssertTrue(app.staticTexts["wordStudy.strong.H7462"].waitForExistence(timeout:5))
        assertStudyCoversBottom(app.screenshot())
        let hebrew = XCTAttachment(screenshot:app.screenshot()); hebrew.name = "Hebrew phrase study"; hebrew.lifetime = .keepAlways; add(hebrew)
        app.buttons["Close Study Center"].tap()
    }

    func testVerseByVersePreview() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["APERIO_UI_TEST"] = "1"
        app.launchEnvironment["APERIO_UI_TEST_RESET"] = "1"
        app.launch()
        app.open(URL(string:"aperio://reader/#Romans/1/24")!)
        XCTAssertTrue(app.buttons["reader.study"].waitForExistence(timeout:20))
        app.buttons["reader.study"].tap(); app.buttons["study.Commentary"].tap()
        let content = app.scrollViews["study.content"]
        let group = content.otherElements["verses.group.24"]
        XCTAssertTrue(group.waitForExistence(timeout:5))
        XCTAssertTrue(group.isHittable,"Verses should start at the selected passage")
        app.otherElements["study.resize"].doubleTap()
        XCTAssertTrue(content.staticTexts["Handed over, and bodies dishonored"].isHittable)
        XCTAssertEqual(content.otherElements.matching(identifier:"verses.note.24").count,1)
        let shot = XCTAttachment(screenshot:app.screenshot()); shot.name = "Romans 1 verse commentary"; shot.lifetime = .keepAlways; add(shot)
        assertStudyCoversBottom(app.screenshot())
        // Independent scrolling still reaches the last note at half height.
        app.otherElements["study.resize"].doubleTap()
        for _ in 0..<14 {
            if content.buttons["verses.read.32"].isHittable { break }
            content.swipeUp()
        }
        XCTAssertTrue(content.buttons["verses.read.32"].isHittable)
        content.buttons["verses.read.32"].tap()
        XCTAssertTrue(app.buttons["reader.passagePicker"].label.contains("Romans 1,"))
        app.open(URL(string:"aperio://reader/#1%20Corinthians/14/33")!)
        app.buttons["reader.study"].tap(); app.buttons["study.Commentary"].tap()
        app.otherElements["study.resize"].doubleTap()
        XCTAssertTrue(content.staticTexts["The God of peace"].waitForExistence(timeout:5))
        XCTAssertTrue(content.staticTexts["The God of peace"].isHittable)
        let corinthians = XCTAttachment(screenshot:app.screenshot()); corinthians.name = "1 Corinthians 14 verse commentary"; corinthians.lifetime = .keepAlways; add(corinthians)
        app.buttons["Close Study Center"].tap()
        app.open(URL(string:"aperio://reader/#Romans/2/1")!)
        app.buttons["reader.study"].tap(); app.buttons["study.Commentary"].tap()
        app.otherElements["study.resize"].doubleTap()
        let note = content.otherElements["verses.note.1"]
        XCTAssertTrue(note.staticTexts["Romans 2:1"].exists)
        app.buttons["Close Study Center"].tap()
    }

    func testCommentaryFollowsTheNewPassageAcrossBooks() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["APERIO_UI_TEST"] = "1"
        app.launchEnvironment["APERIO_UI_TEST_RESET"] = "1"
        app.launch()

        app.open(URL(string:"aperio://reader/#Exodus/2/2")!)
        let picker = app.buttons["reader.passagePicker"]
        XCTAssertTrue(picker.waitForExistence(timeout:20))
        XCTAssertTrue(picker.label.contains("Exodus 2,"))
        app.buttons["reader.study"].tap()
        let content = app.scrollViews["study.content"]
        XCTAssertTrue(content.otherElements["verses.group.1"].waitForExistence(timeout:5))

        picker.tap()
        let search = app.textFields["picker.search"]
        XCTAssertTrue(search.waitForExistence(timeout:5))
        search.tap(); search.typeText("2 Samuel")
        let best = app.buttons["picker.best"]
        XCTAssertTrue(best.waitForExistence(timeout:5)); best.tap()
        pickerChapter(app,19).tap()

        XCTAssertTrue(picker.label.contains("2 Samuel 19,"))
        app.buttons["reader.study"].tap()
        let first = content.otherElements["verses.group.1"]
        XCTAssertTrue(first.waitForExistence(timeout:5))
        XCTAssertTrue(first.staticTexts["Selected passage"].isHittable,"Commentary should open at 2 Samuel 19:1.")
    }

    func testReaderStaysWithinScreenWhileScrolling() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["APERIO_UI_TEST"] = "1"
        app.launchEnvironment["APERIO_UI_TEST_RESET"] = "1"
        app.launch()
        app.open(URL(string:"aperio://reader/#1%20Corinthians/14/3")!)
        let verse = app.descendants(matching:.any).matching(identifier:"verse.3").firstMatch
        XCTAssertTrue(verse.waitForExistence(timeout:20))
        let reader = app.scrollViews["reader.scroll"]
        XCTAssertTrue(reader.exists)
        func assertFits(_ element:XCUIElement,file:StaticString = #filePath,line:UInt = #line) {
            XCTAssertGreaterThanOrEqual(element.frame.minX,reader.frame.minX,file:file,line:line)
            XCTAssertLessThanOrEqual(element.frame.maxX,reader.frame.maxX+1,file:file,line:line)
        }
        assertFits(verse)
        let originalX = verse.frame.minX
        reader.swipeLeft(); XCTAssertEqual(verse.frame.minX,originalX,accuracy:1)
        XCTAssertFalse(app.textViews["note.editor"].exists,"A sideways drag must not open notes")
        reader.swipeRight(); XCTAssertEqual(verse.frame.minX,originalX,accuracy:1)
        XCTAssertFalse(app.textViews["note.editor"].exists,"A sideways drag must not open notes")
        let beforeScroll = verse.frame.minY
        let from = reader.coordinate(withNormalizedOffset:CGVector(dx:0.5,dy:0.6))
        from.press(forDuration:0.05,thenDragTo:reader.coordinate(withNormalizedOffset:CGVector(dx:0.65,dy:0.4)))
        XCTAssertLessThan(verse.frame.minY,beforeScroll-25,"Diagonal vertical swipes must still advance Scripture")
        XCTAssertEqual(verse.frame.minX,originalX,accuracy:1)
        app.open(URL(string:"aperio://reader/#Psalm/119/100")!)
        let threeDigits = app.descendants(matching:.any).matching(identifier:"verse.100").firstMatch
        XCTAssertTrue(threeDigits.waitForExistence(timeout:10)); assertFits(threeDigits)
        let portrait = XCTAttachment(screenshot:app.screenshot()); portrait.name = "Reader horizontal lock portrait"; portrait.lifetime = .keepAlways; add(portrait)
        XCUIDevice.shared.orientation = .landscapeLeft
        XCTAssertTrue(threeDigits.waitForExistence(timeout:5)); assertFits(threeDigits)
        // A sideways swipe turns the page; turning back keeps every verse inside the screen.
        reader.swipeLeft(); reader.swipeRight()
        XCTAssertTrue(threeDigits.waitForExistence(timeout:5)); assertFits(threeDigits)
        XCUIDevice.shared.orientation = .portrait
        app.buttons["reader.study"].tap()
        let handle = app.otherElements["study.resize"]
        XCTAssertTrue(handle.waitForExistence(timeout:5)); handle.doubleTap()
        app.buttons["study.Lexicon"].tap()
        XCTAssertTrue(app.descendants(matching:.any)["words.verse"].waitForExistence(timeout:5),"Words opens on the verse")
        app.buttons["Close Study Center"].tap()
        app.open(URL(string:"aperio://reader/#1%20Corinthians/14/3")!)
        XCTAssertTrue(verse.waitForExistence(timeout:10)); assertFits(verse)
        app.buttons["verse.annotate.3"].tap(); app.buttons["Note"].tap()
        XCTAssertTrue(app.textViews["note.editor"].waitForExistence(timeout:5),"Direct verse notes must remain usable")
        app.buttons["Cancel"].tap()
    }

    // Explicit live-service smoke check; never charges or changes user records.
    func testNLTOnlineReaderPreview() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["APERIO_UI_TEST"] = "1"
        app.launchEnvironment["APERIO_UI_TEST_RESET"] = "1"
        app.launch()
        app.open(URL(string:"aperio://reader/#Psalm/23/1")!)
        XCTAssertTrue(app.buttons["reader.passagePicker"].waitForExistence(timeout:20))
        XCTAssertTrue(app.buttons["reader.passagePicker"].label.contains("BSB"))
        app.buttons["reader.passagePicker"].tap()
        // The translation switch in the picker applies right away.
        XCTAssertTrue(app.buttons["picker.translation.NLT"].waitForExistence(timeout:5))
        app.buttons["picker.translation.NLT"].tap()
        let pickerShot = XCTAttachment(screenshot:app.screenshot()); pickerShot.name = "nlt-translation-picker"; pickerShot.lifetime = .keepAlways; add(pickerShot)
        app.buttons["picker.close"].tap()
        let nltText = app.descendants(matching:.any).matching(NSPredicate(format:"label CONTAINS %@","I have all that I need")).firstMatch
        XCTAssertTrue(nltText.waitForExistence(timeout:30))
        XCTAssertTrue(app.buttons["reader.passagePicker"].label.contains("NLT"))
        let readerShot = XCTAttachment(screenshot:app.screenshot()); readerShot.name = "nlt-psalm23-reader"; readerShot.lifetime = .keepAlways; add(readerShot)
        app.buttons["verse.annotate.1"].tap(); app.buttons["Note"].tap()
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format:"label CONTAINS %@", "I have all that I need")).firstMatch.waitForExistence(timeout:5))
        app.buttons["Cancel"].tap()
        app.buttons["reader.study"].tap(); app.buttons["study.Commentary"].tap()
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format:"label CONTAINS %@", "I have all that I need")).firstMatch.exists)
        app.buttons["study.Lexicon"].tap()
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format:"label CONTAINS %@", "BSB wording")).firstMatch.exists)
        app.buttons["Close Study Center"].tap()
        app.terminate(); app.launchEnvironment["APERIO_UI_TEST_RESET"] = "0"; app.launch()
        app.open(URL(string:"aperio://reader/#Psalm/23/1")!)
        XCTAssertTrue(nltText.waitForExistence(timeout:30))
        XCTAssertTrue(app.buttons["reader.passagePicker"].label.contains("NLT"))
        app.buttons["reader.passagePicker"].tap()
        XCTAssertTrue(app.buttons["picker.translation.BSB"].waitForExistence(timeout:5))
        app.buttons["picker.translation.BSB"].tap(); app.buttons["picker.close"].tap()
        XCTAssertTrue(app.descendants(matching:.any).matching(NSPredicate(format:"label CONTAINS %@","is my shepherd")).firstMatch.waitForExistence(timeout:10))
    }

    func testUnifiedPassagePickerPreview() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["APERIO_UI_TEST"] = "1"
        app.launchEnvironment["APERIO_UI_TEST_RESET"] = "1"
        app.launch()
        XCTAssertTrue(app.buttons["tab.today"].waitForExistence(timeout:20))
        goTo(app,"bible")
        XCTAssertTrue(app.buttons["reader.passagePicker"].waitForExistence(timeout:10))
        func capture(_ name:String) {
            let shot = XCTAttachment(screenshot:app.screenshot()); shot.name = name; shot.lifetime = .keepAlways; add(shot)
        }
        capture("preview-01-reader")
        app.buttons["reader.passagePicker"].tap()
        let search = app.textFields["picker.search"]
        XCTAssertTrue(search.waitForExistence(timeout:5))
        XCTAssertTrue(app.otherElements["picker.dial"].exists || app.descendants(matching:.any)["picker.dial"].exists)
        capture("preview-02-books")
        // Typing a reference goes straight there.
        search.tap(); search.typeText("rom 1 24")
        let best = app.buttons["picker.best"]
        XCTAssertTrue(best.waitForExistence(timeout:5))
        XCTAssertTrue(best.label.contains("Romans 1:24"))
        capture("preview-03-verses")
        best.tap()
        XCTAssertTrue(app.buttons["reader.passagePicker"].label.contains("Romans 1,"))
        XCTAssertTrue(app.buttons["verse.annotate.24"].waitForExistence(timeout:5))
        XCTAssertTrue(app.buttons["verse.annotate.24"].isHittable)
        capture("preview-04-romans")
        // Closing leaves the reader where it was.
        app.buttons["reader.passagePicker"].tap()
        XCTAssertTrue(app.buttons["picker.close"].waitForExistence(timeout:5)); app.buttons["picker.close"].tap()
        XCTAssertTrue(app.buttons["reader.passagePicker"].label.contains("Romans 1,"))
        // A one-chapter book, verse picked from the grid.
        app.buttons["reader.passagePicker"].tap()
        XCTAssertTrue(search.waitForExistence(timeout:5))
        search.tap(); search.typeText("Obadiah")
        XCTAssertTrue(best.waitForExistence(timeout:5)); best.tap()
        XCTAssertTrue(app.buttons["picker.chapter.1"].waitForExistence(timeout:5))
        XCTAssertFalse(app.buttons["picker.chapter.2"].exists)
        let toggle = app.switches["picker.verseToggle"]
        XCTAssertTrue(toggle.waitForExistence(timeout:5))
        toggle.coordinate(withNormalizedOffset:CGVector(dx:0.85,dy:0.5)).tap()
        app.buttons["picker.chapter.1"].tap()
        XCTAssertTrue(app.buttons["picker.verse.1"].waitForExistence(timeout:5))
        XCTAssertFalse(app.buttons["picker.verse.24"].exists)
        app.buttons["picker.verse.1"].tap()
        XCTAssertTrue(app.buttons["reader.passagePicker"].waitForExistence(timeout:5))
        XCTAssertTrue(app.buttons["reader.passagePicker"].label.contains("Obadiah"))
        XCTAssertTrue(app.buttons["verse.annotate.1"].waitForExistence(timeout:5))
        XCTAssertTrue(app.buttons["verse.annotate.1"].isHittable)
        app.buttons["reader.study"].tap()
        XCTAssertTrue(app.otherElements["study.resize"].waitForExistence(timeout:5))
        assertStudyCoversBottom(app.screenshot())
    }

    func testCheckoutReturnOpensReaderAndEditOpensGiving() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["APERIO_UI_TEST"] = "1"
        app.launchEnvironment["APERIO_UI_TEST_RESET"] = "1"
        app.launchEnvironment["APERIO_TEST_STOREFRONT"] = "USA"
        app.launch()
        app.open(URL(string:"aperio://giving/return?attempt=12345678-1234-4234-8234-123456789abc")!)
        XCTAssertTrue(app.buttons["reader.passagePicker"].waitForExistence(timeout:20))
        app.open(URL(string:"aperio://giving/edit")!)
        XCTAssertTrue(app.buttons["giving.amount.25"].waitForExistence(timeout:10))
        XCTAssertFalse(app.staticTexts["Payment received"].exists)
    }

    func testTwoAndThreeDigitVerseNumbersStayOnOneLine() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["APERIO_UI_TEST"] = "1"
        app.launchEnvironment["APERIO_UI_TEST_RESET"] = "1"
        app.launch()
        for (query,resultID,verse) in [("Matthew 7:24","39:7:24",24),("Psalm 119:176","18:119:176",176)] {
            XCTAssertTrue(app.buttons["Search Scripture"].waitForExistence(timeout:20))
            app.buttons["Search Scripture"].tap()
            let field = app.searchFields.firstMatch
            XCTAssertTrue(field.waitForExistence(timeout:5)); field.tap(); field.typeText(query)
            let result = app.buttons["search.result."+resultID]
            XCTAssertTrue(result.waitForExistence(timeout:10)); result.tap()
            let number = app.buttons["verse.annotate.\(verse)"]
            XCTAssertTrue(number.waitForExistence(timeout:5))
            XCTAssertEqual(number.label,"Verse \(verse), highlight or add a note")
            // Linked-word reading exposes the number as a 44-point annotation button.
            let glyphWidth = (String(verse) as NSString).size(withAttributes:[.font:UIFont.monospacedDigitSystemFont(ofSize:12,weight:.regular)]).width
            XCTAssertGreaterThanOrEqual(number.frame.width,glyphWidth,"The number target must fit every digit horizontally")
            XCTAssertLessThanOrEqual(number.frame.height,45,"Verse numbers retain one 44-point tap target")
            let shot = XCTAttachment(screenshot:app.screenshot()); shot.name = query+" verse number"; shot.lifetime = .keepAlways; add(shot)
        }
    }

    func testDailyVerseNotificationPermissionDeliveryAndTap() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["APERIO_UI_TEST"] = "1"
        app.launchEnvironment["APERIO_UI_TEST_RESET"] = "1"
        app.launch()
        XCTAssertTrue(app.buttons["tab.you"].waitForExistence(timeout:20))
        app.buttons["tab.you"].tap(); app.buttons["you.dailyVerse"].tap()
        XCTAssertTrue(app.segmentedControls["subscribe.delivery"].buttons["On my phone"].isSelected)
        let toggle = app.switches["notifications.enabled"]
        XCTAssertTrue(toggle.waitForExistence(timeout:5))
        XCTAssertEqual(toggle.value as? String,"0")
        toggle.tap()
        let springboard = XCUIApplication(bundleIdentifier:"com.apple.springboard")
        let allow = springboard.buttons["Allow"]
        if allow.waitForExistence(timeout:3) { allow.tap() }
        XCTAssertTrue(app.staticTexts["notifications.active"].waitForExistence(timeout:8))
        let preview = app.buttons["notifications.preview"]
        for _ in 0..<4 { if preview.isHittable { break }; app.swipeUp() }
        XCTAssertTrue(preview.isHittable)
        let preferences = XCTAttachment(screenshot:app.screenshot()); preferences.name = "Phone notification preferences"; preferences.lifetime = .keepAlways; add(preferences)
        preview.tap()
        // Leave only once the preview is actually scheduled.
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format:"label CONTAINS %@","preview will arrive")).firstMatch.waitForExistence(timeout:5))
        XCUIDevice.shared.press(.home)
        let verse = springboard.staticTexts.matching(NSPredicate(format:"label == %@","Verse of the Day")).firstMatch
        XCTAssertTrue(verse.waitForExistence(timeout:15),springboard.debugDescription)
        let delivered = XCTAttachment(screenshot:springboard.screenshot()); delivered.name = "Delivered Verse of the Day notification"; delivered.lifetime = .keepAlways; add(delivered)
        verse.tap()
        XCTAssertTrue(app.buttons["reader.passagePicker"].waitForExistence(timeout:10),app.debugDescription)
        let expectedBook = app.buttons["reader.passagePicker"].label
        let expectedChapter = app.buttons["reader.passagePicker"].label
        let destination = XCTAttachment(screenshot:app.screenshot()); destination.name = "Notification opens Scripture"; destination.lifetime = .keepAlways; add(destination)
        app.buttons["tab.you"].tap(); app.buttons["you.dailyVerse"].tap()
        XCTAssertEqual(app.switches["notifications.enabled"].value as? String,"1")
        for _ in 0..<4 { if preview.isHittable { break }; app.swipeUp() }
        preview.tap()
        // Leave only once the preview is actually scheduled.
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format:"label CONTAINS %@","preview will arrive")).firstMatch.waitForExistence(timeout:5))
        XCUIDevice.shared.press(.home)
        // A second Home press makes sure we land on the Home Screen, not the app switcher.
        sleep(1); XCUIDevice.shared.press(.home)
        XCTAssertTrue(verse.waitForExistence(timeout:15),springboard.debugDescription)
        app.terminate()
        verse.tap()
        XCTAssertTrue(app.buttons["reader.passagePicker"].waitForExistence(timeout:15),app.debugDescription)
        XCTAssertEqual(app.buttons["reader.passagePicker"].label,expectedBook)
        XCTAssertEqual(app.buttons["reader.passagePicker"].label,expectedChapter)
        let cold = XCTAttachment(screenshot:app.screenshot()); cold.name = "Notification opens Scripture after termination"; cold.lifetime = .keepAlways; add(cold)
        app.buttons["tab.you"].tap(); app.buttons["you.dailyVerse"].tap()
        if app.switches["notifications.enabled"].value as? String == "1" { app.switches["notifications.enabled"].tap() }
        XCTAssertEqual(app.switches["notifications.enabled"].value as? String,"0")
        app.segmentedControls["subscribe.delivery"].buttons["By email"].tap()
        XCTAssertTrue(app.buttons["subscribe.verse_only"].waitForExistence(timeout:5))
        XCTAssertFalse(app.buttons["subscribe.submit"].isEnabled)
        app.buttons["Done"].tap()
    }

    func testGivingChoicesSubscriptionOptionsAndStudyScrolling() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["APERIO_UI_TEST"] = "1"
        app.launchEnvironment["APERIO_UI_TEST_RESET"] = "1"
        app.launchEnvironment["APERIO_TEST_STOREFRONT"] = "USA"
        app.launch()
        XCTAssertTrue(app.buttons["tab.you"].waitForExistence(timeout:20))
        app.buttons["tab.you"].tap(); app.buttons["you.dailyVerse"].tap()
        app.segmentedControls["subscribe.delivery"].buttons["By email"].tap()
        XCTAssertTrue(app.buttons["subscribe.verse_only"].waitForExistence(timeout:5))
        app.buttons["subscribe.verse_and_updates"].tap()
        XCTAssertTrue(app.buttons["subscribe.verse_and_updates"].isSelected)
        app.buttons["subscribe.verse_only"].tap()
        XCTAssertTrue(app.buttons["subscribe.verse_only"].isSelected)
        let emailShot = XCTAttachment(screenshot:app.screenshot()); emailShot.name = "Email preferences"; emailShot.lifetime = .keepAlways; add(emailShot)
        app.buttons["Done"].tap()
        goTo(app,"give")
        XCTAssertTrue(app.buttons["giving.amount.25"].waitForExistence(timeout:5))
        app.swipeUp()
        app.segmentedControls["giving.frequency"].buttons["Monthly"].tap()
        app.buttons["giving.amount.50"].tap()
        XCTAssertEqual(app.staticTexts["giving.summary"].label,"$50.00")
        app.buttons["giving.amount.Other"].tap()
        app.textFields["giving.custom"].typeText("17.75")
        app.buttons["Done"].tap()
        XCTAssertEqual(app.staticTexts["giving.summary"].label,"$17.75")
        XCTAssertTrue(app.buttons["giving.continue"].isEnabled)
        let give = XCTAttachment(screenshot:app.screenshot()); give.name = "Selected monthly gift"; give.lifetime = .keepAlways; add(give)
        // Never launch a live payment during UI tests.
        goTo(app,"bible")
        app.buttons["reader.study"].tap()
        let handle = app.otherElements["study.resize"]
        XCTAssertTrue(handle.waitForExistence(timeout:5))
        let scroll = app.scrollViews["study.content"]
        app.buttons["study.Insight"].tap()
        func reachLastSection() {
            scroll.swipeUp(velocity:.fast) // Also lets a preceding resize animation settle.
            let y = handle.frame.midY
            let sources = app.buttons["study.sources"]
            for _ in 0..<25 {
                if sources.isHittable { break }
                scroll.swipeUp(velocity:.fast)
            }
            XCTAssertTrue(sources.isHittable,"The final study section must remain reachable at this height")
            XCTAssertEqual(handle.frame.midY,y,accuracy:4,"Scrolling study content must not resize the panel")
            for _ in 0..<25 {
                if app.staticTexts["study.overviewTitle"].isHittable { break }
                scroll.swipeDown(velocity:.fast)
            }
            XCTAssertTrue(app.staticTexts["study.overviewTitle"].isHittable,"The start of the study must remain reachable")
        }
        reachLastSection()
        let start = handle.coordinate(withNormalizedOffset:CGVector(dx:0.5,dy:0.5))
        start.press(forDuration:0.1,thenDragTo:start.withOffset(CGVector(dx:0,dy:155)))
        reachLastSection()
        handle.doubleTap()
        reachLastSection()
        assertStudyCoversBottom(app.screenshot())
    }

    func testRememberedScriptureSearch() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["APERIO_UI_TEST"] = "1"
        app.launchEnvironment["APERIO_UI_TEST_RESET"] = "1"
        app.launch()
        XCTAssertTrue(app.buttons["Search Scripture"].waitForExistence(timeout:20))
        app.buttons["Search Scripture"].tap()
        let field = app.searchFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout:5)); field.tap(); field.typeText("Works tested in fire")
        let result = app.buttons["search.result.45:3:13"]
        XCTAssertTrue(result.waitForExistence(timeout:10))
        let shot = XCTAttachment(screenshot:app.screenshot()); shot.name = "Remembered wording search"; shot.lifetime = .keepAlways; add(shot)
        result.tap()
        XCTAssertTrue(app.buttons["reader.passagePicker"].waitForExistence(timeout:5))
        XCTAssertTrue(app.buttons["reader.passagePicker"].label.contains("1 Corinthians"))
        XCTAssertTrue(app.buttons["verse.annotate.13"].isHittable)
    }

    func testMobileUpdatesAndResizableStudy() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["APERIO_UI_TEST"] = "1"
        app.launchEnvironment["APERIO_UI_TEST_RESET"] = "1"
        app.launchEnvironment["APERIO_TEST_STOREFRONT"] = "USA"
        app.launch()
        XCTAssertTrue(app.buttons["tab.you"].waitForExistence(timeout:20))
        let home = XCTAttachment(screenshot:app.screenshot()); home.name = "Refined header"; home.lifetime = .keepAlways; add(home)
        app.buttons["tab.you"].tap(); app.buttons["you.dailyVerse"].tap()
        app.segmentedControls["subscribe.delivery"].buttons["By email"].tap()
        XCTAssertTrue(app.textFields["subscribe.email"].waitForExistence(timeout:5))
        XCTAssertFalse(app.buttons["subscribe.submit"].isEnabled)
        app.textFields["subscribe.email"].tap(); app.textFields["subscribe.email"].typeText("reader@example.test")
        app.swipeUp()
        XCTAssertFalse(app.buttons["subscribe.submit"].isEnabled)
        app.switches["subscribe.consent"].tap()
        XCTAssertTrue(app.buttons["subscribe.submit"].isEnabled)
        // No automated signup is sent to the public database.
        app.buttons["Done"].tap()
        goTo(app,"give")
        XCTAssertTrue(app.buttons["giving.continue"].waitForExistence(timeout:5))
        let give = XCTAttachment(screenshot:app.screenshot()); give.name = "US giving"; give.lifetime = .keepAlways; add(give)
        goTo(app,"bible")
        app.buttons["reader.passagePicker"].tap()
        XCTAssertTrue(app.textFields["picker.search"].waitForExistence(timeout:5))
        pickerChapter(app,24).tap()
        XCTAssertTrue(app.buttons["reader.passagePicker"].waitForExistence(timeout:5))
        XCTAssertTrue(app.buttons["reader.passagePicker"].label.contains("24"))
        app.buttons["reader.passagePicker"].tap()
        pickerChapter(app,23).tap()
        let study = app.buttons["reader.study"]
        XCTAssertTrue(study.waitForExistence(timeout:5)); sleep(1)
        study.tap()
        let handle = app.otherElements["study.resize"]
        XCTAssertTrue(handle.waitForExistence(timeout:5))
        let initialY = handle.frame.midY
        XCTAssertGreaterThan(initialY,app.frame.height*0.4)
        XCTAssertLessThan(initialY,app.frame.height*0.78)
        assertStudyCoversBottom(app.screenshot())
        let half = XCTAttachment(screenshot:app.screenshot()); half.name = "Half-height Study Center"; half.lifetime = .keepAlways; add(half)
        let start = handle.coordinate(withNormalizedOffset:CGVector(dx:0.5,dy:0.5))
        start.press(forDuration:0.1,thenDragTo:start.withOffset(CGVector(dx:0,dy:-180)))
        XCTAssertLessThan(handle.frame.midY,initialY-100)
        let raisedY = handle.frame.midY
        let raised = handle.coordinate(withNormalizedOffset:CGVector(dx:0.5,dy:0.5))
        raised.press(forDuration:0.1,thenDragTo:raised.withOffset(CGVector(dx:0,dy:140)))
        XCTAssertGreaterThan(handle.frame.midY,raisedY+80)
        assertStudyCoversBottom(app.screenshot())
        app.buttons["Close Study Center"].tap()
        XCTAssertTrue(handle.waitForNonExistence(timeout:3))
        app.buttons["reader.study"].tap()
        XCTAssertTrue(handle.waitForExistence(timeout:5))
        XCTAssertEqual(handle.frame.midY,initialY,accuracy:5)
        handle.doubleTap()
        XCTAssertFalse(app.buttons["tab.today"].exists,"Global navigation stays hidden while studying to avoid covering content")
        assertStudyCoversBottom(app.screenshot())
        app.terminate()
        app.launchEnvironment["APERIO_TEST_STOREFRONT"] = "GBR"
        app.launch()
        XCTAssertTrue(app.buttons["tab.today"].waitForExistence(timeout:20))
        app.buttons["tab.you"].tap()
        XCTAssertTrue(app.buttons["you.privacy"].waitForExistence(timeout:5))
        XCTAssertFalse(app.buttons["you.give"].exists,"External giving must not appear outside the US storefront")
        XCUIDevice.shared.orientation = .landscapeLeft
        defer { XCUIDevice.shared.orientation = .portrait }
        XCTAssertTrue(app.buttons["tab.today"].waitForExistence(timeout:5))
        XCTAssertTrue(app.buttons["tab.today"].isHittable,"The tab capsule stays reachable in landscape")
    }

    func testAppStoreScreenshots() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["APERIO_UI_TEST"] = "1"
        app.launchEnvironment["APERIO_UI_TEST_RESET"] = "1"
        app.launch()
        XCTAssertTrue(app.buttons["tab.today"].waitForExistence(timeout:20))
        func capture(_ name:String) {
            let shot = XCTAttachment(screenshot:app.screenshot())
            shot.name = name; shot.lifetime = .keepAlways; add(shot)
        }
        capture("01-home")
        goTo(app,"bible")
        XCTAssertTrue(app.buttons["reader.study"].waitForExistence(timeout:10))
        capture("02-bible")
        app.buttons["reader.study"].tap()
        XCTAssertTrue(app.buttons["study.Lexicon"].waitForExistence(timeout:5))
        app.otherElements["study.resize"].doubleTap()
        capture("03-commentary")
        app.buttons["study.Lexicon"].tap()
        let phrase = app.buttons.matching(NSPredicate(format:"identifier BEGINSWITH %@","words.word.")).firstMatch
        XCTAssertTrue(phrase.waitForExistence(timeout:5)); phrase.tap()
        XCTAssertTrue(app.staticTexts["wordStudy.phrase"].waitForExistence(timeout:5))
        capture("04-lexicon")
    }

    func testNativeReadingStudyAndPersonalData() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["APERIO_UI_TEST"] = "1"
        app.launchEnvironment["APERIO_UI_TEST_RESET"] = "1"
        app.launch()
        app.launchEnvironment["APERIO_UI_TEST_RESET"] = "0"
        XCTAssertTrue(app.buttons["tab.today"].waitForExistence(timeout:20))
        goTo(app,"bible")
        XCTAssertTrue(app.buttons["reader.study"].waitForExistence(timeout:10))
        let reader = XCTAttachment(screenshot:app.screenshot()); reader.name = "Floating Study Center pill"; reader.lifetime = .keepAlways; add(reader)
        XCTAssertTrue(app.buttons["tab.today"].isHittable)
        app.buttons["reader.study"].tap()
        XCTAssertTrue(app.buttons["study.Lexicon"].waitForExistence(timeout:5))
        app.otherElements["study.resize"].doubleTap()
        XCTAssertFalse(app.buttons["tab.today"].exists,"Global navigation stays hidden while studying to avoid covering content")
        XCTAssertEqual(app.otherElements["study.resize"].value as? String,"100 percent expanded")
        XCTAssertTrue(app.buttons["verse.annotate.5"].waitForNonExistence(timeout:3),"Covered Scripture must not remain exposed to VoiceOver")
        assertStudyCoversBottom(app.screenshot())
        app.buttons["study.Lexicon"].tap()
        XCTAssertTrue(app.descendants(matching:.any)["words.verse"].waitForExistence(timeout:5),"Words opens on the verse")
        let firstPhrase = app.buttons.matching(NSPredicate(format:"identifier BEGINSWITH %@","words.word.")).firstMatch
        XCTAssertTrue(firstPhrase.waitForExistence(timeout:5))
        firstPhrase.tap()
        XCTAssertTrue(app.staticTexts["wordStudy.phrase"].waitForExistence(timeout:5))
        let study = XCTAttachment(screenshot:app.screenshot()); study.name = "Hebrew word study"; study.lifetime = .keepAlways; add(study)
        assertStudyCoversBottom(app.screenshot())
        let all = app.buttons["words.all"]; for _ in 0..<8 where !all.isHittable { app.scrollViews["study.content"].swipeUp() }; all.tap()
        app.buttons["Close Study Center"].tap()
        app.buttons["verse.annotate.1"].tap(); app.buttons["Note"].tap()
        let note = app.textViews["note.editor"]
        XCTAssertTrue(note.waitForExistence(timeout:5)); note.tap(); note.typeText("A quiet reminder from the native test.")
        app.buttons["olive highlight"].tap()
        app.buttons["Save"].tap()
        goTo(app,"saved")
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format:"label CONTAINS %@","A quiet reminder")).firstMatch.waitForExistence(timeout:5))
        goTo(app,"prayer")
        app.buttons["Write a prayer"].tap()
        let title = app.textFields["prayer.title"]; XCTAssertTrue(title.waitForExistence(timeout:5)); title.tap(); title.typeText("A prayer for today")
        let body = app.textViews["prayer.body"]; body.tap(); body.typeText("Thank you for the gift of this day.")
        app.buttons["Save"].tap()
        XCTAssertTrue(app.staticTexts["A prayer for today"].waitForExistence(timeout:5))
        let attachment = XCTAttachment(screenshot:app.screenshot()); attachment.name = "Native prayer journal"; attachment.lifetime = .keepAlways; add(attachment)
        app.terminate(); app.launch()
        goTo(app,"saved")
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format:"label CONTAINS %@","A quiet reminder")).firstMatch.waitForExistence(timeout:5))
        goTo(app,"bible")
        app.buttons["reader.passagePicker"].tap()
        let search = app.textFields["picker.search"]
        XCTAssertTrue(search.waitForExistence(timeout:5))
        search.tap(); search.typeText("Genesis")
        XCTAssertTrue(app.buttons["picker.best"].waitForExistence(timeout:5)); app.buttons["picker.best"].tap()
        let introduction = app.buttons["picker.introduction"]
        XCTAssertTrue(introduction.waitForExistence(timeout:5))
        for _ in 0..<4 where !introduction.isHittable { app.scrollViews["picker.content"].swipeUp() }
        introduction.tap()
        XCTAssertTrue(app.staticTexts["A Beginning Larger Than One Family"].waitForExistence(timeout:5))
        XCTAssertTrue(app.buttons["tab.bible"].isHittable)
        let intro = XCTAttachment(screenshot:app.screenshot()); intro.name = "Book introduction"; intro.lifetime = .keepAlways; add(intro)
    }

    /// The four-tab capsule replaced the old "+" menu. Give lives under You;
    /// Saved and Prayer are the two halves of Journal.
    private func goTo(_ app:XCUIApplication,_ place:String) {
        switch place {
        case "give": app.buttons["tab.you"].tap(); let give = app.buttons["you.give"]; XCTAssertTrue(give.waitForExistence(timeout:5)); give.tap()
        case "saved","prayer":
            app.buttons["tab.journal"].tap()
            let section = app.segmentedControls["journal.section"].buttons[place == "saved" ? "Saved" : "Prayer"]
            XCTAssertTrue(section.waitForExistence(timeout:5)); section.tap()
        default: app.buttons["tab.\(place)"].tap()
        }
    }

    private func assertStudyCoversBottom(_ screenshot:XCUIScreenshot,expectedChannels:[Int] = [48,53,54],file:StaticString = #filePath,line:UInt = #line) {
        guard let image = screenshot.image.cgImage else { return XCTFail("Missing screenshot",file:file,line:line) }
        // Sample the bottom safe area away from the home indicator. The reported
        // regression left Scripture visible in this band. Word study now has a light surface.
        for fraction in [0.08,0.25,0.75,0.92] {
            let rect = CGRect(x:Int(Double(image.width)*fraction),y:image.height-8,width:1,height:1)
            guard let pixel = image.cropping(to:rect) else { return XCTFail("Missing bottom pixel",file:file,line:line) }
            var rgba = [UInt8](repeating:0,count:4)
            let rendered = rgba.withUnsafeMutableBytes { bytes -> Bool in
                guard let context = CGContext(data:bytes.baseAddress,width:1,height:1,bitsPerComponent:8,bytesPerRow:4,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue) else { return false }
                context.draw(pixel,in:CGRect(x:0,y:0,width:1,height:1)); return true
            }
            XCTAssertTrue(rendered,file:file,line:line)
            XCTAssertTrue(zip(rgba.prefix(3),expectedChannels).allSatisfy { abs(Int($0.0)-$0.1) <= 10 },"Drawer must cover the screen's bottom edge with its opaque surface; found \(rgba)",file:file,line:line)
        }
    }

    /// Walks through the design-review changes and saves screenshots to the
    /// folder named by TEST_RUNNER_UX_SCREENS_DIR, when it is set.
    func testFloatingTabBar() {
        continueAfterFailure = true
        let folder = ProcessInfo.processInfo.environment["UX_SCREENS_DIR"]
        let app = XCUIApplication()
        func shot(_ name:String) {
            let image = app.screenshot()
            let attachment = XCTAttachment(screenshot:image); attachment.name = name; attachment.lifetime = .keepAlways; add(attachment)
            if let folder { try? image.pngRepresentation.write(to:URL(fileURLWithPath:folder).appendingPathComponent(name+".png")) }
        }
        app.launchEnvironment["APERIO_UI_TEST"] = "1"
        app.launchEnvironment["APERIO_UI_TEST_RESET"] = "1"
        app.launch()
        XCTAssertTrue(app.buttons["tab.today"].waitForExistence(timeout:20))
        sleep(1); shot("30-capsule-today")
        app.buttons["tab.journal"].tap(); sleep(1)
        XCTAssertTrue(app.buttons["tab.journal"].isSelected)
        shot("31-capsule-journal")
        app.buttons["tab.bible"].tap(); sleep(1)
        let study = app.buttons["reader.study"]
        XCTAssertTrue(study.waitForExistence(timeout:10))
        XCTAssertEqual(study.frame.midY,app.buttons["tab.bible"].frame.midY,accuracy:2,"Study sits inside the capsule")
        XCTAssertFalse(app.descendants(matching:.any)["reader.dock"].exists,"No separate dark Study bar")
        shot("32-capsule-reader")
        app.buttons["tab.today"].tap()
        app.buttons["header.appearance"].tap()
        XCTAssertTrue(app.buttons["Night"].waitForExistence(timeout:5)); app.buttons["Night"].tap(); sleep(1)
        shot("33-capsule-night")
        app.buttons["tab.journal"].tap(); sleep(1)
        shot("34-capsule-journal-night")
        app.buttons["header.appearance"].tap()
        if app.buttons["Automatic"].waitForExistence(timeout:5) { app.buttons["Automatic"].tap() }
    }

    /// A chapter tile in the open book of the passage picker, scrolled into reach.
    private func pickerChapter(_ app: XCUIApplication, _ chapter: Int) -> XCUIElement {
        let tile = app.buttons["picker.chapter.\(chapter)"]
        _ = app.textFields["picker.search"].waitForExistence(timeout:5)
        for _ in 0..<6 where !(tile.exists && tile.isHittable) { app.scrollViews["picker.content"].swipeUp(velocity:.slow) }
        XCTAssertTrue(tile.waitForExistence(timeout:5))
        return tile
    }

    /// The book dial: drag the dot around the ring; the book shows in the middle.
    func testBookDial() {
        continueAfterFailure = false
        let folder = ProcessInfo.processInfo.environment["UX_SCREENS_DIR"]
        let app = XCUIApplication()
        func shot(_ name:String) {
            sleep(1)
            let image = app.screenshot()
            let attachment = XCTAttachment(screenshot:image); attachment.name = name; attachment.lifetime = .keepAlways; add(attachment)
            if let folder { try? image.pngRepresentation.write(to:URL(fileURLWithPath:folder).appendingPathComponent(name+".png")) }
        }
        app.launchEnvironment["APERIO_UI_TEST"] = "1"
        app.launchEnvironment["APERIO_UI_TEST_RESET"] = "1"
        app.launch()
        app.open(URL(string:"aperio://reader/#John/3/1")!)
        let picker = app.buttons["reader.passagePicker"]
        XCTAssertTrue(picker.waitForExistence(timeout:20)); sleep(1)
        picker.tap()
        let dial = app.descendants(matching:.any)["picker.dial"]
        XCTAssertTrue(dial.waitForExistence(timeout:5))
        if app.buttons["Dial"].exists && !app.buttons["Dial"].isSelected { app.buttons["Dial"].tap() }
        XCTAssertTrue((dial.value as? String ?? "").contains("John"))
        shot("85-dial-open")
        // Drag the dot from John round to the Psalms.
        func spot(_ book: Double) -> XCUICoordinate {
            let frame = dial.frame
            let side = min(frame.width,340), radius = side/2 - 22
            let center = CGPoint(x:frame.midX,y:frame.minY + side/2)
            let a = CGFloat((135 + 270 * book / 65) * Double.pi / 180)
            return app.coordinate(withNormalizedOffset:.zero).withOffset(CGVector(dx:center.x + CGFloat(cos(Double(a))) * radius,dy:center.y + CGFloat(sin(Double(a))) * radius))
        }
        spot(42).press(forDuration:0.2,thenDragTo:spot(18),withVelocity:.slow,thenHoldForDuration:0.3)
        XCTAssertTrue((dial.value as? String ?? "").contains("Poetry & Wisdom"),"Dial moved to \(dial.value ?? "")")
        let chapter = app.buttons["picker.chapter.1"]
        XCTAssertTrue(chapter.waitForExistence(timeout:5),"Letting go shows the book's chapters")
        shot("86-dial-psalms-chapters")
        sleep(1)
        // A tap on the ring jumps straight there.
        spot(57).tap()
        let chosen = (dial.value as? String ?? "").components(separatedBy:",").first ?? ""
        XCTAssertTrue((dial.value as? String ?? "").contains("Letters"),"Tapped near Hebrews, got \(chosen)")
        pickerChapter(app,1).tap()
        XCTAssertTrue(picker.waitForExistence(timeout:5))
        XCTAssertTrue(picker.label.contains("\(chosen) 1,"),"\(picker.label) should be \(chosen) 1")
        // The grid is still there for anyone who prefers it.
        picker.tap()
        XCTAssertTrue(app.buttons["Grid"].waitForExistence(timeout:5)); app.buttons["Grid"].tap()
        XCTAssertTrue(app.buttons["picker.book.0"].waitForExistence(timeout:5))
        app.buttons["Dial"].tap()
        XCTAssertTrue(dial.waitForExistence(timeout:5))
        app.buttons["picker.close"].tap()
        for (theme,name) in [("Night","87-dial-night"),("Sepia","88-dial-sepia")] {
            app.buttons["header.appearance"].tap()
            XCTAssertTrue(app.buttons[theme].waitForExistence(timeout:5)); app.buttons[theme].tap()
            XCTAssertTrue(picker.waitForExistence(timeout:5)); picker.tap()
            XCTAssertTrue(dial.waitForExistence(timeout:5))
            shot(name)
            app.buttons["picker.close"].tap()
        }
        app.buttons["header.appearance"].tap()
        if app.buttons["Automatic"].waitForExistence(timeout:5) { app.buttons["Automatic"].tap() }
    }

    /// The redesigned "Go to" picker: type anything, or tap a book then a chapter.
    func testPassagePickerRedesign() {
        continueAfterFailure = false
        let folder = ProcessInfo.processInfo.environment["UX_SCREENS_DIR"]
        let app = XCUIApplication()
        func shot(_ name:String) {
            sleep(1)
            let image = app.screenshot()
            let attachment = XCTAttachment(screenshot:image); attachment.name = name; attachment.lifetime = .keepAlways; add(attachment)
            if let folder { try? image.pngRepresentation.write(to:URL(fileURLWithPath:folder).appendingPathComponent(name+".png")) }
        }
        app.launchEnvironment["APERIO_UI_TEST"] = "1"
        app.launchEnvironment["APERIO_UI_TEST_RESET"] = "1"
        app.launch()
        // Two chapters visited, so "Pick up where you left off" has something to show.
        app.open(URL(string:"aperio://reader/#Psalm/23/1")!)
        let picker = app.buttons["reader.passagePicker"]
        XCTAssertTrue(picker.waitForExistence(timeout:20))
        app.open(URL(string:"aperio://reader/#John/3/1")!)
        XCTAssertTrue(picker.waitForExistence(timeout:10))
        sleep(1)
        picker.tap()
        let search = app.textFields["picker.search"]
        XCTAssertTrue(search.waitForExistence(timeout:5))
        XCTAssertTrue(app.buttons["picker.recent.0"].exists || app.buttons["picker.recent.1"].exists,"Recent chapters show up top")
        XCTAssertTrue((app.descendants(matching:.any)["picker.dial"].value as? String ?? "").contains("John"),"The dial starts on the current book")
        shot("79-picker-open")
        search.tap(); search.typeText("jn 3 16")
        let best = app.buttons["picker.best"]
        XCTAssertTrue(best.waitForExistence(timeout:5))
        XCTAssertTrue(best.label.contains("John 3:16"))
        shot("80-picker-typed")
        app.buttons["Clear"].firstMatch.tap()
        search.typeText("phillipians")
        XCTAssertTrue(best.waitForExistence(timeout:5))
        XCTAssertTrue(best.label.contains("Philippians"),"A small typo still finds the book")
        best.tap()
        XCTAssertTrue(app.buttons["picker.chapter.4"].waitForExistence(timeout:5))
        XCTAssertFalse(app.buttons["picker.chapter.5"].exists)
        shot("81-picker-book-open")
        app.buttons["picker.chapter.4"].tap()
        XCTAssertTrue(picker.waitForExistence(timeout:5))
        XCTAssertTrue(picker.label.contains("Philippians 4,"))
        // Words that aren't a book offer a Scripture search instead.
        picker.tap()
        XCTAssertTrue(search.waitForExistence(timeout:5))
        search.tap(); search.typeText("peace")
        XCTAssertTrue(app.buttons["picker.searchScripture"].waitForExistence(timeout:5))
        shot("82-picker-search-instead")
        app.buttons["picker.close"].tap()
        app.buttons["header.appearance"].tap()
        XCTAssertTrue(app.buttons["Night"].waitForExistence(timeout:5)); app.buttons["Night"].tap()
        XCTAssertTrue(picker.waitForExistence(timeout:5)); picker.tap()
        XCTAssertTrue(app.textFields["picker.search"].waitForExistence(timeout:5))
        shot("83-picker-night")
        app.buttons["picker.close"].tap()
        app.buttons["header.appearance"].tap()
        if app.buttons["Sepia"].waitForExistence(timeout:5) {
            app.buttons["Sepia"].tap()
            XCTAssertTrue(picker.waitForExistence(timeout:5)); picker.tap()
            XCTAssertTrue(app.textFields["picker.search"].waitForExistence(timeout:5))
            shot("84-picker-sepia")
            app.buttons["picker.close"].tap()
            app.buttons["header.appearance"].tap()
        }
        if app.buttons["Automatic"].waitForExistence(timeout:5) { app.buttons["Automatic"].tap() }
    }

    func testReaderCapsule() {
        continueAfterFailure = false
        let folder = ProcessInfo.processInfo.environment["UX_SCREENS_DIR"]
        let app = XCUIApplication()
        func shot(_ name:String) {
            sleep(1)
            let image = app.screenshot()
            let attachment = XCTAttachment(screenshot:image); attachment.name = name; attachment.lifetime = .keepAlways; add(attachment)
            if let folder { try? image.pngRepresentation.write(to:URL(fileURLWithPath:folder).appendingPathComponent(name+".png")) }
        }
        app.launchEnvironment["APERIO_UI_TEST"] = "1"
        app.launchEnvironment["APERIO_UI_TEST_RESET"] = "1"
        app.launch()
        app.open(URL(string:"aperio://reader/#James/1/1")!)
        let study = app.buttons["reader.study"]
        XCTAssertTrue(study.waitForExistence(timeout:20))
        XCTAssertEqual(study.frame.midY,app.buttons["tab.bible"].frame.midY,accuracy:2)
        shot("76-reader-capsule")
        let reader = app.scrollViews["reader.scroll"]
        reader.swipeUp(velocity:.slow)
        XCTAssertTrue(study.waitForNonExistence(timeout:3),"Capsule tucks away while reading on")
        shot("77-reader-capsule-hidden")
        reader.swipeDown(velocity:.slow)
        XCTAssertTrue(study.waitForExistence(timeout:3),"Capsule returns when scrolling back")
        study.tap()
        XCTAssertTrue(app.buttons["Close Study Center"].waitForExistence(timeout:5))
        app.buttons["Close Study Center"].tap()
        app.buttons["header.appearance"].tap()
        XCTAssertTrue(app.buttons["Night"].waitForExistence(timeout:5)); app.buttons["Night"].tap()
        XCTAssertTrue(study.waitForExistence(timeout:5))
        shot("78-reader-capsule-night")
        app.buttons["header.appearance"].tap()
        if app.buttons["Automatic"].waitForExistence(timeout:5) { app.buttons["Automatic"].tap() }
    }

    /// Plans from a downloaded file: the demo file adds an Advent plan and renames
    /// "Anxious to at peace". The new file is used from the next launch.
    func testRemotePlanCatalog() {
        continueAfterFailure = false
        let folder = ProcessInfo.processInfo.environment["UX_SCREENS_DIR"]
        let demo = URL(fileURLWithPath:#filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("PlanCatalog/demo/catalog.json")
        let app = XCUIApplication()
        func shot(_ name:String) {
            sleep(1)
            let image = app.screenshot()
            let attachment = XCTAttachment(screenshot:image); attachment.name = name; attachment.lifetime = .keepAlways; add(attachment)
            if let folder { try? image.pngRepresentation.write(to:URL(fileURLWithPath:folder).appendingPathComponent(name+".png")) }
        }
        func element(_ id:String) -> XCUIElement { app.descendants(matching:.any)[id].firstMatch }
        app.launchEnvironment["APERIO_UI_TEST"] = "1"
        app.launchEnvironment["APERIO_UI_TEST_RESET"] = "1"
        app.launchEnvironment["APERIO_PLANS_URL"] = demo.absoluteString
        app.launch()
        // First launch: built-in plans, while the new file downloads quietly.
        XCTAssertTrue(app.buttons["home.begin"].waitForExistence(timeout:20))
        element("home.plans.browse").tap()
        XCTAssertTrue(element("plans.card.peace").waitForExistence(timeout:8))
        XCTAssertFalse(element("plans.card.advent").exists)
        sleep(4)
        app.terminate()
        // Next launch: the downloaded plans.
        app.launchEnvironment["APERIO_UI_TEST_RESET"] = "0"
        app.launch()
        XCTAssertTrue(app.buttons["home.begin"].waitForExistence(timeout:20))
        let inAdvent = Date() < Calendar(identifier:.gregorian).date(from:DateComponents(year:2026,month:12,day:25))!
        app.swipeUp()
        if inAdvent { XCTAssertTrue(element("home.planCard.advent").waitForExistence(timeout:8),"Advent is suggested on Today") }
        shot("89-plans-today-advent")
        element("home.plans.browse").tap()
        XCTAssertTrue(element("plans.card.peace").waitForExistence(timeout:8))
        XCTAssertTrue(app.staticTexts["From worry to peace"].exists,"The renamed plan shows its new title")
        shot("90-plans-library-updated")
        if inAdvent {
            element("plans.card.advent").tap()
            XCTAssertTrue(element("plan.primary").waitForExistence(timeout:8))
            shot("91-advent-plan")
            for _ in 0..<6 where !element("plan.photoCredit").isHittable { app.swipeUp() }
            XCTAssertTrue(element("plan.photoCredit").label.contains("Max Beck"))
            shot("92-advent-credit")
        }
    }

    func testPlansQuizAndPrayer() {
        continueAfterFailure = false
        let folder = ProcessInfo.processInfo.environment["UX_SCREENS_DIR"]
        let app = XCUIApplication()
        func shot(_ name:String) {
            sleep(1)
            let image = app.screenshot()
            let attachment = XCTAttachment(screenshot:image); attachment.name = name; attachment.lifetime = .keepAlways; add(attachment)
            if let folder { try? image.pngRepresentation.write(to:URL(fileURLWithPath:folder).appendingPathComponent(name+".png")) }
        }
        func tap(_ id:String,_ timeout:Double = 8) {
            let element = app.descendants(matching:.any)[id].firstMatch
            XCTAssertTrue(element.waitForExistence(timeout:timeout),id); element.tap()
        }
        app.launchEnvironment["APERIO_UI_TEST"] = "1"
        app.launchEnvironment["APERIO_UI_TEST_RESET"] = "1"
        app.launch()
        XCTAssertTrue(app.buttons["home.begin"].waitForExistence(timeout:20))
        app.swipeUp(); shot("47-today-plans-row")
        // Browse all plans.
        tap("home.plans.browse")
        XCTAssertTrue(app.descendants(matching:.any)["plans.card.peace"].firstMatch.waitForExistence(timeout:8))
        shot("48-plans-library")
        tap("plans.need.Grief"); shot("49-plans-filter-grief")
        tap("plans.need.All")
        tap("plans.card.peace")
        XCTAssertTrue(app.descendants(matching:.any)["plan.primary"].firstMatch.waitForExistence(timeout:8))
        shot("50-plan-detail")
        app.swipeUp(); shot("51-plan-path")
        app.swipeDown(); app.swipeDown()
        tap("plan.primary")
        XCTAssertTrue(app.descendants(matching:.any)["planDay.title"].firstMatch.waitForExistence(timeout:8))
        shot("52-plan-day-intro")
        tap("planDay.next"); shot("53-plan-day-read")
        tap("planDay.next")
        let reflection = app.textViews["planDay.reflection"]
        XCTAssertTrue(reflection.waitForExistence(timeout:5)); reflection.tap()
        reflection.typeText("I want to name my worry about work to God today.")
        app.descendants(matching:.any)["Reflect"].firstMatch.tap()
        shot("54-plan-day-reflect")
        tap("planDay.next")
        XCTAssertTrue(app.staticTexts["planDay.doneTitle"].waitForExistence(timeout:5))
        shot("55-plan-day-complete")
        tap("planDay.done")
        XCTAssertTrue(app.descendants(matching:.any)["plan.day.0"].firstMatch.waitForExistence(timeout:8))
        app.swipeUp(); shot("56-plan-path-progress")
        app.navigationBars.buttons.element(boundBy:0).tap()
        tap("plans.done")
        app.swipeDown(); app.swipeDown()
        XCTAssertTrue(app.descendants(matching:.any)["home.plan"].firstMatch.waitForExistence(timeout:8))
        shot("57-today-plan-card")
        // Today's quiz.
        app.swipeUp()
        tap("home.quiz")
        XCTAssertTrue(app.buttons["quiz.0.option.0"].waitForExistence(timeout:8))
        shot("58-quiz-question")
        app.buttons["quiz.0.option.1"].tap()
        XCTAssertTrue(app.descendants(matching:.any)["quiz.feedback"].firstMatch.waitForExistence(timeout:5))
        shot("59-quiz-feedback")
        tap("quiz.next"); app.buttons["quiz.1.option.1"].tap(); tap("quiz.next")
        app.buttons["quiz.2.option.2"].tap(); tap("quiz.next")
        XCTAssertTrue(app.staticTexts["quiz.summary"].waitForExistence(timeout:5))
        shot("60-quiz-summary")
        tap("quiz.done")
        // Prayer.
        tap("tab.journal")
        XCTAssertTrue(app.buttons["prayer.begin"].waitForExistence(timeout:8))
        shot("61-prayer-home")
        tap("prayer.new")
        let title = app.textFields["prayer.title"]; XCTAssertTrue(title.waitForExistence(timeout:5)); title.tap(); title.typeText("Mom’s surgery on Friday")
        app.buttons["Family"].tap()
        let body = app.textViews["prayer.body"]; body.tap(); body.typeText("Give the doctors steady hands and give Mom peace.")
        shot("62-prayer-editor")
        app.buttons["Save"].tap()
        XCTAssertTrue(app.buttons["prayer.prayed"].waitForExistence(timeout:5))
        app.buttons["prayer.prayed"].tap()
        shot("63-prayer-list")
        tap("prayer.answered")
        let testimony = app.textFields["prayer.testimony"]; XCTAssertTrue(testimony.waitForExistence(timeout:5)); testimony.tap()
        testimony.typeText("The surgery went well and Mom is home.")
        shot("64-prayer-answered-sheet")
        tap("prayer.saveAnswered")
        app.buttons["Answered · 1"].firstMatch.tap()
        shot("65-prayer-answered-list")
        tap("prayer.begin")
        XCTAssertTrue(app.buttons["session.start"].waitForExistence(timeout:5))
        shot("66-pray-now-setup")
        tap("session.minutes.1"); tap("session.start")
        XCTAssertTrue(app.staticTexts["session.part"].waitForExistence(timeout:5))
        shot("67-pray-now-guided")
        tap("session.amen")
        XCTAssertTrue(app.staticTexts["session.done"].waitForExistence(timeout:5))
        shot("68-pray-now-amen")
        tap("session.close")
        // Night.
        app.buttons["header.appearance"].tap(); app.buttons["Night"].tap(); sleep(1)
        tap("tab.today"); sleep(1)
        tap("home.plan.open")
        XCTAssertTrue(app.descendants(matching:.any)["plan.primary"].firstMatch.waitForExistence(timeout:8))
        shot("69-plan-detail-night")
        app.navigationBars.buttons.element(boundBy:0).tap()
        tap("plans.done")
        app.buttons["header.appearance"].tap(); app.buttons["Automatic"].tap()
    }

    func testTodayBackdrop() {
        continueAfterFailure = false
        let folder = ProcessInfo.processInfo.environment["UX_SCREENS_DIR"]
        let app = XCUIApplication()
        func shot(_ name:String) {
            let image = app.screenshot()
            let attachment = XCTAttachment(screenshot:image); attachment.name = name; attachment.lifetime = .keepAlways; add(attachment)
            if let folder { try? image.pngRepresentation.write(to:URL(fileURLWithPath:folder).appendingPathComponent(name+".png")) }
        }
        func pick(_ mode:String) {
            app.buttons["header.appearance"].tap()
            XCTAssertTrue(app.buttons[mode].waitForExistence(timeout:5)); app.buttons[mode].tap(); sleep(2)
        }
        app.launchEnvironment["APERIO_UI_TEST"] = "1"
        app.launchEnvironment["APERIO_UI_TEST_RESET"] = "1"
        app.launch()
        XCTAssertTrue(app.buttons["header.appearance"].waitForExistence(timeout:20))
        pick("Paper")
        XCTAssertTrue(app.buttons["home.begin"].isHittable)
        shot("44-today-gradient-paper")
        pick("Sepia"); shot("45-today-gradient-sepia")
        pick("Night"); shot("46-today-gradient-night")
        pick("Automatic")
    }

    func testAppearanceMenu() {
        continueAfterFailure = false
        let folder = ProcessInfo.processInfo.environment["UX_SCREENS_DIR"]
        let app = XCUIApplication()
        func shot(_ name:String) {
            let image = app.screenshot()
            let attachment = XCTAttachment(screenshot:image); attachment.name = name; attachment.lifetime = .keepAlways; add(attachment)
            if let folder { try? image.pngRepresentation.write(to:URL(fileURLWithPath:folder).appendingPathComponent(name+".png")) }
        }
        app.launchEnvironment["APERIO_UI_TEST"] = "1"
        app.launchEnvironment["APERIO_UI_TEST_RESET"] = "1"
        app.launch()
        let button = app.buttons["header.appearance"]
        XCTAssertTrue(button.waitForExistence(timeout:20))
        button.tap()
        XCTAssertTrue(app.buttons["Night"].waitForExistence(timeout:5))
        sleep(1); shot("27-appearance-menu")
        app.buttons["Night"].tap(); sleep(1)
        XCTAssertEqual(app.buttons["header.appearance"].value as? String,"Night")
        shot("28-appearance-night")
        app.buttons["header.appearance"].tap()
        XCTAssertTrue(app.buttons["Automatic"].waitForExistence(timeout:5)); app.buttons["Automatic"].tap()
        app.buttons["tab.you"].tap()
        XCTAssertTrue(app.buttons["you.dailyVerse"].waitForExistence(timeout:5))
        sleep(1); shot("29-you-daily-verse")
        app.buttons["you.dailyVerse"].tap()
        XCTAssertTrue(app.descendants(matching:.any)["On my phone"].firstMatch.waitForExistence(timeout:5))
    }

    func testWordStudyInStudyCenter() {
        continueAfterFailure = false
        let folder = ProcessInfo.processInfo.environment["UX_SCREENS_DIR"]
        let app = XCUIApplication()
        func shot(_ name:String) {
            let image = app.screenshot()
            let attachment = XCTAttachment(screenshot:image); attachment.name = name; attachment.lifetime = .keepAlways; add(attachment)
            if let folder { try? image.pngRepresentation.write(to:URL(fileURLWithPath:folder).appendingPathComponent(name+".png")) }
        }
        app.launchEnvironment["APERIO_UI_TEST"] = "1"
        app.launchEnvironment["APERIO_UI_TEST_RESET"] = "1"
        app.launch()
        app.open(URL(string:"aperio://reader/#Ephesians/2/8")!)
        let verse = app.otherElements["verse.8"]
        XCTAssertTrue(verse.waitForExistence(timeout:15)); sleep(1)
        verse.coordinate(withNormalizedOffset:CGVector(dx:0.45,dy:0.3)).press(forDuration:0.9)
        let phrase = app.staticTexts["wordStudy.phrase"]
        XCTAssertTrue(phrase.waitForExistence(timeout:5))
        XCTAssertTrue(app.buttons["study.Lexicon"].isSelected)
        let first = phrase.label
        sleep(1); shot("24-word-study-in-study-center")
        // Choose another word straight from the verse.
        let links = app.otherElements["words.verse"].links.count > 0 ? app.otherElements["words.verse"].links : app.links
        let other = links.allElementsBoundByIndex.first { $0.isHittable && $0.label != first }
        XCTAssertNotNil(other); other?.tap()
        XCTAssertTrue(app.staticTexts["wordStudy.phrase"].waitForExistence(timeout:5))
        XCTAssertNotEqual(app.staticTexts["wordStudy.phrase"].label,first)
        sleep(1); shot("25-word-study-another-word")
        // From a word to what the verse means.
        let content = app.scrollViews["study.content"]
        let toVerse = app.buttons["words.toVerse"]
        for _ in 0..<10 where !toVerse.isHittable { content.swipeUp() }
        toVerse.tap()
        XCTAssertTrue(app.buttons["study.Commentary"].isSelected)
        sleep(1); shot("26-word-to-verse-notes")
    }

    func testUXReviewTour() {
        continueAfterFailure = true
        let folder = ProcessInfo.processInfo.environment["UX_SCREENS_DIR"]
        let app = XCUIApplication()
        func shot(_ name:String) {
            let image = app.screenshot()
            let attachment = XCTAttachment(screenshot:image); attachment.name = name; attachment.lifetime = .keepAlways; add(attachment)
            if let folder { try? image.pngRepresentation.write(to:URL(fileURLWithPath:folder).appendingPathComponent(name+".png")) }
        }
        app.launchEnvironment["APERIO_UI_TEST"] = "1"
        app.launchEnvironment["APERIO_UI_TEST_RESET"] = "1"
        app.launch()
        XCTAssertTrue(app.buttons["tab.today"].waitForExistence(timeout:20))
        XCTAssertTrue(app.buttons["tab.bible"].exists && app.buttons["tab.journal"].exists && app.buttons["tab.you"].exists)
        shot("01-home")
        app.swipeUp(); sleep(1)
        shot("02-home-threads")

        app.open(URL(string:"aperio://reader/#Ephesians/2/8")!)
        XCTAssertTrue(app.buttons["reader.study"].waitForExistence(timeout:15))
        XCTAssertTrue(app.buttons["reader.passagePicker"].label.contains("Ephesians 2,"),app.buttons["reader.passagePicker"].label)
        sleep(1)
        shot("03-reader-dock")

        // Tap a verse: the action bar replaces the dock.
        let scroll = app.scrollViews["reader.scroll"]
        let verse = app.otherElements["verse.8"]
        XCTAssertTrue(verse.waitForExistence(timeout:5))
        verse.coordinate(withNormalizedOffset:CGVector(dx:0.6,dy:0.5)).tap()
        let gold = app.buttons["verse.highlight.gold"]
        XCTAssertTrue(gold.waitForExistence(timeout:5))
        gold.tap()
        XCTAssertTrue(app.buttons["Remove gold highlight"].waitForExistence(timeout:5))
        sleep(1)
        shot("04-verse-actions")
        // Tapping outside the verse text dismisses the bar.
        // Between verse 8 and verse 9, where there is no text.
        app.coordinate(withNormalizedOffset:.zero).withOffset(CGVector(dx:200,dy:(verse.frame.maxY+app.otherElements["verse.9"].frame.minY)/2)).tap()
        XCTAssertTrue(app.buttons["reader.study"].waitForExistence(timeout:3),"Tap elsewhere should dismiss verse actions")
        if app.buttons["Close verse actions"].exists { app.buttons["Close verse actions"].tap() }

        // Press and hold a word for word study.
        verse.coordinate(withNormalizedOffset:CGVector(dx:0.45,dy:0.3)).press(forDuration:0.9)
        if app.staticTexts["wordStudy.phrase"].waitForExistence(timeout:5) {
            XCTAssertTrue(app.buttons["study.Lexicon"].isSelected,"Word study opens in Study Center › Words")
            sleep(1); shot("05-word-study"); app.buttons["Close Study Center"].tap(); sleep(1)
        } else { XCTFail("Long press did not open word study") }

        // Swipe left for the next chapter, right to return.
        scroll.swipeLeft()
        XCTAssertTrue(app.buttons["reader.passagePicker"].label.contains("Ephesians 3,"),app.buttons["reader.passagePicker"].label)
        scroll.swipeRight()
        XCTAssertTrue(app.buttons["reader.passagePicker"].label.contains("Ephesians 2,"),app.buttons["reader.passagePicker"].label)

        // Scrolling down hides the dock and the tab bar.
        sleep(2)
        scroll.swipeUp(velocity:.slow); sleep(1)
        shot("06-reading-chrome-hidden")
        XCTAssertFalse(app.buttons["tab.bible"].exists,"Tab bar should hide while reading")
        scroll.swipeDown(); sleep(1)
        XCTAssertTrue(app.buttons["tab.bible"].waitForExistence(timeout:3),"Tab bar returns on scroll up")

        // The Aa sheet: Night and Paragraphs.
        app.buttons["reader.readingOptions"].tap()
        XCTAssertTrue(app.buttons["reading.appearance.night"].waitForExistence(timeout:5))
        shot("07-aa-sheet")
        app.buttons["reading.appearance.night"].tap()
        app.buttons["Paragraphs"].tap()
        sleep(1)
        shot("08-aa-sheet-night")
        app.buttons["Done"].tap(); sleep(1)
        shot("09-night-reader-paragraphs")
        // Tap a verse inside a paragraph.
        let paragraph = app.scrollViews["reader.scroll"].coordinate(withNormalizedOffset:CGVector(dx:0.5,dy:0.55))
        paragraph.tap()
        if app.buttons["verse.highlight.gold"].waitForExistence(timeout:3) { shot("10-night-paragraph-verse-actions"); app.buttons["Close verse actions"].tap() }
        app.buttons["reader.study"].tap()
        XCTAssertTrue(app.buttons["study.Commentary"].waitForExistence(timeout:5))
        XCTAssertEqual(app.buttons["study.Commentary"].label,"This verse")
        sleep(1)
        shot("11-night-study-center")
        app.buttons["Close Study Center"].tap()
        app.buttons["tab.today"].tap(); sleep(1)
        shot("12-night-home")
        app.buttons["tab.journal"].tap(); sleep(1)
        shot("13-night-journal")

        // Back to Sepia, then Paper through You > Reading settings.
        app.buttons["tab.you"].tap()
        XCTAssertTrue(app.buttons["you.settings"].waitForExistence(timeout:5))
        app.buttons["you.settings"].tap()
        XCTAssertTrue(app.buttons["reading.appearance.sepia"].waitForExistence(timeout:5))
        app.buttons["reading.appearance.sepia"].tap()
        app.buttons["Verse by verse"].tap()
        app.buttons["Done"].tap()
        app.buttons["tab.bible"].tap(); sleep(1)
        shot("14-sepia-reader")
        app.buttons["tab.you"].tap()
        app.buttons["you.settings"].tap()
        XCTAssertTrue(app.buttons["reading.appearance.paper"].waitForExistence(timeout:5))
        app.buttons["reading.appearance.paper"].tap()
        app.buttons["Done"].tap(); sleep(1)
        shot("15-you")
        app.buttons["tab.journal"].tap()
        XCTAssertTrue(app.buttons["Saved"].waitForExistence(timeout:5))
        app.buttons["Saved"].tap(); sleep(1)
        shot("16-journal-saved")

        // Topic search.
        app.buttons["Search Scripture"].tap()
        XCTAssertTrue(app.buttons["Peace when anxious"].waitForExistence(timeout:5))
        app.buttons["Peace when anxious"].tap()
        XCTAssertTrue(app.buttons["search.result.49:4:6"].waitForExistence(timeout:10))
        sleep(1)
        shot("17-search-topic")
        app.buttons["Done"].tap()

        // A reading plan opens its own page from Today.
        app.buttons["tab.today"].tap()
        app.swipeUp()
        let browse = app.buttons["home.plans.browse"]
        XCTAssertTrue(browse.waitForExistence(timeout:8)); browse.tap()
        XCTAssertTrue(app.descendants(matching:.any)["plans.card.peace"].firstMatch.waitForExistence(timeout:8))
        sleep(1)
        shot("18-reading-plans")
    }


    /// Home's morning-light wash at four times of day, saved like the tour.
    func testUXHomeTimesOfDay() {
        let folder = ProcessInfo.processInfo.environment["UX_SCREENS_DIR"]
        func save(_ app:XCUIApplication,_ name:String) {
            let image = app.screenshot()
            let attachment = XCTAttachment(screenshot:image); attachment.name = name; attachment.lifetime = .keepAlways; add(attachment)
            if let folder { try? image.pngRepresentation.write(to:URL(fileURLWithPath:folder).appendingPathComponent(name+".png")) }
        }
        for (hour,name) in [(7,"35-today-dawn"),(13,"36-today-midday"),(19,"37-today-dusk"),(23,"38-today-night")] {
            let app = XCUIApplication()
            app.launchEnvironment["APERIO_UI_TEST"] = "1"
            app.launchEnvironment["APERIO_UI_TEST_RESET"] = "1"
            app.launchEnvironment["APERIO_HOME_HOUR"] = "\(hour)"
            app.launch()
            XCTAssertTrue(app.staticTexts["home.verse"].waitForExistence(timeout:20))
            XCTAssertTrue(app.buttons["home.begin"].exists && app.buttons["home.readInContext"].exists)
            // Ephesians 2:8 ends mid-sentence: the verse runs on to 2:9.
            if app.staticTexts["home.reference"].label.hasPrefix("Ephesians") {
                XCTAssertTrue(app.staticTexts["home.reference"].label.contains("2:8–9"),app.staticTexts["home.reference"].label)
            }
            sleep(2)
            XCTAssertTrue(app.buttons["home.continue"].isHittable,"Continue reading is on the first screen")
            save(app,name)
            app.terminate()
        }
    }

    func testBeginTodayRitual() {
        continueAfterFailure = false
        let folder = ProcessInfo.processInfo.environment["UX_SCREENS_DIR"]
        let app = XCUIApplication()
        func shot(_ name:String) {
            let image = app.screenshot()
            let attachment = XCTAttachment(screenshot:image); attachment.name = name; attachment.lifetime = .keepAlways; add(attachment)
            if let folder { try? image.pngRepresentation.write(to:URL(fileURLWithPath:folder).appendingPathComponent(name+".png")) }
        }
        app.launchEnvironment["APERIO_UI_TEST"] = "1"
        app.launchEnvironment["APERIO_UI_TEST_RESET"] = "1"
        app.launchEnvironment["APERIO_HOME_HOUR"] = "8"
        app.launch()
        XCTAssertTrue(app.buttons["home.begin"].waitForExistence(timeout:20))
        XCTAssertNotEqual(app.buttons["home.week.today"].value as? String,"done")
        app.buttons["home.begin"].tap()
        XCTAssertTrue(app.staticTexts["ritual.verse"].waitForExistence(timeout:5)); sleep(1)
        shot("39-ritual-read")
        app.buttons["ritual.next"].tap(); sleep(1)
        let reflection = app.textViews["ritual.reflection"]
        XCTAssertTrue(reflection.waitForExistence(timeout:5))
        reflection.tap(); reflection.typeText("I keep trying to earn what was given.")
        shot("40-ritual-reflect")
        app.buttons["ritual.next"].tap(); sleep(1)
        let prayer = app.textViews["ritual.prayer"]
        XCTAssertTrue(prayer.waitForExistence(timeout:5))
        prayer.tap(); prayer.typeText("Help me rest in your grace today.")
        shot("41-ritual-pray")
        app.buttons["ritual.next"].tap()
        XCTAssertTrue(app.staticTexts["ritual.doneTitle"].waitForExistence(timeout:5))
        XCTAssertEqual(app.staticTexts["ritual.doneTitle"].label,"Saved to your Journal")
        sleep(1); shot("42-ritual-saved")
        app.buttons["ritual.done"].tap(); sleep(1)
        XCTAssertEqual(app.buttons["home.week.today"].value as? String,"done")
        XCTAssertTrue(app.buttons["home.begin"].label.contains("Done today"))
        shot("43-today-after")
        app.buttons["tab.journal"].tap()
        XCTAssertTrue(app.staticTexts["Help me rest in your grace today."].waitForExistence(timeout:5) || app.descendants(matching:.any).matching(NSPredicate(format:"label CONTAINS %@","rest in your grace")).firstMatch.exists)
    }

    /// Opens the real Apple and Google sign-in from the You tab, against the live
    /// account service, and stops at the provider's page. Types nothing.
    func testSignInEntryPoints() {
        continueAfterFailure = true
        let folder = ProcessInfo.processInfo.environment["UX_SCREENS_DIR"]
        let app = XCUIApplication()
        func shot(_ name:String) {
            let image = XCUIScreen.main.screenshot()
            let attachment = XCTAttachment(screenshot:image); attachment.name = name; attachment.lifetime = .keepAlways; add(attachment)
            if let folder { try? image.pngRepresentation.write(to:URL(fileURLWithPath:folder).appendingPathComponent(name+".png")) }
        }
        app.launchEnvironment["APERIO_UI_TEST"] = "1"
        app.launchEnvironment["APERIO_UI_TEST_RESET"] = "1"
        app.launchEnvironment["APERIO_UI_TEST_ACCOUNT"] = "1"
        app.launch()
        XCTAssertTrue(app.buttons["tab.you"].waitForExistence(timeout:20))
        app.buttons["tab.you"].tap()
        let google = app.buttons["account.google"], apple = app.buttons["account.apple"]
        XCTAssertTrue(google.waitForExistence(timeout:20), "Sign-in buttons appear once the account service answers")
        XCTAssertTrue(apple.exists)
        sleep(1); shot("93-sign-in-buttons")
        // Google: the system asks to use supabase.co, then Google's account page opens.
        google.tap()
        let springboard = XCUIApplication(bundleIdentifier:"com.apple.springboard")
        let allow = springboard.buttons["Continue"]
        if allow.waitForExistence(timeout:8) { shot("94-google-system-prompt"); allow.tap() }
        let googlePage = app.webViews.firstMatch
        let reached = googlePage.waitForExistence(timeout:20)
        sleep(4); shot("95-google-page")
        XCTAssertTrue(reached, "Google's sign-in page opens")
        let cancel = app.buttons["Cancel"]
        if cancel.waitForExistence(timeout:5) { cancel.tap() }
        XCTAssertTrue(apple.waitForExistence(timeout:10))
        // Apple: the system sheet (or a sign-in-to-Apple-Account prompt on a bare simulator).
        apple.tap(); sleep(4); shot("96-apple-sheet")
    }
}

