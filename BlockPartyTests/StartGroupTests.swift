//
//  StartGroupTests.swift
//  BlockPartyTests — Start a group's rules (BP app docs/plans/start-a-group, ticket 02): the name as it's sent and
//  when Create can be tapped, the like names under it, invites first in Groups to join, and a Group read with its
//  status, invite and photo.
//

import XCTest
@testable import BlockParty

@MainActor
final class StartGroupTests: XCTestCase {

    func testNameIsTidiedAndCreateWaitsForThreeToSixtyWithALetter() {
        var draft = StartGroupDraft(name: "  Joetown   Knitters ")
        XCTAssertEqual(draft.cleanName, "Joetown Knitters")
        XCTAssertTrue(draft.ready)
        for name in ["", "ab", "  ab  ", "1234", String(repeating: "x", count: 61)] {
            draft.name = name
            XCTAssertFalse(draft.ready, name)
        }
        draft.name = "abc"
        XCTAssertTrue(draft.ready)
        draft.name = String(repeating: "x", count: 60)
        XCTAssertTrue(draft.ready)
    }

    func testLikeNamesShareAWordMostSharedFirstUpToThreeLiveOnly() {
        func group(_ name: String, _ status: ClubStatus = .approved) -> TownGroup {
            var g = TownGroup(id: name, name: name)
            g.status = status
            return g
        }
        let town = [group("Spinning and Knitting Bee"), group("St. Joseph Lions Club"), group("Knit Night"),
                    group("Knitting Circle of Friends"), group("Knitters waiting", .pending), group("Book Discussion Group")]
        XCTAssertEqual(StartGroupDraft.similar(to: "Joetown Knitters", in: town).map(\.name),
                       ["Spinning and Knitting Bee", "Knit Night", "Knitting Circle of Friends"], "knit, in the Town's order")
        XCTAssertEqual(StartGroupDraft.similar(to: "Friends who knit", in: town).first?.name, "Knitting Circle of Friends",
                       "two words shared beat one")
        XCTAssertEqual(StartGroupDraft.similar(to: "St. Joseph Club", in: town), [], "plain words find nothing")
        XCTAssertEqual(StartGroupDraft.similar(to: "Books", in: town).map(\.name), ["Book Discussion Group"])
        XCTAssertEqual(StartGroupDraft.similar(to: "Kn", in: town), [])
    }

    func testAnInviteComesFirstInGroupsToJoinAndSaysWho() {
        var invited = TownGroup(id: "b", name: "Sunday Runners", memberCount: 1)
        invited.invitedBy = "Sam"
        let soon = TownGroup(id: "a", name: "Lions", meetings: [.init(what: "Meeting", day: "2026-11-23", time: "18:00")],
                             memberCount: 12)
        let now = ISO8601DateFormatter().date(from: "2026-11-22T12:00:00Z")!
        let open = FriendsHomePage.groups([soon, invited], member: { _ in false }, now: now).open
        XCTAssertEqual(open.map(\.id), ["b", "a"])
        XCTAssertEqual(GroupJoinRow.line(invited, members: 1, now: now), "Sam invited you")
    }

    func testAGroupReadsItsStatusInviteAndPhoto() throws {
        let json = """
        [{"id": "g", "name": "Joetown Knitters", "status": "pending", "invited_by": "Sam",
          "image_url": "https://x/group-g.jpg", "photos": [{"url": "https://x/group-g.jpg", "kind": "photo"}]},
         {"id": "h", "name": "Lions"}]
        """
        let groups: [TownGroup] = try Supabase.decode(Data(json.utf8))
        XCTAssertEqual(groups[0].status, .pending)
        XCTAssertEqual(groups[0].invitedBy, "Sam")
        XCTAssertEqual(groups[0].imageUrl?.absoluteString, "https://x/group-g.jpg")
        XCTAssertEqual(groups[0].photos.count, 1)
        XCTAssertEqual(groups[1].status, .approved, "a Group from before reads as live")
        XCTAssertNil(groups[1].invitedBy)
    }

    // MARK: Round 2 (start-a-group 12)

