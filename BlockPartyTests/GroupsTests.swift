//
//  GroupsTests.swift
//  BlockPartyTests — the Town's Groups, once (BP app codebase-health-3 08): one read shared, an overtaken one never
//  lands, an Admin's change shows at once, an ask flips and turns back, and a new account starts from none. Every
//  read and write goes through the app's one client to a test server, so nothing leaves the phone.
//

import XCTest
@testable import BlockParty

@MainActor
final class GroupsTests: XCTestCase {
    private let server = GroupsServer()

    private func model() -> GroupsModel {
        GroupsModel(supabase: Supabase(auth: FakeTokenProvider(userId: "a"), send: server.send))
    }

    private func group(_ id: String, _ name: String? = nil, joined: Bool = false, members: Int = 3) -> TownGroup {
        var g = TownGroup(id: id, name: name ?? id.capitalized, memberCount: members)
        g.joined = joined
        return g
    }

    /// Waits until `count` requests are held at the server.
    private func waitForHeld(_ count: Int) async {
        while server.gate.held < count { await Task.yield() }
    }

    // MARK: Yours, and the rest to join

    /// A Group joined from a Join row stays under Groups to join, showing Joined, until the hold is up; then it moves
    /// up into yours. You and Send to count it yours at once. Every Group stays on See all's list.
    func testAGroupJustJoinedHoldsItsRowThenMovesUp() async throws {
        server.answers = [[group("lions", joined: true), group("quilts"), group("legion")]]
        let groups = GroupsModel(supabase: Supabase(auth: FakeTokenProvider(userId: "a"), send: server.send),
                                 joinedHold: .milliseconds(60))
        await groups.read()
        var joined: Set<String> = ["lions"]
        groups.isMember = { joined.contains($0.id) }
        XCTAssertEqual(groups.split(now: Date()).mine.map(\.id), ["lions"])
        XCTAssertEqual(groups.split(now: Date()).open.map(\.id), ["quilts", "legion"])

        joined.insert("legion")
        groups.joined(try XCTUnwrap(groups.group("legion")))
        XCTAssertEqual(groups.split(now: Date()).mine.map(\.id), ["lions"], "held")
        XCTAssertEqual(groups.split(now: Date()).open.map(\.id), ["quilts", "legion"], "its row stays where it was")
        XCTAssertEqual(groups.yours.map(\.id), ["lions", "legion"], "yours at once for You's Calendar and Send to")

        try await Task.sleep(for: .milliseconds(400))
        XCTAssertEqual(groups.split(now: Date()).mine.map(\.id), ["lions", "legion"], "then it moves up")
        XCTAssertEqual(groups.split(now: Date()).open.map(\.id), ["quilts"])
        XCTAssertEqual(groups.everyGroup(now: Date()).map(\.id), ["lions", "quilts", "legion"], "See all keeps every Group")
    }

    /// Until the session says who's in what, the read's own word.
    func testYoursIsTheReadsWordUntilTheSessionSays() async {
        server.answers = [[group("lions", joined: true), group("quilts")]]
        let groups = model()
        XCTAssertEqual(groups.yours, [], "nothing read yet")
        await groups.read()
        XCTAssertEqual(groups.yours.map(\.id), ["lions"])
    }

    // MARK: Reads

    /// You and Search, asking together, send one request and both get the list.
    func testTwoReadsAskedTogetherSendOne() async {
        server.answers = [[group("lions")]]
        server.held = true
        let groups = model()
        var told = 0
        groups.onRead = { _ in told += 1 }
        async let you = groups.read()
        async let search = groups.read()
        await waitForHeld(1)
        for _ in 0..<20 { await Task.yield() }
        server.gate.open()
        let landed = await (you, search)

        XCTAssertEqual(landed.0?.map(\.id), ["lions"])
        XCTAssertEqual(landed.1?.map(\.id), ["lions"])
        XCTAssertEqual(server.reads, 1)
        XCTAssertEqual(told, 1, "and land it once")
        XCTAssertEqual(groups.all?.map(\.id), ["lions"])
    }

