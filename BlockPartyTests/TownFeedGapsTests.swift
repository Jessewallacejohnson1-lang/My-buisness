//
//  TownFeedGapsTests.swift
//  The Town feed on screen, card under card: a card that leaves takes its space with it, and none under it goes blank
//  (Jesse, 2026-12-28: he deleted his post and one card's space stayed white). Drawn in a window and read back in
//  pixels, since the list itself was right: only what was on screen was wrong.
//

import SwiftUI
import XCTest
@testable import BlockParty

@MainActor
final class TownFeedGapsTests: XCTestCase {
    private var window: UIWindow?
    private let now = Date()

    override func tearDown() async throws {
        window?.isHidden = true
        window = nil
        try await super.tearDown()
    }

    private func post(_ id: String) -> TownPost {
        TownPost(id: id, poster: .init(id: "me", name: "Jesse"), words: "Burger night. Who's in?", posted: now,
                 leavesAt: now.addingTimeInterval(86_400))
    }

    private func event(_ n: Int) -> TownFeedEntry {
        let event = UpcomingEvent(id: "e\(n)", title: "Event \(n)", eventDate: "2099-10-12", startTime: "6 PM",
                                  location: "Millstream Park", goingCount: 0, createdAt: "2026-10-06T16:08:20+00:00",
                                  clubName: nil, sourceName: "City of St. Joseph")
        return TownFeed.entry(TownFeedRow(event: event, leavesAt: now.addingTimeInterval(86_400)))
    }

    /// The feed's column as Town shows it: its cards rise in, and one taken out goes on `Motion.sheet`.
    private struct Column: View {
        let feed: TownFeed
        let actions: RealLifeActions

        var body: some View {
            ScrollView {
                TownFeedColumn(items: TownFeedItem.town(feed.shown, eventOfTheDay: nil))
                    .animation(Motion.sheet, value: feed.hides.gone)
            }
            .background(Hue.paper)
            .environment(feed)
            .environment(actions)
        }
    }

    private func show(_ feed: TownFeed) throws {
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.rootViewController = UIHostingController(rootView: Column(
            feed: feed, actions: RealLifeActions(signedIn: true, needsAccount: false, hold: .zero, flip: .zero,
                                        setGoing: { _, _ in }, setHeart: { _, _ in })))
        window.overrideUserInterfaceStyle = .light  // the strips are read by light's white, whatever the simulator is in
        window.makeKeyAndVisible()
        self.window = window
    }

