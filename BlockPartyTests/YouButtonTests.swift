//
//  YouButtonTests.swift
//  BlockPartyTests — your Profile's round button at the top right of Town and Search (BP app you-tab 17): with no
//  photo it shows your initials, your first and last name's first letters, as the App Store's Apps screen does.
//

import XCTest
@testable import BlockParty

final class YouButtonTests: XCTestCase {
    func testInitialsAreTheFirstAndLastNamesFirstLetters() {
        XCTAssertEqual(YouButton.initials("Jesse Johnson"), "JJ")
        XCTAssertEqual(YouButton.initials("  marlene   ostendorf "), "MO", "trimmed, upper case")
        XCTAssertEqual(YouButton.initials("Mary Ann Smith"), "MS", "first and last, never the middle")
    }

    func testOneNameIsOneLetterAndNoNameIsTheBlankPerson() {
        XCTAssertEqual(YouButton.initials("Jesse"), "J")
        XCTAssertNil(YouButton.initials(""))
        XCTAssertNil(YouButton.initials("   "))
    }

    /// Measured on the App Store's Apps screen at 402 pt (BP app references/profile-top-right).
    func testTheButtonsSizesAreTheReferences() {
        XCTAssertEqual(YouButtonMetric.ring, 45)
        XCTAssertEqual(YouButtonMetric.face, 38)
        XCTAssertEqual(YouButtonMetric.side, 16)
    }
}