    func testTwoKindsAtMostAndADimmedThirdDoesNothing() {
        var picks = GroupKind.tap("Service", in: [])
        picks = GroupKind.tap("Making friends", in: picks)
        XCTAssertEqual(picks, ["Service", "Making friends"])
        XCTAssertEqual(GroupKind.tap("Yoga", in: picks), picks, "a third waits")
        XCTAssertEqual(GroupKind.tap("Service", in: picks), ["Making friends"], "a tap drops a pick")
        XCTAssertEqual(GroupKind.all.count, 20)
        XCTAssertEqual(Set(GroupKind.all).count, 20, "no chip twice")
    }

    func testALoneSecondKindIsSentAsTheFirst() {
        var draft = StartGroupDraft(name: "Joetown Runners")
        draft.kinds = GroupKind.tap("Running", in: draft.kinds)
        draft.kinds = GroupKind.tap("Outdoors", in: draft.kinds)
        XCTAssertEqual(draft.kind, "Running")
        XCTAssertEqual(draft.kind2, "Outdoors")
        draft.kinds = GroupKind.tap("Running", in: draft.kinds)
        XCTAssertEqual(draft.kind, "Outdoors", "the second moves up")
        XCTAssertNil(draft.kind2)
        draft.kinds = []
        XCTAssertNil(draft.kind)
    }

    func testAboutIsSentWithoutBlankEnds() {
        var draft = StartGroupDraft(name: "Joetown Runners")
        draft.about = "  \n We run Saturdays.\n\n  "
        XCTAssertEqual(draft.cleanAbout, "We run Saturdays.")
        draft.about = " \n "
        XCTAssertEqual(draft.cleanAbout, "")
        XCTAssertEqual(StartGroupDraft.aboutMost, 1000)
    }

    func testKindSearchHidesEmptySectionsAndKeepsAGroupsOwnKind() {
        XCTAssertEqual(GroupKind.shown("").map(\.head), ["Hobbies", "Sports", "Community"])
        XCTAssertEqual(GroupKind.shown("ball").map(\.kinds), [["Pickleball"]])
        XCTAssertEqual(GroupKind.shown("zzz"), [], "no match: one grey line on the page")
        let own = GroupKind.own(["Veterans", "Service"])
        XCTAssertEqual(own, ["Veterans"])
        XCTAssertEqual(GroupKind.shown("", own: own).last?.kinds.last, "Veterans", "at the end of Community")
    }

    func testAnInviteThatFailsIsNotAFailedCreate() async throws {
        struct Refused: Error {}
        var made = 0
        let failed = try await StartGroupCreate.make { made += 1 } invite: { throw Refused() }
        XCTAssertEqual(made, 1)
        XCTAssertTrue(failed is Refused, "the invites' failure comes back for the log")
        let sent = try await StartGroupCreate.make {} invite: {}
        XCTAssertNil(sent)
        do {
            _ = try await StartGroupCreate.make { throw Refused() } invite: { XCTFail("no invites for a Group not made") }
            XCTFail("a Group not made is a failed create")
        } catch is Refused {}
    }

    func testATownPhotoIsCroppedToItsMiddleSquare() {
        let wide = UIGraphicsImageRenderer(size: CGSize(width: 70, height: 52)).image { _ in }
        XCTAssertEqual(GroupPhoto.square(wide).size, CGSize(width: 52, height: 52))
        XCTAssertEqual(GroupPhoto.town.count, 8)
        for photo in GroupPhoto.town { XCTAssertNotNil(UIImage(named: "\(photo.name).jpg"), photo.name) }
    }

    func testAGroupReadsItsSecondKindAndWhenItStarted() throws {
        let json = """
        [{"id": "g", "name": "Joetown Runners", "kind": "Running", "kind2": "Outdoors", "created": "2026-12-16T18:00:00+00:00"},
         {"id": "h", "name": "Lions", "kind": "Service"}]
        """
        let groups: [TownGroup] = try Supabase.decode(Data(json.utf8))
        XCTAssertEqual(groups[0].kind2, "Outdoors")
        XCTAssertEqual(groups[0].created, "2026-12-16T18:00:00+00:00")
        XCTAssertNil(groups[1].kind2)
        XCTAssertNil(groups[1].created, "a Group from the town's list")
        XCTAssertEqual(SearchModel.groups(from: groups).first?.sub, "Running, Outdoors")
        XCTAssertEqual(GroupCardsList.found("outdoors", groups: groups, programs: []).groups.map(\.id), ["g"])
    }
}
