//
//  NextOverKeyboardTests.swift
//  Block Party — onboarding's Next pill sits 12 pt over the keyboard's measured top (onboarding-fixes 09):
//  on iOS 27 the keyboard's safe area left it under the keyboard.
//

import XCTest
@testable import BlockParty

final class NextOverKeyboardTests: XCTestCase {
    func testAnOpenKeyboardGivesItsTop() {
        XCTAssertEqual(OnboardingFlow.keyboardTop(CGRect(x: 0, y: 538, width: 402, height: 336), screenHeight: 874), 538)
    }

    func testAKeyboardGoingDownGivesNone() {
        XCTAssertNil(OnboardingFlow.keyboardTop(CGRect(x: 0, y: 874, width: 402, height: 336), screenHeight: 874))
        XCTAssertNil(OnboardingFlow.keyboardTop(.null, screenHeight: 874))
        XCTAssertNil(OnboardingFlow.keyboardTop(CGRect(x: 0, y: 874, width: 402, height: 0), screenHeight: 874))
    }

    func testThePillSits12OverTheKeyboard() {
        // Floor at the home indicator (874 - 34); the keyboard's top at 538: 302 up, plus 12.
        XCTAssertEqual(OnboardingFlow.keyboardLift(top: 538, floor: 840), 314)
        XCTAssertEqual(840 - 314 + 0, 538 - 12)
    }

    func testNoKeyboardNoLift() {
        XCTAssertNil(OnboardingFlow.keyboardLift(top: nil, floor: 840))
        // A keyboard lower than the floor (a hardware keyboard's bar) never pulls the pill down.
        XCTAssertEqual(OnboardingFlow.keyboardLift(top: 860, floor: 840), 12)
    }
}
