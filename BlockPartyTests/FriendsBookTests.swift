//
//  FriendsBookTests.swift
//  BlockPartyTests — friend requests, friends, Unfriend and Block (`FriendsBook`, BP app
//  docs/plans/friends, tickets 03 and 04), driven the way the Friends page, a person's page and Search drive it, against
//  a stand-in server. The 600 ms hold and 0.18 s flip come in shorter, so these run fast.
//

import XCTest
@testable import BlockParty

@MainActor
final class FriendsBookTests: XCTestCase {

    private static let hold: Duration = .milliseconds(150)
    private static let flip: Duration = .milliseconds(90)

    /// Records every ask, and fails, refuses or takes its time when told to.
    @MainActor
    private final class Server {
        var rows: [(kind: String, neighbor: Neighbor)] = []
        var blocked: [Neighbor] = []
        var dot = false
        var writes: [String] = []
        var reads = 0
        var seen = 0
        var failing: Error?
        var delay: Duration = .zero

        func write(_ action: FriendsBook.Action, _ id: String) async throws -> Neighbor.Relation {
            writes.append("\(action) \(id)")
            if delay > .zero { try? await Task.sleep(for: delay) }
            if let failing { throw failing }
            return FriendsBook.answer(to: action)
        }
    }

    private static func person(_ name: String, _ relation: Neighbor.Relation = .stranger) -> Neighbor {
        Neighbor(userId: name, displayName: name, avatarUrl: nil, since: nil, relation: relation, mutualFriends: 0)
    }

    private func book(_ server: Server, anonymous: Bool = false) -> FriendsBook {
        FriendsBook(read: { server.reads += 1; return server.rows },
                    readBlocked: { server.blocked },
                    readDot: { server.dot },
                    markSeen: { server.seen += 1 },
                    write: { try await server.write($0, $1) },
                    hasAccount: { !anonymous },
                    hold: Self.hold, flip: Self.flip)
    }

    private func wait(_ duration: Duration = .milliseconds(60)) async {
        try? await Task.sleep(for: duration)
    }

    /// Past the hold, the flip and a little more: only for a check that nothing happened (no shake).
    /// A check that something did happen waits on it (`waitWhile`), never a fixed time.
    private func waitOutTurnBack() async {
        await wait(Self.hold + Self.flip + .milliseconds(150))
    }

    // MARK: A neighbour's code

    func testACodesRequestGoesByItselfOnlyToAStranger() async {
        let server = Server()
        let b = book(server)
        let ana = Self.person("Ana")
        b.requestFromCode(ana)
        XCTAssertEqual(b.relation(ana), .sent, "the page opens on Cancel request")
        await wait()
        b.requestFromCode(ana)
        await wait()
        XCTAssertEqual(server.writes, ["add Ana"], "once, however often it's asked")

        b.requestFromCode(Self.person("Friend", .friends))
        b.requestFromCode(Self.person("Blocked", .blocked))
        b.requestFromCode(Self.person("Asked", .received))
        await wait()
        XCTAssertEqual(server.writes, ["add Ana"], "only someone they don't stand anywhere with yet")
    }

    // MARK: The button

    func testAddShowsRequestSentAtOnceAndKeepsTheServersAnswer() async {
        let server = Server()
        let b = book(server)
        let ana = Self.person("Ana")
        b.act(.add, ana)
        XCTAssertEqual(b.relation(ana), .sent)
        await wait()
        XCTAssertEqual(b.relation(ana), .sent)
        XCTAssertEqual(server.writes, ["add Ana"])
    }

    func testCancelConfirmAndDeleteEachShowTheirAnswer() async {
        let server = Server()
        let b = book(server)
        b.act(.cancel, Self.person("Ana", .sent))
        b.act(.confirm, Self.person("Ben", .received))
        b.act(.delete, Self.person("Cal", .received))
        await wait()
        XCTAssertEqual(b.relation(Self.person("Ana", .sent)), .stranger)
        XCTAssertEqual(b.relation(Self.person("Ben", .received)), .friends)
        XCTAssertEqual(b.relation(Self.person("Cal", .received)), .stranger)
    }

    func testAFailedTapHoldsFlipsBackThenShakesWhileAScreenIsOpen() async throws {
        let server = Server()
        server.failing = URLError(.notConnectedToInternet)
        let b = book(server)
        b.screenOpened()
        let ana = Self.person("Ana")
        b.act(.add, ana)
        await wait(.milliseconds(60))
        XCTAssertEqual(b.relation(ana), .sent, "holds what was tapped first")
        try await waitWhile(b.failures["Ana"] == nil)
        XCTAssertEqual(b.relation(ana), .stranger)
        XCTAssertEqual(b.failures["Ana"], 1)
    }

    func testAFailureWithNoScreenOpenFlipsBackWithoutShaking() async {
        let server = Server()
        server.failing = URLError(.notConnectedToInternet)
        let b = book(server)
        let ana = Self.person("Ana")
        b.act(.add, ana)
        await waitOutTurnBack()
        XCTAssertEqual(b.relation(ana), .stranger)
        XCTAssertNil(b.failures["Ana"])
    }

    func testTheDailyLimitFlipsBackAtOnceAndSaysWhy() async {
        let server = Server()
        server.failing = SupabaseError(message: "friend_limit", status: 400)
        let b = book(server)
        b.screenOpened()
        let ana = Self.person("Ana")
        b.act(.add, ana)
        await wait()
        XCTAssertEqual(b.relation(ana), .stranger)
        XCTAssertEqual(b.problem, .limit)
        XCTAssertNil(b.failures["Ana"], "said in words, not shaken")
    }

    func testNoNameFlipsBackAndAsksForOne() async {
        let server = Server()
        server.failing = SupabaseError(message: "friend_name_needed", status: 400)
        let b = book(server)
        b.act(.add, Self.person("Ana"))
        await wait()
        XCTAssertEqual(b.problem, .nameNeeded)
    }

    func testOneTapPerPersonAtATime() async {
        let server = Server()
        server.delay = .milliseconds(200)
        let b = book(server)
        let ana = Self.person("Ana")
        b.act(.add, ana)
        b.act(.cancel, Self.person("Ana", .sent))
        await wait(.milliseconds(300))
        XCTAssertEqual(server.writes, ["add Ana"])
        XCTAssertEqual(b.relation(ana), .sent)
    }

    // MARK: The page

