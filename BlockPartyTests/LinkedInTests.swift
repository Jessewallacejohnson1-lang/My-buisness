//
//  LinkedInTests.swift
//  Connect LinkedIn (BP app friends 10): only a profile link is taken, in the one shape the server keeps, and
//  the card asks once.
//

import XCTest
@testable import BlockParty

final class LinkedInTests: XCTestCase {

    private func link(_ pasted: String) -> String? { LinkedIn.profileLink(pasted)?.absoluteString }

    func testAProfileLinkComesBackInOneShape() {
        XCTAssertEqual(link("https://www.linkedin.com/in/ana-lee-12ab"), "https://www.linkedin.com/in/ana-lee-12ab/")
        XCTAssertEqual(link("https://www.linkedin.com/in/ana-lee/?utm_source=share&utm_medium=member_ios"),
                       "https://www.linkedin.com/in/ana-lee/")
        XCTAssertEqual(link("linkedin.com/in/ana-lee"), "https://www.linkedin.com/in/ana-lee/")
        XCTAssertEqual(link("  http://linkedin.com/in/ana-lee/  "), "https://www.linkedin.com/in/ana-lee/")
    }

    func testACountryLinkBecomesWww() {
        XCTAssertEqual(link("https://ca.linkedin.com/in/ana-lee"), "https://www.linkedin.com/in/ana-lee/")
    }

    func testTheLinkIsFoundInsideLinkedInsShareWords() {
        XCTAssertEqual(link("Check out Ana Lee's profile on LinkedIn https://www.linkedin.com/in/ana-lee?trk=x"),
                       "https://www.linkedin.com/in/ana-lee/")
    }

    func testANonLatinNameStaysPercentEncoded() {
        XCTAssertEqual(link("https://www.linkedin.com/in/%E5%BC%A0%E4%BC%9F-12ab"),
                       "https://www.linkedin.com/in/%E5%BC%A0%E4%BC%9F-12ab/")
    }

    func testAnythingElseIsRefused() {
        XCTAssertNil(link("https://www.linkedin.com/in/me/"), "opens whoever taps it on their own page")
        XCTAssertNil(link("https://www.linkedin.com/company/bad-habit/"))
        XCTAssertNil(link("https://www.linkedin.com/feed/"))
        XCTAssertNil(link("https://notlinkedin.com/in/ana-lee"))
        XCTAssertNil(link("https://evil.com/in/ana-lee?x=linkedin.com/in/ana"))
        XCTAssertNil(link("Ana Lee"))
        XCTAssertNil(link(""))
    }

    func testItAsksOnceAndOnlyARealAccountThatPickedIt() {
        XCTAssertTrue(LinkedIn.shouldAsk(picked: ["music", "networking"], link: nil, realAccount: true, asked: false))
        XCTAssertFalse(LinkedIn.shouldAsk(picked: ["music"], link: nil, realAccount: true, asked: false))
        XCTAssertFalse(LinkedIn.shouldAsk(picked: ["networking"], link: "https://www.linkedin.com/in/ana/",
                                          realAccount: true, asked: false))
        XCTAssertFalse(LinkedIn.shouldAsk(picked: ["networking"], link: nil, realAccount: false, asked: false))
        XCTAssertFalse(LinkedIn.shouldAsk(picked: ["networking"], link: nil, realAccount: true, asked: true))
    }

    func testAskedIsKeptPerAccount() {
        let phone = UserDefaults(suiteName: "LinkedInTests")!
        phone.removePersistentDomain(forName: "LinkedInTests")
        XCTAssertFalse(LinkedIn.asked("A", phone))
        LinkedIn.markAsked("A", phone)
        XCTAssertTrue(LinkedIn.asked("a", phone))
        XCTAssertFalse(LinkedIn.asked("B", phone))
    }
}
