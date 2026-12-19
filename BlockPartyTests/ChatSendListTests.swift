//
//  ChatSendListTests.swift
//  BlockPartyTests — Send to (BP app backlog 48): a tap picks a face and a second unpicks it, one Send sends the
//  Event's card to each pick once in its own chat, a typed message follows the card, and a failed send keeps the picks.
//  A post goes the same way, by its id (backlog 73).
//

import XCTest
@testable import BlockParty

@MainActor
final class ChatSendListTests: XCTestCase {
    private let server = FakeServer()
    private lazy var chats = ChatBook(supabase: Supabase(auth: FakeTokenProvider(userId: "me"), send: server.send))

    private static func friend(_ name: String) -> Neighbor {
        Neighbor(userId: name, displayName: name, avatarUrl: nil, since: nil, relation: .friends, mutualFriends: 0)
    }

    private func list(_ names: String..., sends: ChatDraft = .event("e1")) async -> ChatSendList {
        let rows = names.map { (kind: "friend", neighbor: Self.friend($0)) }
        let book = FriendsBook(read: { rows }, readDot: { false }, markSeen: {}, write: { _, _ in .friends },
                               hasAccount: { true })
        let list = ChatSendList(sends: sends, chats: chats, book: book)
        await list.load(groups: nil, actions: nil)
        return list
    }

    private func target(_ list: ChatSendList, _ name: String) throws -> ChatSendList.Target {
        try XCTUnwrap(list.targets?.first { $0.name == name })
    }

    /// Each `send_chat_message` the server got, as its arguments.
    private func sends() throws -> [[String: Any]] {
        try server.requests.filter { $0.url?.lastPathComponent == "send_chat_message" }.map {
            try XCTUnwrap(try JSONSerialization.jsonObject(with: XCTUnwrap($0.httpBody)) as? [String: Any])
        }
    }

    private func answerSent(_ chat: String = "c-new") {
        server.answers["rpc/send_chat_message"] =
            .init(body: #"[{"chat_id":"\#(chat)","id":"server-1","created_at":"2026-12-13T18:00:00+00:00"}]"#)
    }

    func testATapPicksAFaceAndASecondUnpicksIt() async throws {
        let list = await list("Maya", "Tom")
        list.toggle(try target(list, "Tom"))
        list.toggle(try target(list, "Maya"))
        XCTAssertEqual(list.picked, ["Tom", "Maya"], "in the order tapped")
        list.toggle(try target(list, "Tom"))
        XCTAssertEqual(list.picked, ["Maya"])
        XCTAssertTrue(try sends().isEmpty, "a pick sends nothing")
    }

    func testSendGoesToEachPickOnceInItsOwnChat() async throws {
        answerSent()
        let list = await list("Maya", "Tom", "Ben")
        list.toggle(try target(list, "Maya"))
        list.toggle(try target(list, "Ben"))
        let went = await list.sendPicked(words: "   ")
        XCTAssertTrue(went)
        let sent = try sends()
        XCTAssertEqual(sent.map { $0["p_to"] as? String }, ["Maya", "Ben"], "each to their own chat, no group chat")
        XCTAssertEqual(sent.map { $0["p_event"] as? String }, ["e1", "e1"])
        XCTAssertTrue(sent.allSatisfy { $0["p_body"] == nil }, "blank words send no message")
        XCTAssertTrue(list.picked.isEmpty, "what went comes off the picks")
    }

    func testATypedMessageFollowsTheCardInTheSameChat() async throws {
        answerSent("c-maya")
        let list = await list("Maya")
        list.toggle(try target(list, "Maya"))
        _ = await list.sendPicked(words: "  See you there!  ")
        let sent = try sends()
        XCTAssertEqual(sent.count, 2)
        XCTAssertEqual(sent[0]["p_event"] as? String, "e1", "the card first")
        XCTAssertEqual(sent[1]["p_body"] as? String, "See you there!", "then the words, as their own message")
        XCTAssertEqual(sent[1]["p_chat"] as? String, "c-maya", "into the chat the card went to")
    }

    func testSendingAPostMakesAMessageHoldingThePostsID() async throws {
        answerSent()
        let list = await list("Maya", sends: .post("p7"))
        list.toggle(try target(list, "Maya"))
        let went = await list.sendPicked(words: "")
        XCTAssertTrue(went)
        let sent = try sends()
        XCTAssertEqual(sent.count, 1)
        XCTAssertEqual(sent[0]["p_event"] as? String, "p7", "the post's id, which the server tells from an Event's")
        XCTAssertEqual(sent[0]["p_to"] as? String, "Maya")
    }

    func testAFailedSendKeepsThePicksAndARetrySendsEachOnce() async throws {
        let list = await list("Maya", "Tom")
        list.toggle(try target(list, "Maya"))
        list.toggle(try target(list, "Tom"))
        server.failure = URLError(.notConnectedToInternet)
        let went = await list.sendPicked(words: "hi")
        XCTAssertFalse(went)
        XCTAssertEqual(list.picked, ["Maya", "Tom"], "still picked, for another Send")
        let first = try sends().map { $0["p_client"] as? String }

        server.failure = nil
        answerSent()
        let again = await list.sendPicked(words: "hi")
        XCTAssertTrue(again)
        let retry = try sends().suffix(4).map { $0["p_client"] as? String }
        XCTAssertEqual(retry.compactMap { $0 }.count, 4)
        XCTAssertEqual(retry[0], first[0], "Maya's card keeps its name: the server takes it as the same message")
        XCTAssertEqual(retry[2], first[1], "and Tom's")
    }
}
