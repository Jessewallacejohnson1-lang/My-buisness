//
//  GroupChatTabTests.swift
//  BlockPartyTests — the Group page's Group chat tab (BP app start-a-group 14): the one gate the Event page's Going chat
//  row and the tab both read, and what the tab does to the chat while it shows and while Details does: its banners, its
//  red dot and its thread.
//

import XCTest
@testable import BlockParty

@MainActor
final class GroupChatTabTests: XCTestCase {
    private let server = FakeServer()
    private lazy var supabase = Supabase(auth: FakeTokenProvider(userId: "me"), send: server.send)
    private lazy var api = ChatAPI(supabase)
    private var defaults: UserDefaults!

    override func setUp() {
        super.setUp()
        defaults = UserDefaults(suiteName: "GroupChatTabTests")
        defaults.removePersistentDomain(forName: "GroupChatTabTests")
    }

    private let clubJSON = """
        {"chat_id":"k1","kind":"club","name":"Rod and Gun Club","others":[],"last_kind":"text","last_body":"Ice?",
         "last_mine":false,"last_sender":"Ben Ortiz","last_at":"2026-11-03T17:00:00+00:00","unread":true,
         "request":false,"waiting":false,"event":null,"last_host":false,"is_host":false,"lights":true,"club_id":"g7"}
        """

    // MARK: The gate

    func testTheGateShowsTheChatOnlyToSomeoneInItAndNeverWhenHidden() {
        let gate = ChatGate(defaults: defaults)
        XCTAssertFalse(gate.shows(listed: nil, isIn: true), "nothing read yet")
        gate.read = ChatAccess(state: .open, isHost: false)
        XCTAssertTrue(gate.shows(listed: nil, isIn: true))
        XCTAssertFalse(gate.shows(listed: nil, isIn: false), "not a member")
        gate.read = ChatAccess(state: .hidden, isHost: false)
        XCTAssertFalse(gate.shows(listed: nil, isIn: true), "under 18: no tab")
    }

    func testNoBirthdayYetShowsTheTabUntilTheWheelSaysUnder13() async throws {
        let gate = ChatGate(defaults: defaults)
        gate.read = ChatAccess(state: .ask, isHost: false)
        XCTAssertTrue(gate.shows(listed: nil, isIn: true), "the tab shows, and a tap asks")
        let chats = ChatBook(supabase: supabase)
        let opened = await gate.asked(saved: false, chats) { try await $0.groupAccess("g7") }
        XCTAssertFalse(opened)
        XCTAssertFalse(gate.shows(listed: nil, isIn: true), "under 13 on the wheel: the tab goes")
        XCTAssertTrue(ChatGate(defaults: defaults).tooYoung, "this phone remembers not to ask again")
    }

    func testASavedBirthdayReadsAgainAndOpensTheTab() async throws {
        server.answers["rpc/get_group_chat"] = .init(body: #"[{"state":"open","is_host":false}]"#)
        let gate = ChatGate(defaults: defaults)
        gate.read = ChatAccess(state: .ask, isHost: false)
        let opened = await gate.asked(saved: true, ChatBook(supabase: supabase)) { try await $0.groupAccess("g7") }
        XCTAssertTrue(opened)
        XCTAssertEqual(gate.read?.state, .open)
    }

    func testAChatOnYourListShowsBeforeTheReadUnlessTheServerHidesIt() throws {
        let rows: [Chat] = try Supabase.decode(Data("[\(clubJSON)]".utf8))
        let chat = try XCTUnwrap(rows.first)
        let gate = ChatGate(defaults: defaults)
        XCTAssertTrue(gate.shows(listed: chat, isIn: true))
        gate.read = ChatAccess(state: .hidden, isHost: false)
        XCTAssertFalse(gate.shows(listed: chat, isIn: true))
    }

    // MARK: The tab and the chat

    func testBannersComeWhileDetailsShowsAndStopWhileTheTabDoes() async throws {
        server.answers["rpc/join_group_chat"] = .init(body: #""k1""#)
        server.answers["rpc/get_chat_messages"] = .init(body: "[]")
        let book = ChatBook(supabase: supabase)
        let thread = ChatThread(api: api, me: "me", chat: nil, book: book, club: "g7")
        let banner = { Push.banner(kind: PushKind.groupChat.rawValue, chat: "k1", openChat: book.open?.chatID) }
        XCTAssertTrue(banner(), "the thread hasn't started: Details shows")
        await book.show(thread)
        XCTAssertFalse(banner(), "the tab is up: its own chat drops no banner")
        book.hide(thread)
        XCTAssertNil(book.open)
        XCTAssertTrue(banner(), "back on Details")
        XCTAssertEqual(thread.chatID, "k1", "the thread stays for coming back")
        await book.show(thread)
        XCTAssertFalse(banner())
        XCTAssertEqual(server.requests.filter { $0.url?.path.contains("join_group_chat") == true }.count, 1,
                       "coming back reads, and joins only once")
    }

    func testTheDotShowsOnDetailsAndGoesOnceTheTabOpens() async throws {
        server.answers["rpc/get_chats"] = .init(body: "[\(clubJSON)]")
        server.answers["rpc/join_group_chat"] = .init(body: #""k1""#)
        server.answers["rpc/get_chat_messages"] = .init(body: "[]")
        server.answers["rpc/mark_chat_read"] = .init(body: "null")
        let book = ChatBook(supabase: supabase)
        await book.refresh()
        XCTAssertEqual(book.chat(forGroup: "g7")?.unread, true, "the tab's red dot on Details")
        let thread = ChatThread(api: api, me: "me", chat: nil, book: book, club: "g7")
        XCTAssertFalse(server.requests.contains { $0.url?.path.contains("mark_chat_read") == true },
                       "nothing is marked read before the tab is picked")
        await book.show(thread)
        XCTAssertEqual(book.chat(forGroup: "g7")?.unread, false)
        XCTAssertTrue(server.requests.contains { $0.url?.path.contains("mark_chat_read") == true })
    }
}
