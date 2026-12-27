import XCTest
@testable import BlockParty

/// Which site a link is on (BP app codebase-health-5 06): one table of hosts, asked of every reader.
@MainActor
final class LinkSiteTests: XCTestCase {

    private func news(_ post: URL) -> TownNews {
        TownNews(id: "n", place: "Flour & Flower Bakery", words: "Maple danish.", post: post, leavesAt: .distantFuture)
    }

    /// Facebook, Instagram or a website by its name, whatever the link's spelling; and every reader says what the
    /// site says: the News page's line (`via`), the post card's last line (`postedOn`), the Event page's button and
    /// its link row, and a photo's credit.
    func testOneTableOfHosts() throws {
        let table: [(link: String, app: LinkSite.App?, name: String, short: String)] = [
            ("https://www.facebook.com/x/posts/1", .facebook, "facebook.com", "facebook"),
            ("https://facebook.com/x", .facebook, "facebook.com", "facebook"),
            ("https://m.facebook.com/story.php?id=1", .facebook, "facebook.com", "facebook"),
            ("https://business.facebook.com/x", .facebook, "business.facebook.com", "business.facebook"),
            ("https://WWW.Facebook.com/x", .facebook, "Facebook.com", "Facebook"),
            ("https://fb.com/x", .facebook, "fb.com", "fb"),
            ("https://www.fb.com/x", .facebook, "fb.com", "fb"),
            ("https://fb.me/e/abc", .facebook, "fb.me", "fb"),
            ("https://www.instagram.com/p/abc/", .instagram, "instagram.com", "instagram"),
            ("https://instagram.com/p/abc/", .instagram, "instagram.com", "instagram"),
            ("https://help.instagram.com/x", .instagram, "help.instagram.com", "help.instagram"),
            ("https://notfacebook.com/x", nil, "notfacebook.com", "notfacebook"),
            ("https://www.csbsju.edu/news/x", nil, "csbsju.edu", "csbsju"),
            ("https://stjosephmn.gov/news/1", nil, "stjosephmn.gov", "stjosephmn"),
            ("https://m.startribune.com/x", nil, "startribune.com", "startribune"),
            ("https://Better-with-age-2027.eventbrite.com", nil, "Better-with-age-2027.eventbrite.com",
             "Better-with-age-2027.eventbrite"),
            ("https://m.me/krewe", nil, "m.me", "m"),
            ("http://localhost/x", nil, "localhost", "localhost"),
        ]
        for line in table {
            let url = try XCTUnwrap(URL(string: line.link))
            let site = try XCTUnwrap(LinkSite(url), line.link)
            XCTAssertEqual(site.app, line.app, line.link)
            XCTAssertEqual(site.name, line.name, line.link)
            XCTAssertEqual(site.short, line.short, line.link)

            XCTAssertEqual(news(url).via, line.app?.word, "the News page's line, \(line.link)")
            XCTAssertEqual(TownNews.postedOn(url), line.app?.word ?? line.short, "the post card's last line, \(line.link)")
            let row = try XCTUnwrap(EventPage.sourceLink(url), line.link)
            XCTAssertEqual(EventPage.linkWord(row), line.app?.word ?? "Website", "the Event page's button, \(line.link)")
            XCTAssertEqual(row.text, line.app?.word ?? line.name, "the Event page's link row, \(line.link)")
            XCTAssertEqual(PlacePicture(url: url, kind: .photo, site: url).creditLine, line.short, "a photo's credit, \(line.link)")
        }
    }

    /// Not a web page with a host: no line, no row, no credit.
    func testALinkWithNoHostIsNoSite() throws {
        let mail = try XCTUnwrap(URL(string: "mailto:a@b.c"))
        XCTAssertNil(LinkSite(mail))
        XCTAssertNil(LinkSite(nil))
        XCTAssertNil(LinkSite(URL(string: "https://www./x")), "nothing left once \"www.\" is off")
        XCTAssertNil(LinkSite(URL(string: "https://m./x")), "nothing left once \"m.\" is off")
        XCTAssertNil(news(mail).via)
        XCTAssertNil(TownNews.postedOn(mail))
        XCTAssertNil(EventPage.sourceLink(mail))
        XCTAssertNil(EventPage.sourceLink(nil))
        XCTAssertNil(PlacePicture(url: mail, kind: .photo, site: mail).creditLine)
        XCTAssertNil(PlacePicture(url: mail, kind: .photo).creditLine, "no page it came from")
    }

    /// A Place's links (`BusinessPage.rows`): the server says which is which, and a website goes by its name.
    func testAPlacesWebsiteGoesByItsName() {
        let rows = BusinessPage.rows([PlaceLink(kind: "website", url: "https://www.krewemn.com/menu"),
                                      PlaceLink(kind: "facebook", url: "https://fb.me/krewe"),
                                      PlaceLink(kind: "instagram", url: "https://www.instagram.com/krewe/")])
        XCTAssertEqual(rows.map(\.text), ["krewemn.com", "Facebook", "Instagram"])
        XCTAssertEqual(BusinessPage.rows([PlaceLink(kind: "website", url: "https://www.facebook.com/krewe")]).map(\.text),
                       ["facebook.com"], "a Facebook page given as the website stays a website")
        XCTAssertEqual(EditPlaceDraft.shown("https://WWW.Facebook.com/BadHabitBeer/"), "Facebook.com/BadHabitBeer")
    }
}
