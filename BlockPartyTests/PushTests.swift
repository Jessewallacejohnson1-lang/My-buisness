//
//  PushTests.swift
//  BlockPartyTests — push reaches the phone (BP app notifications 02): the token goes to the account with its build's
//  kind, Log out takes it back, and a tap on an alert waits to open its page or its chat.
//

import XCTest
@testable import BlockParty

@MainActor
final class PushTests: XCTestCase {
    private lazy var auth = FakeTokenProvider(userId: "a")
    private lazy var server = FakeServer()
    private lazy var phone: UserDefaults = {
        let name = "PushTests.\(UUID().uuidString)"
        addTeardownBlock { UserDefaults(suiteName: name)?.removePersistentDomain(forName: name) }
        return UserDefaults(suiteName: name)!
    }()
    private var supabase: Supabase { Supabase(auth: auth, send: server.send) }
    private let token = Data([0x0a, 0xff, 0x00, 0x7b])

    private func profile(_ provision: String) -> Data {
        Data("<?xml?><plist><dict><key>Entitlements</key><dict><key>aps-environment</key>\n\t\t<string>\(provision)</string></dict></dict></plist>".utf8)
    }

    func testOnlyADevelopmentProfileMeansAppleSandbox() {
        XCTAssertTrue(Push.sandbox(provision: profile("development")))
        XCTAssertFalse(Push.sandbox(provision: profile("production")), "an ad hoc build")
        XCTAssertFalse(Push.sandbox(provision: nil), "TestFlight and the App Store carry no profile")
    }

    func testTheTokenGoesToTheSignedInAccountWithItsBuildsKind() async throws {
        await Push.arrived(token, supabase: supabase, phone: phone, sandbox: true)

        XCTAssertEqual(server.requests.map { $0.url!.path }, ["/rest/v1/rpc/register_push_token"])
        let body = try XCTUnwrap(server.lastBody as? [String: Any])
        XCTAssertEqual(body["p_token"] as? String, "0aff007b")
        XCTAssertEqual(body["p_sandbox"] as? Bool, true)
        XCTAssertEqual(phone.string(forKey: Push.tokenKey), "0aff007b")
    }

    func testSignedOutTheTokenIsOnlyKeptForTheNextSignIn() async {
        auth.userId = nil
        await Push.arrived(token, supabase: supabase, phone: phone, sandbox: false)

        XCTAssertTrue(server.requests.isEmpty)
        XCTAssertEqual(phone.string(forKey: Push.tokenKey), "0aff007b")
    }

    func testLogOutTakesThisPhonesTokenOffTheAccountBeforeTheSessionEnds() async throws {
        phone.set("0aff007b", forKey: Push.tokenKey)
        var pathsAtSignOut: [String] = []
        let server = server
        let model = ProfileModel(supabase: supabase, phone: phone, signOut: {
            pathsAtSignOut = server.requests.map { $0.url!.path }
        })

        await model.signOut()

        XCTAssertEqual(pathsAtSignOut.filter { $0.contains("push") }, ["/rest/v1/rpc/forget_push_token"])
        XCTAssertEqual(server.requests.last?.url?.path, "/rest/v1/rpc/forget_push_token")
        XCTAssertEqual((server.lastBody as? [String: Any])?["p_token"] as? String, "0aff007b")
    }

    func testAPhoneThatNeverGotATokenLogsOutWithNoCall() async {
        await Push.forget(supabase: supabase, phone: phone)
        XCTAssertTrue(server.requests.isEmpty)
    }

    func testATapOpensTheAlertsChatElseItsLink() {
        let chat = "99999999-8888-7777-6666-55555555555A"
        let event = "https://blockpartymn.com/e/11111111-2222-3333-4444-555555555555"
        XCTAssertEqual(Push.Tap(["chat": chat, "link": event]), .chat(chat.lowercased()))
        XCTAssertEqual(Push.Tap(["link": event]), .link(URL(string: event)!))
        XCTAssertNil(Push.Tap(["aps": ["alert": "hi"]]))
        // A Claim's alert (business-accounts 04): You, where Review and your Place are.
        XCTAssertEqual(Push.Tap(["kind": "claim"]), .you)
        XCTAssertNil(Push.Tap(["chat": "not a chat"]))
    }

    func testAnAlertsEventLinkWaitsAsAnySharedLinkDoes() {
        var code = WaitingCode()
        XCTAssertTrue(code.opened(URL(string: "https://blockpartymn.com/e/11111111-2222-3333-4444-555555555555")!, signedOut: false))
        XCTAssertNil(code.takeEvent(ready: false))
        XCTAssertEqual(code.takeEvent(ready: true), "11111111-2222-3333-4444-555555555555")
    }

    func testAnAlertsChatWaitsForTheTabsOnceAndGoesWithTheAccount() {
        var code = WaitingCode()
        code.openChat("c1")
        XCTAssertNil(code.takeChat(ready: false), "not before the tabs are up")
        XCTAssertEqual(code.takeChat(ready: true), "c1")
        XCTAssertNil(code.takeChat(ready: true), "once")
        code.openChat("c2")
        code.forget()
        XCTAssertNil(code.takeChat(ready: true), "not the next account's")
    }

    func testTheLastTapIsTakenOnce() {
        let taps = PushTaps()
        taps.waiting = .chat("c1")
        XCTAssertEqual(taps.take(), .chat("c1"))
        XCTAssertNil(taps.take())
    }
}
