//
//  SwipeAwayTests.swift
//  Block Party — when a swipe from the left edge leaves a screen, and that no stack or cover is added without a way out by a swipe (BP app backlog
//  157). Photos whole and Apple's camera have a drag down or Cancel, not the edge swipe.
//

import XCTest
@testable import BlockParty

final class SwipeAwayTests: XCTestCase {

    func testLetGoPastHalfwayLeavesAndAFlickBackStays() {
        XCTAssertTrue(SwipeAway.leaves(x: 210, speed: 0, width: 402))
        XCTAssertFalse(SwipeAway.leaves(x: 190, speed: 0, width: 402))
        XCTAssertTrue(SwipeAway.leaves(x: 50, speed: 800, width: 402), "a fling leaves early")
        XCTAssertFalse(SwipeAway.leaves(x: 300, speed: -800, width: 402), "a flick back stays")
        XCTAssertFalse(SwipeAway.leaves(x: 10, speed: 0, width: 0))
    }

    /// Files whose stack's pages all show Apple's bar, which keeps Apple's swipe, or that push nothing.
    private static let stacksWithAppleBar: Set<String> = [
        "EditPlace.swift", "InsightsPage.swift", "GroupCalendar.swift", "GroupCards.swift", "EditProfileView.swift",
        "InterestsSheet.swift",
    ]

    /// Files with a full-screen cover whose content swipes out in its own file, and which one that is.
    private static let covers: [String: String] = [
        "RootView.swift": "New post, SJMapView and BusinessSetup: swipesAway",
        "SearchNowMap.swift": "SJMapView: swipesAway",
        "SettingsPage.swift": "swipesAway on the cover",
        "YourCode.swift": "CodeScanner: swipesAway",
        "PhotoAdjust.swift": "PhotoAdjustView: swipesAway",
        "NewPost.swift": "PhotoAdjustView: swipesAway",
        "OnboardingProfile.swift": "Apple's camera, with Apple's Cancel",
        "EventPage.swift": "CoverPhotoViewer: a drag down",
        "BusinessPage.swift": "CoverPhotoViewer: a drag down",
        "FeedPostCard.swift": "CoverPhotoViewer: a drag down",
        "TownNewsCard.swift": "CoverPhotoViewer: a drag down",
        "ChatPage.swift": "Apple's zoom: a drag down",
        "ProfilePage.swift": "Apple's zoom: a drag down",
    ]

    /// A stack whose pages hide the bar needs `SwipeBack`, and a full-screen cover needs its own way out by a swipe
    /// (Jesse, 2026-12-29: "every single place in the app, you're allowed to just swipe out").
    func testEveryStackAndCoverSwipesOut() throws {
        let app = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("BlockParty")
        let files = try XCTUnwrap(FileManager.default.enumerator(at: app, includingPropertiesForKeys: nil))
        var stacks: [String] = [], covers: Set<String> = [], away: [String] = [], back: [String] = []
        for case let file as URL in files where file.pathExtension == "swift" {
            let code = try String(contentsOf: file, encoding: .utf8).components(separatedBy: .newlines)
                .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }.joined(separator: "\n")
            let name = file.lastPathComponent
            if code.contains("NavigationStack {") || code.contains("NavigationStack("),
               !code.contains("SwipeBack("), !Self.stacksWithAppleBar.contains(name) { stacks.append(name) }
            if code.contains("fullScreenCover(") { covers.insert(name) }
            if code.contains(".swipesAway") { away.append(name) }
            if code.contains(".swipesBack(") { back.append(name) }
        }
        XCTAssertEqual(stacks, [], "add SwipeBack to the stack's first page, or say here why Apple's swipe works")
        XCTAssertEqual(covers.subtracting(Self.covers.keys).sorted(), [], "a cover with no swipe out: see swipesAway")
        XCTAssertEqual(Set(Self.covers.keys).subtracting(covers).sorted(), [], "no cover there any more")
        XCTAssertEqual(away.sorted(), ["BusinessSetup.swift", "NewPost.swift", "PhotoAdjust.swift", "SJMapView.swift",
                                       "SettingsPage.swift", "YourCode.swift"], "a cover lost or gained its swipe")
        XCTAssertEqual(back.sorted(), ["BusinessSetup.swift", "OnboardingFlow.swift"], "a flow lost or gained its swipe")
    }
}
