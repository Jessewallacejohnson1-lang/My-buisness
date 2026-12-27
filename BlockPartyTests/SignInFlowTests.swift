//
//  SignInFlowTests.swift
//  BlockPartyTests — after a sign-in, what comes next (BP app codebase-health-5 03): the rules that lived only in the
//  onboarding view. Each goes through the phone's own doors to the fake server, with stand-ins for Apple's sheets and
//  Facebook's Graph, so nothing leaves the phone.
//

import XCTest
@testable import BlockParty

@MainActor
final class SignInFlowTests: XCTestCase {
    private let session = #"{"access_token":"a","refresh_token":"r","expires_at":2000000000,"provider_token":"fb-token","user":{"id":"u1","app_metadata":{}}}"#
    private let friends = #"{"friends":[{"id":"f1","name":"Sam Rivera","avatar_url":null,"town":"St. Joseph"}]}"#

    /// What the screen hands in: Apple's sheet answers a token, the web sheet comes back with a code.
    private let screen = SignInScreen(apple: { _ in (Data("apple.token".utf8), nil, nil) },
                                      web: { _, _ in URL(string: "blockparty://auth-callback?code=c1")! })
    /// The same, Apple's code with its token.
    private var apple: SignInScreen {
        SignInScreen(apple: { _ in (Data("apple.token".utf8), nil, Data("apple-code".utf8)) }, web: screen.web)
    }

    /// A phone of its own on a fake server: the steps, the boxes, the account and the flow between them.
    @MainActor
    private final class Phone {
        let server = FakeServer(), gate = Gate()
        let store: OnboardingStore
        private let defaults: UserDefaults
        /// Holds the Facebook friends answer at `gate` until the test opens it.
        var friendsHeld = false
        /// How many times Facebook's Graph was read.
        var graphReads = 0

        private lazy var send = Supabase.Send { @MainActor [weak self, server, gate] request in
            if self?.friendsHeld == true, request.url!.lastPathComponent == "facebook-friends" { await gate.wait() }
            return try await server.send.run(request)
        }
        lazy var auth = AuthStore(send: send)
        lazy var flow: SignInFlow = {
            let auth = auth, supabase = Supabase(auth: auth, send: send)
            let profile = ProfileModel(supabase: supabase, phone: defaults, signOut: { await auth.signOut() })
            let doors = SignInDoors.phone(auth: auth, profile: profile, supabase: supabase, noSignal: { false }) { [weak self] _ in
                self?.graphReads += 1
                return (FacebookProfile(first: "Avery", last: "Lund"), nil)
            }
            return SignInFlow(store: store, auth: auth, doors: doors)
        }()
        var form: AccountForm { flow.form }

        init(defaults: UserDefaults) {
            self.defaults = defaults
            store = OnboardingStore(defaults: defaults)
            // Facebook's own step would come first for an Apple sign-up while `-facebook-sign-in` is on: not these tests'.
            store.facebookOffered = false
            store.facebookOnAccount = { false }
        }

        func sent(_ path: String) -> Int { server.requests.filter { $0.url!.lastPathComponent == path }.count }

        /// What each delete of an account sent.
        var deletes: [[String: String]] {
            server.requests.filter { $0.url!.lastPathComponent == "delete-account" }
                .compactMap { $0.httpBody.flatMap { try? JSONSerialization.jsonObject(with: $0) } as? [String: String] }
        }

        /// On to Birthday, 10 years old, and its Next: "Come back when you're 13" is up.
        func saysTen() {
            for _ in 0..<10 where store.step.rawValue < OnboardingStep.birthday.rawValue { store.next() }
            store.birthday = Calendar.current.date(byAdding: .year, value: -10, to: .now)
            store.next()
            XCTAssertTrue(store.tooYoung)
        }