    /// A read sent before a write (a Leave, an edit) never lands after the read the write sends: what it showed stays.
    func testAReadAFreshOneOvertookNeverLands() async {
        server.answers = [[group("lions", joined: true)], [group("lions", joined: false)]]
        server.held = true
        let groups = model()
        let old = Task { await groups.read() }
        await waitForHeld(1)
        let fresh = Task { await groups.read(fresh: true) }
        await waitForHeld(2)
        server.gate.open()

        let late = await old.value
        _ = await fresh.value
        XCTAssertNil(late, "overtaken")
        XCTAssertEqual(groups.all?.first?.joined, false, "the fresh read's word")
        XCTAssertEqual(server.reads, 2)
    }

    /// A failed read keeps the last list and hands back nothing.
    func testAFailedReadKeepsTheList() async {
        server.answers = [[group("lions")]]
        let groups = model()
        await groups.read()
        server.failing = true
        let failed = await groups.read()

        XCTAssertNil(failed)
        XCTAssertEqual(groups.all?.map(\.id), ["lions"])
    }

    /// Real-life actions learns each fresh read, and only fresh ones: a failed or overtaken read tells nothing.
    func testRealLifeActionsLearnsEachFreshRead() async {
        let actions = RealLifeActions(signedIn: true, needsAccount: true, hold: .zero, flip: .zero,
                                      setGoing: { _, _ in }, setHeart: { _, _ in })
        var told: [Int] = []
        let groups = model()
        groups.onRead = { told.append($0[0].memberCount); actions.read($0) }
        server.answers = [[group("lions", joined: true, members: 9)]]
        await groups.read()
        XCTAssertEqual(told, [9])
        XCTAssertEqual(actions.member(group("lions")), .init(isMember: true, count: 9), "the read's joined and count")

        server.failing = true
        await groups.read()
        XCTAssertEqual(told, [9], "a failed read tells nothing")

        server.failing = false
        server.answers = [[group("lions", members: 3)], [group("lions", joined: true, members: 9)]]
        server.held = true
        let overtaken = Task { await groups.read() }
        await waitForHeld(1)
        let fresh = Task { await groups.read(fresh: true) }
        await waitForHeld(2)
        server.gate.open()
        _ = await (overtaken.value, fresh.value)
        XCTAssertEqual(told, [9, 9], "the overtaken read tells nothing")
    }

    /// A new account sees none of the last one's Groups or asks; the last one's read out then never lands, and the
    /// next read goes out fresh rather than joining it.
    func testAnAccountChangeClearsGroupsAndAsks() async {
        let groups = model()
        var asked = group("bible")
        asked.isPrivate = true
        asked.asked = true
        server.answers = [[asked]]
        await groups.read()
        XCTAssertTrue(groups.isAsked(asked))

        server.answers = [[group("lions")], [group("knitters")]]
        server.held = true
        let last = Task { await groups.read() }
        await waitForHeld(1)
        groups.accountChanged()
        XCTAssertNil(groups.all, "a's Groups")
        XCTAssertFalse(groups.isAsked(asked), "a's asks")

        let next = Task { await groups.read() }
        await waitForHeld(2)
        server.gate.open()
        let late = await last.value
        let landed = await next.value
        XCTAssertNil(late)
        XCTAssertEqual(landed?.map(\.id), ["knitters"], "b's own read")
        XCTAssertEqual(groups.all?.map(\.id), ["knitters"])
    }

    /// Each word the server sends for a Group's state, and one it doesn't know, which reads as approved.
    func testStatusFromEachServerWord() throws {
        let json = """
        [{"id": "a", "name": "A", "status": "pending"}, {"id": "b", "name": "B", "status": "approved"},
         {"id": "c", "name": "C", "status": "rejected"}, {"id": "d", "name": "D", "status": "closed"},
         {"id": "e", "name": "E", "status": "paused"}, {"id": "f", "name": "F"}]
        """
        let read: [TownGroup] = try Supabase.decode(Data(json.utf8))
        XCTAssertEqual(read.map(\.status), [.pending, .approved, .rejected, .closed, .approved, .approved])
    }

