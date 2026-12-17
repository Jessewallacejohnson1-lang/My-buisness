//
//  FriendsTabTests.swift
//  BlockPartyTests — what the Friends tab works out for itself from the session's models (BP app codebase-health-4
//  04): Friends are going, the Town feed's cards then the calendar's friend games, and the Week's faces from both.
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
        XCTAssertEqual(DailyWeek.friendsGoing(in: cards)[day], [sam, ana],
                       "the Week's faces: the feed's friend, then the one only a game brings, each once")
    }
}
