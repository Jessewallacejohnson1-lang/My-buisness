//
//  PendingCodeTests.swift
//  BlockPartyTests — Enter the code comes back after a relaunch while its code works (BP app onboarding-fixes 01).
//

import XCTest
@testable import BlockParty

@MainActor
final class PendingCodeTests: XCTestCase {
    private var defaults: UserDefaults!
    private let suite = "PendingCodeTests"
    private let sent = Date(timeIntervalSince1970: 2_000_000_000)

    override func setUp() {
        super.setUp()
        defaults = UserDefaults(suiteName: suite)
        defaults.removePersistentDomain(forName: suite)
    }

    override func tearDown() {
        PendingCode.clear(defaults)
        defaults.removePersistentDomain(forName: suite)
        super.tearDown()
    }

    private func kept(_ way: OnboardingAccount = .confirm, for codeFor: OnboardingAccount? = .create) -> PendingCode {
        PendingCode(way: way, codeFor: codeFor, email: "avery@example.com", sentAt: sent)
    }

    func testAKeptCodeComesBackWithinItsHour() {
        kept().save(password: "joetown!", defaults)
        XCTAssertEqual(PendingCode.load(defaults, now: sent.addingTimeInterval(59 * 60)), kept())
        XCTAssertEqual(PendingCode.password(), "joetown!")
    }

    func testAfterTheHourItIsForgottenPasswordToo() {
        kept().save(password: "joetown!", defaults)
        XCTAssertNil(PendingCode.load(defaults, now: sent.addingTimeInterval(PendingCode.life)))
        XCTAssertNil(defaults.data(forKey: PendingCode.key), "an old code is cleared, not kept")
        XCTAssertNil(PendingCode.password())
    }

    func testOnlyCreateAccountKeepsAPassword() {
        kept().save(password: "joetown!", defaults)
        kept(.confirm, for: .logIn).save(password: "joetown!", defaults)
        XCTAssertNil(PendingCode.password(), "Log in's code saves no password, so none is kept")
        kept(.code, for: nil).save(password: nil, defaults)
        XCTAssertEqual(PendingCode.load(defaults, now: sent)?.way, .code)
    }

    func testOnlyACodeScreenIsKept() {
        kept(.create, for: nil).save(password: nil, defaults)
        XCTAssertNil(PendingCode.load(defaults, now: sent))
    }

    func testTheFlowOpensOnEnterTheCodeAndTheWelcomesResetKeepsIt() {
        // The store reads the clock: a code sent a minute ago.
        PendingCode(way: .confirm, codeFor: .create, email: "avery@example.com", sentAt: .now.addingTimeInterval(-60))
            .save(password: nil, defaults)
        let store = OnboardingStore(defaults: defaults)
        XCTAssertEqual(store.account, .confirm, "a relaunch opens on Enter the code")
        // A launch with no account resets the flow: Enter the code stays up.
        store.reset()
        XCTAssertEqual(store.account, .confirm)
        XCTAssertNotNil(defaults.data(forKey: PendingCode.key), "the reset clears onboarding's keys, not this one")
        store.open(nil)
        XCTAssertNil(store.account)
    }

    func testNoKeptCodeOpensOnTheWelcome() {
        XCTAssertNil(OnboardingStore(defaults: defaults).account)
    }

    func testAfterARelaunchTheCodeSavesTheKeptPasswordAndGoesOn() async {
        let server = FakeServer(), auth = AuthStore(send: server.send), form = AccountForm()
        form.resume(kept(), password: "joetown!")
        server.answers["verify"] = .init(body: #"{"access_token":"a","refresh_token":"r","expires_at":2000000000,"user":{"id":"u1","app_metadata":{}}}"#)
        server.answers["user"] = .init(body: "{}")
        form.code = "482916"
        var wentOn = false
        await form.submit(.confirm, auth: auth) { wentOn = true; return nil }
        XCTAssertTrue(wentOn, "on to the Name step")
        XCTAssertEqual(server.requests.map { $0.url!.lastPathComponent }, ["verify", "user"])
        let sent = server.requests.last?.httpBody.flatMap { try? JSONSerialization.jsonObject(with: $0) } as? [String: String]
        XCTAssertEqual(sent, ["password": "joetown!"], "Create account's password, kept through the relaunch")
    }

    func testResumeFillsTheFormForTheCode() {
        let form = AccountForm()
        form.resume(kept(), password: "joetown!")
        XCTAssertEqual(form.mail, "avery@example.com")
        XCTAssertEqual(form.codeFor, .create)
        XCTAssertEqual(form.password, "joetown!")
        XCTAssertFalse(form.canSubmit(.confirm))
        form.code = "482916"
        XCTAssertTrue(form.canSubmit(.confirm))
    }
}
