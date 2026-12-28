//
//  PushAlertsTests.swift
//  BlockPartyTests — the Launch build's alerts (BP app notifications 03): a tap opens what its kind names, Settings'
//  switches read and write the server's list, and the ask before Apple's comes once at each moment.
//

import XCTest
import UserNotifications
@testable import BlockParty

@MainActor
final class PushAlertsTests: XCTestCase {
    private lazy var auth = FakeTokenProvider(userId: "a")
    private lazy var server = FakeServer()
    private var supabase: Supabase { Supabase(auth: auth, send: server.send) }
    private lazy var phone: UserDefaults = {
        let name = "PushAlertsTests.\(UUID().uuidString)"
        addTeardownBlock { UserDefaults(suiteName: name)?.removePersistentDomain(forName: name) }
        return UserDefaults(suiteName: name)!
    }()

    func testACommentOpensTheBellAReviewTownAndAFriendRequestItsPerson() {
        let person = "https://blockpartymn.com/n/11111111-2222-3333-4444-555555555555"
        XCTAssertEqual(Push.Tap(["kind": "comment", "post": "p1"]), .bell)
        XCTAssertEqual(Push.Tap(["kind": "post_review", "post": "p1"]), .town)
        XCTAssertEqual(Push.Tap(["kind": "friend_request", "link": person]), .link(URL(string: person)!))
        XCTAssertEqual(Push.Tap(["kind": "group_chat", "chat": "99999999-8888-7777-6666-55555555555a"]),
                       .chat("99999999-8888-7777-6666-55555555555a"))
        XCTAssertNil(Push.Tap(["kind": "a kind from a later build"]))
    }

    /// BP app break-it 51 and 55: your Event or post turned down in Review opens the bell, whose row says it and opens
    /// New event or New post filled in; Town doesn't have it. The payloads are `send-push`'s for
    /// `private.alert_post_review`'s four alerts.
    func testAnEventOrPostTurnedDownInReviewOpensTheBell() {
        let event = "https://blockpartymn.com/e/11111111-2222-3333-4444-555555555555"
        let post = "99999999-8888-7777-6666-555555555555"
        func alert(_ words: String, _ more: [String: String] = [:], thread: String? = nil) -> [AnyHashable: Any] {
            var aps: [String: Any] = ["alert": ["body": words], "sound": "default"]
            aps["thread-id"] = thread
            var payload: [AnyHashable: Any] = ["aps": aps, "kind": "post_review"]
            for (key, value) in more { payload[key] = value }
            return payload
        }
        XCTAssertEqual(Push.Tap(alert("Your event wasn't approved.")), .bell)
        XCTAssertEqual(Push.Tap(alert("Your event is live.", ["link": event])), .link(URL(string: event)!))
        XCTAssertEqual(Push.Tap(alert("Your post is live.", ["post": post])), .town)
        XCTAssertEqual(Push.Tap(alert("Your post wasn't approved.", ["post": post], thread: "post-rejected")), .bell)
        XCTAssertEqual(Push.Tap(alert("Your post wasn't approved.", ["post": post])), .town,
                       "one sent before the server named its thread opens as it did")
    }

    func testWhileOpenOnlyAMessageOutsideItsChatDropsABanner() {
        XCTAssertTrue(Push.banner(kind: "message", chat: "C1", openChat: nil))
        XCTAssertTrue(Push.banner(kind: "going_chat", chat: "c1", openChat: "c2"))
        XCTAssertFalse(Push.banner(kind: "group_chat", chat: "C1", openChat: "c1"), "inside that chat")
        XCTAssertFalse(Push.banner(kind: "comment", chat: nil, openChat: nil), "the dots tell the rest")
        XCTAssertFalse(Push.banner(kind: nil, chat: "c1", openChat: nil))
    }

    /// notifications 06: the bell's page leads back to the switch only after a Don't Allow.
    func testTheBellsOffRowShowsOnlyAfterDontAllow() {
        XCTAssertTrue(AlertsOffRow.onBell(.denied))
        for status: UNAuthorizationStatus? in [nil, .notDetermined, .authorized, .provisional, .ephemeral] {
            XCTAssertFalse(AlertsOffRow.onBell(status), "\(String(describing: status))")
        }
    }

    func testEveryKindHasOneSwitchInThePagesOrder() {
        XCTAssertEqual(PushKind.groups.flatMap(\.kinds), PushKind.allCases)
        XCTAssertEqual(PushKind.allCases.count, 14, "the Launch build's 8 and 1.0.1's 6 (01's page, 04)")
        XCTAssertEqual(PushSwitches.kinds(["comment", "morning_of"]), [.comment], "a later build's kind is left out")
    }

