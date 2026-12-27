//
//  CommentsTests.swift
//  BlockPartyTests — comments on a post (BP app backlog 38): what the sheet reads, what a sent comment does with each
//  answer of the check, the pill agreeing with the sheet, who a reply's @ offers first, the count the feed carries
//  and the bell's grouped rows.
//

import XCTest
@testable import BlockParty

@MainActor
final class CommentsTests: XCTestCase {
    private let posted = "2026-11-21T15:00:00+00:00"

    private func post(comments: Int = 0) -> TownPost {
        TownPost(id: "p1", poster: .init(id: "marlene", name: "Marlene Ostendorf"), words: "Sledding after school?",
                 posted: Date(), leavesAt: Date().addingTimeInterval(86_400), comments: comments)
    }

    private func api(_ server: FakeServer) -> CommunityAPI {
        CommunityAPI(Supabase(auth: FakeTokenProvider(userId: "me"), send: server.send))
    }

    private func methods(_ server: FakeServer, _ path: String) -> [String] {
        server.requests.filter { $0.url!.path.hasSuffix(path) }.compactMap(\.httpMethod)
    }

    func testTheSheetReadsEachCommentWithItsWriter() throws {
        let json = """
        [{"id":"c1","body":"Count me in @Dale Brunner","created_at":"\(posted)","mine":false,"can_delete":true,
          "author":{"id":"ana","name":"Ana Nguyen","photo":"https://x/ana.jpg"},
          "at_names":[{"kind":"user","id":"dale","name":"Dale Brunner"},"junk"]},
         {"id":"c2","body":"No writer","created_at":"\(posted)","author":null},
         {"id":"c3","body":"Mine","created_at":"\(posted)","mine":true,"can_delete":true,
          "author":{"id":"me","name":"Jesse"},"at_names":null}]
        """
        let comments = try CommunityAPI.commentRows(from: Data(json.utf8))
        XCTAssertEqual(comments.map(\.id), ["c1", "c3"], "one with no writer (blocked or gone) is left out")
        XCTAssertEqual(comments[0].author.name, "Ana Nguyen")
        XCTAssertEqual(comments[0].authorPhoto?.absoluteString, "https://x/ana.jpg")
        XCTAssertEqual(comments[0].atNames, [AtName(kind: .user, id: "dale", name: "Dale Brunner")])
        XCTAssertTrue(comments[0].canDelete, "on your post")
        XCTAssertFalse(comments[0].mine)
        XCTAssertTrue(comments[1].mine)
        XCTAssertFalse(comments.contains(where: \.posting))
    }

