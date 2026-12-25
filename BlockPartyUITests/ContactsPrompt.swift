//
//  ContactsPrompt.swift
//  Block Party — iPhone's contacts prompt, allowed: SpringBoard's Continue, then the Contacts sheet's
//  "Share All 7 Contacts" (iOS 26), whichever is up. Out of the app's reach, so a test answers it here.
//  A test that resets the answer first (`resetAuthorizationStatus(for: .contacts)`) sees it every run.
//

import XCTest

enum ContactsPrompt {
    private static let allow = NSPredicate(format: "label == 'Continue' OR label BEGINSWITH 'Share All' OR label == 'Allow Full Access'")

    /// The prompt's allow button, when one is up and can take a tap.
    private static var button: XCUIElement? {
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let sheet = XCUIApplication(bundleIdentifier: "com.apple.ContactsUI.LimitedAccessPromptView")
        return [springboard, sheet].lazy.map { $0.buttons.matching(allow).firstMatch }.first { $0.exists && $0.isHittable }
    }

    /// Whether the prompt is up.
    static var isUp: Bool { button != nil }

    /// Allows it until `done`, for at most 20 s. One tap a round: the sheet's button tapped while SpringBoard's
    /// alert still leaves goes stale.
    static func allow(until done: () -> Bool) {
        let deadline = Date().addingTimeInterval(20)
        while !done(), Date() < deadline {
            button?.tap()
            RunLoop.current.run(until: Date().addingTimeInterval(0.3))
        }
    }
}