        /// Back on the first question, and the sign-out it sends (5 s at most).
        func backOut() async {
            for _ in 0..<10 where store.step != store.firstQuestion { store.next() }
            flow.back()
            XCTAssertEqual(store.step, .welcome, "the Welcome at once")
            for _ in 0..<1000 where sent("logout") == 0 { try? await Task.sleep(for: .milliseconds(5)) }
            XCTAssertFalse(auth.isSignedIn, "signed out")
        }

        /// Waits, 5 s at most, until the held friends read has reached the gate.
        func friendsReadIsHeld() async {
            for _ in 0..<1000 where gate.held == 0 { try? await Task.sleep(for: .milliseconds(5)) }
            XCTAssertEqual(gate.held, 1, "the friends read is out")
        }
    }

    /// A phone whose server signs anyone in, and answers Your profile's read with `row`.
    private func phone(row: String) -> Phone {
        let name = "SignInFlowTests.\(UUID().uuidString)"
        addTeardownBlock { UserDefaults(suiteName: name)?.removePersistentDomain(forName: name) }
        let phone = Phone(defaults: UserDefaults(suiteName: name)!)
        phone.server.answers["token"] = .init(body: session)
        phone.server.answers["town_profiles"] = .init(body: row)
        phone.server.answers["facebook-friends"] = .init(body: friends)
        return phone
    }

    private let noRow = "[]"
    private let notOnboarded = #"[{"user_id":"u1","display_name":"Avery Lund","avatar_url":null,"interests":[],"onboarded_at":null,"created_at":"2026-09-01T12:00:00Z"}]"#
    private let onboarded = #"[{"user_id":"u1","display_name":"Avery Lund","avatar_url":null,"interests":[],"onboarded_at":"2026-10-01T12:00:00Z","created_at":"2026-09-01T12:00:00Z"}]"#

    /// Signed in, but Your profile's read has no answer: the pill says so and the phone signs out again, so the
    /// Welcome never holds a half-made sign-in.
    func testSignedInButTheProfileReadFailsSignsOutAgain() async {
        let phone = phone(row: noRow)
        phone.server.answers["town_profiles"] = .init(status: 500, body: "{}")
        await phone.flow.signIn(.apple, on: screen)
        XCTAssertEqual(phone.sent("token"), 1, "the sign-in itself went through")
        XCTAssertEqual(phone.sent("town_profiles"), 1, "and Your profile was asked for")
        XCTAssertEqual(phone.form.signInLine, AuthStore.Words.offline)
        XCTAssertEqual(phone.form.appleRefusals, 1, "Apple's pill shakes")
        for _ in 0..<1000 where phone.auth.isSignedIn { try? await Task.sleep(for: .milliseconds(5)) }
        XCTAssertFalse(phone.auth.isSignedIn, "signed out again")
        XCTAssertEqual(phone.store.step, .welcome, "and the Welcome stays")
        XCTAssertNil(phone.store.noAccount)
    }

    /// Facebook fills a new account's steps only: someone logging back in waits on no Graph read.
    func testFacebookFillsANewAccountOnly() async {
        let new = phone(row: noRow)
        await new.flow.signIn(.facebook, on: screen)
        await new.store.friendsRead?.value
        XCTAssertEqual(new.graphReads, 1)
        XCTAssertEqual([new.store.firstName, new.store.lastName], ["Avery", "Lund"], "Facebook's name fills the Name step")
        XCTAssertTrue(new.store.facebookLinked)
        XCTAssertEqual(new.store.facebookFriends.map(\.name), ["Sam Rivera"])
        XCTAssertEqual(new.store.step, .greeting, "on to the typed welcome (onboarding 73)")

        let back = phone(row: onboarded)
        await back.flow.signIn(.facebook, on: screen)
        XCTAssertNil(back.store.friendsRead, "no friends read")
        XCTAssertEqual(back.graphReads, 0, "no Graph read")
        XCTAssertEqual(back.sent("facebook-friends"), 0)
        XCTAssertEqual(back.store.firstName, "")
        XCTAssertFalse(back.store.facebookLinked)
        XCTAssertTrue(back.store.finished, "straight in")
    }

