//
//  GroupCardsTests.swift
//  BlockPartyTests — a Group page's cards (BP app docs/plans/start-a-group, ticket 10): the look and faces as the server
//  sends them, the +N, the Next card's get-together and who added it, the head line, and Edit group's colour and Pinned.
//

import XCTest
@testable import BlockParty

@MainActor
final class GroupCardsTests: XCTestCase {

    func testLookReadsTheColourAndPinnedAndForgivesAnUnknownColour() throws {
        let look = try Supabase.decode(Data(#"{"colour": "lilac", "pinned": "  Headlamps on.  "}"#.utf8), as: GroupLook?.self)
        XCTAssertEqual(look, GroupLook(colour: .lilac, pinned: "Headlamps on."))
        let odd = try Supabase.decode(Data(#"{"colour": "orange", "pinned": "   "}"#.utf8), as: GroupLook?.self)
        XCTAssertEqual(odd, GroupLook(), "a colour the app doesn't know and a blank Pinned read as none")
        XCTAssertNil(try Supabase.decode(Data("null".utf8), as: GroupLook?.self), "a Group you may not see")
        XCTAssertEqual(GroupCardColour.allCases.map(\.rawValue), ["cream", "green", "blue", "pink", "lilac", "sand"],
                       "the mock's six, in order, as set_group_look takes them")
    }

    func testFacesSkipAFaceThatWontDecode() throws {
        let json = #"{"members": [{"user_id": "a", "display_name": "Ana", "avatar_url": null}, {"display_name": "no id"}],"#
            + #" "chat": [], "next": [{"user_id": "b"}], "next_count": 7, "friends_in": ["C9"]}"#
        let faces = try XCTUnwrap(try Supabase.decode(Data(json.utf8), as: GroupFaces?.self))
        XCTAssertEqual(faces.members.map(\.id), ["a"])
        XCTAssertEqual(faces.next.map(\.id), ["b"])
        XCTAssertEqual(faces.nextCount, 7)
        XCTAssertEqual(faces.friendsIn, ["c9"], "friends in the Group, as the app's ids are written")
    }

    func testMoreIsTheRestAndNeverZero() {
        XCTAssertEqual(GroupCards.more(total: 42, shown: 6), 36)
        XCTAssertNil(GroupCards.more(total: 4, shown: 4))
        XCTAssertNil(GroupCards.more(total: 0, shown: 0))
    }

    func testNextIsTheFirstGetTogetherStillToComeThatIsntAway() {
        let now = Town.midnight("2026-12-15")!.addingTimeInterval(20 * 3600)  // Tue 8 PM
        let meetings = [
            TownGroup.Meeting(what: "Run", day: "2026-12-19", time: "09:00"),
            TownGroup.Meeting(what: "Run", day: "2026-12-15", time: "18:00"),
            TownGroup.Meeting(what: "Away run", day: "2026-12-17", time: "18:00", away: true),
            TownGroup.Meeting(what: "Run", day: "2026-12-18", time: "18:00"),
        ]
        XCTAssertEqual(GroupCards.next(meetings, now: now)?.day, "2026-12-18", "tonight's is over; an away run is skipped")
        XCTAssertNil(GroupCards.next([], now: now))
    }

    func testYourAddPutsYouFirstAndCountsYou() {
        let others = [GroupFace(userId: "a"), GroupFace(userId: "b")]
        let none = GroupCards.nextFaces(others: others, othersCount: 9, me: nil)
        XCTAssertEqual(none.faces.map(\.id), ["a", "b"])
        XCTAssertEqual(none.count, 9)
        let mine = GroupCards.nextFaces(others: others, othersCount: 9, me: GroupFace(userId: "me"))
        XCTAssertEqual(mine.faces.map(\.id), ["me", "a", "b"])
        XCTAssertEqual(mine.count, 10)
        XCTAssertEqual(GroupCards.nextFaces(others: [], othersCount: 0, me: nil).count, 0, "nobody: no faces, never 0")
    }

    func testHeadLineSaysTheMembersOnlyFromOne() {
        let group = TownGroup(id: "g", name: "St. Joe Run Club", kind: "Running")
        XCTAssertEqual(GroupPage.headLine(group, members: 42), "Running · \(Town.everyday) · 42 members")
        XCTAssertEqual(GroupPage.headLine(group, members: 0), "Running · \(Town.everyday)")
    }

    func testEditGroupSavesAColourOrPinnedChangeAlone() {
        let group = TownGroup(id: "g", name: "Joetown Sewing Circle")
        let start = EditGroupDraft(group, editors: [], look: GroupLook(colour: nil, pinned: "Tea at 6"))
        XCTAssertEqual(start.colour, .cream, "none picked shows cream")
        var draft = start
        XCTAssertFalse(draft.canSave(from: start))
        draft.colour = .green
        XCTAssertTrue(draft.canSave(from: start))
        XCTAssertTrue(draft.lookChanged(from: start))
        XCTAssertFalse(draft.groupChanged(from: start), "nothing for edit_group or its check")
        draft.colour = .cream
        draft.pinned = "  Tea at 6 "
        XCTAssertFalse(draft.canSave(from: start), "the same Pinned, spaces aside")
        draft.pinned = "   "
        XCTAssertEqual(draft.look, GroupLook(colour: .cream, pinned: nil), "a blank Pinned clears it")
    }
}