    func testRequestsNewestFirstThenFriendsAToZ() async {
        let server = Server()
        server.rows = [("accepted", Self.person("Marlene", .friends)),
                       ("request", Self.person("Sarah", .received)), ("request", Self.person("Junie", .received)),
                       ("friend", Self.person("Marlene", .friends)), ("friend", Self.person("Dale", .friends))]
        let b = book(server)
        await b.refresh()
        XCTAssertTrue(b.loaded)
        XCTAssertEqual(b.page.accepted.map(\.displayName), ["Marlene"])
        XCTAssertEqual(b.requests.map(\.displayName), ["Sarah", "Junie"])
        XCTAssertEqual(b.friends.map(\.displayName), ["Dale", "Marlene"])
    }

    func testConfirmMovesTheRequestIntoFriendsAToZ() async {
        let server = Server()
        server.rows = [("request", Self.person("Sam", .received)),
                       ("friend", Self.person("Marlene", .friends)), ("friend", Self.person("Tess", .friends))]
        let b = book(server)
        await b.refresh()
        b.act(.confirm, Self.person("Sam", .received))
        XCTAssertEqual(b.requests.map(\.displayName), [])
        XCTAssertEqual(b.friends.map(\.displayName), ["Marlene", "Sam", "Tess"])
    }

    /// The Friends tab (five-tabs 02) leads Your friends with a request just confirmed, so its
    /// row is seen landing, then A to Z, five before See all.
    func testTheTabLeadsYourFriendsWithAJustConfirmedRequest() async {
        let server = Server()
        server.rows = [("request", Self.person("Zed", .received))]
            + ["Ann", "Bea", "Cal", "Dee", "Eve"].map { ("friend", Self.person($0, .friends)) }
        let b = book(server)
        await b.refresh()
        XCTAssertEqual(b.justConfirmed, [])
        XCTAssertEqual(FriendsHomePage.shown(b.friends, first: b.justConfirmed, limit: 5).map(\.id),
                       ["Ann", "Bea", "Cal", "Dee", "Eve"])
        b.act(.confirm, Self.person("Zed", .received))
        XCTAssertEqual(b.justConfirmed, ["Zed"])
        XCTAssertEqual(FriendsHomePage.shown(b.friends, first: b.justConfirmed, limit: 5).map(\.id),
                       ["Zed", "Ann", "Bea", "Cal", "Dee"])
    }

    // MARK: The Friends tab's Groups (five-tabs 02)

    private static func group(_ name: String, _ day: String? = nil, _ time: String? = nil) -> TownGroup {
        TownGroup(id: name, name: name, meetings: day.map { [.init(what: "Meeting", day: $0, time: time)] } ?? [])
    }

    /// Yours stay in the read's order; the rest go soonest get-together first, a group with none last.
    func testGroupsToJoinGoSoonestFirstAndYoursKeepTheirOrder() {
        let all = [Self.group("Quilts", "2026-11-04", "09:00"), Self.group("Lions", "2026-11-03", "18:00"),
                   Self.group("Legion", "2026-11-03", "13:30"), Self.group("Walkers"), Self.group("Books", "2026-11-02")]
        let sunday = Self.townDate(2026, 11, 1, hour: 12)
        let split = GroupsModel.split(all, member: { ["Quilts", "Books"].contains($0.id) }, now: sunday)
        XCTAssertEqual(split.mine.map(\.id), ["Quilts", "Books"])
        XCTAssertEqual(split.open.map(\.id), ["Legion", "Lions", "Walkers"])
    }

    /// Your Profile, in no Group yet, offers the Friends tab's first two to join; in one, none (BP app first-look 07).
    @MainActor
    func testYourProfileOffersTwoGroupsUntilYoureInOne() {
        let all = [Self.group("Quilts", "2026-11-04", "09:00"), Self.group("Lions", "2026-11-03", "18:00"),
                   Self.group("Legion", "2026-11-03", "13:30"), Self.group("Walkers")]
        let sunday = Self.townDate(2026, 11, 1, hour: 12)
        XCTAssertEqual(ProfileView.toJoin(GroupsModel.split(all, member: { _ in false }, now: sunday)).map(\.id),
                       ["Legion", "Lions"])
        XCTAssertEqual(ProfileView.toJoin(GroupsModel.split(all, member: { $0.id == "Quilts" }, now: sunday)).map(\.id), [])
    }

    /// A get-together from earlier today is over: the next one counts, and with none the group goes last.
    func testAGetTogetherThatHasStartedIsPassedOver() {
        let monday = Self.townDate(2026, 11, 2, hour: 12)
        var knights = Self.group("Knights", "2026-11-02", "08:30")
        knights.meetings.append(.init(what: "Breakfast", day: "2026-11-09", time: "08:30"))
        let early = Self.group("Early", "2026-11-02", "09:00")
        let tonight = Self.group("Tonight", "2026-11-02", "18:00")
        XCTAssertEqual(GroupJoinRow.line(knights, members: 0, now: monday), "Meets Nov 9")
        XCTAssertNil(GroupJoinRow.line(early, members: 0, now: monday))
        XCTAssertEqual(GroupsModel.split([early, knights, tonight], member: { _ in false }, now: monday).open.map(\.id),
                       ["Tonight", "Knights", "Early"])
    }

