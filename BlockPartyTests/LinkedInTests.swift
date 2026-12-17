//
//  LinkedInTests.swift
//  Connect LinkedIn (BP app friends 10): only a profile link is taken, in the one shape the server keeps, and
//  your Profile offers it in a row, never a pop-up (onboarding-fixes 08).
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

    func testItIsOfferedByThePickOrTwoNetworkingEvents() {
        XCTAssertTrue(LinkedIn.offered(picked: ["music", "networking"], networkingGoing: 0))
        XCTAssertTrue(LinkedIn.offered(picked: ["music"], networkingGoing: 2), "Jesse's 2, past or coming")
        XCTAssertFalse(LinkedIn.offered(picked: ["music"], networkingGoing: 1))
        XCTAssertFalse(LinkedIn.offered(picked: [], networkingGoing: 0))
    }

    func testTheRowShowsOnlyToARealAccountWithNoLinkThatNeverHidIt() {
        XCTAssertTrue(LinkedIn.showsRow(offered: true, link: nil, realAccount: true, hidden: false))
        XCTAssertFalse(LinkedIn.showsRow(offered: false, link: nil, realAccount: true, hidden: false))
        XCTAssertFalse(LinkedIn.showsRow(offered: true, link: "https://www.linkedin.com/in/ana/", realAccount: true,
                                         hidden: false))
        XCTAssertFalse(LinkedIn.showsRow(offered: true, link: nil, realAccount: false, hidden: false))
        XCTAssertFalse(LinkedIn.showsRow(offered: true, link: nil, realAccount: true, hidden: true))
    }

    func testHiddenIsKeptPerAccount() {
        let phone = UserDefaults(suiteName: "LinkedInTests")!
        phone.removePersistentDomain(forName: "LinkedInTests")
        XCTAssertFalse(LinkedIn.hidden("A", phone))
        LinkedIn.hide("A", phone)
        XCTAssertTrue(LinkedIn.hidden("a", phone))
        XCTAssertFalse(LinkedIn.hidden("B", phone))
    }

    func testTheSamplesOfferItByTwoNetworkingEvents() throws {
        var request = URLRequest(url: URL(string: "https://x.supabase.co/rest/v1/event_rsvps?select=event_id,club_events!inner(id)")!)
        request.httpMethod = "GET"
        let data = try XCTUnwrap(SampleAnswers.answer(request))
        struct Row: Decodable { let eventId: String }
        XCTAssertEqual(try Supabase.decode(data, as: [Row].self).count, LinkedIn.eventsToOffer)
    }
}
