//
//  OnScreen.swift
//  Block Party — every tab stays built, so a button can have a copy on a tab that stands off screen. XCUITest
//  sometimes fails the test when asked `isHittable` of that copy ("Failed to determine hittability … Activation
//  point invalid", BP app backlog 20), so this asks only the copies whose middle is inside the window.
//

import XCTest

extension XCUIElementQuery {
    /// The one a thumb can reach.
    func onScreen(in app: XCUIApplication) -> XCUIElement? {
        let window = app.windows.firstMatch.frame
        return allElementsBoundByIndex.first {
            let frame = $0.frame
            return !frame.isEmpty && window.contains(CGPoint(x: frame.midX, y: frame.midY)) && $0.isHittable
        }
    }
}
