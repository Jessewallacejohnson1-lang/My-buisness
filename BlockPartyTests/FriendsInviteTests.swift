//
//  FriendsInviteTests.swift
//  Block Party — the invite's words match the sender's age group (BP app friends 27).
//

import XCTest
@testable import BlockParty

final class FriendsInviteTests: XCTestCase {
    private let before = "Join me on BlockParty, St. Joseph's events, clubs and neighbors in one app."

    func testEachAgeEdgePicksItsLine() {
        XCTAssertEqual(FriendsInvite.words(age: nil), before)
        XCTAssertEqual(FriendsInvite.words(age: 12), before)
        XCTAssertEqual(FriendsInvite.words(age: 13), "ok this app is lowkey actually good 😭 every game and thing going on in st joe")
        XCTAssertTrue(FriendsInvite.words(age: 17).hasPrefix("ok this app"))
        XCTAssertEqual(FriendsInvite.words(age: 18), "YO check out this app called BlockParty. it has local events! 🎉")
        XCTAssertTrue(FriendsInvite.words(age: 24).hasPrefix("YO"))
        XCTAssertEqual(FriendsInvite.words(age: 25),
                       "Have you seen BlockParty? Everything going on in St. Joe in one app. Events, clubs, neighbors 🙌")
        XCTAssertTrue(FriendsInvite.words(age: 39).hasPrefix("Have you seen"))
        XCTAssertEqual(FriendsInvite.words(age: 40), "Hi! I've been using BlockParty to keep up with St. Joe. "
            + "Events, clubs and town news all in one place. Thought you'd like it.")
        XCTAssertTrue(FriendsInvite.words(age: 59).hasPrefix("Hi!"))
        XCTAssertEqual(FriendsInvite.words(age: 60), "Hello! I joined BlockParty, a free app for St. Joseph. "
            + "It shows the town's events, clubs and church news. Here is the link to get it:")
        XCTAssertTrue(FriendsInvite.words(age: 95).hasPrefix("Hello!"))
    }

    /// The account's birthday wins over onboarding's, and Messages' one text ends with the website.
    @MainActor func testTheAccountsBirthdayPicksTheMessage() throws {
        defer { (FriendsInvite.accountBirthday, FriendsInvite.onboardingBirthday) = (nil, nil) }
        let eighteen = try XCTUnwrap(OnboardingAge.calendar.date(byAdding: .year, value: -18, to: .now))
        FriendsInvite.onboardingBirthday = OnboardingAge.calendar.date(byAdding: .year, value: -70, to: .now)
        FriendsInvite.accountBirthday = eighteen
        XCTAssertEqual(FriendsInvite.message, FriendsInvite.words(age: 18) + " blockpartymn.com")
        FriendsInvite.accountBirthday = nil
        XCTAssertEqual(FriendsInvite.words, FriendsInvite.words(age: 70))
    }
}