    /// The tallest run of rows one colour from edge to edge, in points, from the first card to the screen's foot: the
    /// paper's white (a gap), or with `grey` any other (a strip between cards).
    private func tallestBlank(_ name: String, grey: Bool = false) throws -> CGFloat {
        let window = try XCTUnwrap(window)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let shot = UIGraphicsImageRenderer(size: window.bounds.size, format: format).image { _ in
            window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
        }
        let picture = XCTAttachment(image: shot)
        picture.name = name
        picture.lifetime = .keepAlways
        add(picture)
        let image = try XCTUnwrap(shot.cgImage)
        let width = image.width, height = image.height
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        let context = try XCTUnwrap(CGContext(data: &pixels, width: width, height: height, bitsPerComponent: 8,
                                              bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
                                              bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        let rows: [(one: Bool, white: Bool)] = (0..<height).map { y in
            let start = y * width * 4
            let one = stride(from: start, to: start + width * 4, by: 4).allSatisfy { at in
                (0..<3).allSatisfy { abs(Int(pixels[at + $0]) - Int(pixels[start + $0])) < 3 }
            }
            return (one, (0..<3).allSatisfy { pixels[start + $0] > 252 })
        }
        var tallest = 0, run = 0
        for row in rows.drop(while: { $0.one && $0.white }) {
            run = row.one && row.white != grey ? run + 1 : 0
            tallest = max(tallest, run)
        }
        return CGFloat(tallest)
    }

    private func settle(_ seconds: Double = 1) async throws { try await Task.sleep(for: .seconds(seconds)) }

    /// The blank left once the cards have come to rest. A gap gets up to 10 s to close: GitHub's machine had drawn three
    /// frames of a card's fold a second after it began, and its picture of that moment read as a gap (BP app backlog
    /// 176). One still there after that is the feed's.
    private func blankAtRest(_ name: String) async throws -> CGFloat {
        try await settle()
        var blank = try tallestBlank(name)
        let giveUp = Date().addingTimeInterval(10)
        while blank >= 40, Date() < giveUp {
            try await settle(0.5)
            blank = try tallestBlank("\(name), read again")
        }
        return blank
    }

    func testDeletingYourPostLeavesNoBlankCard() async throws {
        let entries = [TownFeedEntry(item: .post(post("mine")), leavesAt: now.addingTimeInterval(86_400))] + (1...9).map(event)
        let feed = TownFeed { entries }
        await feed.refresh()
        try show(feed)
        let before = try await blankAtRest("before")

        await feed.hides.delete(post("mine"))
        let after = try await blankAtRest("after")

        XCTAssertLessThan(before, 40, "the feed had a gap to begin with")
        XCTAssertLessThan(after, 40, "a card's space stayed blank after the post above it was deleted")
    }

    /// Your post goes up and the feed reads a new order: a card you saw sinks, and the one under them all comes up.
    func testANewOrderLeavesNoBlankCard() async throws {
        var order = Array(1...9)
        let feed = TownFeed { order.map(self.event) }
        await feed.refresh()
        try show(feed)
        try await settle()

        order = [2, 3, 4, 5, 6, 7, 1, 8, 9]
        await feed.reload()
        let blank = try await blankAtRest("new order")

        XCTAssertLessThan(blank, 40, "a card that moved up went blank")
    }

    /// Not interested, once its Undo line has gone.
    func testNotInterestedLeavesNoBlankCard() async throws {
        let feed = TownFeed { (1...9).map(self.event) }
        await feed.refresh()
        try show(feed)
        try await settle()

        await feed.hides.hide(id: "e2", host: "", mute: false)
        feed.hides.undoEnded("e2")
        let blank = try await blankAtRest("not interested")

        XCTAssertLessThan(blank, 40, "a card went blank after the one above it was hidden")
    }

    /// No grey strip between cards (Jesse, 2026-12-28): under a neighbour's words, a business's, or round a Newsroom's.
    func testNoGreyStripBetweenCards() async throws {
        let away = now.addingTimeInterval(86_400), link = try XCTUnwrap(URL(string: "https://x.test/p"))
        var newsroom = TownNews(id: "n2", place: "The Newsleader", words: "City council meets Monday.", post: link, leavesAt: away)
        newsroom.newsroom = true
        let entries = [TownFeedEntry(item: .post(post("mine")), leavesAt: away),
                       TownFeedEntry(item: .news(TownNews(id: "n1", place: "The Wandering Cow", words: "Four scoops for $5 on Fridays.",
                                                          post: link, leavesAt: away)), leavesAt: away),
                       TownFeedEntry(item: .news(newsroom), leavesAt: away), event(1)]
        let feed = TownFeed { entries }
        await feed.refresh()
        try show(feed)
        try await settle()

        XCTAssertLessThanOrEqual(try tallestBlank("strips", grey: true), 1, "a grey strip sits between two cards")
    }

    /// Your post's faded card stays until the post itself takes its place on top: a read that lands with it first moves
    /// nothing. Up while Review had it, the post stands in the list; deleted then, its faded card never comes back.
    func testTheFadedCardLeavesOnceAndNeverComesBack() async {
        let outbox = PostOutbox(), button = PostReveal()
        button.pause = { _ in }
        let mine = post("mine"), away = now.addingTimeInterval(86_400)
        let feed = TownFeed { [TownFeedEntry(item: .post(mine), leavesAt: away)] }
        let sent = PostOutbox.Sent(id: "mine", draft: NewPostDraft(), photos: [], name: "Jesse", picture: nil)
        var during: String?
        await outbox.check(sent, button: button, ask: { (.waiting, nil) }, live: {}).value
        XCTAssertEqual(outbox.onItsWay(in: feed)?.id, "mine", "waiting for review")
        await feed.refresh()
        XCTAssertNil(outbox.onItsWay(in: feed), "Review let it up: the post itself shows")
        await feed.hides.delete(mine)
        XCTAssertNil(outbox.onItsWay(in: feed), "deleted, its faded card came back")

        let next = TownFeed { [TownFeedEntry(item: .post(mine), leavesAt: away)] }
        let posting = PostOutbox()
        let check = posting.check(sent, button: button, ask: { (.live, nil) }, live: {
            await next.refresh()
            during = posting.onItsWay(in: next)?.id
        })
        await check.value
        while posting.sent != nil { await Task.yield() }
        XCTAssertEqual(during, "mine", "the faded card left before the post took its place")
        XCTAssertNil(posting.onItsWay(in: next))
        XCTAssertEqual(posting.justPosted, "mine")
    }

    /// Community stories go by the Town feed's hides: one deleted, or hidden once its Undo line ends, is out.
    func testARowOutsideTheFeedGoesByItsHidesToo() async {
        let feed = TownFeed { [] }
        let mine = TownFeedItem.post(post("mine"))
        let story = TownFeedItem.news(TownNews(id: "n1", place: "JoeTown", words: "Merch", post: URL(string: "https://x.test/p")!,
                                               leavesAt: now.addingTimeInterval(86_400)))
        XCTAssertFalse(feed.hides.isHidden(mine))
        await feed.hides.delete(post("mine"))
        XCTAssertTrue(feed.hides.isHidden(mine))
        await feed.hides.hide(id: "n1", host: "JoeTown", mute: false)
        XCTAssertFalse(feed.hides.isHidden(story), "its Undo line stands in its place")
        feed.hides.undoEnded("n1")
        XCTAssertTrue(feed.hides.isHidden(story))
    }

    /// The read just after your post goes up fails: it's asked again until the post is in, and no more than 3 times.
    func testAPostThatIsUpGetsIntoTownOnAWeakSignal() async {
        let mine = TownFeedEntry(item: .post(post("mine")), leavesAt: now.addingTimeInterval(86_400))
        var reads = 0
        let feed = TownFeed(read: {
            reads += 1
            if reads < 3 { throw URLError(.notConnectedToInternet) }
            return [mine]
        }, waitToRetry: { _ in })
        await feed.reload(for: "mine")
        XCTAssertEqual(feed.post("mine")?.id, "mine")
        XCTAssertEqual(reads, 3)

        reads = 10
        await feed.reload(for: "never")
        XCTAssertEqual(reads, 14, "one read, then three more")
    }
}
