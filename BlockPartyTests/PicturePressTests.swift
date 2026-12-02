//
//  PicturePressTests.swift
//  The Picture press (BP app framed-card 01): the picture's grow and the dim around the card.
//

import XCTest
@testable import BlockParty

@MainActor
final class PicturePressTests: XCTestCase {

    /// Jesse: "grow 105. 20 percent dim"; under Reduce Motion the picture holds still and the dim alone says it.
    func testThePictureGrowsFivePercentAndTheRestDimsTwenty() {
        XCTAssertEqual(FeedMotion.pictureScale(isPressed: true, reduceMotion: false), 1.05)
        XCTAssertEqual(FeedMotion.pictureScale(isPressed: false, reduceMotion: false), 1)
        XCTAssertEqual(FeedMotion.pictureScale(isPressed: true, reduceMotion: true), 1)
        XCTAssertEqual(FeedMotion.pressDim, 0.20)
    }
}
