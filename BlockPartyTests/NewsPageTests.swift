//
//  NewsPageTests.swift
//  BlockPartyTests — a News's post's own words for its News page (BP app docs/plans/town-feed, ticket 65): the cards
//  on screen ask for them in one read, an answer is kept, a failed read is asked again, and the page says where the
//  post was made.
//

import XCTest
@testable import BlockParty

@MainActor
final class NewsPageTests: XCTestCase {

    private func news(_ id: String, post: String = "https://www.facebook.com/flourandflowerbakery/posts/pfbid0") -> TownNews {
        TownNews(id: id, place: "Flour & Flower Bakery", words: "Maple danish, pear scone.", post: URL(string: post)!,
                 leavesAt: .distantFuture, title: "New Fall Pastries and Pies")
    }

    /// Waits for the store's read to finish, a second at most.
    private func settle(_ store: NewsPostWords) async {
        for _ in 0..<100 where store.reading { try? await Task.sleep(for: .milliseconds(10)) }
    }

    func testCardsAskingTogetherAreOneRead() async {
        var asked: [[String]] = []
        let store = NewsPostWords { ids in
            asked.append(ids)
            return ["a": NewsCaption(text: "PASTRIES\n-Morning bun", placeID: "p1")]
        }
        store.gather = .milliseconds(1)
        store.want("a")
        store.want("b")
        store.want("a")
        await settle(store)
        XCTAssertEqual(asked, [["a", "b"]], "the cards on screen go in one read, each once")
        XCTAssertEqual(store.words["a"], NewsCaption(text: "PASTRIES\n-Morning bun", placeID: "p1"))
        XCTAssertNil(store.words["b"])
        XCTAssertTrue(store.none.contains("b"), "a News with no words of its own is known, so its card opens the post")
        store.want("a")
        store.want("b")
        await settle(store)
        XCTAssertEqual(asked.count, 1, "an answer is kept: neither is asked again")
    }

    func testAFailedReadIsAskedAgain() async {
        var calls = 0
        let store = NewsPostWords { _ in
            calls += 1
            if calls == 1 { throw URLError(.notConnectedToInternet) }
            return ["a": NewsCaption(text: "Open late Friday", placeID: nil)]
        }
        store.gather = .milliseconds(1)
        store.want("a")
        await settle(store)
        XCTAssertNil(store.words["a"])
        XCTAssertFalse(store.none.contains("a"), "a failure isn't kept as no words")
        store.want("a")
        await settle(store)
        XCTAssertEqual(calls, 2)
        XCTAssertEqual(store.words["a"]?.text, "Open late Friday")
    }

    func testATapBeforeItsReadWaitsForTheWords() async {
        let store = NewsPostWords { ids in ids.contains("a") ? ["a": NewsCaption(text: "Open late Friday", placeID: nil)] : [:] }
        store.gather = .milliseconds(1)
        let got = await store.caption("a")
        XCTAssertEqual(got?.text, "Open late Friday", "a card tapped before its read landed still opens its page")
        let clock = ContinuousClock.now
        let missing = await store.caption("b")
        XCTAssertNil(missing, "a News with no words of its own opens its post")
        XCTAssertLessThan(ContinuousClock.now - clock, .milliseconds(900), "it doesn't wait out the second once the read says none")
    }

    /// Kwik Trip's holiday specials had no words of their own, so its card's logo and name opened nothing (Jesse,
    /// 2026-12-19, BP app references/news-card-deals): the place's id comes with the read either way.
    func testANewsWithNoWordsStillKnowsItsPlace() async {
        let store = NewsPostWords { _ in ["k": NewsCaption(text: "", placeID: "kwik")] }
        store.gather = .milliseconds(1)
        store.want("k")
        await settle(store)
        XCTAssertNil(store.words["k"], "no words of its own: its card still opens its post")
        XCTAssertTrue(store.none.contains("k"))
        XCTAssertEqual(store.places["k"], "kwik", "its logo and name open its place")
    }

    /// A website story has no words of its own, but Block Party's summary of it, which its page reads (news 07).
    func testAWebsiteStorysSummaryComesWithTheRead() async {
        let store = NewsPostWords { _ in ["s": NewsCaption(text: "", placeID: "knsi", summary: "The city picks up trees.")] }
        store.gather = .milliseconds(1)
        store.want("s")
        await settle(store)
        XCTAssertEqual(store.summaries["s"], "The city picks up trees.")
        XCTAssertNil(store.words["s"], "a summary is not the post's own words")
        XCTAssertEqual(store.places["s"], "knsi")
    }

    /// Only a Newsroom's story on its own website opens the summary page (news 07): not a business's, whose card is a
    /// post, and not a Newsroom's Facebook post, which has its own words.
    func testOnlyANewsroomsWebsiteStoryOpensTheStoryPage() {
        var story = news("a", post: "https://knsiradio.com/2026/12/31/tree-pickup/")
        XCTAssertFalse(story.opensStoryPage, "a business's own website")
        story.newsroom = true
        XCTAssertTrue(story.opensStoryPage)
        var post = news("b")
        post.newsroom = true
        XCTAssertFalse(post.opensStoryPage, "a Newsroom's Facebook post keeps its words and View on Facebook")
    }

    /// Two taps inside the wait for its words open one place: its News page when the words come, else its post, and
    /// never both (BP app break-it 11). Once that wait is over a tap opens again.
    func testASecondTapWhileTheFirstWaitsDoesNothing() async {
        var words: [String: NewsCaption] = ["a": NewsCaption(text: "Open late Friday", placeID: nil)]
        let store = NewsPostWords { _ in
            try await Task.sleep(for: .milliseconds(100))
            return words
        }
        store.gather = .milliseconds(1)
        let tap = NewsTap()
        var pages = 0, posts = 0
        func tapped(_ id: String) -> Task<Void, Never>? {
            tap.open(read: store.words[id] != nil, words: { await store.caption(id) != nil },
                     page: { pages += 1 }, post: { posts += 1 })
        }

        let first = tapped("a")
        XCTAssertNil(tapped("a"), "the second tap starts no wait of its own")
        XCTAssertEqual([pages, posts], [0, 0], "nothing opens while the words are on their way")
        await first?.value
        XCTAssertEqual([pages, posts], [1, 0], "its News page once, and its post stays shut")

        XCTAssertNil(tapped("a"), "its words are read: the page at once")
        XCTAssertEqual([pages, posts], [2, 0])

        // A post with no words of its own: its post, once.
        words = [:]
        let none = tapped("b")
        XCTAssertNil(tapped("b"))
        await none?.value
        XCTAssertEqual([pages, posts], [2, 1], "no words: its post once, not twice")
    }

    /// Two fast taps on a card's post line open the post once (BP app post-card 11), a tap that waited for its words
    /// first too; once it has opened, a tap opens it again.
    func testTwoFastTapsOpenThePostOnce() async {
        let tap = NewsTap()
        var opened = 0
        func post() -> Task<Void, Never>? {
            tap.post {
                try? await Task.sleep(for: .milliseconds(50))
                opened += 1
            }
        }
        let first = post()
        XCTAssertNil(post(), "the second tap while the first opens it")
        await first?.value
        XCTAssertEqual(opened, 1)
        await post()?.value
        XCTAssertEqual(opened, 2, "a later tap opens it again")

        var after: Task<Void, Never>?
        await tap.open(read: false, words: { false }, page: {}, post: { after = post() })?.value
        XCTAssertNotNil(after, "its words never came: the wait lets its own post through")
        await after?.value
        XCTAssertEqual(opened, 3)
    }
}
