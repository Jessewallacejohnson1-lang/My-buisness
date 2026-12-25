import XCTest
@testable import BlockParty

/// Which site a link is on (BP app codebase-health-5 06): one table of hosts, asked of every reader.
@MainActor
final class LinkSiteTests: XCTestCase {

    private func news(_ post: URL) -> TownNews {
        TownNews(id: "n", place: "Flour & Flower Bakery", words: "Maple danish.", post: post, leavesAt: .distantFuture)
    }

    /// Today's answers, copy by copy, before one value takes them over: the News page's line (`via`), the post
    /// card's last line (`postedOn`), the Event page's button and its link row, and a photo's credit.
    func testOneTableOfHosts() throws {
        let table: [(link: String, via: String?, posted: String, button: String, row: String, credit: String)] = [
            ("https://www.facebook.com/x/posts/1", "Facebook", "Facebook", "Facebook", "Facebook", "facebook"),
            ("https://facebook.com/x", "Facebook", "Facebook", "Facebook", "Facebook", "facebook"),
            ("https://m.facebook.com/story.php?id=1", "Facebook", "Facebook", "Facebook", "Facebook", "m.facebook"),
            ("https://business.facebook.com/x", "Facebook", "Facebook", "Facebook", "Facebook", "business.facebook"),
            ("https://WWW.Facebook.com/x", "Facebook", "Facebook", "Facebook", "Facebook", "WWW.Facebook"),
            ("https://fb.com/x", nil, "Facebook", "Website", "fb.com", "fb"),
            ("https://www.fb.com/x", nil, "Facebook", "Website", "fb.com", "fb"),
            ("https://fb.me/e/abc", nil, "Facebook", "Website", "fb.me", "fb"),
            ("https://www.instagram.com/p/abc/", "Instagram", "Instagram", "Instagram", "Instagram", "instagram"),
            ("https://instagram.com/p/abc/", "Instagram", "Instagram", "Instagram", "Instagram", "instagram"),
            ("https://help.instagram.com/x", "Instagram", "Instagram", "Instagram", "Instagram", "help.instagram"),
            ("https://notfacebook.com/x", nil, "notfacebook", "Facebook", "Facebook", "notfacebook"),
            ("https://www.csbsju.edu/news/x", nil, "csbsju", "Website", "csbsju.edu", "csbsju"),
            ("https://stjosephmn.gov/news/1", nil, "stjosephmn", "Website", "stjosephmn.gov", "stjosephmn"),
            ("https://m.startribune.com/x", nil, "startribune", "Website", "m.startribune.com", "m.startribune"),
            ("https://Better-with-age-2027.eventbrite.com", nil, "better-with-age-2027.eventbrite", "Website",
             "Better-with-age-2027.eventbrite.com", "Better-with-age-2027.eventbrite"),
            ("http://localhost/x", nil, "localhost", "Website", "localhost", "localhost"),
        ]
        for line in table {
            let url = try XCTUnwrap(URL(string: line.link))
            XCTAssertEqual(news(url).via, line.via, "the News page's line, \(line.link)")
            XCTAssertEqual(TownNews.postedOn(url), line.posted, "the post card's last line, \(line.link)")
            let row = try XCTUnwrap(EventPage.sourceLink(url), line.link)
            XCTAssertEqual(EventPage.linkWord(row), line.button, "the Event page's button, \(line.link)")
            XCTAssertEqual(row.text, line.row, "the Event page's link row, \(line.link)")
            XCTAssertEqual(PlacePicture(url: url, kind: .photo, site: url).creditLine, line.credit, "a photo's credit, \(line.link)")
        }
    }

    /// Not a web page with a host: no line, no row, no credit.
    func testALinkWithNoHostIsNoSite() throws {
        let mail = try XCTUnwrap(URL(string: "mailto:a@b.c"))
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