    private static func townDate(_ year: Int, _ month: Int, _ day: Int, hour: Int) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = Town.timeZone
        return calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
    }

    /// "Meets tonight 6 PM", the bell's short words after "Meets", then the members from 3 (first-look 04).
    func testAGroupToJoinSaysWhenItMeetsNext() {
        let monday = Self.townDate(2026, 11, 2, hour: 12)
        func line(_ day: String?, _ time: String?, members: Int = 0) -> String? {
            GroupJoinRow.line(Self.group("G", day, time), members: members, now: monday)
        }
        XCTAssertEqual(line("2026-11-02", "18:00"), "Meets tonight 6 PM")
        XCTAssertEqual(line("2026-11-03", "09:30", members: 1), "Meets tomorrow 9:30 AM")
        XCTAssertEqual(line("2026-11-03", "09:30", members: 2), "Meets tomorrow 9:30 AM")
        XCTAssertEqual(line("2026-11-05", "13:00", members: 12), "Meets Thu 1 PM · 12 members")
        XCTAssertEqual(line("2026-11-19", "18:00"), "Meets Nov 19")
        XCTAssertNil(line(nil, nil))
        XCTAssertEqual(line(nil, nil, members: 3), "3 members")
    }

    func testAFailedConfirmSlidesTheRowBackIntoRequests() async throws {
        let server = Server()
        server.rows = [("request", Self.person("Sam", .received))]
        server.failing = URLError(.timedOut)
        let b = book(server)
        await b.refresh()
        b.act(.confirm, Self.person("Sam", .received))
        XCTAssertEqual(b.friends.map(\.displayName), ["Sam"])
        try await waitWhile(b.requests.isEmpty)
        XCTAssertEqual(b.requests.map(\.displayName), ["Sam"])
        XCTAssertEqual(b.friends.map(\.displayName), [])
    }

    func testDeleteTakesTheRequestAway() async {
        let server = Server()
        server.rows = [("request", Self.person("Sam", .received))]
        let b = book(server)
        await b.refresh()
        b.act(.delete, Self.person("Sam", .received))
        XCTAssertTrue(b.requests.isEmpty)
        XCTAssertTrue(b.accepted.isEmpty && b.friends.isEmpty)
    }

    func testAFailedReadIsNotEmptyItSaysItFailed() async {
        let server = Server()
        let b = FriendsBook(read: { throw URLError(.notConnectedToInternet) }, readDot: { false },
                            markSeen: { server.seen += 1 }, write: { _, _ in .stranger }, hasAccount: { true })
        await b.refresh()
        XCTAssertFalse(b.loaded, "never 'No friends yet' after a failed read")
        XCTAssertTrue(b.failed)
        await b.seen()
        XCTAssertEqual(server.seen, 0, "nothing drawn, nothing seen")
    }

    func testAReadAgreesWithTapsThatAreDone() async {
        let server = Server()
        let b = book(server)
        b.act(.add, Self.person("Ana"))
        await wait()
        server.rows = [("friend", Self.person("Ana", .friends))]
        await b.refresh()
        XCTAssertEqual(b.relation(Self.person("Ana", .friends)), .friends, "Ana confirmed since")
    }

    /// A request you sent never comes back in the Friends page's read: Request sent stays on
    /// that person's search row and page after a visit to Friends.
    func testATapOnSomeoneTheReadDoesNotReturnStays() async {
        let server = Server()
        server.rows = [("friend", Self.person("Dale", .friends))]
        let b = book(server)
        let ana = Self.person("Ana")
        b.act(.add, ana)
        await wait()
        await b.refresh()
        XCTAssertEqual(b.relation(ana), .sent)
    }

    // MARK: The dot

    func testTheDotClearsOncePageHasBeenSeen() async {
        let server = Server()
        server.dot = true
        let b = book(server)
        await b.refreshDot()
        XCTAssertTrue(b.dot)
        await b.refresh()
        await b.seen()
        XCTAssertFalse(b.dot)
        XCTAssertEqual(server.seen, 1)
    }

    // MARK: A visit to the Friends tab (BP app break-it 19)

    /// The tab is on Chats or Groups, where no request shows: nothing counts as seen, and it waits for the Friends page.
    func testAVisitOffTheFriendsPageLeavesANewRequestUnseen() async {
        let server = Server()
        server.dot = true
        server.rows = [("request", Self.person("Sam", .received))]
        let b = book(server)
        await b.visit { false }
        XCTAssertTrue(b.waiting, "the tab turns to Friends for it")
        XCTAssertTrue(b.dot, "read by the visit itself, and kept until the request is shown")
        XCTAssertEqual(server.seen, 0)
    }

    func testAVisitOnTheFriendsPageSeesTheRequest() async {
        let server = Server()
        server.dot = true
        server.rows = [("request", Self.person("Sam", .received))]
        let b = book(server)
        await b.visit { true }
        XCTAssertFalse(b.dot)
        XCTAssertEqual(server.seen, 1)
        // Seen, it still waits on your answer, and no visit turns to Friends for it again.
        server.dot = false
        await b.visit { false }
        XCTAssertEqual(b.requests.count, 1)
        XCTAssertFalse(b.waiting)
    }

    /// "Sam accepted your friend request." lights no dot; the server sends it until it is seen.
    func testAnAcceptedLineWaitsForTheFriendsPage() async {
        let server = Server()
        server.rows = [("accepted", Self.person("Sam", .friends))]
        let b = book(server)
        await b.visit { false }
        XCTAssertTrue(b.waiting)
        XCTAssertEqual(server.seen, 0, "seen here, it would be gone from the next read, never shown")
        await b.visit { true }
        XCTAssertEqual(server.seen, 1)
        // Shown, the line stays on the page until the next read, and the next visit turns nowhere for it.
        XCTAssertEqual(b.accepted.count, 1)
        XCTAssertFalse(b.waiting)
        // Still coming from the server (the mark never reached it): it waits again.
        await b.refresh()
        XCTAssertTrue(b.waiting)
    }

    /// The Friends tab was tapped while the visit's read was out: what shows when it lands is what counts.
    func testAVisitAsksWhatShowsOnceItsReadIsIn() async {
        let server = Server()
        server.dot = true
        var shows = false
        let b = FriendsBook(read: { shows = true; return [("request", Self.person("Sam", .received))] },
                            readDot: { server.dot }, markSeen: { server.seen += 1 }, write: { _, _ in .stranger },
                            hasAccount: { true })
        await b.visit { shows }
        XCTAssertEqual(server.seen, 1)
        XCTAssertFalse(b.dot)
    }

    /// The tab opens on Friends from what is known as it comes on screen, so the dot never shows before the page is read.
    func testTheDotComingOnBringsThePageWithIt() async {
        let server = Server()
        server.dot = true
        server.rows = [("request", Self.person("Sam", .received))]
        let b = book(server)
        await b.refreshDot()
        XCTAssertTrue(b.waiting, "known before the Friends tab is tapped")
        XCTAssertEqual(server.reads, 1)
        // Still on at the next visit to Town: no second read.
        await b.refreshDot()
        XCTAssertEqual(server.reads, 1)
    }

    /// A Group invite lights the dot too and shows on Groups: with no new request the visit clears it, as before.
    func testAVisitWithNothingNewForFriendsClearsTheDotOnAnyPage() async {
        let server = Server()
        server.dot = true
        server.rows = [("friend", Self.person("Ana", .friends))]
        let b = book(server)
        await b.visit { false }
        XCTAssertFalse(b.waiting)
        XCTAssertFalse(b.dot)
        XCTAssertEqual(server.seen, 1)
    }

    func testAFailedVisitSeesNothingAndTurnsNowhere() async {
        let server = Server()
        let b = FriendsBook(read: { throw URLError(.notConnectedToInternet) }, readDot: { true },
                            markSeen: { server.seen += 1 }, write: { _, _ in .stranger }, hasAccount: { true })
        await b.visit { true }
        XCTAssertFalse(b.waiting)
        XCTAssertEqual(server.seen, 0)
    }

    func testAnAnonymousAccountReadsNothingAndHasNoDot() async {
        let server = Server()
        server.dot = true
        let b = book(server, anonymous: true)
        await b.refreshDot()
        await b.refresh()
        XCTAssertFalse(b.dot)
        XCTAssertFalse(b.loaded)
        XCTAssertEqual(server.reads, 0)
    }

    func testAnotherAccountKeepsNothingOfTheLastOne() async {
        let server = Server()
        server.dot = true
        server.rows = [("friend", Self.person("Ana", .friends))]
        let b = book(server)
        await b.refreshDot()
        await b.refresh()
        b.reset()
        XCTAssertFalse(b.dot)
        XCTAssertFalse(b.loaded)
        XCTAssertTrue(b.friends.isEmpty)
    }

    // MARK: Unfriend and Block (ticket 04)

    func testTheSheetOffersUnfriendAndBlockToAFriendAndBlockToAnyoneElse() {
        XCTAssertEqual(FriendsBook.menuChoices(for: .friends), [.unfriend, .block])
        for relation in [Neighbor.Relation.stranger, .sent, .received] {
            XCTAssertEqual(FriendsBook.menuChoices(for: relation), [.block])
        }
    }

    func testUnfriendTakesThemOutOfYourFriendsAndBackToAddFriend() async {
        let server = Server()
        server.rows = [("friend", Self.person("Sam", .friends)), ("friend", Self.person("Tess", .friends))]
        let b = book(server)
        await b.refresh()
        let sam = Self.person("Sam", .friends)
        b.act(.unfriend, sam)
        XCTAssertEqual(b.friends.map(\.displayName), ["Tess"])
        await wait()
        XCTAssertEqual(b.relation(sam), .stranger)
        XCTAssertEqual(server.writes, ["unfriend Sam"])
    }

    func testAFailedUnfriendComesBackAndShakes() async throws {
        let server = Server()
        server.rows = [("friend", Self.person("Sam", .friends))]
        server.failing = URLError(.notConnectedToInternet)
        let b = book(server)
        await b.refresh()
        b.screenOpened()
        b.act(.unfriend, Self.person("Sam", .friends))
        XCTAssertTrue(b.friends.isEmpty)
        try await waitWhile(b.failures["Sam"] == nil)
        XCTAssertEqual(b.friends.map(\.displayName), ["Sam"])
        XCTAssertEqual(b.failures["Sam"], 1)
    }

    func testABlockHidesThemEverywhereAtOnce() async {
        let server = Server()
        server.rows = [("accepted", Self.person("Sam", .friends)), ("request", Self.person("Junie", .received)),
                       ("friend", Self.person("Sam", .friends))]
        let b = book(server)
        await b.refresh()
        b.act(.block, Self.person("Sam", .friends))
        b.act(.block, Self.person("Junie", .received))
        XCTAssertTrue(b.accepted.isEmpty)
        XCTAssertTrue(b.requests.isEmpty)
        XCTAssertTrue(b.friends.isEmpty)
        let found = NeighborSearch.State.found([Self.person("Sam"), Self.person("Ana")])
        XCTAssertEqual(b.visible(found), .found([Self.person("Ana")]))
        XCTAssertEqual(b.visible(.found([Self.person("Sam")])), NeighborSearch.State.none,
                       "nobody left is nobody found")
    }

    func testABlockStaysAfterTheNextReadOfFriends() async {
        let server = Server()
        server.rows = [("friend", Self.person("Sam", .friends))]
        let b = book(server)
        await b.refresh()
        b.act(.block, Self.person("Sam", .friends))
        await wait()
        server.rows = []
        await b.refresh()
        XCTAssertEqual(b.visible([Self.person("Sam")]), [], "still hidden from an older search result")
    }

    /// The Friends page reads again when a page goes back after a block; a read that left
    /// before the block landed still lists them, and must not bring them back.
    func testAReadThatStillListsSomeoneYouBlockedKeepsThemHidden() async {
        let server = Server()
        server.rows = [("friend", Self.person("Sam", .friends))]
        server.blocked = []
        let b = book(server)
        await b.refresh()
        b.act(.block, Self.person("Sam", .friends))
        await wait()
        await b.refresh()
        await b.refreshBlocked()
        XCTAssertTrue(b.friends.isEmpty)
        XCTAssertEqual(b.visible([Self.person("Sam", .friends)]), [])
    }

    func testABlockWhileAnotherTapIsBeingSentSaysItDidNotGo() async {
        let server = Server()
        server.delay = .milliseconds(200)
        let b = book(server)
        b.act(.add, Self.person("Ana Lee"))
        b.act(.block, Self.person("Ana Lee", .sent))
        XCTAssertEqual(b.problem, .blockFailed("Ana"))
        await wait(.milliseconds(300))
        XCTAssertEqual(server.writes, ["add Ana Lee"])
    }

    func testAFailedBlockBringsThemBackAndSaysSoInWords() async throws {
        let server = Server()
        server.rows = [("friend", Self.person("Sam Rivera", .friends))]
        server.failing = URLError(.notConnectedToInternet)
        let b = book(server)
        await b.refresh()
        b.screenOpened()
        b.act(.block, Self.person("Sam Rivera", .friends))
        XCTAssertTrue(b.friends.isEmpty)
        try await waitWhile(b.problem == nil)
        XCTAssertEqual(b.friends.map(\.displayName), ["Sam Rivera"])
        XCTAssertEqual(b.problem, .blockFailed("Sam"))
        XCTAssertEqual(b.problem?.message, "Check your connection and try again.")
        XCTAssertNil(b.failures["Sam Rivera"], "said in words, not shaken")
    }

    /// The Town feed hears of a Block or an Unblock only once the server took it (BP app backlog 145).
    func testABlockThatWentTellsTheFeed() async throws {
        let server = Server()
        let b = book(server)
        var told: [String] = []
        b.blockChanged = { told.append("\($0) \($1)") }
        let sam = Self.person("Sam", .friends)
        server.failing = URLError(.notConnectedToInternet)
        b.act(.block, sam)
        try await waitWhile(b.problem == nil)
        XCTAssertEqual(told, [], "one that didn't go changes nothing")
        server.failing = nil
        b.act(.block, sam)
        try await waitWhile(told.isEmpty)
        b.act(.unblock, sam)
        try await waitWhile(told.count < 2)
        XCTAssertEqual(told, ["Sam true", "Sam false"])
    }

    func testTheBlockedListUnblocksAtOnce() async {
        let server = Server()
        server.blocked = [Self.person("Hank", .blocked), Self.person("Tess", .blocked)]
        let b = book(server)
        await b.refreshBlocked()
        XCTAssertTrue(b.blockedLoaded)
        XCTAssertEqual(b.blocked.map(\.displayName), ["Hank", "Tess"])
        b.act(.unblock, Self.person("Hank", .blocked))
        XCTAssertEqual(b.blocked.map(\.displayName), ["Tess"])
        await wait()
        XCTAssertEqual(server.writes, ["unblock Hank"])
        XCTAssertEqual(b.relation(Self.person("Hank", .blocked)), .stranger)
    }

    func testAFailedUnblockComesBackAndShakes() async {
        let server = Server()
        server.blocked = [Self.person("Hank", .blocked)]
        server.failing = URLError(.notConnectedToInternet)
        let b = book(server)
        await b.refreshBlocked()
        b.screenOpened()
        b.act(.unblock, Self.person("Hank", .blocked))
        XCTAssertTrue(b.blocked.isEmpty)
        await waitOutTurnBack()
        XCTAssertEqual(b.blocked.map(\.displayName), ["Hank"])
        XCTAssertEqual(b.failures["Hank"], 1)
    }

    func testSomeoneYouJustBlockedIsOnTheBlockedListWhenItReads() async {
        let server = Server()
        let b = book(server)
        let sam = Self.person("Sam", .friends)
        b.act(.block, sam)
        await wait()
        server.blocked = [Self.person("Sam", .blocked)]
        await b.refreshBlocked()
        XCTAssertEqual(b.blocked.map(\.displayName), ["Sam"])
    }

    func testAnEmptyBlockedListIsLoadedAndEmpty() async {
        let b = book(Server())
        await b.refreshBlocked()
        XCTAssertTrue(b.blockedLoaded)
        XCTAssertTrue(b.blocked.isEmpty)
    }

    func testAFailedBlockedReadSaysItFailed() async {
        let b = FriendsBook(read: { [] }, readBlocked: { throw URLError(.notConnectedToInternet) },
                            readDot: { false }, markSeen: {}, write: { _, _ in .stranger }, hasAccount: { true })
        await b.refreshBlocked()
        XCTAssertFalse(b.blockedLoaded)
        XCTAssertTrue(b.blockedFailed)
    }
}

