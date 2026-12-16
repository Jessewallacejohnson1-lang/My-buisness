import XCTest
@testable import BlockParty

/// Enter the code's block sits in the middle of the room between the BlockParty. name and the number pad
/// (BP app onboarding-fixes 10).
final class CodeBlockMiddleTests: XCTestCase {
    /// The name's letters end 7.5 pt above its 52 pt row's foot (a 37 pt name centred in it).
    private let letters: CGFloat = 110 + 52 - (52 - 180 / BlockPartyWordmark.aspect) / 2

    func testTheGapsAboveAndBelowTheBlockMatch() {
        let gap = OnboardingFlow.codeGap(top: 110, block: 200, floor: 583)
        let blockTop = 110 + OnboardingHeadingRow.height + gap
        XCTAssertEqual(blockTop - letters, 583 - (blockTop + 200), accuracy: 0.01)
    }

    func testNeverCloserThanTodaysGap() {
        XCTAssertEqual(OnboardingFlow.codeGap(top: 110, block: 400, floor: 583), 18)
    }

    func testFollowsTheKeyboardsTop() {
        let low = OnboardingFlow.codeGap(top: 110, block: 200, floor: 840)
        let high = OnboardingFlow.codeGap(top: 110, block: 200, floor: 583)
        XCTAssertEqual(low - high, (840 - 583) / 2, accuracy: 0.01)
    }
}
