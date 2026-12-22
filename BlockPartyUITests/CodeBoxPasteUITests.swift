//
//  CodeBoxPasteUITests.swift
//  Block Party — Enter the code takes a pasted code (BP app onboarding-fixes 13). Gmail's codes never reach the
//  keyboard's AutoFill bar, so iOS's Paste menu on the box is their only way in: a code copied with its email's words
//  is pasted from a touch and hold, or from a tap on the open box, and the box keeps the six digits.
//
//  Run on the "BlockParty Tests" simulator, never the screenshot one (`sim-guard.sh`).
//

import XCTest

final class CodeBoxPasteUITests: XCTestCase {

    private let email = "Your code is 621086 It works for 1 hour."

    /// Enter the code with nothing sent, the email's line on the clipboard.
    private func codeScreen() -> (XCUIApplication, XCUIElement) {
        continueAfterFailure = false
        let app = XCUIApplication()
        // The test runner keeps the app's data between runs: start unfinished, on the Welcome.
        app.launchArguments = ["-ui-tests", "-onboarding", "-onboarding.step", "welcome", "-onboarding.finished", "NO",
                               "-onboarding-account", "code"]
        app.launch()
        UIPasteboard.general.string = email
        let box = app.textFields["Code"]
        XCTAssertTrue(box.waitForExistence(timeout: 10), "Enter the code's box")
        return (app, box)
    }

    /// Paste, then the box holds the code: iOS may ask first before the app reads what another app copied.
    private func paste(_ app: XCUIApplication, into box: XCUIElement) {
        let paste = app.menuItems["Paste"]
        XCTAssertTrue(paste.waitForExistence(timeout: 5), "iOS's Paste shows on the code box")
        paste.tap()
        let allow = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons["Allow Paste"]
        if allow.waitForExistence(timeout: 2) { allow.tap() }
        expectation(for: NSPredicate(format: "value == %@", "621086"), evaluatedWith: box)
        waitForExpectations(timeout: 5)
    }

    func testTouchAndHoldPastesTheCode() {
        let (app, box) = codeScreen()
        box.press(forDuration: 1.0)
        paste(app, into: box)
        // The proof still: every digit whole, the 6, 0 and 8 too.
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "code-box-621086"
        shot.lifetime = .keepAlways
        add(shot)
    }

    func testTapOnTheOpenBoxPastesTheCode() {
        let (app, box) = codeScreen()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5), "the box opens with the keypad")
        box.tap()
        paste(app, into: box)
    }
}
