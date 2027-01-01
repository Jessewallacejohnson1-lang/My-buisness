//
//  PostButtonTests.swift
//  The Post button's place beside the tab bar and the circle that opens New post (BP app backlog 45), and after Post
//  the post's fall into it and the check's answer on it and the pill (backlog 64).
//

import XCTest
@testable import BlockParty

@MainActor
final class PostButtonTests: XCTestCase {
    /// On Jesse's 402 pt phone the bar narrows from 360 pt to 290, and the button sits on its bottom line.
    func testTheButtonSitsBesideTheBarOnItsBottomLine() {
        let screen = CGSize(width: 402, height: 874)
        XCTAssertEqual(screen.width - 2 * TabBarMetric.margin - PostButtonMetric.room, 290)
        let centre = PostButtonMetric.centre(in: screen)
        XCTAssertEqual(centre.x, 402 - 21 - 30)
        XCTAssertEqual(centre.y, 874 - 21 - 30, "the bar's own centre line: 21 pt up from the edge, 60 pt tall")
    }

    /// The circle grows from the button to past the screen's farthest corner, the top left, so no corner is left
    /// uncovered when New post fades in.
    func testTheCircleCoversTheWholeScreen() {
        for screen in [CGSize(width: 402, height: 874), CGSize(width: 420, height: 912), CGSize(width: 375, height: 667)] {
            let centre = PostButtonMetric.centre(in: screen)
            let r = PostButtonMetric.cover(from: centre, in: screen)
            for corner in [CGPoint.zero, CGPoint(x: screen.width, y: 0), CGPoint(x: 0, y: screen.height),
                           CGPoint(x: screen.width, y: screen.height)] {
                let d = ((corner.x - centre.x) * (corner.x - centre.x) + (corner.y - centre.y) * (corner.y - centre.y)).squareRoot()
                XCTAssertLessThan(d, r, "\(screen): corner \(corner) left out")
            }
        }
    }

    // MARK: After Post (backlog 64)

    /// The post leaves from where New post drew it, at full size, and meets the button's top as a 32 pt circle, then
    /// is gone into it.
    func testThePostFallsFromNewPostOntoTheButton() throws {
        let screen = CGSize(width: 402, height: 874)
        let fall = PostFall(words: "Flowers on my walk today", wordsSize: 17, wordsFrame: CGRect(x: 16, y: 230, width: 370, height: 22),
                            photo: nil, photoFrame: CGRect(x: 0, y: 266, width: 402, height: 222))
        let start = try XCTUnwrap(fall.pose(at: 0, in: screen))
        XCTAssertEqual(start.centre, CGPoint(x: 201, y: 230 + 258 / 2), "the words and photo as one card, at its middle")
        XCTAssertEqual(start.scale.width, 1)
        let hit = try XCTUnwrap(fall.pose(at: PostFall.hit, in: screen))
        let button = PostButtonMetric.centre(in: screen)
        XCTAssertEqual(hit.centre.x, button.x, accuracy: 0.01)
        XCTAssertEqual(hit.centre.y + PostFall.round / 2, button.y - PostButtonMetric.size / 2, accuracy: 0.01,
                       "its bottom on the button's top")
        XCTAssertEqual(hit.scale.width * 258, PostFall.round, accuracy: 0.01, "the card's height cut round to 32 pt")
        XCTAssertNil(fall.pose(at: PostFall.gone, in: screen))
    }

    private func sent(_ id: String) -> PostOutbox.Sent {
        var draft = NewPostDraft()
        draft.words = "Flowers on my walk today"
        return PostOutbox.Sent(id: id, draft: draft, photos: [], name: "Sam", picture: nil,
                               photoURL: URL(string: "https://example.com/\(id).jpg"))
    }

    private func inbox(_ name: String) -> HelloInbox {
        let keep = UserDefaults(suiteName: name)!
        keep.removePersistentDomain(forName: name)
        return HelloInbox(keep: keep)
    }