    // MARK: An Admin's changes

    /// An Admin's edit shows at once, in the list every screen reads, and tells Search; the newest of two quick edits
    /// wins, and the server's word after them lands.
    func testAnEditShowsAtOnceAndTheNewestWins() async {
        server.answers = [[group("lions", "Lions")]]
        let groups = model()
        var shelf: [[String]] = []
        groups.onChange = { shelf.append($0.map(\.name)) }
        await groups.read()

        server.answers = [[group("lions", "Lions Club")], [group("lions", "St. Joe Lions")]]
        server.held = true
        var first = group("lions", "Lions Club")
        groups.saved(first)
        XCTAssertEqual(groups.group("lions")?.name, "Lions Club", "at once")
        await waitForHeld(1)
        first.name = "St. Joe Lions"
        groups.saved(first)
        XCTAssertEqual(groups.group("lions")?.name, "St. Joe Lions", "the newest")
        await waitForHeld(2)
        server.gate.open()
        while server.reads < 2 || groups.all?.first?.name != "St. Joe Lions" { await Task.yield() }
        for _ in 0..<20 { await Task.yield() }

        XCTAssertEqual(groups.all?.map(\.name), ["St. Joe Lions"], "the first edit's read never lands over the second")
        XCTAssertEqual(shelf, [["Lions"], ["Lions Club"], ["St. Joe Lions"]], "Search hears each change once")
    }

    /// An edit to a Group no read has yet (opened from a code before the list came, or a sample) stays on its page
    /// through a read without it, and gives way to a read with it.
    func testAnEditToAGroupNotYetReadStays() async {
        let groups = model()
        server.answers = [[], [group("sewing", "Sewing Circle")]]
        groups.saved(group("sewing", "Joetown Sewing Circle"))
        XCTAssertEqual(groups.group("sewing")?.name, "Joetown Sewing Circle")
        while server.reads < 1 { await Task.yield() }
        for _ in 0..<20 { await Task.yield() }
        XCTAssertEqual(groups.group("sewing")?.name, "Joetown Sewing Circle", "a read without it keeps the edit")

        await groups.read(fresh: true)
        XCTAssertEqual(groups.group("sewing")?.name, "Sewing Circle", "the server's, once it has it")
    }

    /// Closing a Group takes it out of every list at once.
    func testClosingTakesItOutAtOnce() async {
        server.answers = [[group("lions"), group("knitters")]]
        let groups = model()
        await groups.read()
        server.held = true
        groups.closed("lions")
        XCTAssertEqual(groups.all?.map(\.id), ["knitters"])
        XCTAssertNil(groups.group("lions"))
    }

    // MARK: Asks

    /// Ask flips at once and turns back with a shake when the server says no; a read sets it, and one begun before a
    /// tap says nothing of it.
    func testAnAskFlipsAtOnceAndTurnsBackOnANo() async {
        var bible = group("bible")
        bible.isPrivate = true
        let groups = model()
        await groups.toggleAsk(bible)
        XCTAssertTrue(groups.isAsked(bible))
        await groups.toggleAsk(bible)
        XCTAssertFalse(groups.isAsked(bible), "a second tap takes it back")
        XCTAssertEqual(server.sent("ask_to_join").map { $0["p_on"] as? Bool }, [true, false])

        server.refused = ["ask_to_join"]
        await groups.toggleAsk(bible)
        XCTAssertFalse(groups.isAsked(bible), "refused: back as it was")
        XCTAssertEqual(groups.askFailures["bible"], 1, "and it shakes")

        server.refused = []
        server.answers = [[bible]]
        server.held = true
        let before = Task { await groups.read() }
        await waitForHeld(1)
        await groups.toggleAsk(bible)
        server.gate.open()
        _ = await before.value
        XCTAssertTrue(groups.isAsked(bible), "a read from before the tap says nothing of it")
        server.held = false
        await groups.read()
        XCTAssertFalse(groups.isAsked(bible), "a newer one does")
    }

