//
//  ProfileSiteTests.swift
//  BlockPartyTests — a Profile's three links (BP app you-tab 19): each site takes only its own profile links, in the one
//  shape the server keeps, and Edit profile sends only the ones that changed.
//

import XCTest
@testable import BlockParty

@MainActor
final class ProfileSiteTests: XCTestCase {
    private func check(_ site: ProfileSite, _ table: [(typed: String, kept: String?)], line: UInt = #line) {
        for row in table {
            XCTAssertEqual(site.link(row.typed)?.absoluteString, row.kept, row.typed, line: line)
        }
    }

    func testInstagramTakesItsLinkOrAName() {
        let ana = "https://www.instagram.com/ana.lee_1/"
        check(.instagram, [
            ("https://www.instagram.com/ana.lee_1?igsh=MWx0&utm_source=qr", ana),
            ("instagram.com/ana.lee_1", ana),
            ("  @Ana.Lee_1 ", ana),
            ("ana.lee_1", ana),
            ("Follow me https://instagram.com/ana.lee_1/", ana),
            ("@krewemn.com", "https://www.instagram.com/krewemn.com/"),
            ("https://www.instagram.com/p/DezQTPEjSr0/", nil),
            ("https://www.instagram.com/reel/DezQTPEjSr0/", nil),
            ("https://www.instagram.com/", nil),
            ("https://www.facebook.com/ana.lee", nil),
            ("facebook.com", nil),
            ("krewemn.com", nil),
            ("ana lee", nil),
            ("https://notinstagram.com/ana", nil),
        ])
    }

    func testFacebookTakesANameANumberOrItsShortLink() {
        let ana = "https://www.facebook.com/ana.lee.5/", number = "https://www.facebook.com/profile.php?id=61550000000000"
        check(.facebook, [
            ("https://www.facebook.com/ana.lee.5", ana),
            ("https://m.facebook.com/ana.lee.5/?ref=bookmarks", ana),
            ("fb.com/ana.lee.5", ana),
            ("https://www.facebook.com/profile.php?id=61550000000000&mibextid=ZbWKwL", number),
            ("https://www.facebook.com/people/Ana-Lee/61550000000000/", number),
            ("https://www.facebook.com/share/1AbCdEf9/?mibextid=wwXIfr", "https://www.facebook.com/share/1AbCdEf9/"),
            ("https://www.facebook.com/share/p/1AbCdEf9/", nil),
            ("https://www.facebook.com/groups/12345/", nil),
            ("https://www.facebook.com/friends/", nil),
            ("https://www.facebook.com/messages/", nil),
            ("https://www.facebook.com/ana.lee.5/posts/123", nil),
            ("https://www.facebook.com/permalink.php?story_fbid=1&id=61550000000000", nil),
            ("https://www.instagram.com/ana.lee/", nil),
            ("Ana Lee", nil),
            ("https://evil.com/?x=facebook.com/ana", nil),
        ])
    }

    func testAKeptLinkReadsBackFromItsBox() {
        for (site, link) in [(ProfileSite.instagram, "https://www.instagram.com/ana.lee/"),
                             (.facebook, "https://www.facebook.com/profile.php?id=61550000000000"),
                             (.facebook, "https://www.facebook.com/share/1AbCdEf9/"),
                             (.linkedin, "https://www.linkedin.com/in/ana-lee/")] {
            XCTAssertEqual(site.link(EditPlaceDraft.shown(link))?.absoluteString, link)
        }
    }

    // MARK: Saving

    private let server = FakeServer()
    private lazy var phone: UserDefaults = {
        let name = "ProfileSiteTests.\(UUID().uuidString)"
        addTeardownBlock { UserDefaults(suiteName: name)?.removePersistentDomain(forName: name) }
        return UserDefaults(suiteName: name)!
    }()

    private var saves: [[String: Any]] {
        server.requests.filter { $0.httpMethod == "POST" && $0.url!.path.hasSuffix("town_profiles") }
            .compactMap { $0.httpBody.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] } }
    }

    func testOnlyTheLinksThatChangedAreSentAndAnEmptiedOneGoes() async {
        server.answers["town_profiles"] = FakeServer.Answer(body: """
            [{"user_id":"a","display_name":"Avery","interests":["coffee"],"onboarded_at":"2026-12-24T12:00:00Z","color":"blue",
              "instagram_url":"https://www.instagram.com/avery/","facebook_url":"https://www.facebook.com/avery.l/"}]
            """)
        let profile = ProfileModel(supabase: Supabase(auth: FakeTokenProvider(userId: "a"), send: server.send), phone: phone, signOut: {})
        await profile.read()
        XCTAssertEqual(profile.links.mapValues(\.absoluteString),
                       [.instagram: "https://www.instagram.com/avery/", .facebook: "https://www.facebook.com/avery.l/"])

        let linkedin = URL(string: "https://www.linkedin.com/in/avery/")!
        let problem = await profile.save(name: "Avery", links: [.instagram: profile.links[.instagram], .facebook: nil, .linkedin: linkedin])

        XCTAssertNil(problem)
        XCTAssertEqual(Set(saves.last?.keys.map { $0 } ?? []), ["user_id", "updated_at", "facebook_url", "linkedin_url"],
                       "not the color, the Interests or the link that stayed")
        XCTAssertTrue(saves.last?["facebook_url"] is NSNull)
        XCTAssertEqual(saves.last?["linkedin_url"] as? String, linkedin.absoluteString)
        XCTAssertEqual(profile.links.count, 2)
        XCTAssertEqual(profile.links[.linkedin], linkedin)
    }
}
