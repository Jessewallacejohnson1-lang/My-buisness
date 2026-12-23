//
//  ChatBookTests.swift
//  BlockPartyTests — chat's model (BP app five-tabs 05): what a list row says, how the server's messages and what's
//  on its way merge, a send and a failed send, the first message to someone, the answers, the typing dots and
//  the dot, and a Going chat's row, join and updates. What the server allows is `supabase/tests/chat_with_friends.test.mjs` and `going_chat.test.mjs`.
//

import XCTest
@testable import BlockParty

@MainActor
final class ChatBookTests: XCTestCase {
    private let server = FakeServer()
    private lazy var supabase = Supabase(auth: FakeTokenProvider(userId: "me"), send: server.send)
    private lazy var api = ChatAPI(supabase)
    private let now = Date(timeIntervalSince1970: 1_793_750_400)  // 2026-11-03, about noon in the Town

    private func chatJSON(id: String = "c1", kind: String = "direct", name: String? = nil, last: String = "hi",
                          lastKind: String = "text", mine: Bool = false, sender: String = "Sam Rivera",
                          unread: Bool = false, request: Bool = false, waiting: Bool = false) -> String {
        """
        {"chat_id":"\(id)","kind":"\(kind)","name":\(name.map { "\"\($0)\"" } ?? "null"),
         "others":[{"user_id":"sam","display_name":"Sam Rivera","avatar_url":null,"since":null,"relation":"friends",
                    "mutual_friends":0,"friends_since":"2024-03-01T12:00:00+00:00"},
                   {"user_id":"kim","display_name":"Kim Thao","avatar_url":null,"since":null,"relation":"friends",
                    "mutual_friends":0,"friends_since":null}],
         "last_kind":"\(lastKind)","last_body":"\(last)","last_mine":\(mine),"last_sender":"\(sender)",
         "last_at":"2026-11-03T17:00:00+00:00","unread":\(unread),"request":\(request),"waiting":\(waiting)}
        """
    }

    private func chats(_ rows: String...) throws -> [Chat] {
        try Supabase.decode(Data("[\(rows.joined(separator: ","))]".utf8))
    }

    private func message(_ id: String, _ words: String = "hi", from: String = "sam", at seconds: TimeInterval = 0,
                         state: ChatMessage.State = .sent) -> ChatMessage {
        ChatMessage(id: id, serverID: state == .sent ? "s-\(id)" : nil, senderID: from, content: .text(words),
                    at: now.addingTimeInterval(seconds), state: state)
    }

    // MARK: What a row says

    func testARowsTitleAndLine() throws {
        let direct = try chats(chatJSON(last: "See you Saturday!"))[0]
        XCTAssertEqual(direct.title, "Sam Rivera")
        XCTAssertEqual(ChatWords.preview(direct), "See you Saturday!")
        XCTAssertEqual(direct.others[0].friendsSince, "2024-03-01T12:00:00+00:00")

        let named = try chats(chatJSON(kind: "group", name: "Trivia crew", last: "in"))[0]
        XCTAssertEqual(named.title, "Trivia crew")
        XCTAssertEqual(ChatWords.preview(named), "Sam: in", "a group says who")
        let unnamed = try chats(chatJSON(kind: "group"))[0]
        XCTAssertEqual(unnamed.title, "Sam, Kim")

        XCTAssertEqual(ChatWords.preview(try chats(chatJSON(mine: true))[0]), "You: hi")
        XCTAssertEqual(ChatWords.preview(try chats(chatJSON(lastKind: "photo"))[0]), "Sent a photo")
        XCTAssertEqual(ChatWords.preview(try chats(chatJSON(lastKind: "event"))[0]), "Sent an Event")
    }

    func testAStampSaysTheDayInCapitals() {
        let clock = Town.clock(now).uppercased()
        XCTAssertEqual(ChatWords.stamp(now, now: now), "TODAY \(clock)")
        XCTAssertEqual(ChatWords.stamp(now.addingTimeInterval(-24 * 3600), now: now), "YESTERDAY \(clock)")
        XCTAssertEqual(ChatWords.stamp(now.addingTimeInterval(-2 * 24 * 3600), now: now), "SUNDAY \(clock)")
    }

    // MARK: The look (messages 02)

    func testYourBubblesColourGoesByItsHeightOnTheScreen() {
        XCTAssertEqual(Hue.chatMineHex(y: 0), 0x9935D4, "above the first stop: the top's violet")
        XCTAssertEqual(Hue.chatMineHex(y: 338), 0x843AE5)
        XCTAssertEqual(Hue.chatMineHex(y: 462), 0x783DEF, "halfway between two stops, halfway between their colours")
        XCTAssertEqual(Hue.chatMineHex(y: 790), 0x5554FA)
        XCTAssertEqual(Hue.chatMineHex(y: 2000), 0x5057FA, "below the screen: the bottom's blue")
    }

    func testTheChatFollowsADragLeftThenSlows() {
        XCTAssertEqual(ChatLook.timesShift(-10), 0, "a finger moving right moves nothing")
        XCTAssertEqual(ChatLook.timesShift(40), 40)
        XCTAssertEqual(ChatLook.timesShift(64), 64)
        XCTAssertEqual(ChatLook.timesShift(164), 82, accuracy: 0.001)
    }

    private func event(_ id: String, day: String, time: String? = "6 PM", cancelled: Bool = false) -> DailyEvent {
        var item = FeedCardItem(UpcomingEvent(id: id, title: id, eventDate: day, startTime: time, location: nil,
                                              goingCount: 0, createdAt: ""))
        item.cancelled = cancelled
        return YouCalendar.event(from: item)!
    }