    /// On Log in, only an account with no profile row at all gets "No account found" (its Log in another way deletes
    /// the account). A real neighbour's row with no onboarded stamp goes on to the first question, and an onboarded
    /// one straight in.
    func testOnlyAnAccountWithNoProfileRowGetsNoAccountFound() async {
        let empty = phone(row: noRow)
        empty.store.open(.logIn)
        await empty.flow.signIn(.apple, on: screen)
        XCTAssertEqual(empty.store.noAccount?.way, .apple, "No account found is up")
        XCTAssertEqual(empty.store.account, .logIn, "over Log in")
        XCTAssertEqual(empty.store.step, .welcome)
        XCTAssertTrue(empty.auth.isSignedIn, "still signed in, for its Create account")

        let neighbour = phone(row: notOnboarded)
        neighbour.store.open(.logIn)
        await neighbour.flow.signIn(.apple, on: screen)
        XCTAssertNil(neighbour.store.noAccount, "a real neighbour is never asked")
        XCTAssertNil(neighbour.store.account)
        XCTAssertEqual(neighbour.store.step, .greeting, "on to the typed welcome (onboarding 73)")
        XCTAssertFalse(neighbour.store.finished)

        let done = phone(row: onboarded)
        done.store.open(.logIn)
        await done.flow.signIn(.apple, on: screen)
        XCTAssertNil(done.store.noAccount)
        XCTAssertTrue(done.store.finished, "straight in")
    }

    /// The Facebook friends answer lands only before Birthday: after it, their step would add a dash mid-flow.
    func testAFacebookFriendsAnswerAfterBirthdayIsDropped() async {
        let late = phone(row: noRow)
        late.friendsHeld = true
        await late.flow.signIn(.facebook, on: screen)
        await late.friendsReadIsHeld()
        for _ in 0..<10 where late.store.step.rawValue < OnboardingStep.birthday.rawValue { late.store.next() }
        XCTAssertEqual(late.store.step, .birthday)
        late.gate.open()
        await late.store.friendsRead?.value
        XCTAssertEqual(late.sent("facebook-friends"), 1, "the read went")
        XCTAssertEqual(late.store.facebookFriends, [], "and its answer was dropped")

        let early = phone(row: noRow)
        early.friendsHeld = true
        await early.flow.signIn(.facebook, on: screen)
        await early.friendsReadIsHeld()
        for _ in 0..<10 where early.store.step.rawValue < OnboardingStep.gender.rawValue { early.store.next() }
        XCTAssertEqual(early.store.step, .gender, "the step before Birthday (onboarding 73)")
        early.gate.open()
        await early.store.friendsRead?.value
        XCTAssertEqual(early.store.facebookFriends.map(\.name), ["Sam Rivera"], "before Birthday it lands")
    }

    /// "No account found"'s Log in another way deletes the account the sign-in just made, with Apple's code so
    /// BlockParty leaves Apple's list too; the phone signs out and Log in stays.
    func testLogInAnotherWayDeletesTheEmptyAccountWithApplesCode() async {
        let phone = phone(row: noRow)
        phone.store.open(.logIn)
        await phone.flow.signIn(.apple, on: apple)
        XCTAssertNotNil(phone.store.noAccount)
        await phone.flow.deleteEmptyAccount(on: apple)
        XCTAssertEqual(phone.deletes, [["apple_code": "apple-code"]])
        XCTAssertFalse(phone.auth.isSignedIn, "signed out")
        XCTAssertNil(phone.store.noAccount, "the sheet is gone")
        XCTAssertEqual(phone.store.account, .logIn, "and Log in stays")
        XCTAssertNil(phone.flow.noAccountLine)
    }

