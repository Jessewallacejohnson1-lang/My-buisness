//
//  EventCalendarModelTests.swift
//  BlockPartyTests — the Event calendar's own rules, without Search (BP app codebase-health-4 03): the account
//  change, and a day's games less your hides. The pill's kept read and the reader's order are in `TownFilesTests`.
//

import XCTest
@testable import BlockParty

@MainActor
final class EventCalendarModelTests: XCTestCase {
    /// Another account never sees the last one's friends Going on the Event calendar (BP app codebase-health-3 23): a
    /// read the last account sent never lands, and the new account's read lands even when its rows match.
    func testAnAccountChangeVoidsTheCalendarReadInFlight() async {
        final class Gate { var held = false; var open: (() -> Void)?; var empty = false }
        let gate = Gate()
        let rows = #"""
        [{"card":{"id":"e1","title":"Trivia night","event_date":"2026-10-12","start_time":"7 PM","going_count":1,
          "going":false,"created_at":"2026-10-06T16:08:20+00:00","friends_going":[{"name":"Anna","photo":null}]}}]
        """#
        let send = Supabase.Send { @MainActor request in
            // Only the year's read is held: the order's (feed-learns 24) answers at once, and finds no order in it.
            if gate.held && request.url!.lastPathComponent == "get_town_calendar" {
                await withCheckedContinuation { done in gate.open = { done.resume() } }
            }
            let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
            return (Data((gate.empty ? "[]" : rows).utf8), response)
        }
        let model = EventCalendarModel(supabase: Supabase(auth: FakeTokenProvider(), send: send))
        let friends = { model.events?.flatMap { $0.item.friendsGoing.map(\.name) } }

        gate.held = true
        let old = Task { await model.load() }
        while gate.open == nil { await Task.yield() }
        model.accountChanged()
        gate.open?()
        await old.value
        XCTAssertNil(model.events, "the last account's read never lands")

        gate.held = false
        await model.load()
        XCTAssertEqual(friends(), ["Anna"])
        model.accountChanged()
        XCTAssertEqual(friends(), [], "the last account's friends go at once")
        await model.load()
        XCTAssertEqual(friends(), ["Anna"], "the same rows, read as the new account, show its friends Going")

        model.accountChanged()
        gate.empty = true
        await model.load()
        XCTAssertEqual(model.events?.count, 0, "a new account with no Events never keeps the last one's")
    }

    /// Offline, a read that fails while a newer one is in flight still counts when that newer one is cancelled (the
    /// Town feed's Today leaving under a pushed page): the Town's page showed its grey rows for good (BP app
    /// codebase-health-5 08).
    func testAFailedReadCountsWhenTheNewerOneIsCancelled() async {
        final class Gate { var calls = 0; var failFirst: (() -> Void)?; var secondSent = false }
        let gate = Gate()
        let send = Supabase.Send { @MainActor request in
            guard request.url!.lastPathComponent == "get_town_calendar" else { throw URLError(.notConnectedToInternet) }
            gate.calls += 1
            if gate.calls == 1 {
                await withCheckedContinuation { done in gate.failFirst = { done.resume() } }
                throw URLError(.notConnectedToInternet)
            }
            gate.secondSent = true
            try await Task.sleep(for: .seconds(60))
            throw URLError(.notConnectedToInternet)
        }
        let model = EventCalendarModel(supabase: Supabase(auth: FakeTokenProvider(), send: send))
        let older = Task { await model.load() }
        while gate.failFirst == nil { await Task.yield() }
        let newer = Task { await model.load() }
        while !gate.secondSent { await Task.yield() }
        gate.failFirst?()
        await older.value
        XCTAssertFalse(model.failed, "no Couldn't load while the newer read is still out: it may yet land")
        newer.cancel()
        await newer.value
        XCTAssertNil(model.events)
        XCTAssertTrue(model.failed, "nothing kept and the read failed: Couldn't load, never grey rows for good")
    }

    private func game(_ id: String, day: String = "2027-01-09", host: String = "Apollo", friend: String? = nil) -> DailyEvent {
        var row = UpcomingEvent(id: id, title: id, eventDate: day, startTime: "7 PM", location: nil, goingCount: 0,
                                createdAt: "")
        row.game = try! JSONDecoder().decode(Game.self, from: Data("""
        {"sport": "Hockey", "teams": [{"name": "Apollo", "short": "Apollo"}, {"name": "Sartell", "short": "Sartell"}]}
        """.utf8))
        var event = YouCalendar.event(from: row)!
        event.item.hostName = host
        event.item.friendsGoing = friend.map { [FeedFriend(name: $0, photo: nil)] } ?? []
        return event
    }

    /// A day's games, less your hides, by one rule for the map, Search's small map and Friends are going (game-card 38,
    /// 42): a game you said Not interested to, one whose host you muted, and one the Town feed already shows all stay
    /// out; an Event that isn't a game is never one.
    func testADaysGamesLeaveOutWhatYouHidAndWhatTheFeedShows() async throws {
        let model = EventCalendarModel(supabase: Supabase(auth: FakeTokenProvider(), send: FakeServer().send))
        var bingo = game("bingo", friend: "Sam")
        bingo.item.game = nil
        model.show([game("kept", friend: "Sam"), game("hidden", friend: "Sam"), game("muted", host: "Sartell", friend: "Sam"),
                    game("in-feed", friend: "Sam"), game("no-friends"), game("next-day", day: "2027-01-10", friend: "Sam"),
                    bingo], now: Date())
        let hides = FeedHides(choose: { _ in nil }, readMuted: { [] }, deletePost: { _ in })
        await hides.hide(id: "hidden", host: "Apollo", mute: false)
        await hides.hide(id: "muted", host: "Sartell", mute: true)
        // A card showing Undo stays in (`FeedHides.isHidden`): a later hide ends the mute's Undo.
        await hides.hide(id: "elsewhere", host: "Library", mute: false)
        let feed = [try XCTUnwrap(model.events?.first { $0.id == "in-feed" }).item]

        XCTAssertEqual(model.games(on: "2027-01-09", without: feed, hides: hides).map(\.id).sorted(), ["kept", "no-friends"],
                       "the map's day")
        XCTAssertEqual(model.games(without: feed, hides: hides).map(\.id).sorted(), ["kept", "next-day", "no-friends"])
        XCTAssertEqual(model.friendGames(without: feed, hides: hides, now: Date()).map(\.id).sorted(), ["kept", "next-day"],
                       "Friends are going: a friend's, by the same rule")
        XCTAssertEqual(model.friendGames(without: feed, hides: hides, now: Town.midnight("2027-01-11")!).map(\.id), [],
                       "never one that's over")
    }

    /// Backlog 20: Not interested takes its Event off every screen the calendar feeds at once, Mute all its host's; the
    /// days follow.
    func testAHideLeavesTheCalendarAtOnce() {
        let model = EventCalendarModel(supabase: Supabase(auth: FakeTokenProvider(), send: FakeServer().send))
        model.show([game("kept"), game("hidden"), game("muted-1", host: "Sartell"), game("muted-2", host: "Sartell")],
                   now: Date())
        model.drop(FeedHide(id: "hidden", hostName: "Apollo", mute: false))
        model.drop(FeedHide(id: "muted-1", hostName: "Sartell", mute: true))
        XCTAssertEqual(model.events?.map(\.id), ["kept"])
        XCTAssertEqual(model.days?.values.flatMap { $0 }.map(\.id), ["kept"], "the Week's days too")
    }
}