    func testThePlusListsYourGoingAndYourHeartsSoonestFirstElseTheTowns() {
        let going = [event("market", day: "2026-11-20"), event("off", day: "2026-11-04", cancelled: true)]
        let liked = [event("music", day: "2026-11-05"), event("market", day: "2026-11-20"), event("over", day: "2026-11-01")]
        let town = (1...12).map { event("t\($0)", day: "2026-12-\(String(format: "%02d", 13 - $0))").item }
        XCTAssertEqual(ChatLook.eventsToSend(going: going, liked: liked, town: town, now: now).map(\.id), ["music", "market"],
                       "each once, soonest first, never one that's over or called off")
        XCTAssertEqual(ChatLook.eventsToSend(going: [], liked: [], town: town, now: now).map(\.id),
                       (3...12).reversed().map { "t\($0)" }, "with none of yours: the Town's next ten")
    }

    func testAStampGoesBeforeTheFirstAndAfterAGap() {
        XCTAssertTrue(ChatWords.needsStamp(message("a"), after: nil))
        XCTAssertFalse(ChatWords.needsStamp(message("b", at: 14 * 60), after: message("a")))
        XCTAssertTrue(ChatWords.needsStamp(message("b", at: 15 * 60), after: message("a")))
    }

    // MARK: Going chats

    private let cardJSON = #"{"id":"e1","title":"Holiday Market","event_date":"2026-12-05","going_count":24,"created_at":"2026-11-03T17:00:00+00:00"}"#

    private func goingJSON(id: String = "g1", card: String? = nil, last: String = "Vendors by 8:30", mine: Bool = false,
                           sender: String = "Sam Lee", host: Bool = false, isHost: Bool = false, unread: Bool = false,
                           lights: Bool = false) -> String {
        """
        {"chat_id":"\(id)","kind":"going","name":null,"others":[],"last_kind":"text","last_body":"\(last)","last_mine":\(mine),
         "last_sender":"\(sender)","last_at":"2026-11-03T17:00:00+00:00","unread":\(unread),"request":false,"waiting":false,
         "event":\(card ?? cardJSON),"last_host":\(host),"is_host":\(isHost),"lights":\(lights)}
        """
    }

    func testAGoingChatsRowIsItsEvent() throws {
        let row = try chats(goingJSON(host: true))[0]
        XCTAssertEqual(row.kind, .going)
        XCTAssertEqual(row.title, "Holiday Market")
        XCTAssertEqual(row.card?.id, "e1")
        XCTAssertEqual(ChatWords.preview(row), "Host: Vendors by 8:30")
        XCTAssertEqual(ChatWords.preview(try chats(goingJSON(last: "See you", sender: "Maya Ruiz"))[0]), "Maya: See you")
        XCTAssertEqual(ChatWords.preview(try chats(goingJSON(last: "See you", mine: true, host: true))[0]), "You: See you")
    }

    func testOneOddCardLeavesOutOnlyItsRow() async throws {
        server.answers["rpc/get_chats"] = .init(body: "[\(goingJSON(id: "odd", card: #"{"nope":1}"#)),\(chatJSON(id: "d"))]")
        let book = ChatBook(supabase: supabase)
        await book.refresh()
        XCTAssertEqual(book.chats?.count, 2)
        XCTAssertFalse(book.failed)
        XCTAssertEqual(book.messages.map(\.id), ["d"])
    }

    func testAKindOfChatThisBuildDoesntKnowLeavesOutOnlyItsRow() async throws {
        server.answers["rpc/get_chats"] = .init(body: "[\(chatJSON(id: "new", kind: "neighborhood")),\(chatJSON(id: "d"))]")
        let book = ChatBook(supabase: supabase)
        await book.refresh()
        XCTAssertEqual(book.chats?.map(\.id), ["d"])
        XCTAssertFalse(book.failed)
    }