    /// Back on the first question signs out and keeps the account, for Log in. A Facebook friends answer that lands
    /// after it is dropped: the next sign-up on this phone isn't theirs (BP app codebase-health-5 03).
    func testBackSignsOutAndDropsALateFriendsAnswer() async {
        let phone = phone(row: noRow)
        phone.friendsHeld = true
        await phone.flow.signIn(.facebook, on: screen)
        await phone.friendsReadIsHeld()
        await phone.backOut()
        XCTAssertEqual(phone.deletes, [], "the account is kept")
        phone.gate.open()
        await phone.store.friendsRead?.value
        XCTAssertEqual(phone.store.facebookFriends, [])
        XCTAssertFalse(phone.store.facebookLinked)
    }

    /// Under 13's Close deletes the account made before Birthday, with Apple's code, signs out, and the Welcome is
    /// back with no answers kept. Not gone: the page stays, signed in, says so, and Close tries again with the same code.
    func testUnder13sCloseDeletesTheAccountAndStartsOver() async {
        let phone = phone(row: noRow)
        await phone.flow.signIn(.apple, on: apple)
        phone.saysTen()
        phone.server.answers["delete-account"] = .init(status: 500, body: "{}")
        await phone.flow.closeTooYoung(on: apple)
        XCTAssertTrue(phone.flow.closeFailed)
        XCTAssertEqual(phone.flow.closeFailures, 1)
        XCTAssertTrue(phone.store.tooYoung, "the page stays")
        XCTAssertTrue(phone.auth.isSignedIn)

        phone.server.answers["delete-account"] = nil
        await phone.flow.closeTooYoung(on: apple)
        XCTAssertEqual(phone.deletes, [["apple_code": "apple-code"], ["apple_code": "apple-code"]])
        XCTAssertFalse(phone.flow.closeFailed)
        XCTAssertFalse(phone.auth.isSignedIn, "signed out")
        XCTAssertFalse(phone.store.tooYoung)
        XCTAssertEqual(phone.store.step, .welcome)
        XCTAssertNil(phone.store.birthday)
    }

    /// An Apple sign-up, Back, then another account, by Facebook or by email: its delete never sends the Apple
    /// account's code (BP app codebase-health-5 03).
    func testApplesCodeNeverGoesWithAnotherAccountsDelete() async {
        for way in ["facebook", "email"] {
            let phone = phone(row: noRow)
            await phone.flow.signIn(.apple, on: apple)
            await phone.backOut()
            phone.server.answers["token"] = .init(body: session.replacingOccurrences(of: #""id":"u1""#, with: #""id":"u2""#))
            if way == "facebook" {
                await phone.flow.signIn(.facebook, on: apple)
            } else {
                phone.store.open(.logIn)
                phone.form.email = "avery@example.com"
                phone.form.password = "joetown!"
                await phone.flow.submit(on: apple)
            }
            XCTAssertEqual(phone.auth.userId, "u2", way)
            phone.saysTen()
            await phone.flow.closeTooYoung(on: apple)
            XCTAssertEqual(phone.deletes, [[:]], "\(way): the delete goes, with no code")
        }
    }

    /// "You already have an account" turns Create account into Log in before its way in runs, so a sign-in with no
    /// account there gets "No account found", not a new account.
    func testYouAlreadyHaveAnAccountTurnsTheScreenIntoLogInFirst() {
        let phone = phone(row: noRow)
        phone.store.open(.create)
        phone.form.taken = true
        var seen: [OnboardingAccount?] = []
        phone.flow.closeTaken(to: .logIn, on: screen) { seen.append(phone.store.account) }
        XCTAssertFalse(phone.form.taken, "the sheet closes")
        XCTAssertEqual(seen, [], "its way in waits for the sheet to go")
        phone.flow.takenClosed()
        phone.flow.takenClosed()
        XCTAssertEqual(seen, [.logIn], "Log in is up before the way in runs, and it runs once")
    }
}

/// Holds whoever waits until the test opens it.
@MainActor
private final class Gate {
    private var waiting: [CheckedContinuation<Void, Never>] = []
    var held: Int { waiting.count }

    func wait() async { await withCheckedContinuation { waiting.append($0) } }

    func open() {
        waiting.forEach { $0.resume() }
        waiting = []
    }
}