/// People you may know on Daily (daily-tab 22): the X takes someone off at once and a failed
/// one brings them back; Add friend keeps the card for its Cancel; a friend made elsewhere goes.
@MainActor
final class FriendsBookSuggestionTests: XCTestCase {
    private struct Offline: Error {}

    private static func person(_ name: String, mutual: Int = 0, group: String? = nil) -> Neighbor {
        Neighbor(userId: name, displayName: name, avatarUrl: nil, since: nil, relation: .stranger,
                 mutualFriends: mutual, sharedGroup: group)
    }

    private func book(_ people: [Neighbor], hides: @escaping (String) async throws -> Void = { _ in },
                      write: @escaping (FriendsBook.Action, String) async throws -> Neighbor.Relation = {
                          action, _ in FriendsBook.answer(to: action) },
                      anonymous: Bool = false) -> FriendsBook {
        FriendsBook(read: { [] }, readDot: { false }, markSeen: {}, write: write,
                    readSuggestions: { people }, writeHide: hides,
                    hasAccount: { !anonymous }, hold: .milliseconds(50), flip: .milliseconds(30))
    }

    func testTheReasonLineIsFriendsSharedThenTheGroupThenInstagramsLine() {
        XCTAssertEqual(Self.person("A", mutual: 4).suggestLine, "4 mutual friends")
        XCTAssertEqual(Self.person("A", mutual: 1, group: "Lions Club").suggestLine, "1 mutual friend")
        XCTAssertEqual(Self.person("A", group: "Lions Club").suggestLine, "Both in Lions Club")
        XCTAssertEqual(Self.person("A").suggestLine, "Suggested for you")
    }