    func testSettlingAReportGoesThroughItsEdgeFunction() async throws {
        server.answers["settle-chat-report"] = .init(body: #"{"ok":true}"#)
        try await api.resolve(report: "r1", hide: true)
        XCTAssertEqual(server.requests.last?.url?.path, "/functions/v1/settle-chat-report")
        let body = try XCTUnwrap(server.lastBody as? [String: Any])
        XCTAssertEqual(body["report"] as? String, "r1")
        XCTAssertEqual(body["hide"] as? Bool, true)
    }

    func testOnlyAnUpdateLightsTheDotAndReadingClearsIt() async throws {
        server.answers["rpc/get_chats"] = .init(body: "[\(goingJSON(unread: true, lights: false))]")
        let book = ChatBook(supabase: supabase)
        await book.refresh()
        XCTAssertFalse(book.unread, "chatter bolds its row and lights nothing")
        XCTAssertEqual(book.chat(forEvent: "e1")?.id, "g1")

        server.answers["rpc/get_chats"] = .init(body: "[\(goingJSON(unread: true, lights: true))]")
        await book.refresh()
        XCTAssertTrue(book.unread)
        book.markedRead("g1")
        XCTAssertFalse(book.unread)
        XCTAssertEqual(book.chats?.first?.unread, false)
    }

    func testAHostsWordsComeBackAsUpdatesWithWhoWroteThem() throws {
        let rows = try ChatAPI.messages(from: Data(#"""
        [{"id":"s1","client_id":"c1","sender_id":"SAM","kind":"text","body":"Moved inside","photo_path":null,"photo_w":null,"photo_h":null,
          "card":null,"created_at":"2026-11-03T17:00:00+00:00","host":true,
          "sender":{"user_id":"sam","display_name":"Sam Lee","avatar_url":null,"since":null,"relation":"none","mutual_friends":0,"friends_since":null}},
         {"id":"s2","client_id":"c2","sender_id":"ANA","kind":"text","body":"ok","photo_path":null,"photo_w":null,"photo_h":null,
          "card":null,"created_at":"2026-11-03T17:01:00+00:00","host":false,"sender":null}]
        """#.utf8))
        XCTAssertEqual(rows[0].host, true)
        XCTAssertEqual(rows[0].sender?.displayName, "Sam Lee")
        XCTAssertEqual(rows[1].host, false)
        XCTAssertNil(rows[1].sender, "a banned sender goes unnamed")
    }

    /// Backlog 73: a post comes in the card column as the Town feed sends it; one its reader can't see comes as null.
    func testAPostReadsAsThePostAndAGoneOneAsNothing() throws {
        let rows = try ChatAPI.messages(from: Data(#"""
        [{"id":"s1","client_id":"c1","sender_id":"ANA","kind":"post","body":null,"photo_path":null,"photo_w":null,"photo_h":null,
          "card":{"id":"p7","title":"Farmers market is packed today","location":null,"image_url":"https://example.com/p.jpg",
                  "created_at":"2026-12-18T15:00:00+00:00","leaves_at":"2026-12-25T15:00:00+00:00","heart_count":2,
                  "hearted":false,"kind":"post",
                  "poster":{"id":"ana","name":"Ana Lee","photo":null,"tagged":[],"aspect":1.5,"friends_only":false}},
          "created_at":"2026-12-18T17:00:00+00:00","host":false,"sender":null},
         {"id":"s2","client_id":"c2","sender_id":"ANA","kind":"post","body":null,"photo_path":null,"photo_w":null,"photo_h":null,
          "card":null,"created_at":"2026-12-18T17:01:00+00:00","host":false,"sender":null}]
        """#.utf8))
        XCTAssertEqual(rows.count, 2, "a gone post keeps its message")
        guard case .post(let post?) = rows[0].content else { return XCTFail("a post, read whole") }
        XCTAssertEqual(post.id, "p7")
        XCTAssertEqual(post.poster.name, "Ana Lee")
        XCTAssertEqual(post.words, "Farmers market is packed today")
        XCTAssertEqual(post.photoAspect, 1.5)
        XCTAssertTrue(rows[0].isCard)
        XCTAssertEqual(rows[0].quote.kind, "post")
        guard case .post(nil) = rows[1].content else { return XCTFail("isn't available") }
        XCTAssertEqual(ChatWords.quoted(ChatQuote(kind: "post", body: nil)), "Post")
    }

    func testAGoingChatJoinsBeforeItReadsAndOpensNoTypingChannel() async throws {
        server.answers["rpc/join_going_chat"] = .init(body: #""g9""#)
        server.answers["rpc/get_chat_messages"] = .init(body: "[]")
        let thread = ChatThread(api: api, me: "me", chat: nil, going: "e1")
        XCTAssertTrue(thread.isRoom)
        XCTAssertFalse(thread.loaded, "loading until it's joined, never an empty chat you can't write to")
        await thread.read()
        XCTAssertEqual(thread.chatID, "g9")
        XCTAssertTrue(thread.loaded)
        XCTAssertFalse(thread.gone)
    }

    func testARefusedJoinIsBelievedOnlyAfterTheRetriesAndThePageGoes() async throws {
        server.answers["rpc/join_going_chat"] = .init(status: 403, body: #"{"message":"chat_not_going"}"#)
        let thread = ChatThread(api: api, me: "me", chat: nil, going: "e1")
        thread.joinWaits = [.zero, .zero]
        await thread.read()
        XCTAssertTrue(thread.gone)
        XCTAssertEqual(thread.chatID, nil)
        XCTAssertEqual(server.requests.filter { $0.url?.path.contains("join_going_chat") == true }.count,
                       3)
    }

    func testAHostsSendIsAnUpdateAtOnceAndARefusalSendsThePageAway() async throws {
        server.answers["rpc/send_chat_message"] = .init(status: 403, body: #"{"message":"chat_not_going"}"#)
        let thread = ChatThread(api: api, me: "me", chat: "g1", going: nil, isHost: true)
        let why = await thread.send("Doors at 9")
        XCTAssertEqual(thread.messages.first?.host, true)
        XCTAssertTrue(thread.gone)
        XCTAssertEqual(why, "You're not in this chat anymore.")
    }

    // MARK: Group chats

    private func clubJSON(last: String = "Ice isn't safe yet", mine: Bool = false, sender: String = "Ben Ortiz",
                          unread: Bool = false, lights: Bool = false) -> String {
        """
        {"chat_id":"k1","kind":"club","name":"Rod and Gun Club","others":[],"last_kind":"text","last_body":"\(last)",
         "last_mine":\(mine),"last_sender":"\(sender)","last_at":"2026-11-03T17:00:00+00:00","unread":\(unread),
         "request":false,"waiting":false,"event":null,"last_host":false,"is_host":false,"lights":\(lights),"club_id":"g7"}
        """
    }

    func testAGroupChatsRowIsItsGroupAndSaysWhoWrote() throws {
        let row = try chats(clubJSON())[0]
        XCTAssertEqual(row.kind, .club)
        XCTAssertEqual(row.title, "Rod and Gun Club")
        XCTAssertEqual(row.clubId, "g7")
        XCTAssertEqual(ChatWords.preview(row), "Ben: Ice isn't safe yet")
        XCTAssertEqual(ChatWords.preview(try chats(clubJSON(last: "Thanks", mine: true))[0]), "You: Thanks")
    }

    func testAGroupChatIsFoundByItsGroupAndItsWordsLightTheDot() async throws {
        server.answers["rpc/get_chats"] = .init(body: "[\(clubJSON(unread: true, lights: true))]")
        let book = ChatBook(supabase: supabase)
        await book.refresh()
        XCTAssertEqual(book.chat(forGroup: "g7")?.id, "k1")
        XCTAssertNil(book.chat(forGroup: "other"))
        XCTAssertTrue(book.unread, "a Group has no host, so every message lights it")
        book.markedRead("k1")
        XCTAssertFalse(book.unread)
    }

    func testAGroupChatJoinsBeforeItReadsAndOpensNoTypingChannel() async throws {
        server.answers["rpc/join_group_chat"] = .init(body: #""k9""#)
        server.answers["rpc/get_chat_messages"] = .init(body: "[]")
        let thread = ChatThread(api: api, me: "me", chat: nil, club: "g7")
        XCTAssertTrue(thread.isRoom)
        XCTAssertFalse(thread.loaded, "\"Say hi\" never flashes over old messages")
        await thread.read()
        XCTAssertEqual(thread.chatID, "k9")
        XCTAssertTrue(thread.loaded)
        XCTAssertFalse(server.requests.contains { $0.url?.path.contains("chat_reads") == true }, "no Seen")
    }

    func testAGroupChatOpenedFromTheListStillJoinsSoItUndoesYourLeave() async throws {
        server.answers["rpc/join_group_chat"] = .init(body: #""k1""#)
        server.answers["rpc/get_chat_messages"] = .init(body: "[]")
        let thread = ChatThread(api: api, me: "me", chat: "k1", club: "g7")
        await thread.read()
        XCTAssertEqual(server.requests.filter { $0.url?.path.contains("join_group_chat") == true }.count, 1)
    }

    func testARefusedGroupChatJoinIsBelievedOnlyAfterTheRetriesAndThePageGoes() async throws {
        server.answers["rpc/join_group_chat"] = .init(status: 403, body: #"{"message":"chat_not_going"}"#)
        let thread = ChatThread(api: api, me: "me", chat: nil, club: "g7")
        thread.joinWaits = [.zero, .zero]
        await thread.read()
        XCTAssertTrue(thread.gone)
        XCTAssertEqual(server.requests.filter { $0.url?.path.contains("join_group_chat") == true }.count,
                       3)
    }

    func testAnEventGoesToYourGroupsWithNoChatYetOnlyWhenYouMayBeInOne() async throws {
        server.answers["rpc/get_chats"] = .init(body: "[\(clubJSON())]")
        let book = ChatBook(supabase: supabase)
        await book.refresh()
        let rodAndGun = TownGroup(id: "g7", name: "Rod and Gun Club"), lions = TownGroup(id: "g8", name: "Lions Club")
        server.answers["rpc/get_group_chat"] = .init(body: #"[{"state":"birthday","is_host":false}]"#)
        let noBirthday = await book.groupsToSend([rodAndGun, lions])
        XCTAssertEqual(noBirthday, [])
        server.answers["rpc/get_group_chat"] = .init(body: #"[{"state":"none","is_host":false}]"#)
        let underEighteen = await book.groupsToSend([lions])
        XCTAssertEqual(underEighteen, [])
        var before = server.requests.count
        let all = await book.groupsToSend([rodAndGun])
        XCTAssertEqual(all, [])
        XCTAssertEqual(server.requests.count, before, "nothing to ask about")
        server.answers["rpc/get_group_chat"] = .init(body: #"[{"state":"open","is_host":false}]"#)
        let offered = await book.groupsToSend([rodAndGun, lions])
        XCTAssertEqual(offered.map(\.id), ["g8"], "a Group whose chat is on the list goes as that chat")
        XCTAssertEqual(server.lastBody as? [String: String], ["p_club": "g8"])
        before = server.requests.count
        let again = await book.groupsToSend([lions])
        XCTAssertEqual(again.map(\.id), ["g8"])
        XCTAssertEqual(server.requests.count, before, "a yes is kept, so the next Send to opens at once")
        book.accountChanged()
        server.answers["rpc/get_group_chat"] = .init(body: #"[{"state":"none","is_host":false}]"#)
        let nextAccount = await book.groupsToSend([lions])
        XCTAssertEqual(nextAccount, [], "another account asks again")
    }

    func testAskingAboutAGroupChatReadsItsOwnFunction() async throws {
        server.answers["rpc/get_group_chat"] = .init(body: #"[{"state":"birthday","is_host":false}]"#)
        let access = try await api.groupAccess("g7")
        XCTAssertEqual(access, ChatAccess(state: .ask, isHost: false))
    }

    func testALimitInAGoingChatSaysSoInMinutes() {
        XCTAssertEqual(ChatWords.refused(SupabaseError(message: "chat_slow_down", status: 403)),
                       "You're sending a lot. Try again in a few minutes.")
    }

    func testABlockFromAPressTakesTheirWordsAtOnce() async throws {
        let thread = ChatThread(api: api, me: "me", chat: "g1")
        server.answers["rpc/send_chat_message"] = .init(status: 500, body: "{}")
        await thread.send("mine")
        thread.dropMessages(from: "ME")
        XCTAssertTrue(thread.messages.isEmpty)
    }

    // MARK: The list

    func testARequestLightsNoDotAndLeavesTheChats() async throws {
        server.answers["rpc/get_chats"] = .init(body: "[\(chatJSON(id: "a", unread: true)),\(chatJSON(id: "b", request: true))]")
        let book = ChatBook(supabase: supabase)
        XCTAssertNil(book.chats, "not read yet: loading, never empty")
        await book.refresh()
        XCTAssertEqual(book.messages.map(\.id), ["a"])
        XCTAssertEqual(book.requests.map(\.id), ["b"])
        XCTAssertTrue(book.unread)
        book.markedRead("a")
        XCTAssertFalse(book.unread, "read on screen: the dot goes at once")

        server.answers["rpc/get_chats"] = .init(body: "[\(chatJSON(id: "b", unread: false, request: true))]")
        await book.refresh()
        XCTAssertFalse(book.unread)
    }

    func testAFailedReadKeepsTheListAndSaysSo() async throws {
        server.answers["rpc/get_chats"] = .init(body: "[\(chatJSON())]")
        let book = ChatBook(supabase: supabase)
        await book.refresh()
        server.failure = URLError(.notConnectedToInternet)
        await book.refresh()
        XCTAssertEqual(book.chats?.count, 1)
        XCTAssertTrue(book.failed)
    }

    func testAnotherAccountKeepsNoChat() async throws {
        server.answers["rpc/get_chats"] = .init(body: "[\(chatJSON(unread: true))]")
        let book = ChatBook(supabase: supabase)
        await book.refresh()
        book.accountChanged()
        XCTAssertNil(book.chats)
        XCTAssertFalse(book.unread)
    }

    func testFindsTheChatWithAPerson() async throws {
        server.answers["rpc/get_chats"] = .init(body: "[\(chatJSON(id: "g", kind: "group")),\(chatJSON(id: "d"))]")
        let book = ChatBook(supabase: supabase)
        await book.refresh()
        let sam = try XCTUnwrap(book.chats?.last?.others.first)
        XCTAssertEqual(book.chat(with: sam)?.id, "d", "the direct one, never a group they're in")
    }

    /// The client's mode says so: samples and offline show no chats and read nothing.
    func testSamplesAndOfflineReadNothing() async {
        for mode: Supabase.Mode in [.samples(refuse: false), .offline(back: .distantFuture, fault: false, kept: true)] {
            var client = supabase
            client.mode = mode
            let book = ChatBook(supabase: client)
            await book.refresh()
            XCTAssertEqual(book.chats, [])
        }
        XCTAssertTrue(server.requests.isEmpty)
    }

    // MARK: Merging

    func testTheServersCopyWinsAndWhatsOnItsWayStays() {
        let sending = message("new", "on its way", from: "me", at: 30, state: .sending)
        let failed = message("bad", "didn't go", from: "me", at: 20, state: .failed)
        let merged = ChatThread.merged([message("a", "old copy"), failed, sending],
                                       [message("a", "server copy", at: 0), message("b", at: 10)])
        XCTAssertEqual(merged.map(\.id), ["a", "b", "bad", "new"])
        XCTAssertEqual(merged[0].content, .text("server copy"))
    }

    func testASentMessageTheServerNoLongerGivesGoes() {
        // Hidden by the admin, or from someone just blocked: inside the page's range and not in it.
        let merged = ChatThread.merged([message("a"), message("hidden", at: 5), message("b", at: 10)],
                                       [message("a"), message("b", at: 10)])
        XCTAssertEqual(merged.map(\.id), ["a", "b"])
    }

    func testAPageJoinsOlderMessagesAndKeepsOneSentWhileItWasOut() {
        let older = ChatThread.merged([message("c", at: 100)], [message("a", at: 0), message("b", at: 10)])
        XCTAssertEqual(older.map(\.id), ["a", "b", "c"])
        let raced = ChatThread.merged([message("a"), message("just-sent", from: "me", at: 60)], [message("a")])
        XCTAssertEqual(raced.map(\.id), ["a", "just-sent"], "sent while the read was out")
    }

    /// `get_chat_messages`' answer for the messages numbered so, a second apart, newest first as the server sends them.
    private func said(_ numbers: ClosedRange<Int>, then newer: [String] = []) -> FakeServer.Answer {
        .init(body: "[\((newer + numbers.reversed().map { row($0) }).joined(separator: ","))]")
    }

    /// The server's row for message `n`, said `n` seconds in; `client`: the phone's id for it, when it's yours.
    private func row(_ n: Int, client: String? = nil) -> String {
        #"{"id":"s\#(n)","client_id":"\#(client ?? "m\(n)")","sender_id":"\#(client == nil ? "sam" : "me")","kind":"text","#
            + #""body":"\#(n)","photo_path":null,"photo_w":null,"photo_h":null,"card":null,"created_at":"\#(stamp(n))"}"#
    }

    private func stamp(_ n: Int) -> String { DateHelpers.timestampString(now.addingTimeInterval(TimeInterval(n))) }

    private func ids(_ numbers: ClosedRange<Int>) -> [String] { numbers.map { "m\($0)" } }

    func testMoreSaidWhileAwayThanAPageHoldsLeavesNoHole() async throws {
        let thread = ChatThread(api: api, me: "me", chat: "c1")
        server.answers["rpc/get_chat_messages"] = said(1...3)
        await thread.read()
        XCTAssertEqual(thread.messages.map(\.id), ids(1...3))
        XCTAssertFalse(thread.hasOlder)
        await thread.send("didn't go")  // the fake server gives no row back: it stays, failed
        // Away, 45 more are said. Back, the read brings the newest 40, which stop short of what was on screen.
        server.answers["rpc/get_chat_messages"] = said(9...48)
        await thread.read()
        XCTAssertEqual(thread.messages.filter { $0.state == .sent }.map(\.id), ids(9...48), "nothing sits under a hole")
        XCTAssertEqual(thread.messages.last?.state, .failed, "what hasn't gone stays")
        XCTAssertTrue(thread.hasOlder, "the rest reads on the way up")
        // Scrolling up reads on from the oldest on screen.
        server.answers["rpc/get_chat_messages"] = said(1...8)
        await thread.readOlder()
        let asked = try XCTUnwrap(server.lastBody as? [String: Any])
        XCTAssertEqual(asked["p_before"] as? String, stamp(10), "a second past the oldest: the server reads before whole seconds")
        XCTAssertEqual(thread.messages.filter { $0.state == .sent }.map(\.id), ids(1...48), "every one, in order")
        XCTAssertFalse(thread.hasOlder)
    }

    func testYourOwnMessageSentAsYouComeBackStillLeavesNoHole() async throws {
        let thread = ChatThread(api: api, me: "me", chat: "c1")
        server.answers["rpc/get_chat_messages"] = said(1...3)
        await thread.read()
        // Away, 44 more are said. Back, yours goes before the read returns: it's the newest on screen, and in the page.
        server.answers["rpc/send_chat_message"] = .init(body: #"[{"chat_id":"c1","id":"s48","created_at":"\#(stamp(48))"}]"#)
        await thread.send("on my way")
        let mine = try XCTUnwrap(thread.messages.last?.id)
        server.answers["rpc/get_chat_messages"] = said(9...47, then: [row(48, client: mine)])
        await thread.read()
        XCTAssertEqual(thread.messages.map(\.id), ids(9...47) + [mine], "1 to 3 would sit under a hole")
        XCTAssertTrue(thread.hasOlder)
    }

    func testAnEmptyChatThatFillsWhileAwayReadsOnUp() async throws {
        let thread = ChatThread(api: api, me: "me", chat: "c1")
        await thread.read()
        XCTAssertTrue(thread.loaded)
        XCTAssertFalse(thread.hasOlder, "nothing said yet")
        server.answers["rpc/get_chat_messages"] = said(6...45)
        await thread.read()
        XCTAssertTrue(thread.hasOlder, "5 more wait above the page")
    }

    func testAMessageGoneFromThePageIsNoHole() async throws {
        // The newest 40 of a long chat, never scrolled up. One is hidden: the page reaches a message further back.
        let thread = ChatThread(api: api, me: "me", chat: "c1")
        server.answers["rpc/get_chat_messages"] = said(61...100)
        await thread.read()
        let page = try ChatAPI.messages(from: Data(said(60...79, then: (81...100).reversed().map { row($0) }).body.utf8))
        XCTAssertEqual(page.count, ChatThread.page)
        XCTAssertFalse(ChatThread.stopsShort(page, of: thread.messages), "nothing older is on screen to sit under a hole")
        XCTAssertEqual(ChatThread.merged(thread.messages, page).map(\.id), ids(60...79) + ids(81...100))
    }

    func testAFullPageThatReachesWhatsOnScreenKeepsIt() async throws {
        let thread = ChatThread(api: api, me: "me", chat: "c1")
        server.answers["rpc/get_chat_messages"] = said(1...40)
        await thread.read()
        XCTAssertTrue(thread.hasOlder)
        // Ten more while away: the newest 40 reach back into what's on screen, so nothing is missing.
        server.answers["rpc/get_chat_messages"] = said(11...50)
        await thread.read()
        XCTAssertEqual(thread.messages.map(\.id), ids(1...50))
        // Exactly a page more: its oldest follows the newest on screen, but the phone can't know, so it reads on.
        server.answers["rpc/get_chat_messages"] = said(51...90)
        await thread.read()
        XCTAssertEqual(thread.messages.map(\.id), ids(51...90))
        XCTAssertTrue(thread.hasOlder)
    }

    func testOlderMessagesAskedForBeforeThePageWasLeftAloneArentPutUnderIt() async throws {
        // An older page waits at the server with the answer it had when asked.
        let slow = Supabase(auth: FakeTokenProvider(userId: "me"), send: Supabase.Send { @MainActor [self] request in
            let answer = try await server.send.run(request)
            let older = request.httpBody.map { String(decoding: $0, as: UTF8.self).contains("p_before") } ?? false
            if older { await withCheckedContinuation { held = $0 } }
            return answer
        })
        let thread = ChatThread(api: ChatAPI(slow), me: "me", chat: "c1")
        server.answers["rpc/get_chat_messages"] = said(41...80)
        await thread.read()
        server.answers["rpc/get_chat_messages"] = said(1...40)
        let older = Task { await thread.readOlder() }
        for _ in 0..<1_000 where held == nil { await Task.yield() }
        XCTAssertNotNil(held, "the older page is out, waiting at the server")
        // Meanwhile 90 more are said, and a read leaves only its page.
        server.answers["rpc/get_chat_messages"] = said(131...170)
        await thread.read()
        held?.resume()
        await older.value
        XCTAssertEqual(thread.messages.map(\.id), ids(131...170), "1 to 40 would sit under a hole")
        XCTAssertTrue(thread.hasOlder, "the way up still reads on, from 131")
    }

    // MARK: Sending

    private func sent(_ chat: String = "c1") -> FakeServer.Answer {
        .init(body: #"[{"chat_id":"\#(chat)","id":"server-1","created_at":"2026-11-03T18:00:00+00:00"}]"#)
    }

    private func args() throws -> [String: Any] {
        let request = try XCTUnwrap(server.requests.last { $0.url!.lastPathComponent == "send_chat_message" })
        return try XCTUnwrap(try JSONSerialization.jsonObject(with: XCTUnwrap(request.httpBody)) as? [String: Any])
    }

    func testAMessageShowsAtOnceThenItsSent() async throws {
        server.answers["rpc/send_chat_message"] = sent()
        let thread = ChatThread(api: api, me: "me", chat: "c1")
        await thread.send("  hello  ")
        XCTAssertEqual(thread.messages.count, 1)
        XCTAssertEqual(thread.messages[0].content, .text("hello"))
        XCTAssertEqual(thread.messages[0].state, .sent)
        XCTAssertEqual(thread.messages[0].serverID, "server-1")
        let body = try args()
        XCTAssertEqual(body["p_chat"] as? String, "c1")
        XCTAssertEqual(body["p_body"] as? String, "hello")
        XCTAssertEqual(body["p_client"] as? String, thread.messages[0].id)
        await thread.send("   ")
        XCTAssertEqual(thread.messages.count, 1, "nothing to send")
    }

    func testAFailedSendStaysAndARetryIsTheSameMessage() async throws {
        server.failure = URLError(.notConnectedToInternet)
        let thread = ChatThread(api: api, me: "me", chat: "c1")
        await thread.send("hello")
        XCTAssertEqual(thread.messages[0].state, .failed)
        XCTAssertEqual(thread.failures, 1)
        let client = thread.messages[0].id

        server.failure = nil
        server.answers["rpc/send_chat_message"] = sent()
        await thread.retry(thread.messages[0])
        XCTAssertEqual(thread.messages.count, 1)
        XCTAssertEqual(thread.messages[0].state, .sent)
        XCTAssertEqual(try args()["p_client"] as? String, client, "a retry can't send it twice")
    }

    func testTheFirstMessageToSomeoneMakesTheChat() async throws {
        server.answers["rpc/send_chat_message"] = sent("new-chat")
        let thread = ChatThread(api: api, me: "me", chat: nil, to: "sam")
        XCTAssertTrue(thread.loaded, "nothing to wait for")
        await thread.send("hi Sam")
        XCTAssertEqual(try args()["p_to"] as? String, "sam")
        XCTAssertEqual(thread.chatID, "new-chat")
        await thread.send("again")
        XCTAssertEqual(try args()["p_chat"] as? String, "new-chat")
    }

    func testARefusalSaysWhy() async {
        server.answers["rpc/send_chat_message"] = .init(status: 400, body: #"{"message":"chat_limit"}"#)
        let thread = ChatThread(api: api, me: "me", chat: "c1")
        let why = await thread.send("hi")
        XCTAssertEqual(why, "You've sent a lot of new messages today. Try again tomorrow.")
        XCTAssertEqual(thread.messages[0].state, .refused, "no retry: it would only be refused again")
    }

    private var trivia: FeedCardItem {
        FeedCardItem(UpcomingEvent(id: "e1", title: "Trivia", eventDate: "2026-11-05", startTime: "6 PM", location: nil,
                                   goingCount: 0, createdAt: ""))
    }

    /// break-it 06: the page raises what a send hands back as an alert, so a good Event send hands back nothing,
    /// whatever an older send was refused for.
    func testAGoodEventSendRaisesNoOlderRefusal() async {
        let thread = ChatThread(api: api, me: "me", chat: "c1")
        for refusal in ["chat_slow_down", "chat_event_gone"] {
            server.answers["rpc/send_chat_message"] = .init(status: 400, body: #"{"message":"\#(refusal)"}"#)
            let refused = refusal == "chat_slow_down" ? await thread.send("hi") : await thread.send(card: trivia)
            XCTAssertNotNil(refused, refusal)
            server.answers["rpc/send_chat_message"] = sent()
            let good = await thread.send(card: trivia)
            XCTAssertEqual(thread.messages.last?.state, .sent)
            XCTAssertNil(good, "after \(refusal), a good Event send raises no alert")
        }
    }

    private var held: CheckedContinuation<Void, Never>?

    /// Sending fast is how "You're sending a lot" comes, so sends are out together: each still says only its own.
    func testSendsOutTogetherEachSayTheirOwnRefusal() async {
        let good = sent().body
        // Words wait at the server, then are refused; an Event goes at once.
        let slow = Supabase(auth: FakeTokenProvider(userId: "me"), send: Supabase.Send { @MainActor [self] request in
            let words = request.httpBody.map { String(decoding: $0, as: UTF8.self).contains("p_body") } ?? false
            if words { await withCheckedContinuation { held = $0 } }
            let response = HTTPURLResponse(url: request.url!, statusCode: words ? 400 : 200, httpVersion: nil, headerFields: nil)!
            return (Data((words ? #"{"message":"chat_slow_down"}"# : good).utf8), response)
        })
        let thread = ChatThread(api: ChatAPI(slow), me: "me", chat: "c1")
        let words = Task { await thread.send("hi") }
        for _ in 0..<1_000 where held == nil { await Task.yield() }
        XCTAssertNotNil(held, "the words are out, waiting at the server")
        let event = await thread.send(card: trivia)
        XCTAssertNil(event, "the Event went: the words' refusal isn't its to raise")
        held?.resume()
        let why = await words.value
        XCTAssertEqual(why, "You're sending a lot. Try again in a few minutes.")
        XCTAssertEqual(thread.messages.map(\.state), [.refused, .sent])
    }

    func testALongMessageIsCutToWhatTheDatabaseTakes() async throws {
        server.answers["rpc/send_chat_message"] = sent()
        let thread = ChatThread(api: api, me: "me", chat: "c1")
        await thread.send(String(repeating: "x", count: ChatThread.longest + 5))
        XCTAssertEqual((try args()["p_body"] as? String)?.count, ChatThread.longest)
    }

    func testAcceptShowsAtOnceAndAFailureTakesItBack() async throws {
        server.answers["rpc/get_chats"] = .init(body: "[\(chatJSON(id: "r", request: true))]")
        let book = ChatBook(supabase: supabase)
        await book.refresh()
        let chat = try XCTUnwrap(book.chats?.first)
        server.answers["rpc/accept_chat"] = .init(status: 500, body: "{}")
        do {
            try await book.accept(chat)
            XCTFail("it failed")
        } catch {}
        XCTAssertEqual(book.requests.map(\.id), ["r"], "back in Requests")
        server.answers["rpc/accept_chat"] = .init(body: "null")
        server.answers["rpc/get_chats"] = .init(body: "[\(chatJSON(id: "r"))]")
        try await book.accept(chat)
        XCTAssertEqual(book.messages.map(\.id), ["r"])
    }

    private func eventMessage(cancelled: Bool, day: String = "2030-01-01") -> String {
        """
        [{"id":"1","client_id":"E","sender_id":"sam","kind":"event","body":null,"photo_path":null,"photo_w":null,"photo_h":null,
          "card":{"id":"e","title":"Bingo","event_date":"\(day)","start_time":"7 PM","created_at":"2026-11-01T00:00:00+00:00",
                  "going_count":0,"going":false,"cancelled":\(cancelled),"all_day":false},
          "created_at":"2026-11-03T18:00:00+00:00"}]
        """
    }

    func testAnEventSentToYouCanBeAnsweredUntilItsOff() async throws {
        server.answers["rpc/get_chat_messages"] = .init(body: eventMessage(cancelled: false))
        var thread = ChatThread(api: api, me: "me", chat: "c1")
        await thread.read()
        XCTAssertEqual(thread.answerable?.id, "e")

        server.answers["rpc/get_chat_messages"] = .init(body: eventMessage(cancelled: true))
        thread = ChatThread(api: api, me: "me", chat: "c1")
        await thread.read()
        XCTAssertNil(thread.answerable, "called off: nothing to say I'm in to")

        server.answers["rpc/get_chat_messages"] = .init(body: eventMessage(cancelled: false, day: "2020-01-01"))
        thread = ChatThread(api: api, me: "me", chat: "c1")
        await thread.read()
        XCTAssertNil(thread.answerable, "over")
    }

    func testReadingDecodesEachKindAndMarksRead() async throws {
        server.answers["rpc/get_chat_messages"] = .init(body: """
        [{"id":"3","client_id":"C","sender_id":"SAM","kind":"event","body":null,"photo_path":null,"photo_w":null,"photo_h":null,
          "card":null,"created_at":"2026-11-03T18:00:02+00:00"},
         {"id":"2","client_id":"B","sender_id":"sam","kind":"photo","body":null,"photo_path":"sam/x.jpg","photo_w":800,"photo_h":600,
          "card":null,"created_at":"2026-11-03T18:00:01+00:00"},
         {"id":"1","client_id":"A","sender_id":"me","kind":"text","body":"hi","photo_path":null,"photo_w":null,"photo_h":null,
          "card":null,"created_at":"2026-11-03T18:00:00+00:00"}]
        """)
        server.answers["object/sign/chat-photos"] = .init(body: #"[{"error":null,"path":"sam/x.jpg","signedURL":"/object/sign/chat-photos/sam/x.jpg?token=t"}]"#)
        let thread = ChatThread(api: api, me: "me", chat: "c1")
        await thread.read()
        XCTAssertTrue(thread.loaded)
        XCTAssertEqual(thread.messages.map(\.id), ["a", "b", "c"], "oldest first")
        XCTAssertEqual(thread.messages[0].content, .text("hi"))
        XCTAssertEqual(thread.messages[1].content, .photo(path: "sam/x.jpg", width: 800, height: 600))
        XCTAssertEqual(thread.messages[2].content, .event(nil), "a gone Event says so")
        XCTAssertEqual(thread.messages[2].senderID, "sam", "ids compare in one case")
        XCTAssertEqual(thread.links["sam/x.jpg"]?.absoluteString.hasSuffix("/storage/v1/object/sign/chat-photos/sam/x.jpg?token=t"), true)
        XCTAssertEqual(server.requests.last?.url?.lastPathComponent, "mark_chat_read")
        XCTAssertFalse(server.requests.contains { $0.url?.path.contains("chat_reads") == true }, "no Seen (messages 02)")
    }

    // MARK: What the screen asks

    func testTheDotsComeWithOthersAndGoOnTheirOwn() async throws {
        let thread = ChatThread(api: api, me: "me", chat: "c1")
        thread.heardTyping("me")
        XCTAssertTrue(thread.typing.isEmpty, "never your own")
        thread.heardTyping("sam")
        XCTAssertEqual(thread.typing, ["sam"])
        thread.stopTyping()
        XCTAssertTrue(thread.typing.isEmpty)
    }
}