    /// An ask taken back as the account changes, then refused, stays out of the new account's asks, with no shake.
    func testATakeBackRefusedAfterAnAccountChangeTurnsNothingBack() async {
        var bible = group("bible")
        bible.isPrivate = true
        let groups = model()
        await groups.toggleAsk(bible)
        server.refused = ["ask_to_join"]
        server.heldWrites = true
        let takeBack = Task { await groups.toggleAsk(bible) }
        await waitForHeld(1)
        groups.accountChanged()
        server.gate.open()
        await takeBack.value

        XCTAssertFalse(groups.isAsked(bible))
        XCTAssertEqual(groups.askFailures, [:])
    }

    /// The Admin's answer reads the Groups again, so the member count and You's dot follow it.
    func testAnAnswerReadsTheGroupsAgain() async throws {
        server.answers = [[group("bible", members: 4)]]
        let groups = model()
        try await groups.answer("bible", user: "sam", yes: true)
        while server.reads < 1 { await Task.yield() }
        for _ in 0..<20 { await Task.yield() }

        XCTAssertEqual(server.sent("answer_join").first?["p_yes"] as? Bool, true)
        XCTAssertEqual(groups.group("bible")?.memberCount, 4)
    }

    // MARK: A Group page

    /// The Admin's take-off goes to the server, and a refusal comes back as an error for the page to put the Event back;
    /// the Calendar's two reads fail apart, so one that answers still shows.
    func testTakeOffAndTheCalendarsReads() async {
        let groups = model()
        do { try await groups.takeOff("e1") } catch { XCTFail("sent: \(error)") }
        XCTAssertEqual(server.sent("take_off_group_event").first?["p_event"] as? String, "e1")

        server.refused = ["take_off_group_event", "get_group_events"]
        do {
            try await groups.takeOff("e1")
            XCTFail("a refused take-off throws")
        } catch {}
        let read = await groups.calendar("bible")
        XCTAssertNil(read.events, "the failed read")
        XCTAssertNotNil(read.calendar, "the one that answered")
    }
}

/// The test server for Groups: `get_groups` answers from `answers`, one per request as each goes, held at `gate`
/// while `held`; every other call, held there while `heldWrites`, answers 200 unless it is `refused`.
@MainActor
private final class GroupsServer {
    var answers: [[TownGroup]] = []
    var held = false
    var heldWrites = false
    var failing = false
    var refused: Set<String> = []
    let gate = Gate()
    private(set) var reads = 0
    private var bodies: [(function: String, body: [String: Any])] = []

    func sent(_ function: String) -> [[String: Any]] { bodies.filter { $0.function == function }.map(\.body) }

    var send: Supabase.Send {
        Supabase.Send { @MainActor [self] request in
            let function = request.url!.lastPathComponent
            func answer(_ status: Int, _ body: String) -> (Data, HTTPURLResponse) {
                (Data(body.utf8), HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: nil)!)
            }
            if failing { throw URLError(.notConnectedToInternet) }
            if function == "get_groups" {
                reads += 1
                let list = answers.isEmpty ? [] : answers.removeFirst()
                if held { await gate.wait() }
                return answer(200, FakeServer.Answer.groups(list).body)
            }
            let body = request.httpBody.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] } ?? [:]
            bodies.append((function, body))
            if heldWrites { await gate.wait() }
            if refused.contains(function) { return answer(400, #"{"message":"no"}"#) }
            return answer(200, function == "get_group_calendar" ? "null" : "[]")
        }
    }
}

/// Holds each request that waits on it until `open`.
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
