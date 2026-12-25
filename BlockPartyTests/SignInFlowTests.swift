//
//  SignInFlowTests.swift
//  BlockPartyTests — after a sign-in, what comes next (BP app codebase-health-5 03): the four rules that lived only in
//  the onboarding view. Each goes through the phone's own doors to the fake server, with stand-ins for Apple's sheets
//  and Facebook's Graph, so nothing leaves the phone.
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

    /// A phone of its own on a fake server: the steps, the boxes, the account and the flow between them.
    @MainActor
    private final class Phone {
        let server = FakeServer(), gate = Gate(), form = AccountForm()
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
            return SignInFlow(store: store, form: form, auth: auth, doors: doors)
        }()

        init(defaults: UserDefaults) {
            self.defaults = defaults
            store = OnboardingStore(defaults: defaults)
            // Facebook's own step would come first for an Apple sign-up while `-facebook-sign-in` is on: not these tests'.
            store.facebookOffered = false
            store.facebookOnAccount = { false }
        }

        func sent(_ path: String) -> Int { server.requests.filter { $0.url!.lastPathComponent == path }.count }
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
        XCTAssertEqual(phone.form.signInLine, AuthStore.Words.offline)
        XCTAssertEqual(phone.form.appleRefusals, 1, "Apple's pill shakes")
        for _ in 0..<200 where phone.auth.isSignedIn { await Task.yield() }
        XCTAssertFalse(phone.auth.isSignedIn, "signed out again")
        XCTAssertEqual(phone.store.step, .welcome, "and the Welcome stays")
        XCTAssertNil(phone.store.noAccount)
    }

    /// Facebook fills a new account's steps only: someone logging back in waits on no Graph read.
    func testFacebookFillsANewAccountOnly() async {
        let new = phone(row: noRow)
        await new.flow.signIn(.facebook, on: screen)
        await new.flow.friendsRead?.value
        XCTAssertEqual(new.graphReads, 1)
        XCTAssertEqual([new.store.firstName, new.store.lastName], ["Avery", "Lund"], "Facebook's name fills the Name step")
        XCTAssertTrue(new.store.facebookLinked)
        XCTAssertEqual(new.store.facebookFriends.map(\.name), ["Sam Rivera"])
        XCTAssertEqual(new.store.step, .profile, "on to the first question")

        let back = phone(row: onboarded)
        await back.flow.signIn(.facebook, on: screen)
        XCTAssertNil(back.flow.friendsRead, "no friends read")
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
        XCTAssertEqual(neighbour.store.step, .profile, "on to the first question")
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
        while late.gate.held == 0 { await Task.yield() }
        for _ in 0..<10 where late.store.step.rawValue < OnboardingStep.birthday.rawValue { late.store.next() }
        XCTAssertEqual(late.store.step, .birthday)
        late.gate.open()
        await late.flow.friendsRead?.value
        XCTAssertEqual(late.sent("facebook-friends"), 1, "the read went")
        XCTAssertEqual(late.store.facebookFriends, [], "and its answer was dropped")

        let early = phone(row: noRow)
        early.friendsHeld = true
        await early.flow.signIn(.facebook, on: screen)
        while early.gate.held == 0 { await Task.yield() }
        for _ in 0..<10 where early.store.step.rawValue < OnboardingStep.photo.rawValue { early.store.next() }
        XCTAssertEqual(early.store.step, .photo, "the step before Birthday")
        early.gate.open()
        await early.flow.friendsRead?.value
        XCTAssertEqual(early.store.facebookFriends.map(\.name), ["Sam Rivera"], "before Birthday it lands")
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
