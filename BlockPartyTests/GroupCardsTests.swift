//
//  GroupCardsTests.swift
//  BlockPartyTests — a Group page (BP app docs/plans/start-a-group, tickets 10 and 13): the faces as the server sends
//  them, the get-together next, Coming up's rows of three, the Started line, the meta line and the Members title, and
//  the day a week's tap opens New event on.
//

import XCTest
@testable import BlockParty

@MainActor
final class GroupCardsTests: XCTestCase {

    func testFacesReadTheInvitedAndTheAdminAndSkipAFaceThatWontDecode() throws {
        let json = #"{"members": [{"user_id": "a", "display_name": "Ana", "avatar_url": null}, {"display_name": "no id"}],"#
            + #" "friends_in": ["C9"], "invited": [{"user_id": "i1", "display_name": "Ivy"}, {}], "admin": "AD-1"}"#
        let faces = try XCTUnwrap(try Supabase.decode(Data(json.utf8), as: GroupFaces?.self))
        XCTAssertEqual(faces.members.map(\.id), ["a"])
        XCTAssertEqual(faces.friendsIn, ["c9"], "friends in the Group, as the app's ids are written")
        XCTAssertEqual(faces.invited.map(\.id), ["i1"], "a face with no id is left out")
        XCTAssertEqual(faces.admin, "ad-1")
        let seeded = try XCTUnwrap(try Supabase.decode(Data(#"{"members": [], "admin": null}"#.utf8), as: GroupFaces?.self))
        XCTAssertNil(seeded.admin, "a Group from the town's list has no Admin")
        XCTAssertEqual(seeded.invited, [], "only the Admin is sent the invited")
    }

    /// The Groups tab shows a Group's photo in its own shape, at most 3:4 tall (event-photos 39).
    func testAGroupsCardTakesItsPhotosShape() throws {
        func group(_ photo: String, image: String = "null") throws -> TownGroup {
            try Supabase.decode(Data(#"{"id": "g", "name": "Lions", "image_url": \#(image), "photos": [\#(photo)]}"#.utf8), as: TownGroup.self)
        }
        func sent(_ size: String) -> String { #"{"url": "https://x/a.webp", "kind": "photo"\#(size)}"# }
        XCTAssertEqual(try XCTUnwrap(GroupsTabCard.aspect(group(sent(#", "w": 1200, "h": 800"#)))), 1.5, accuracy: 0.001)
        XCTAssertEqual(try XCTUnwrap(GroupsTabCard.aspect(group(sent(#", "w": 600, "h": 1200"#)))), 0.75, accuracy: 0.001, "no taller")
        XCTAssertEqual(GroupsTabCard.aspect(try group(sent(""))), 1, "no size sent")
        XCTAssertEqual(GroupsTabCard.aspect(try group(sent(#", "w": 1200, "h": 800"#), image: #""https://x/own.jpg""#)), 1,
                       "a neighbour's own is the square it was cropped to")
        XCTAssertNil(GroupsTabCard.aspect(try group("")), "a logo or initials keep the strip")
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

    func testComingUpShowsTheNextThreeSoonestFirst() {
        let now = Town.midnight("2026-12-15")!.addingTimeInterval(20 * 3600)  // Tue 8 PM
        let group = TownGroup(id: "g", name: "Run Club")
        let meetings = ["2026-12-14", "2026-12-22", "2026-12-17", "2026-12-29", "2027-01-05"]
            .map { TownGroup.Meeting(what: "Run", day: $0, time: "18:00", place: "Millstream Park") }
        let plans = GroupCalendar.plans(group, meetings: meetings, events: [])
        let rows = GroupPage.comingUp(plans, now: now)
        XCTAssertEqual(rows.map { Town.day($0.starts) }, ["2026-12-17", "2026-12-22", "2026-12-29"],
                       "the past one left out, three at most, soonest first")
        XCTAssertEqual(GroupPage.planLine(rows[0]), "6 PM · Millstream Park", "the time and the place, no date")
        XCTAssertEqual(GroupPage.comingUp([], now: now).count, 0)
    }

    func testTheWeekDotsOnlyTheDaysWithSomethingStillToCome() {
        let now = Town.midnight("2026-12-15")!.addingTimeInterval(20 * 3600)  // Tue 8 PM
        let group = TownGroup(id: "g", name: "Run Club")
        let meetings = ["2026-12-15", "2026-12-17", "2026-12-21", "2026-12-22"]
            .map { TownGroup.Meeting(what: "Run", day: $0, time: "09:00") }
        let plans = GroupCalendar.plans(group, meetings: meetings, events: [])
        XCTAssertEqual(GroupPage.busy(plans, now: now).map { Town.day($0) }.sorted(), ["2026-12-17", "2026-12-21"],
                       "this morning's is over, and the 22nd is past the week")
        XCTAssertEqual(GroupPage.busy([], now: now), [])
    }

    func testAPullDownStretchesTheWashAndNeverMovesItOffTheTop() {
        XCTAssertEqual(GroupPage.wash(at: -121).offset, 0, "pulled down 121 pt, it stays at the top edge")
        XCTAssertEqual(GroupPage.wash(at: -121).stretch * GroupPage.Metric.wash, GroupPage.Metric.wash + 121, accuracy: 0.01)
        XCTAssertEqual(GroupPage.wash(at: 50).offset, -50, "scrolled, it goes up with the page")
        XCTAssertEqual(GroupPage.wash(at: 50).stretch, 1)
    }

    func testStartedIsLeftOutWithoutCreated() {
        XCTAssertNil(GroupPage.startedLine(nil))
        XCTAssertNil(GroupPage.startedLine("not a date"))
        XCTAssertEqual(GroupPage.startedLine("2026-12-16T18:00:00Z"), "Started Dec 16, 2026")
    }

    func testTheMetaLineGivesTheCountOnlyToThoseOutsideAndFromThree() {
        var group = TownGroup(id: "g", name: "Lions")
        XCTAssertEqual(GroupPage.metaWords(group, members: 12, inside: false), [Town.everyday, "12 members"])
        XCTAssertEqual(GroupPage.metaWords(group, members: 12, inside: true), [Town.everyday], "inside: on Members")
        XCTAssertEqual(GroupPage.metaWords(group, members: 2, inside: false), [Town.everyday], "a count shows from 3")
        group.isPrivate = true
        XCTAssertEqual(GroupPage.metaWords(group, members: 3, inside: false), [Town.everyday, "Private", "3 members"])
        XCTAssertEqual(GroupPage.membersTitle(7), "Members · 7")
        XCTAssertEqual(GroupPage.membersTitle(2), "Members")
    }

    func testAWeekDayOpensNewEventAtSevenThatEvening() {
        let now = Town.midnight("2026-12-16")!.addingTimeInterval(10 * 3600)  // Wed 10 AM
        let week = GroupPage.week(from: now)
        XCTAssertEqual(week.map { Town.day($0) },
                       ["2026-12-16", "2026-12-17", "2026-12-18", "2026-12-19", "2026-12-20", "2026-12-21", "2026-12-22"])
        XCTAssertEqual(NewEventDraft.defaultWhen(on: week[3], now: now), Town.midnight("2026-12-19")!.addingTimeInterval(19 * 3600))
        let late = Town.midnight("2026-12-16")!.addingTimeInterval(21 * 3600)  // today, 9 PM: 7 is past
        XCTAssertEqual(NewEventDraft.defaultWhen(on: week[0], now: late), NewEventDraft.defaultWhen(now: late))
    }

    func testEditGroupSavesNothingUnchanged() {
        let group = TownGroup(id: "g", name: "Joetown Sewing Circle")
        let start = EditGroupDraft(group, editors: [])
        var draft = start
        XCTAssertFalse(draft.canSave(from: start))
        draft.isPrivate = true
        XCTAssertTrue(draft.canSave(from: start))
    }
}