    /// A phone of its own for the post's line, on a plain Tuesday afternoon: only the plain lines match.
    private func lines(_ name: String) -> PostLines.Reads {
        let phone = UserDefaults(suiteName: name + ".lines")!
        phone.removePersistentDomain(forName: name + ".lines")
        let tuesday = Town.gregorian.date(from: DateComponents(year: 2026, month: 12, day: 15, hour: 14))!
        return PostLines.Reads(name: { "Sam" }, now: { tuesday }, phone: phone)
    }

    /// A yes turns the + into its check, and only then the pill says the post's own line, its tap opening the post,
    /// and offers to send it (backlog 72): one pill, once.
    func testAYesTurnsThePlusIntoTheCheckThenSaysYouPosted() async {
        let inbox = inbox(#function)
        let button = PostReveal()
        var held: (checked: Bool, said: Bool)?
        button.pause = { _ in held = (button.checked, !inbox.items.isEmpty) }
        await PostOutbox().check(sent("p1"), button: button, inbox: inbox, lines: lines(#function), ask: { (.live, nil) },
                                 live: {}).value
        XCTAssertEqual(held?.checked, true, "the check holds")
        XCTAssertEqual(held?.said, false, "the pill waits for the check")
        XCTAssertEqual(button.checks, 1)
        XCTAssertFalse(button.checked, "back to the + as the pill drops")
        XCTAssertEqual(button.shakes, 0)
        XCTAssertEqual(inbox.items.count, 1, "one pill, once")
        let said = inbox.items.last?.message(town: [])
        XCTAssertTrue(PostLines.lines(.plain).map { PostLines.fill($0, name: "Sam") }.contains(said?.text ?? ""),
                      "a plain line, with the name: \(said?.text ?? "none")")
        XCTAssertEqual(said?.target, .post("p1"))
        XCTAssertEqual(said?.logo, URL(string: "https://example.com/p1.jpg"), "the post's photo at its left")
        XCTAssertEqual(said?.send?.payload.shareText, "Sam: Flowers on my walk today", "Send shares the post")
    }

    /// The kind the check names picks the line's deck (BP app backlog 74): a lost pet hears its own line.
    func testTheCheckNamesTheKindAndThePillSaysItsLine() async {
        let inbox = inbox(#function)
        await PostOutbox().check(sent("p3"), button: PostReveal(), inbox: inbox, lines: lines(#function),
                                 ask: { (.live, "lostPet") }, live: {}).value
        let said = inbox.items.last?.message(town: [])?.text ?? ""
        XCTAssertTrue(PostLines.lines(.lostPet).map { PostLines.fill($0, name: "Sam") }.contains(said), "a lost pet line: \(said)")
    }

    /// A poll hears a poll's line, even one the check calls a question (BP app backlog 158).
    func testAPollHearsItsOwnLine() async {
        let inbox = inbox(#function)
        var draft = NewPostDraft()
        draft.words = "First post!"
        draft.poll = PollDraft(choices: ["Pizza", "Burger"], days: 3)
        await PostOutbox().check(PostOutbox.Sent(id: "p5", draft: draft, photos: [], name: "Sam", picture: nil),
                                 button: PostReveal(), inbox: inbox, lines: lines(#function),
                                 ask: { (.live, "question") }, live: {}).value
        let said = inbox.items.last?.message(town: [])?.text ?? ""
        XCTAssertTrue(PostLines.lines(.poll).map { PostLines.fill($0, name: "Sam") }.contains(said), said)
    }

    /// Backlog 20: a second post sent before the first one's answer takes the faded card, but the first still gets its
    /// check and its pill; the card stays the second's.
    func testTwoPostsCloseTogetherEachGetTheirCheckAndPill() async {
        let inbox = inbox(#function)
        let button = PostReveal()
        button.pause = { _ in }
        let outbox = PostOutbox()
        var answerFirst: CheckedContinuation<Void, Never>?
        let first = outbox.check(sent("p1"), button: button, inbox: inbox, lines: lines(#function),
                                 ask: { await withCheckedContinuation { answerFirst = $0 }; return (.live, nil) }, live: {})
        while answerFirst == nil { await Task.yield() }
        await outbox.check(sent("p2"), button: button, inbox: inbox, lines: lines(#function), ask: { (.waiting, nil) },
                           live: {}).value
        answerFirst?.resume()
        await first.value
        XCTAssertEqual(button.checks, 1, "the first one's check")
        XCTAssertEqual(inbox.items.filter { !$0.waitingPost }.compactMap { if case .post(let post) = $0.what { post.id } else { nil } },
                       ["p1"])
        XCTAssertEqual(inbox.items.filter(\.waitingPost).map(\.id), ["post:p2"],
                       "the second one kept, unsaid, while Review decides (BP app break-it 55)")
        XCTAssertEqual(outbox.sent?.id, "p2")
        XCTAssertEqual(outbox.sent?.state, .waiting, "the card says the second one's answer")
    }

    /// Backlog 20: words alone by someone with no photo: the pill shows their initials, in the color
    /// their name has everywhere.
    func testAWordsOnlyPostWithNoPictureShowsTheirInitials() {
        var draft = NewPostDraft()
        draft.words = "Lost cat on Ash St"
        let post = HelloItem.Post(PostOutbox.Sent(id: "p3", draft: draft, photos: [], name: "Sam", picture: nil), up: true)
        let said = HelloItem(what: .post(post), at: Date()).message(town: [])
        XCTAssertNil(said?.logo)
        XCTAssertEqual(said?.name, "Sam")
        let place = HelloItem.Post(PostOutbox.Sent(id: "p4", draft: draft, photos: [], name: "Blockparty.", picture: nil,
                                                   asPlace: true), up: true)
        let asPlace = HelloItem(what: .post(place), at: Date()).message(town: [])
        XCTAssertEqual(asPlace?.name, "Blockparty.", "the pill's circle is the page's own: the same name, the same color")
    }

    /// A no adds neither "You posted" nor the check: the + shakes, and the pill says it didn't go up, its tap
    /// opening New post again with why.
    func testANoShakesThePlusAndSaysItDidntGoUp() async {
        let inbox = inbox(#function)
        let button = PostReveal()
        let outbox = PostOutbox()
        var during: PostOutbox.State?
        button.pause = { _ in during = outbox.sent?.state }
        await outbox.check(sent("p2"), button: button, inbox: inbox, ask: { (.declined("Keep it kind."), nil) }, live: {}).value
        XCTAssertEqual(during, .posting, "the card says it with the shake and the pill, not while the post falls")
        XCTAssertEqual(button.checks, 0)
        XCTAssertEqual(button.shakes, 1)
        XCTAssertFalse(inbox.items.contains { if case .post(let post) = $0.what { post.up } else { false } })
        let said = inbox.items.last?.message(town: [])
        XCTAssertEqual(said?.text, "Your post didn't go up")
        XCTAssertNil(said?.send, "no offer to send a post that didn't go up")
        XCTAssertEqual(said?.target, .newPost)
        XCTAssertTrue(outbox.reopen())
        XCTAssertEqual(outbox.back?.reason, "Keep it kind.")
    }

    /// The X puts the circle back before New post fades, to shrink from; a swipe has already moved it off, so all goes
    /// at once (BP app backlog 157).
    func testTheXBringsTheCircleBackAndASwipeDropsItAll() {
        for swiped in [false, true] {
            let reveal = PostReveal()
            reveal.presented = true
            reveal.shown = true
            reveal.grown = true
            reveal.close(reduceMotion: swiped)
            XCTAssertEqual(reveal.drawn, !swiped)
            XCTAssertEqual(reveal.blank, !swiped)
            if swiped { XCTAssertFalse(reveal.presented) }
        }
    }
}