    /// A neighbour who joined lately says so (BP app first-look 03); a shared friend or Group still comes first.
    func testANewNeighbourSaysNewInTheTown() throws {
        var new = Self.person("A")
        new.newNeighbor = true
        XCTAssertEqual(new.suggestLine, "New in \(Town.everyday)")
        new.mutualFriends = 1
        XCTAssertEqual(new.suggestLine, "1 mutual friend")
        let row = #"[{"user_id":"u1","display_name":"Ana","avatar_url":null,"since":null,"relation":"none","mutual_friends":0,"friends_since":null,"shared_group":null,"new_neighbor":true}]"#
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        let people = try decoder.decode([Neighbor].self, from: Data(row.utf8))
        XCTAssertEqual(people.first?.suggestLine, "New in \(Town.everyday)")
        // An older row with no new_neighbor still decodes.
        let old = row.replacingOccurrences(of: #","new_neighbor":true"#, with: "")
        XCTAssertNil(try decoder.decode([Neighbor].self, from: Data(old.utf8)).first?.newNeighbor)
    }

    /// An adult who keeps Going to the same kind of Event says "Similar interests" (BP app town-feed 91); a shared
    /// friend or Group still comes first, and an older row without the column decodes to nil.
    func testASharedHabitSaysSimilarInterests() throws {
        var similar = Self.person("A")
        similar.similarEvents = true
        XCTAssertEqual(similar.suggestLine, "Similar interests")
        similar.newNeighbor = true
        XCTAssertEqual(similar.suggestLine, "Similar interests")
        similar.sharedGroup = "Lions Club"
        XCTAssertEqual(similar.suggestLine, "Both in Lions Club")
        similar.mutualFriends = 1
        XCTAssertEqual(similar.suggestLine, "1 mutual friend")
        let row = #"[{"user_id":"u1","display_name":"Ana","avatar_url":null,"since":null,"relation":"none","mutual_friends":0,"friends_since":null,"shared_group":null,"new_neighbor":null,"similar_events":true}]"#
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        XCTAssertEqual(try decoder.decode([Neighbor].self, from: Data(row.utf8)).first?.suggestLine, "Similar interests")
        let old = row.replacingOccurrences(of: #","similar_events":true"#, with: "")
        XCTAssertNil(try decoder.decode([Neighbor].self, from: Data(old.utf8)).first?.similarEvents)
    }

    func testTheReadFillsTheRowInTheServersOrder() async {
        let b = book([Self.person("Kim", mutual: 4), Self.person("Hal", mutual: 2)])
        XCTAssertEqual(b.suggested, [])
        await b.refreshSuggestions()
        XCTAssertEqual(b.suggested.map(\.displayName), ["Kim", "Hal"])
    }

    func testAnAnonymousAccountHasNone() async {
        let b = book([Self.person("Kim")], anonymous: true)
        await b.refreshSuggestions()
        XCTAssertEqual(b.suggested, [])
    }

    func testTheXTakesThemOffAtOnceAndTellsTheServer() async {
        var hidden: [String] = []
        let b = book([Self.person("Kim"), Self.person("Hal")], hides: { hidden.append($0) })
        await b.refreshSuggestions()
        b.hide(Self.person("Kim"))
        XCTAssertEqual(b.suggested.map(\.displayName), ["Hal"])
        try? await Task.sleep(for: .milliseconds(30))
        XCTAssertEqual(hidden, ["Kim"])
    }

    func testAnXThatFailsBringsThemBackWhereTheyWere() async throws {
        let b = book([Self.person("Kim"), Self.person("Hal")], hides: { _ in throw Offline() })
        await b.refreshSuggestions()
        b.hide(Self.person("Kim"))
        XCTAssertEqual(b.suggested.map(\.displayName), ["Hal"])
        try await waitWhile(b.suggested.count < 2)
        XCTAssertEqual(b.suggested.map(\.displayName), ["Kim", "Hal"])
    }

    func testAddFriendKeepsTheCardForItsCancelButAFriendGoes() async {
        let b = book([Self.person("Kim"), Self.person("Hal")])
        await b.refreshSuggestions()
        b.act(.add, Self.person("Kim"))
        b.act(.confirm, Self.person("Hal"))
        try? await Task.sleep(for: .milliseconds(60))
        XCTAssertEqual(b.suggested.map(\.displayName), ["Kim"])
        XCTAssertEqual(b.relation(b.suggested[0]), .sent)
    }

    /// The server leaves out anyone you asked; coming back to Daily keeps their card and Cancel.
    func testSomeoneYouAskedKeepsTheirCardWhenDailyReadsAgain() async {
        var people = [Self.person("Kim"), Self.person("Hal")]
        let b = FriendsBook(read: { [] }, readDot: { false }, markSeen: {},
                            write: { action, _ in FriendsBook.answer(to: action) },
                            readSuggestions: { people }, hasAccount: { true },
                            hold: .milliseconds(50), flip: .milliseconds(30))
        await b.refreshSuggestions()
        b.act(.add, Self.person("Kim"))
        try? await Task.sleep(for: .milliseconds(60))
        people = [Self.person("Hal")]
        await b.refreshSuggestions()
        XCTAssertEqual(b.suggested.map(\.displayName), ["Kim", "Hal"])
        XCTAssertEqual(b.relation(b.suggested[0]), .sent)
    }

    func testAnotherAccountKeepsNoneOfThem() async {
        let b = book([Self.person("Kim")])
        await b.refreshSuggestions()
        b.hide(Self.person("Kim"))
        b.reset()
        XCTAssertEqual(b.suggested, [])
    }

    // MARK: New since your last visit (friends 26)

    private func newBook(_ people: @escaping () -> [Neighbor], keep: UserDefaults,
                         account: @escaping () -> String? = { "me" }) -> FriendsBook {
        FriendsBook(read: { [] }, readDot: { false }, markSeen: {}, write: { action, _ in FriendsBook.answer(to: action) },
                    readSuggestions: people, hasAccount: { true }, keep: keep, account: account,
                    hold: .milliseconds(50), flip: .milliseconds(30))
    }

    private func phone() -> UserDefaults {
        let name = "FriendsNew-\(UUID().uuidString)"
        addTeardownBlock { UserDefaults().removePersistentDomain(forName: name) }
        return UserDefaults(suiteName: name)!
    }

    func testTheFirstReadMarksNobodyThenNewPeopleComeFirstWithTheDot() async {
        let keep = phone()
        var people = [Self.person("Kim"), Self.person("Hal")]
        let b = newBook({ people }, keep: keep)
        await b.refreshSuggestions()
        XCTAssertFalse(b.suggested.contains { b.isNew($0) }, "a first visit marks nobody")
        people = [Self.person("Kim"), Self.person("Hal"), Self.person("Ana"), Self.person("Joe")]
        await b.refreshSuggestions()
        XCTAssertEqual(b.suggested.map(\.displayName), ["Ana", "Joe", "Kim", "Hal"], "new first, each part in the server's order")
        XCTAssertEqual(b.suggested.map { b.isNew($0) }, [true, true, false, false])
        await b.refreshSuggestions()
        XCTAssertFalse(b.suggested.contains { b.isNew($0) }, "the next visit, the dot is gone")
        XCTAssertEqual(b.suggested.map(\.displayName), ["Kim", "Hal", "Ana", "Joe"])
    }

    /// Search's row reads them too (BP app backlog 148); only the Friends tab's visit takes the dots away.
    func testSearchsReadLeavesTheDotsForTheFriendsTab() async {
        let keep = phone()
        var people = [Self.person("Kim")]
        let b = newBook({ people }, keep: keep)
        await b.refreshSuggestions()
        people = [Self.person("Kim"), Self.person("Ana")]
        await b.refreshSuggestions(marks: false)
        await b.refreshSuggestions(marks: false)
        XCTAssertEqual(b.suggested.filter { b.isNew($0) }.map(\.displayName), ["Ana"])
        await b.refreshSuggestions()
        XCTAssertEqual(b.suggested.filter { b.isNew($0) }.map(\.displayName), ["Ana"], "the Friends tab still says who is new")
        await b.refreshSuggestions()
        XCTAssertFalse(b.suggested.contains { b.isNew($0) })
    }

    /// Search's read still on its way: the Friends tab's goes ahead, and Search's, landing after, changes nothing.
    func testTheFriendsTabNeverWaitsOnSearchsRead() async {
        let gate = AsyncStream<Void>.makeStream()
        var reads = 0
        let b = FriendsBook(read: { [] }, readDot: { false }, markSeen: {}, write: { action, _ in FriendsBook.answer(to: action) },
                            readSuggestions: {
                                reads += 1
                                guard reads == 1 else { return [Self.person("Ana")] }
                                for await _ in gate.stream { break }
                                return [Self.person("Kim")]
                            }, hasAccount: { true }, keep: phone(), account: { "me" })
        let search = Task { await b.refreshSuggestions(marks: false) }
        while reads == 0 { await Task.yield() }
        await b.refreshSuggestions()
        XCTAssertEqual(b.suggested.map(\.displayName), ["Ana"])
        gate.continuation.yield()
        await search.value
        XCTAssertEqual(b.suggested.map(\.displayName), ["Ana"], "the older read lands on nothing")
    }

    /// Leaving a tab calls its read off: that is no failed page.
    func testAReadCalledOffIsNotAFailedOne() async {
        let b = FriendsBook(read: { try await Task.sleep(for: .seconds(60)); return [] }, readDot: { false }, markSeen: {},
                            write: { action, _ in FriendsBook.answer(to: action) }, readSuggestions: { [] },
                            hasAccount: { true }, keep: phone(), account: { "me" })
        let read = Task { await b.refresh() }
        await Task.yield()
        read.cancel()
        await read.value
        XCTAssertFalse(b.failed)
    }

    func testThePhoneRemembersAcrossLaunchesPerAccount() async {
        let keep = phone()
        var people = [Self.person("Kim")]
        var me = "me"
        await newBook({ people }, keep: keep, account: { me }).refreshSuggestions()
        people = [Self.person("Kim"), Self.person("Ana")]
        let later = newBook({ people }, keep: keep, account: { me })
        await later.refreshSuggestions()
        XCTAssertEqual(later.suggested.filter { later.isNew($0) }.map(\.displayName), ["Ana"], "a new launch still knows Kim")
        me = "other"
        await later.refreshSuggestions()
        XCTAssertFalse(later.suggested.contains { later.isNew($0) }, "another account starts on its own first visit")
    }

    func testASecondReadWhileOneIsOnItsWayKeepsTheDots() async {
        let keep = phone()
        var people = [Self.person("Kim")]
        var reads = 0
        let b = FriendsBook(read: { [] }, readDot: { false }, markSeen: {}, write: { action, _ in FriendsBook.answer(to: action) },
                            readSuggestions: { reads += 1; try? await Task.sleep(for: .milliseconds(80)); return people },
                            hasAccount: { true }, keep: keep, account: { "me" })
        await b.refreshSuggestions()
        people = [Self.person("Kim"), Self.person("Ana")]
        async let first: Void = b.refreshSuggestions()
        async let second: Void = b.refreshSuggestions()
        _ = await (first, second)
        XCTAssertEqual(reads, 2, "the overlapping read is skipped")
        XCTAssertEqual(b.suggested.filter { b.isNew($0) }.map(\.displayName), ["Ana"])
    }

    func testAFailedReadKeepsTheDotAndAnotherAccountDropsIt() async {
        let keep = phone()
        var people = [Self.person("Kim")]
        var fails = false
        let b = FriendsBook(read: { [] }, readDot: { false }, markSeen: {}, write: { action, _ in FriendsBook.answer(to: action) },
                            readSuggestions: { if fails { throw Offline() }; return people }, hasAccount: { true },
                            keep: keep, account: { "me" })
        await b.refreshSuggestions()
        people = [Self.person("Kim"), Self.person("Ana")]
        await b.refreshSuggestions()
        fails = true
        await b.refreshSuggestions()
        XCTAssertEqual(b.suggested.filter { b.isNew($0) }.map(\.displayName), ["Ana"])
        b.reset()
        XCTAssertFalse(b.isNew(Self.person("Ana")))
    }
}

/// Contacts (friends 06): what leaves the phone, and how the page splits contacts once the server
/// answers. The server's side is `supabase/tests/match_contacts.test.mjs`.
@MainActor
final class ContactsMatchTests: XCTestCase {

    func testOnlyScrambledCodesLeaveThePhoneAndMatchTheServersScrambling() {
        // The server's scrambling: sha256 hex of "ben@example.com", and of "15551230003".
        XCTAssertEqual(ContactCodes.email("  Ben@Example.COM "), "f871a76fb7b15231306b634dd91b385c48e9298974308e28e161d845e3e6f060")
        XCTAssertEqual(ContactCodes.phone("(555) 123-0003"), "8338c01f521a16acddcce9236f9594fb512e2c26dd83751506706cb12d28f16f")
        XCTAssertNil(ContactCodes.email("not an email"))
        XCTAssertEqual(ContactCodes.phone("(555) 123-0003"), ContactCodes.phone("+1 555 123 0003"),
                       "a 10-digit US number takes its 1")
        XCTAssertNil(ContactCodes.phone("911"))
        XCTAssertFalse(ContactCodes.email("ben@example.com")!.contains("ben"))
    }

    func testAtMost2000CodesEmailsFirst() {
        let contacts = (0..<1500).map { PhoneContact(id: "\($0)", name: "P\($0)", phone: "1", thumbnail: nil,
                                                     emailCodes: ["e\($0)"], phoneCodes: ["p\($0)"]) }
        let sent = ContactCodes.payload(contacts)
        XCTAssertEqual(sent.emails.count + sent.phones.count, ContactCodes.cap)
        XCTAssertEqual(sent.emails.first, "e0")
    }

    func testMatchedContactsLeaveInviteAndInviteNeedsAPhone() async {
        let ana = PhoneContact(id: "a", name: "Ana Lee", phone: "555 123 0001", thumbnail: nil, emailCodes: ["ea"])
        let ben = PhoneContact(id: "b", name: "ben ortiz", phone: "555 123 0002", thumbnail: nil, emailCodes: ["eb"],
                               phoneCodes: ["pb"])
        let ben2 = PhoneContact(id: "b2", name: "Ben Ortiz", phone: "(555) 123-0002", thumbnail: nil, phoneCodes: ["pb"])
        let cal = PhoneContact(id: "c", name: "Cal Ruiz", phone: nil, thumbnail: nil, emailCodes: ["ec"])
        var asked: ([String], [String])?
        let model = ContactsMatch(match: { emails, phones in
            asked = (emails, phones)
            return [(code: "ea", neighbor: Neighbor.samples[0])]
        })
        await model.show([cal, ben2, ben, ana])
        XCTAssertEqual(asked?.0, ["ea", "eb", "ec"], "A to Z, case aside")
        guard case .ready(let onApp, let invite) = model.state else { return XCTFail("\(model.state)") }
        XCTAssertEqual(onApp, [Neighbor.samples[0]])
        XCTAssertEqual(invite.count, 1, "Ana matched; Cal has no phone; Ben's number saved twice shows once")
    }

    // MARK: The kept answer and the day's limit (break-it 22)

    private static let ana = PhoneContact(id: "a", name: "Ana", phone: "1", thumbnail: nil, emailCodes: ["e"])
    private static let ben = PhoneContact(id: "b", name: "Ben", phone: "2", thumbnail: nil, emailCodes: ["f"])
    /// Yesterday's answer: Ana is on Block Party.
    private static let kept = ContactsKept.Kept(day: "2026-12-24", found: [.init(code: "e", neighbor: Neighbor.samples[0])])

    private func lists(_ model: ContactsMatch, _ line: UInt = #line) -> (onApp: [Neighbor], invite: [String])? {
        guard case .ready(let onApp, let invite) = model.state else { XCTFail("\(model.state)", line: line); return nil }
        return (onApp, invite.map(\.name))
    }

    func testAtTheDaysLimitTheKeptListsStayAndWithNoneKeptInviteShowsAlone() async {
        let limit: ([String], [String]) async throws -> [(code: String, neighbor: Neighbor)] = { _, _ in
            throw SupabaseError(message: "contacts_limit", status: 400)
        }
        let limited = ContactsMatch(match: limit, kept: { Self.kept })
        await limited.show([Self.ana, Self.ben])
        XCTAssertEqual(lists(limited)?.onApp, [Neighbor.samples[0]])
        XCTAssertEqual(lists(limited)?.invite, ["Ben"], "the kept match stays off Invite")
        let never = ContactsMatch(match: limit, kept: { nil })
        await never.show([Self.ana, Self.ben])
        XCTAssertEqual(lists(never)?.onApp, [])
        XCTAssertEqual(lists(never)?.invite, ["Ana", "Ben"], "Invite needs no check")
    }

    func testAKeptMatchWhoseContactHasGoneFromThePhoneIsLeftOut() async {
        let model = ContactsMatch(match: { _, _ in throw SupabaseError(message: "contacts_limit", status: 400) },
                                  kept: { Self.kept })
        await model.show([Self.ben])
        XCTAssertEqual(lists(model)?.onApp, [], "Ana's contact was deleted since the answer was kept")
        XCTAssertEqual(lists(model)?.invite, ["Ben"])
    }

    func testOfflineKeepsTheKeptListsAndWithNoneKeptSaysTryAgain() async {
        let offline: ([String], [String]) async throws -> [(code: String, neighbor: Neighbor)] = { _, _ in
            throw URLError(.notConnectedToInternet)
        }
        let model = ContactsMatch(match: offline, kept: { Self.kept })
        await model.show([Self.ana, Self.ben])
        XCTAssertEqual(lists(model)?.onApp, [Neighbor.samples[0]])
        let never = ContactsMatch(match: offline, kept: { nil })
        await never.show([Self.ana, Self.ben])
        XCTAssertEqual(never.state, .failed)
    }

    func testTheKeptAnswerShowsAtOnceAndTheChecksAnswerTakesItsPlace() async {
        var during: ContactsMatch.State?
        var model: ContactsMatch!
        model = ContactsMatch(match: { _, _ in
            during = model.state
            return [(code: "f", neighbor: Neighbor.samples[1])]
        }, kept: { Self.kept })
        await model.show([Self.ana, Self.ben])
        guard case .ready(let before, _) = during else { return XCTFail("\(String(describing: during))") }
        XCTAssertEqual(before, [Neighbor.samples[0]], "the kept lists are up while the check is on its way")
        XCTAssertEqual(lists(model)?.onApp, [Neighbor.samples[1]])
        XCTAssertEqual(lists(model)?.invite, ["Ana"])
    }

    func testLeavingMidCheckStillLandsItsAnswer() async {
        let model = ContactsMatch(match: { _, _ in
            try await Task.sleep(for: .milliseconds(50))
            return [(code: "e", neighbor: Neighbor.samples[0])]
        }, kept: { nil })
        let check = Task { await model.show([Self.ana]) }
        check.cancel()
        await check.value
        XCTAssertEqual(lists(model)?.onApp, [Neighbor.samples[0]], "the server counted the check, so its answer is used")
    }

    func testThePillReadsTodaysKeptAnswerAndNoOlderOne() {
        XCTAssertEqual(ContactsMatch.today(Self.kept, day: "2026-12-24"), [Neighbor.samples[0]])
        XCTAssertNil(ContactsMatch.today(Self.kept, day: "2026-12-25"), "yesterday's: the pill checks")
        XCTAssertNil(ContactsMatch.today(nil, day: "2026-12-25"))
    }

    func testAnAddIsWrittenIntoTheKeptAnswer() async {
        let keep = UserDefaults(suiteName: #function)!
        keep.removePersistentDomain(forName: #function)
        let ana = Neighbor.samples[2]
        ContactsKept.keep([(code: "e", neighbor: ana)], account: "me", keep: keep)
        let book = FriendsBook(read: { [] }, readDot: { false }, markSeen: {}, write: { action, _ in FriendsBook.answer(to: action) },
                               hasAccount: { true }, keep: keep, account: { "me" })
        book.act(.add, ana, ask: false)
        try? await Task.sleep(for: .milliseconds(60))
        XCTAssertEqual(ContactsKept.read("me", keep: keep)?.found.first?.neighbor.relation, .sent,
                       "Contacts opened again doesn't offer Add friend")
    }

    func testNoCodesAsksNobody() async {
        let model = ContactsMatch(match: { _, _ in XCTFail("asked"); return [] })
        await model.show([PhoneContact(id: "a", name: "Ana", phone: "1", thumbnail: nil)])
        guard case .ready(let onApp, let invite) = model.state else { return XCTFail() }
        XCTAssertTrue(onApp.isEmpty)
        XCTAssertEqual(invite.count, 1)
    }
}
