//
//  FriendsTabTests.swift
//  BlockPartyTests — what the Friends tab works out for itself from the session's models (BP app codebase-health-4
//  04): Friends are going, the Town feed's cards then the calendar's friend games; the page's rows and the faces row's
//  contacts (friends 21).
//

import XCTest
@testable import BlockParty

@MainActor
final class FriendsTabTests: XCTestCase {
    private let sam = FeedFriend(name: "Sam", photo: nil)
    private let ana = FeedFriend(name: "Ana", photo: nil)
    private let day = Town.day(Date().addingTimeInterval(2 * 86_400))

    private func event(_ id: String, game: Bool, friends: [FeedFriend]) -> DailyEvent {
        var row = UpcomingEvent(id: id, title: id, eventDate: day, startTime: "7 PM", location: nil, goingCount: 0,
                                createdAt: "")
        if game {
            row.game = try! JSONDecoder().decode(Game.self, from: Data("""
            {"sport": "Hockey", "teams": [{"name": "Apollo", "short": "Apollo"}, {"name": "Sartell", "short": "Sartell"}]}
            """.utf8))
        }
        var event = YouCalendar.event(from: row)!
        event.item.hostName = "Apollo"
        event.item.friendsGoing = friends
        return event
    }

    /// The feed's cards first, then each game a friend is Going to that the feed leaves out: never one the feed
    /// shows, one you hid, or one no friend is going to.
    func testFriendsAreGoingIsTheFeedThenItsMissingFriendGames() async throws {
        let calendar = EventCalendarModel(supabase: Supabase(auth: FakeTokenProvider(), send: FakeServer().send))
        let concert = event("concert", game: false, friends: [sam])
        calendar.show([event("in-feed", game: true, friends: [sam]), event("game", game: true, friends: [ana]),
                       event("hidden", game: true, friends: [ana]), event("no-friends", game: true, friends: []),
                       concert], now: Date())
        let hides = FeedHides(choose: { _ in nil }, readMuted: { [] }, deletePost: { _ in })
        await hides.hide(id: "hidden", host: "Apollo", mute: false)
        await hides.hide(id: "elsewhere", host: "Library", mute: false)
        let feed = [concert.item, try XCTUnwrap(calendar.events?.first { $0.id == "in-feed" }).item]

        let cards = FriendsHomePage.cards(feed: feed, hides: hides, calendar: calendar, now: Date())

        XCTAssertEqual(cards.map(\.id), ["concert", "in-feed", "game"])
    }

    private func person(_ name: String, _ relation: Neighbor.Relation = .friends) -> Neighbor {
        Neighbor(userId: name, displayName: name, avatarUrl: nil, since: nil, relation: relation, mutualFriends: 0)
    }

    /// Friends 21 (Jesse picked A): with nobody yet, no Invite friends line; the ways-in card comes first and Suggested
    /// for you under it, five at most. With friends, the card goes back to the foot.
    func testNobodyYetPutsTheWaysCardOverSuggestions() {
        let suggested = (1...7).map { person("s\($0)", .stranger) }
        XCTAssertEqual(FriendsHomePage.pageRowIDs(suggested: suggested),
                       ["ways", "title:Suggested for you"] + (1...5).map { "suggestion:s\($0)" })
        XCTAssertEqual(FriendsHomePage.pageRowIDs(), ["ways"], "nobody and no suggestions: the card alone")
        XCTAssertEqual(FriendsHomePage.pageRowIDs(friends: [person("ana")], suggested: [person("s1", .stranger)]),
                       ["title:Your friends", "friend:ana", "title:Suggested for you", "suggestion:s1", "ways"])
    }

    /// The faces row's contacts: only those with a phone number, a photo first then A to Z, a number saved twice once,
    /// twenty at most.
    func testFacesRowShowsPhotoContactsFirst() {
        func contact(_ name: String, phone: String?, photo: Bool, code: String? = nil) -> PhoneContact {
            PhoneContact(id: name, name: name, phone: phone, thumbnail: photo ? Data([1]) : nil,
                         phoneCodes: [code ?? name])
        }
        let picked = FriendsFacesPick.contacts([
            contact("Zoe", phone: "1", photo: true), contact("Amy", phone: "2", photo: false),
            contact("Ben", phone: nil, photo: true), contact("Cal", phone: "3", photo: true),
            contact("Cal again", phone: "3", photo: true, code: "Cal"),
        ])
        XCTAssertEqual(picked.map(\.name), ["Cal", "Zoe", "Amy"])
        let many = (0..<30).map { contact(String(format: "P%02d", $0), phone: "\($0)", photo: false) }
        XCTAssertEqual(FriendsFacesPick.contacts(many).count, 20)
    }
}
