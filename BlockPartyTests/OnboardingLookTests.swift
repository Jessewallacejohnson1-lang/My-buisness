//
//  OnboardingLookTests.swift
//  Block Party — Luma's look (BP app onboarding 34): every question names the SF Symbol drawn in its
//  grey circle. A misspelt name draws nothing and fails nowhere else, so each is checked against iOS.
//  The Big art look's cake (onboarding 43) has to be sharp at its 124 pt.
//

import UIKit
import XCTest
@testable import BlockParty

final class OnboardingLookTests: XCTestCase {

    func testEveryQuestionStepsSymbolExists() {
        for step in OnboardingStep.allCases where step != .welcome {
            XCTAssertNotNil(UIImage(systemName: step.symbol), "\(step): no SF Symbol \(step.symbol)")
        }
    }

    func testTheAccountScreensSymbolsExist() throws {
        for way in [OnboardingAccount.create, .forgot, .code, .newPassword] {
            let symbol = try XCTUnwrap(way.symbol)
            XCTAssertNotNil(UIImage(systemName: symbol), "\(way): no SF Symbol \(symbol)")
        }
    }

    /// Birthday's art is Jesse's cake, not a symbol (onboarding 36, 43): the asset has to be in the app, and
    /// sharp at the Big art look's 124 pt on a 3x screen.
    func testBirthdayCakeIsInTheApp() throws {
        let cake = try XCTUnwrap(UIImage(named: OnboardingBirthdayField.cakeImage))
        XCTAssertGreaterThanOrEqual(cake.size.height * cake.scale, BigArt.art * 3)
    }

    /// The alerts ask's yellow bell (notifications 05) is the bell page's, drawn sharp for its 124 pt on a 3x screen.
    func testTheAsksBellIsSharpAt124() throws {
        let bell = try XCTUnwrap(UIImage(named: "EmptyBell"))
        XCTAssertGreaterThanOrEqual(bell.size.height * bell.scale, 124 * 3)
    }

    /// Under 13's art is one emoji, drawn by Apple's emoji font.
    func testUnder13ArtIsOneEmoji() {
        XCTAssertEqual(OnboardingTooYoung.art.count, 1)
        XCTAssertTrue(OnboardingTooYoung.art.unicodeScalars.first?.properties.isEmojiPresentation == true)
    }

    /// The Welcome's two photos (onboarding 54): both in the app, the coin picks either, and the
    /// screenshot flag beats the coin.
    func testWelcomePhotoTakesTurns() {
        let photos = OnboardingWelcome.photos
        for name in [photos.dogs, photos.millstream] {
            XCTAssertNotNil(UIImage(named: name), "\(name) is not in the app")
        }
        XCTAssertEqual(OnboardingWelcome.pickPhoto(flag: nil, coin: true), photos.dogs)
        XCTAssertEqual(OnboardingWelcome.pickPhoto(flag: nil, coin: false), photos.millstream)
        XCTAssertEqual(OnboardingWelcome.pickPhoto(flag: "millstream", coin: true), photos.millstream)
        XCTAssertEqual(OnboardingWelcome.pickPhoto(flag: "dogs", coin: false), photos.dogs)
    }

    /// The Next pill's colours read in the dark, at rest, pressed and not allowed (backlog 41): white on its cream
    /// measured 1.13:1. It checks the tokens, not that the pill uses them.
    func testNextPillColorsReadInTheDark() throws {
        for (words, fill) in [(Hue.surface, Hue.ink), (Hue.surface, Hue.nextPressed), (Hue.nextOffWords, Hue.nextOff)] {
            let both = try [words, fill].map {
                EventLook.contrastWithWhite(try XCTUnwrap(UInt32($0.onDarkCanvas.hexString.dropFirst(), radix: 16)))
            }
            XCTAssertGreaterThanOrEqual(both.max()! / both.min()!, 4.5, "\(both)")
        }
    }
}
