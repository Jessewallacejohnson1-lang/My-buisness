//
//  ContactBubblesTests.swift
//  Block Party — "See who's on BlockParty", onboarding's Contacts step as bubbles (BP app onboarding 52): who has a
//  bubble and in what order, the name under it, when there is nobody to show, and a tick only after Send.
//

import MessageUI
import XCTest
@testable import BlockParty

@MainActor
final class ContactBubblesTests: XCTestCase {
    private func contact(_ name: String, given: String = "", photo: Bool = false, phone: String? = "555") -> PhoneContact {
        PhoneContact(id: "c:" + name, name: name, phone: phone, thumbnail: photo ? Data([1]) : nil, given: given)
    }

    private func neighbor(_ name: String, _ relation: Neighbor.Relation = .stranger) -> Neighbor {
        Neighbor(userId: "n:" + name, displayName: name, avatarUrl: nil, since: nil, relation: relation, mutualFriends: 0)
    }

    /// Neighbours you could still add come first, so they have the large spots; then contacts with a photo, then the
    /// rest A to Z; nine bubbles at most.
    func testNeighboursFirstThenPhotosThenAToZ() {
        // A to Z, as `ContactCodes.invite` hands them over.
        let invite = [contact("Abe"), contact("Bea", photo: true), contact("Cy", photo: true), contact("Dot")]
        let picked = ContactBubbles.pick(onApp: [neighbor("Sam", .friends), neighbor("Maya Larson"), neighbor("Heidi", .sent)],
                                         invite: invite)
        XCTAssertEqual(picked.map(\.name), ["Maya Larson", "Bea", "Cy", "Abe", "Dot"])
        XCTAssertEqual(picked.map { $0.neighbor != nil }, [true, false, false, false, false],
                       "a friend or a request already sent has no bubble")

        let many = (0..<14).map { contact("P\(String(format: "%02d", $0))") }
        XCTAssertEqual(ContactBubbles.pick(onApp: [neighbor("Maya")], invite: many).count, ContactBubbles.spots.count)
        XCTAssertEqual(ContactBubbles.spots.count, 9)
        XCTAssertEqual(ContactBubbles.spots.map(\.size), ContactBubbles.spots.map(\.size).sorted(by: >), "largest first")
    }

    /// The first name as the phone holds it; a contact with none ("Dad", a business) shows its whole name. A neighbour
    /// shows the first word of their BlockParty name.
    func testTheNameUnderABubble() {
        let picked = ContactBubbles.pick(onApp: [neighbor("Maya Larson")],
                                         invite: [contact("Brian Pfannenstein", given: "Brian"), contact("Dad"),
                                                  contact("Grandma Rose", given: "Grandma Rose")])
        XCTAssertEqual(picked.map(\.first), ["Maya", "Brian", "Dad", "Grandma Rose"])
    }

    /// The step is skipped when the phone holds nobody the check could find or Messages could text.
    func testNobodyToShow() {
        XCTAssertFalse(ContactBubbles.anyToShow([]))
        XCTAssertFalse(ContactBubbles.anyToShow([contact("Name only", phone: nil)]))
        XCTAssertTrue(ContactBubbles.anyToShow([contact("Abe")]))
        XCTAssertTrue(ContactBubbles.anyToShow([PhoneContact(id: "e", name: "Email only", phone: nil, thumbnail: nil,
                                                             emailCodes: ["code"])]))
    }

    /// An invite's tick: after Send, never after Cancel or a text that failed.
    func testATickOnlyAfterSend() {
        var ticks = 0
        MessagesComposer.finished(.cancelled) { ticks += 1 }
        MessagesComposer.finished(.failed) { ticks += 1 }
        XCTAssertEqual(ticks, 0)
        MessagesComposer.finished(.sent) { ticks += 1 }
        XCTAssertEqual(ticks, 1)
    }

    /// The check failed (no connection, nothing kept): the phone's own contacts still have their bubbles to invite.
    func testAFailedCheckStillHasTheInvites() async {
        let model = ContactsMatch(match: { _, _ in throw URLError(.notConnectedToInternet) }, kept: { nil })
        await model.show([PhoneContact(id: "c:Cy", name: "Cy", phone: "555", thumbnail: nil, phoneCodes: ["cy"]),
                          PhoneContact(id: "c:Abe", name: "Abe", phone: "556", thumbnail: nil, phoneCodes: ["abe"]),
                          PhoneContact(id: "c:Mail", name: "Mail only", phone: nil, thumbnail: nil, emailCodes: ["m"])])
        XCTAssertEqual(model.state, .failed)
        XCTAssertEqual(ContactBubbles.pick(onApp: [], invite: model.invitable).map(\.name), ["Abe", "Cy"])
    }

    /// Every spot is on the screen and clear of the telephone in the middle, of the words over it and, with its name,
    /// of the grey line under it: on Jesse's phone, a small one (the iPhone SE) and a large one.
    func testTheSpotsClearTheTelephone() {
        for size in [CGSize(width: 402, height: 874), CGSize(width: 375, height: 667), CGSize(width: 440, height: 956)] {
            let phone = ContactBubbles.telephone(in: size)
            for (index, spot) in ContactBubbles.spots.enumerated() {
                let frame = ContactBubbles.frame(spot, in: size)
                XCTAssertTrue(CGRect(origin: .zero, size: size).contains(frame), "spot \(index) at \(size)")
                XCTAssertGreaterThanOrEqual(frame.minY, ContactBubbles.wordsEnd, "spot \(index) under the words at \(size)")
                XCTAssertLessThanOrEqual(frame.maxY + ContactBubbles.name, size.height - ContactBubbles.foot,
                                         "spot \(index)'s name over the grey line at \(size)")
                // Partiful's small bubble sits over its telephone's top corner; none covers the middle of ours.
                XCTAssertFalse(frame.intersects(phone.insetBy(dx: phone.width * 0.3, dy: phone.height * 0.2)),
                               "spot \(index) at \(size)")
            }
        }
    }
}
