//
//  GroupCardFacesTests.swift
//  Block Party — the faces under each Group card on the Groups tab (BP app docs/plans/friends/issues/17).
//

import XCTest
@testable import BlockParty

final class GroupCardFacesTests: XCTestCase {
    private func face(_ first: String, friend: Bool) -> GroupFace {
        GroupFace(userId: first, displayName: "\(first) Brunner", friend: friend)
    }

    /// Friends by first name, two at most, then the rest counted; no friend in it, the count alone; under 3, no row.
    func testTheMembersWords() {
        let dale = face("Dale", friend: true), marlene = face("Marlene", friend: true)
        let sam = face("Sam", friend: true), ana = face("Ana", friend: false)
        XCTAssertEqual(GroupsTabCard.membersLine([dale, marlene, sam], count: 18), "Dale, Marlene and 16 others")
        XCTAssertEqual(GroupsTabCard.membersLine([dale, ana], count: 17), "Dale and 16 others")
        XCTAssertEqual(GroupsTabCard.membersLine([dale, marlene], count: 3), "Dale, Marlene and 1 other")
        XCTAssertEqual(GroupsTabCard.membersLine([ana], count: 12), "12 members")
        XCTAssertEqual(GroupsTabCard.membersLine([], count: 12), "12 members")
        XCTAssertNil(GroupsTabCard.membersLine([dale, marlene], count: 2))
    }

    /// `get_groups`' faces decode with whether each is a friend; a Group read without them has none, and a face that
    /// won't decode is left out.
    func testFacesFromGetGroups() throws {
        let json = """
        [{"id": "a", "name": "Lions", "member_count": 18, "faces": [
           {"user_id": "u1", "display_name": "Dale Brunner", "avatar_url": "https://x.test/d.jpg", "friend": true},
           {"display_name": "No Id"},
           {"user_id": "u2", "display_name": "Ana Samuels", "avatar_url": null, "friend": false}]},
         {"id": "b", "name": "Quilters"}]
        """
        let read: [TownGroup] = try Supabase.decode(Data(json.utf8))
        XCTAssertEqual(read[0].faces.map(\.userId), ["u1", "u2"])
        XCTAssertEqual(read[0].faces.map(\.friend), [true, false])
        XCTAssertEqual(read[0].faces.first?.avatarUrl, "https://x.test/d.jpg")
        XCTAssertEqual(read[1].faces, [])
    }
}