    func testASentCommentGoesUpPendingAndTheCheckSaysYes() async throws {
        let server = FakeServer()
        
        server.answers["moderate-post"] = .init(body: #"{"ok":true,"reason":""}"#)
        let dale = AtName(kind: .user, id: "dale", name: "Dale Brunner")
        let check = await api(server).sendComment(id: "c9", post: "p1", body: "Hi @Dale Brunner", atNames: [dale])
        XCTAssertEqual(check, .shown)
        let insert = try XCTUnwrap(server.requests.first { $0.url!.path.hasSuffix("event_comments") && $0.httpMethod == "POST" })
        let row = try XCTUnwrap(insert.httpBody.flatMap { try JSONSerialization.jsonObject(with: $0) as? [String: Any] })
        XCTAssertEqual(row["id"] as? String, "c9")
        XCTAssertEqual(row["event_id"] as? String, "p1")
        XCTAssertEqual(row["user_id"] as? String, "me")
        XCTAssertEqual(row["body"] as? String, "Hi @Dale Brunner")
        XCTAssertNil(row["status"], "the database makes it pending; the app can't say otherwise")
        XCTAssertEqual((row["at_names"] as? [[String: String]])?.first?["id"], "dale")
        let check2 = server.requests.last { $0.url!.path.hasSuffix("moderate-post") }
        XCTAssertEqual(check2.flatMap { $0.httpBody }.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: String] },
                       ["comment": "c9"])
        XCTAssertFalse(methods(server, "event_comments").contains("DELETE"))
    }

    func testATurnedDownCommentSaysWhy() async {
        let server = FakeServer()
        server.answers["moderate-post"] = .init(body: #"{"ok":false,"reason":"Please keep it kind."}"#)
        let check = await api(server).sendComment(id: "c9", post: "p1", body: "idiot", atNames: [])
        XCTAssertEqual(check, .declined("Please keep it kind."))
        XCTAssertFalse(methods(server, "event_comments").contains("DELETE"), "it stays turned down, counted in the day's 50")
        XCTAssertEqual(CommunityAPI.declineWords("  "), "This comment can't be posted as it is.")
    }

    func testTheDaysFiftyUsedTakesItBackDown() async {
        let server = FakeServer()
        server.answers["moderate-post"] = .init(status: 429, body: #"{"ok":false,"reason":"Not checked."}"#)
        let check = await api(server).sendComment(id: "c9", post: "p1", body: "Hi", atNames: [])
        XCTAssertEqual(check, .busy)
        XCTAssertEqual(methods(server, "event_comments"), ["POST", "DELETE"])
    }

    func testNoAnswerReadsTheCommentOnceBeforeTakingItBack() async {
        let server = FakeServer()
        server.answers["moderate-post"] = .init(status: 502, body: #"{"ok":false}"#)
        server.answers["event_comments"] = .init(body: #"[{"status":"shown"}]"#)
        let yes = await api(server).sendComment(id: "c9", post: "p1", body: "Hi", atNames: [])
        XCTAssertEqual(yes, .shown, "the lost answer was a yes")
        XCTAssertEqual(methods(server, "event_comments"), ["POST", "GET"])

        let still = FakeServer()
        still.answers["moderate-post"] = .init(status: 502, body: #"{"ok":false}"#)
        still.answers["event_comments"] = .init(body: #"[{"status":"pending"}]"#)
        let none = await api(still).sendComment(id: "c9", post: "p1", body: "Hi", atNames: [])
        XCTAssertEqual(none, .noAnswer)
        XCTAssertEqual(methods(still, "event_comments"), ["POST", "GET", "DELETE"], "taken back, so a resend can't post it twice")
    }

    func testAFailedInsertTakesBackWhateverWentUp() async {
        let server = FakeServer()
        server.answers["event_comments"] = .init(status: 500, body: "{}")
        let check = await api(server).sendComment(id: "c9", post: "p1", body: "Hi", atNames: [])
        XCTAssertEqual(check, .noAnswer)
        XCTAssertEqual(methods(server, "event_comments"), ["POST", "DELETE"])
        XCTAssertTrue(methods(server, "moderate-post").isEmpty)
    }

    func testThePillFollowsTheSheet() async {
        let server = FakeServer()
        server.answers["rpc/get_post_comments"] = .init(body: """
        [{"id":"c1","body":"Yes!","created_at":"\(posted)","author":{"id":"ana","name":"Ana Nguyen"},"can_delete":false}]
        """)
        server.answers["moderate-post"] = .init(body: #"{"ok":true}"#)
        let thread = CommentThread(post: post(comments: 4), api: api(server))
        XCTAssertEqual(thread.count, 4, "the feed's count until the sheet reads")
        await thread.load()
        XCTAssertEqual(thread.count, 1, "then the list, so pill and sheet agree")
        let me = TownPost.Person(id: "me", name: "Jesse")
        let refused = await thread.send("Count me in", names: [], me: me, photo: nil)
        XCTAssertNil(refused)
        XCTAssertEqual(thread.count, 2)
        XCTAssertEqual(thread.comments.last?.body, "Count me in")
        XCTAssertEqual(thread.comments.last?.posting, false)
        let deleted = await thread.delete(thread.comments[1])
        XCTAssertTrue(deleted)
        XCTAssertEqual(thread.count, 1)
    }

    /// A card laid out again, or a second card of the same post, finds the thread the first one left.
    func testEachPostKeepsOneThread() {
        let server = FakeServer()
        let first = CommentThread.of(post(), api: api(server))
        XCTAssertTrue(CommentThread.of(post(comments: 9), api: api(server)) === first)
        XCTAssertTrue(CommentThread.existing(post().id) === first)
    }

    // MARK: A fresh read's count (BP app break-it 29)

    private func post(_ id: String, comments: Int) -> TownPost {
        TownPost(id: id, poster: .init(id: "marlene", name: "Marlene Ostendorf"), words: "Sledding after school?",
                 posted: Date(), leavesAt: Date().addingTimeInterval(86_400), comments: comments)
    }

    private func story(_ id: String, comments: Int) -> TownNews {
        TownNews(id: id, place: "Minnesota Street Market", words: "Donate at the register.",
                 post: URL(string: "https://www.facebook.com/msm/posts/1")!, leavesAt: Date().addingTimeInterval(86_400),
                 title: "Annual Food Drive", comments: comments)
    }

    /// A Town feed whose read answers these posts.
    private func townFeed(_ posts: [TownPost]) -> TownFeed {
        TownFeed(read: { posts.map { TownFeedEntry(item: .post($0), leavesAt: .distantFuture) } })
    }

    private let twoComments = """
    [{"id":"c1","body":"Yes!","created_at":"2026-11-21T15:00:00+00:00","author":{"id":"ana","name":"Ana Nguyen"}},
     {"id":"c2","body":"In","created_at":"2026-11-21T15:00:00+00:00","author":{"id":"dale","name":"Dale Brunner"}}]
    """

    /// Its comments opened at 2 and closed, three more written since: a Town refresh's 5 is what the card's pill says,
    /// with no sheet opening. Your comment counts on top as it lands, and the sheet's next read is the list again.
    func testATownRefreshsCountReachesTheKeptThread() async {
        let server = FakeServer()
        server.answers["rpc/get_post_comments"] = .init(body: twoComments)
        server.answers["moderate-post"] = .init(body: #"{"ok":true}"#)
        let thread = CommentThread.of(post("p29", comments: 2), api: api(server))
        await thread.load()
        XCTAssertEqual(thread.count, 2)
        await townFeed([post("p29", comments: 5), post("p29-unopened", comments: 7)]).refresh()
        XCTAssertEqual(CommentThread.existing("p29")?.count, 5, "the refresh's count, not the list the sheet left")
        XCTAssertNil(CommentThread.existing("p29-unopened"), "a post never opened keeps no thread: its card says the read's 7")
        let refused = await thread.send("Count me in", names: [], me: .init(id: "me", name: "Jesse"), photo: nil)
        XCTAssertNil(refused)
        XCTAssertEqual(thread.count, 6, "yours lands on top of the read's count")
        await townFeed([post("p29", comments: 1)]).refresh()
        XCTAssertEqual(thread.count, 1, "a read that counts fewer (some deleted) is said too")
        let kept = TownFeed(read: { throw URLError(.notConnectedToInternet) },
                            kept: { [TownFeedEntry(item: .post(self.post("p29", comments: 9)), leavesAt: .distantFuture)] })
        await kept.refresh()
        XCTAssertEqual(kept.shown.map(\.id), ["p29"])
        XCTAssertEqual(thread.count, 1, "the list kept on the phone is older than the sheet: it hands nothing over")
        await thread.load()
        XCTAssertEqual(thread.count, 2, "the sheet read again: its list")
    }

    /// A sheet that opened and never read (no signal) still takes the next read's count.
    func testAFreshReadReachesAThreadTheSheetNeverRead() {
        let thread = CommentThread.of(post("p29-unread", comments: 2), api: api(FakeServer()))
        CommentThread.read(posts: [post("p29-unread", comments: 5)])
        XCTAssertEqual(thread.count, 5)
    }

    /// A News's pill follows a read the same way.
    func testAFreshReadsCountReachesANewsThread() async {
        let server = FakeServer()
        server.answers["rpc/get_post_comments"] = .init(body: twoComments)
        let thread = CommentThread.of(story("n29", comments: 2), api: api(server))
        await thread.load()
        let feed = TownFeed(read: { [TownFeedEntry(item: .news(self.story("n29", comments: 5)), leavesAt: .distantFuture)] })
        await feed.refresh()
        XCTAssertEqual(thread.count, 5)
    }

    /// The reads that go round the Town feed's: a #tag's posts, a Profile's posts and the bell's rows.
    func testAProfilesReadAndTheBellsReachTheKeptThread() async {
        let server = FakeServer()
        server.answers["rpc/get_post_comments"] = .init(body: twoComments)
        let thread = CommentThread.of(post("p29-profile", comments: 2), api: api(server))
        let story = CommentThread.of(story("n29-bell", comments: 2), api: api(server))
        await thread.load()
        await story.load()
        await PostsRead { [self] in [post("p29-profile", comments: 5)] }.load()
        XCTAssertEqual(thread.count, 5, "a #tag's read (BP app break-it 24)")
        await PostsRead(of: "marlene") { [self] in [post("p29-profile", comments: 4)] }.load()
        XCTAssertEqual(thread.count, 4, "a Profile's posts read")
        let news = self.story("n29-bell", comments: 3)
        let bell = Notices(read: { [] }, named: { [self] in
            [NamedNotice(post: post("p29-profile", comments: 6), how: .commented, at: Date()),
             NamedNotice(post: nil, news: news, how: .replied, at: Date())]
        }, keep: UserDefaults(suiteName: "CommentsTests.bell")!)
        await bell.refresh()
        XCTAssertEqual(thread.count, 6, "the bell says people commented: so does the post")
        XCTAssertEqual(story.count, 3)
    }

    /// Liked's read hands its News's counts over (BP app break-it 52); one that fails hands nothing, whatever list it kept.
    func testLikedsReadReachesANewsThreadAndAFailedOneDoesNot() async {
        let server = FakeServer()
        server.answers["rpc/get_post_comments"] = .init(body: twoComments)
        let thread = CommentThread.of(story("n52-liked", comments: 2), api: api(server))
        await thread.load()
        var answer: Result<[TownNews], Error> = .success([story("n52-liked", comments: 5)])
        let liked = YouModel(reads: { _, _ in ([], try answer.get()) })
        await liked.refresh()
        XCTAssertEqual(thread.count, 5)
        await thread.load()
        XCTAssertEqual(thread.count, 2, "the sheet read again: its list")
        answer = .failure(URLError(.notConnectedToInternet))
        await liked.refresh()
        XCTAssertEqual(liked.news.map(\.comments), [5], "the failed read keeps the old list")
        XCTAssertEqual(thread.count, 2, "and hands nothing over")
    }

    func testATurnedDownCommentLeavesTheListAndTheCount() async {
        let server = FakeServer()
        server.answers["moderate-post"] = .init(body: #"{"ok":false,"reason":"Please keep it kind."}"#)
        let thread = CommentThread(post: post(), api: api(server))
        await thread.load()
        let refused = await thread.send("idiot", names: [], me: .init(id: "me", name: "Jesse"), photo: nil)
        XCTAssertEqual(refused, CommentRefusal(words: "Not posted. Please keep it kind.", red: true))
        XCTAssertTrue(thread.comments.isEmpty)
        XCTAssertEqual(thread.count, 0)
    }

    func testAFailedDeleteComesBack() async {
        let server = FakeServer()
        server.answers["rpc/get_post_comments"] = .init(body: """
        [{"id":"c1","body":"Yes!","created_at":"\(posted)","author":{"id":"me","name":"Jesse"},"mine":true,"can_delete":true}]
        """)
        let thread = CommentThread(post: post(), api: api(server))
        await thread.load()
        server.failure = URLError(.notConnectedToInternet)
        let deleted = await thread.delete(thread.comments[0])
        XCTAssertFalse(deleted)
        XCTAssertEqual(thread.comments.map(\.id), ["c1"])
    }

    func testAReplyOffersTheThreadFirstNeverYou() async {
        let server = FakeServer()
        server.answers["rpc/get_post_comments"] = .init(body: """
        [{"id":"c1","body":"a","created_at":"\(posted)","author":{"id":"ana","name":"Ana Nguyen"}},
         {"id":"c2","body":"b","created_at":"\(posted)","author":{"id":"me","name":"Jesse"}},
         {"id":"c3","body":"c","created_at":"\(posted)","author":{"id":"dale","name":"Dale Brunner"}},
         {"id":"c4","body":"d","created_at":"\(posted)","author":{"id":"ana","name":"Ana Nguyen"}}]
        """)
        let thread = CommentThread(post: post(), api: api(server))
        await thread.load()
        XCTAssertEqual(thread.people(me: "me").map(\.name.name), ["Ana Nguyen", "Dale Brunner", "Marlene Ostendorf"])
        XCTAssertEqual(CommentCopy.placeholder(poster: "Marlene Ostendorf"), "Add a comment for Marlene")
        XCTAssertEqual(CommentCopy.placeholder(poster: nil), "Add a comment…")
    }

    /// A Place's post offers who wrote there, never the Place as a person (BP app break-it 26).
    func testAReplyOnAPlacesPostLeavesThePlaceOut() async {
        let server = FakeServer()
        server.answers["rpc/get_post_comments"] = .init(body: """
        [{"id":"c1","body":"a","created_at":"\(posted)","author":{"id":"ana","name":"Ana Nguyen"}}]
        """)
        var post = post()
        post.host = FollowRow(targetType: .place, targetId: "marlene", name: "Marlene's Diner", kind: nil, picture: nil,
                              pictureKind: nil)
        let thread = CommentThread(post: post, api: api(server))
        await thread.load()
        XCTAssertEqual(thread.people(me: "me").map(\.name.name), ["Ana Nguyen"])
    }

    /// A Place's post (`TownPost.host`) says the Place's whole name, never its first word ("Add a comment for Bad",
    /// BP app break-it 26); a neighbour's keeps the first name, and a post of a Place you run is your own.
    func testTheBoxNamesAPlaceWhole() {
        func box(_ name: String, place: Bool, runs: Bool = false, me: String? = "me") -> String {
            var post = TownPost(id: "p-\(name)", poster: .init(id: "who", name: name), words: "Open late tonight.",
                                posted: Date(), leavesAt: Date().addingTimeInterval(86_400))
            if place { post.host = FollowRow(targetType: .place, targetId: "who", name: name, kind: nil, picture: nil,
                                             pictureKind: nil) }
            post.runs = runs
            return CommentThread(post: post, api: api(FakeServer())).placeholder(me: me)
        }
        XCTAssertEqual(box("Bad Habit Brewing", place: true), "Add a comment for Bad Habit Brewing")
        XCTAssertEqual(box("The Local Blend", place: true), "Add a comment for The Local Blend")
        XCTAssertEqual(box("St. Joseph Meat Market", place: true), "Add a comment for St. Joseph Meat Market")
        XCTAssertEqual(box("Marlene Ostendorf", place: false), "Add a comment for Marlene")
        XCTAssertEqual(box("Bad Habit Brewing", place: true, runs: true), "Add a comment…", "your own Place's post")
        XCTAssertEqual(box("Marlene Ostendorf", place: false, me: "who"), "Add a comment…", "your own post")
        XCTAssertEqual(box("Marlene Ostendorf", place: false, me: nil), "Add a comment for Marlene")
        let news = CommentThread(news: news(), api: api(FakeServer()))
        XCTAssertEqual(news.placeholder(me: "me"), "Add a comment…", "a News has nobody who posted it")
    }

    func testTheFeedCarriesEachPostsCount() throws {
        let json = """
        [{"id":"p1","title":"Sledding?","created_at":"\(posted)","leaves_at":"2099-10-14T15:00:00+00:00",
          "kind":"post","poster":{"id":"u1","name":"Marlene","tagged":[],"comments":3}},
         {"id":"p2","title":"Hi","created_at":"\(posted)","leaves_at":"2099-10-14T15:00:00+00:00",
          "kind":"post","poster":{"id":"u1","name":"Marlene"}}]
        """
        let posts = try CommunityAPI.townFeedLines(from: Data(json.utf8)).compactMap { line -> TownPost? in
            if case .post(let post) = line { return post }
            return nil
        }
        XCTAssertEqual(posts.map(\.comments), [3, 0])
    }

    func testTheBellGroupsCommentsAndReplies() throws {
        let json = """
        [{"id":"p1","title":"Sledding?","created_at":"\(posted)","leaves_at":"2099-10-14T15:00:00+00:00","kind":"post",
          "poster":{"id":"me","name":"Jesse"},"how":"commented","who":{"id":"dale","name":"Dale Brunner","photo":null},
          "others":2,"at":"2026-11-21T16:00:00+00:00"},
         {"id":"p2","title":"Pint night","created_at":"\(posted)","leaves_at":"2099-10-14T15:00:00+00:00","kind":"post",
          "poster":{"id":"sam","name":"Sam Rivera"},"how":"replied","who":{"id":"ana","name":"Ana Nguyen"},
          "others":0,"at":"2026-11-21T15:30:00+00:00"},
         {"id":"p3","title":"x","created_at":"\(posted)","leaves_at":"2099-10-14T15:00:00+00:00","kind":"post",
          "poster":{"id":"sam","name":"Sam Rivera"},"how":"commented","who":null,"others":0,"at":"2026-11-21T15:30:00+00:00"}]
        """
        let rows = try CommunityAPI.commentNoticeRows(from: Data(json.utf8))
        XCTAssertEqual(rows.map(\.post?.id), ["p1", "p2"], "one with no writer is left out")
        XCTAssertEqual(rows.map(\.name), ["Dale Brunner", "Ana Nguyen"])
        XCTAssertEqual(rows.map(\.othersLabel), ["2 others", nil])
        XCTAssertEqual(rows.map(\.words), ["commented on your post.", "replied to you."])
        XCTAssertTrue(rows.allSatisfy(\.opensComments))
        XCTAssertEqual(NamedNotice(post: rows[0].post, how: .commented, others: 1).othersLabel, "1 other")

        var newer = rows[0]
        newer.at = rows[0].when.addingTimeInterval(60)
        XCTAssertNotEqual(newer.id, rows[0].id, "a new comment lights the dot again")
        XCTAssertEqual(BellRow.merged([], [], named: rows).first?.id, rows[0].id, "newest first, by the comment's time")
    }

    // MARK: Comments on News (BP app news 03)

    private func news(comments: Int = 0) -> TownNews {
        TownNews(id: "n1", place: "Minnesota Street Market", words: "Donate at the register.",
                 post: URL(string: "https://www.facebook.com/msm/posts/1")!, leavesAt: Date().addingTimeInterval(86_400),
                 title: "Annual Food Drive", comments: comments)
    }

    /// A News's comment goes up by its news_id, its pill starts at the feed's count, and a reply offers its writers
    /// alone: a News has nobody who posted it, so the box says "Add a comment…".
    func testANewsCommentGoesUpByItsNewsID() async throws {
        let server = FakeServer()
        server.answers["rpc/get_post_comments"] = .init(body: """
        [{"id":"c1","body":"Dropping off cans","created_at":"\(posted)","author":{"id":"ana","name":"Ana Nguyen"}}]
        """)
        server.answers["moderate-post"] = .init(body: #"{"ok":true,"reason":""}"#)
        let thread = CommentThread(news: news(comments: 5), api: api(server))
        XCTAssertNil(thread.poster)
        XCTAssertEqual(thread.count, 5, "the feed's count until the sheet reads")
        await thread.load()
        XCTAssertEqual(thread.people(me: "me").map(\.name.name), ["Ana Nguyen"], "its writers, no poster")
        let refused = await thread.send("Thanks!", names: [], me: .init(id: "me", name: "Jesse"), photo: nil)
        XCTAssertNil(refused)
        XCTAssertEqual(thread.count, 2)
        let insert = try XCTUnwrap(server.requests.first { $0.url!.path.hasSuffix("event_comments") && $0.httpMethod == "POST" })
        let row = try XCTUnwrap(insert.httpBody.flatMap { try JSONSerialization.jsonObject(with: $0) as? [String: Any] })
        XCTAssertEqual(row["news_id"] as? String, "n1")
        XCTAssertNil(row["event_id"], "a comment is on a post or a News, never both")
        XCTAssertTrue(CommentThread.of(news(), api: api(server)) === CommentThread.of(news(comments: 9), api: api(server)))
    }

    /// The feed's News row carries its count; an @ of you on a News is a bell row that opens that News.
    func testANewsReplyOnTheBellOpensTheNews() throws {
        let feed = """
        [{"id":"n1","title":"Annual Food Drive","created_at":"\(posted)","leaves_at":"2099-10-14T15:00:00+00:00","kind":"news",
          "source_url":"https://www.facebook.com/msm/posts/1","source_name":"Minnesota Street Market","poster":{"comments":4}}]
        """
        guard case .news(let item)? = try CommunityAPI.townFeedLines(from: Data(feed.utf8)).first else { return XCTFail() }
        XCTAssertEqual(item.comments, 4)
        let bell = """
        [{"id":"n1","title":"Annual Food Drive","image_url":"https://x/food.webp","created_at":"\(posted)",
          "leaves_at":"2099-10-14T15:00:00+00:00","kind":"news","poster":{"comments":2},"how":"replied",
          "who":{"id":"ana","name":"Ana Nguyen"},"others":0,"at":"2026-11-21T16:00:00+00:00",
          "source_name":"Minnesota Street Market","source_url":"https://www.facebook.com/msm/posts/1","description":"Donate."}]
        """
        let rows = try CommunityAPI.commentNoticeRows(from: Data(bell.utf8))
        XCTAssertEqual(rows.count, 1)
        XCTAssertNil(rows[0].post)
        XCTAssertEqual(rows[0].news?.id, "n1")
        XCTAssertEqual(rows[0].words, "replied to you.")
        XCTAssertEqual(rows[0].name, "Ana Nguyen")
        XCTAssertEqual(rows[0].thumbnail?.absoluteString, "https://x/food.webp")
        XCTAssertTrue(rows[0].opensComments)
    }
}