    func testThe101AlertsOpenTheirEventOrGroupAndNeverDropABanner() {
        let event = "https://blockpartymn.com/e/11111111-2222-3333-4444-555555555555"
        let group = "https://blockpartymn.com/g/11111111-2222-3333-4444-555555555555"
        for kind in ["event_today", "game_final", "friend_going", "group_event"] {
            XCTAssertEqual(Push.Tap(["kind": kind, "link": event]), .link(URL(string: event)!), kind)
            XCTAssertFalse(Push.banner(kind: kind, chat: nil, openChat: nil), kind)
        }
        for kind in ["group_invite", "group_yes"] {
            XCTAssertEqual(Push.Tap(["kind": kind, "link": group]), .link(URL(string: group)!), kind)
        }
    }

    func testFriendsGoingStartsOffInSamples() async {
        let switches = PushSwitches(supabase: Supabase(auth: auth, send: server.send, mode: .samples(refuse: false)))
        await switches.load()
        XCTAssertEqual(switches.isOn(.friendGoing), false)
        XCTAssertEqual(switches.isOn(.gameFinal), true)
    }

    func testTheSwitchesShowTheServersListAndATapWritesIt() async throws {
        server.answers["rpc/get_push_off"] = .init(body: #"["comment"]"#)
        let switches = PushSwitches(supabase: supabase)
        await switches.load()
        XCTAssertEqual(switches.isOn(.comment), false)
        XCTAssertEqual(switches.isOn(.message), true)

        await switches.set(.goingChat, on: false)

        XCTAssertEqual(server.requests.last?.url?.path, "/rest/v1/rpc/set_push_off")
        let body = try XCTUnwrap(server.lastBody as? [String: Any])
        XCTAssertEqual(body["p_kind"] as? String, "going_chat")
        XCTAssertEqual(body["p_off"] as? Bool, true)
        XCTAssertEqual(switches.isOn(.goingChat), false)
    }

    func testARefusedSwitchTurnsBackAndShakes() async {
        server.answers["rpc/get_push_off"] = .init(body: "[]")
        let switches = PushSwitches(supabase: supabase)
        await switches.load()
        server.answers["rpc/set_push_off"] = .init(status: 400, body: #"{"message":"no"}"#)

        await switches.set(.comment, on: false)

        XCTAssertEqual(switches.isOn(.comment), true, "back where the server is")
        XCTAssertEqual(switches.failures[.comment], 1)
    }

    func testBeforeTheServerAnswersTheSwitchesWait() {
        XCTAssertNil(PushSwitches(supabase: supabase).isOn(.message))
    }

    func testEachMomentAsksOnceAndOnlyBeforeApplesAnswer() {
        let going = PushAsk.Moment.going(event: "Music in Millstream Park")
        XCTAssertTrue(PushAsk.mayAsk(going, notAsked: true, phone: phone))
        XCTAssertFalse(PushAsk.mayAsk(going, notAsked: false, phone: phone), "Apple's answer is in")
        PushAsk.shared.shown(going, phone: phone)
        XCTAssertFalse(PushAsk.mayAsk(.going(event: "Another"), notAsked: true, phone: phone), "once for Attend")
        XCTAssertTrue(PushAsk.mayAsk(.friend(name: "Sarah Lindgren"), notAsked: true, phone: phone),
                      "Add friend still may")
    }

    func testTheAskShowsTheAlertYoudGet() {
        XCTAssertEqual(PushAsk.Moment.friend(name: "Sarah Lindgren").alert.body, "Sarah Lindgren accepted your friend request.")
        XCTAssertEqual(PushAsk.Moment.friend(name: "Sarah Lindgren").line, "Find out right away when Sarah accepts.")
        XCTAssertEqual(PushAsk.Moment.message(to: "Maya Lund").line, "Find out right away when Maya writes back.")
        XCTAssertEqual(PushAsk.Moment.message(to: nil).line, "Find out right away when someone writes back.")
        XCTAssertEqual(PushAsk.Moment.going(event: "Fall Fest").line, "Find out right away if it moves or is canceled.")
        XCTAssertEqual(PushAsk.Moment.going(event: "Fall Fest", day: "Sat, Dec 12").alert.body,
                       "Fall Fest moved to Sat, Dec 12 · 7 PM.", "the day as the real alert gives it")
    }
}
