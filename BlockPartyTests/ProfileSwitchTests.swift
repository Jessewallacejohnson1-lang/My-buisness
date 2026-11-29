//
//  ProfileSwitchTests.swift
//  BlockPartyTests — Profile's three switches ("Show my plans to friends", "Show me to neighbors
//  going", "Suggest me to people I may know"): each answers at once, sends one write at a time so
//  the server ends where the switch does, writes only its own column, flips back and counts a
//  failure when the server refuses, and writes nothing before the row has said. Through the fake
//  server, as the other profile tests, so nothing leaves the phone.
//

import XCTest
@testable import BlockParty

@MainActor
final class ProfileSwitchTests: XCTestCase {
    private lazy var auth = FakeTokenProvider(userId: "a")
    private lazy var server = FakeServer()
    private lazy var phone: UserDefaults = {
        let name = "ProfileSwitchTests.\(UUID().uuidString)"
        addTeardownBlock { UserDefaults(suiteName: name)?.removePersistentDomain(forName: name) }
        return UserDefaults(suiteName: name)!
    }()
    /// Holds each switch's write until the test lets it go.
    private let hold = Hold()

    /// The model on the fake server, its row (every switch on) ready to land; `held` keeps each
    /// switch's write waiting on `hold`.
    private func model(held: Bool = false) -> ProfileModel {
        server.answers["town_profiles"] = FakeServer.Answer(body: """
            [{"user_id":"a","display_name":"Avery Lund","interests":["coffee"],
              "plans_to_friends":true,"plans_to_neighbors":true,"suggest_me":true,
              "onboarded_at":"2026-10-01T12:00:00Z","created_at":"2026-09-01T12:00:00Z"}]
            """)
        let server = server, hold = hold
        let send = Supabase.Send { @MainActor request in
            if held, request.httpMethod == "PATCH" { await hold.wait() }
            return try await server.send.run(request)
        }
        return ProfileModel(supabase: Supabase(auth: auth, send: send), phone: phone, signOut: {})
    }

    /// Each switch write's body, in the order sent.
    private var writes: [[String: Bool]] {
        server.requests.filter { $0.httpMethod == "PATCH" }.map { request in
            request.httpBody.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Bool] } ?? [:]
        }
    }

    func testASwitchAnswersAtOnceAndARefusedWriteFlipsItBack() async {
        let profile = model(held: true)
        await profile.read()
        XCTAssertEqual(profile.plansToFriends, true)

        async let tap: Void = profile.setPlansToFriends(false)
        while hold.held == 0 { await Task.yield() }
        XCTAssertEqual(profile.plansToFriends, false, "the switch moved before the server answered")
        hold.open()
        await tap
        XCTAssertEqual(writes, [["plans_to_friends": false]])
        XCTAssertEqual(profile.plansToFriends, false)
        XCTAssertEqual(profile.plansFailures, 0)

        server.failure = URLError(.notConnectedToInternet)
        await profile.setPlansToFriends(true)
        XCTAssertEqual(profile.plansToFriends, false, "flipped back")
        XCTAssertEqual(profile.plansFailures, 1, "one shake")
    }

    /// Taps made while a write is out go as their latest value once it lands: one write at a
    /// time, and the server ends on the last tap.
    func testQuickTapsAreSentOneAtATimeAndTheLastOneWins() async {
        let profile = model(held: true)
        await profile.read()

        async let first: Void = profile.setPlansToFriends(false)
        while hold.held == 0 { await Task.yield() }
        await profile.setPlansToFriends(true)
        await profile.setPlansToFriends(false)
        await profile.setPlansToFriends(true)
        XCTAssertEqual(hold.held, 1, "one write out at a time")
        hold.open()
        await first

        XCTAssertEqual(writes, [["plans_to_friends": false], ["plans_to_friends": true]])
        XCTAssertEqual(profile.plansToFriends, true)
        XCTAssertEqual(profile.plansFailures, 0)
    }

    func testShowMeToNeighborsWritesItsOwnColumnAndFlipsBackOnAFailure() async {
        let profile = model()
        await profile.read()

        await profile.setPlansToNeighbors(false)
        XCTAssertEqual(writes, [["plans_to_neighbors": false]])
        XCTAssertEqual(profile.plansToNeighbors, false)

        server.failure = URLError(.notConnectedToInternet)
        await profile.setPlansToNeighbors(true)
        XCTAssertEqual(profile.plansToNeighbors, false, "flipped back")
        XCTAssertEqual(profile.neighborsFailures, 1)
        XCTAssertEqual(profile.plansFailures, 0, "only its own switch shakes")
    }

    func testSuggestMeWritesItsOwnColumnAndFlipsBackOnAFailure() async {
        let profile = model()
        await profile.read()

        await profile.setSuggestMe(false)
        XCTAssertEqual(writes, [["suggest_me": false]])
        XCTAssertEqual(profile.suggestMe, false)

        server.failure = URLError(.notConnectedToInternet)
        await profile.setSuggestMe(true)
        XCTAssertEqual(profile.suggestMe, false, "flipped back")
        XCTAssertEqual(profile.suggestFailures, 1)
        XCTAssertEqual(profile.plansFailures, 0, "only its own switch shakes")
    }

    /// Till the row lands the switches show greyed and a tap changes nothing.
    func testBeforeTheRowLandsATapWritesNothing() async {
        let profile = model()
        XCTAssertNil(profile.plansToFriends)

        await profile.setPlansToFriends(false)
        await profile.setPlansToNeighbors(false)
        await profile.setSuggestMe(false)

        XCTAssertTrue(server.requests.isEmpty)
        XCTAssertNil(profile.plansToFriends)
        XCTAssertNil(profile.plansToNeighbors)
        XCTAssertNil(profile.suggestMe)
    }
}

/// Holds each request that waits on it until `open`; once open, lets every later one through.
@MainActor
private final class Hold {
    private var waiting: [CheckedContinuation<Void, Never>] = []
    private var isOpen = false
    var held: Int { waiting.count }

    func wait() async {
        guard !isOpen else { return }
        await withCheckedContinuation { waiting.append($0) }
    }

    func open() {
        isOpen = true
        waiting.forEach { $0.resume() }
        waiting = []
    }
}
