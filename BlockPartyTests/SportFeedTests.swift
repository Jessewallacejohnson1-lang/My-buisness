//
//  SportFeedTests.swift
//  Block Party — a sport's own feed (BP app school-search 15): `sport_feed`'s answer read, the tabs that show, each
//  tab's rows, which game gets the photo card, the day words, and the sport words the read answers.
//

import XCTest
@testable import BlockParty

@MainActor
final class SportFeedTests: XCTestCase {
    /// Noon in St. Joseph on Wednesday, Dec 30, 2026.
    private let now = Date(timeIntervalSince1970: 1_798_653_600)

    private func card(_ id: String, _ day: String, game: Bool = true, final: Bool = false) -> String {
        let teams = #"{"sport":"Boys Basketball","teams":[{"name":"Apollo"},{"name":"Sartell"}]\#(final ? #","final":[61,58]"# : "")}"#
        return #"""
        {"id":"\#(id)","title":"\#(id)","event_date":"\#(day)","start_time":"7 PM","going_count":0,
         "created_at":"2026-12-01T16:00:00+00:00"\#(game ? #","game":"# + teams : "")}
        """#
    }

    private func story(_ id: String) -> String {
        #"""
        {"id":"\#(id)","title":"Sartell girls beat Albany 71-53","image_url":null,"source_name":"St. Cloud LIVE",
         "created_at":"2026-12-29T14:00:00+00:00","leaves_at":"2027-01-28T14:00:00+00:00","place_picture":null,
         "description":"Photo gallery.","kind":"news","source_url":"https://example.com/\#(id)","poster":null,
         "heart_count":0,"hearted":false}
        """#
    }

    /// Basketball as the read sends it: three games today, one tomorrow and a college game Saturday; two finals; a meet
    /// to watch Saturday and a league to join; two News.
    private func basketball() throws -> SportFeed {
        let games = [("g1", "2026-12-30", 2), ("g2", "2026-12-30", 1), ("g3", "2026-12-30", 2), ("g4", "2026-12-31", 2),
                     ("g5", "2027-01-02", 1)].map { #"{"card":\#(card($0.0, $0.1)),"level":\#($0.2)}"# }
        let scores = [("s1", "2026-12-29"), ("s2", "2026-12-27")].map { #"{"card":\#(card($0.0, $0.1, final: true)),"level":2}"# }
        let events = [#"{"card":\#(card("meet", "2027-01-02", game: false)),"watch":true}"#,
                      #"{"card":\#(card("league", "2027-01-05", game: false)),"watch":false}"#,
                      #"{"card":{"id":"broken"},"watch":false}"#]
        let json = #"{"games":[\#(games.joined(separator: ","))],"scores":[\#(scores.joined(separator: ","))],"#
            + #""events":[\#(events.joined(separator: ","))],"news":[\#(story("n1")),\#(story("n2"))]}"#
        return try CommunityAPI.sportFeedRows(Data(json.utf8))
    }

    private func words(_ rows: [SportFeed.Row]) -> [String] {
        rows.map { row in
            switch row {
            case .day(let day, let after): "\(day) / \(after)"
            case .head(let words): words
            case .photo(let card): "photo \(card.id)"
            case .small(let card): "small \(card.id)"
            case .event(let card): "event \(card.id)"
            case .news(let news): "news \(news.id)"
            }
        }
    }

    func testTheAnswerReadsAndABrokenRowIsLeftOut() throws {
        let feed = try basketball()
        XCTAssertEqual(feed.games.map(\.id), ["g1", "g2", "g3", "g4", "g5"])
        XCTAssertEqual(feed.games.map(\.level), [2, 1, 2, 2, 1])
        XCTAssertEqual(feed.scores.first?.item.game?.final, [61, 58])
        XCTAssertEqual(feed.events.map(\.id), ["meet", "league"], "the row that doesn't decode is left out")
        XCTAssertEqual(feed.watching.map(\.id), ["meet"])
        XCTAssertEqual(feed.joining.map(\.id), ["league"])
        XCTAssertEqual(feed.news.map(\.id), ["n1", "n2"])
    }

    /// A varsity game's lower games come with it, in the read's order, and a broken one is left out; a read without them
    /// (the database before school-search 17) has none.
    func testAVarsityGameHoldsItsLowerGames() throws {
        func lower(_ level: String, _ card: String) -> String { #"{"level":"\#(level)","card":\#(card)}"# }
        let levels = [lower("JV", card("jv", "2026-12-31")), lower("B-squad", #"{"id":"broken"}"#), lower("C-squad", card("c", "2026-12-31"))]
        let json = #"{"games":[{"card":\#(card("g1", "2026-12-31")),"level":2,"levels":[\#(levels.joined(separator: ","))]},"#
            + #"{"card":\#(card("g2", "2026-12-31")),"level":2}],"scores":[],"events":[],"news":[]}"#
        let feed = try CommunityAPI.sportFeedRows(Data(json.utf8))
        XCTAssertEqual(feed.games.map { $0.levels.map(\.name) }, [["JV", "C-squad"], []])
        XCTAssertEqual(feed.games[0].levels.map(\.id), ["jv", "c"])
        XCTAssertEqual(words(feed.rows(.games, now: now)), ["Tomorrow / Thursday", "small g1", "small g2"],
                       "a lower game is no row of its own")
    }

    /// "JV, C-squad · 7 PM": the time only when they all start together and have one.
    func testTheLineOfLowerGames() throws {
        func level(_ name: String, _ time: String?) throws -> SportLevel {
            let start = time.map { #""\#($0)""# } ?? "null"
            let json = #"{"id":"\#(name)","title":"\#(name)","event_date":"2026-12-31","start_time":\#(start),"going_count":0,"#
                + #""created_at":"2026-12-01T16:00:00+00:00"}"#
            return SportLevel(name: name, item: FeedCardItem(try Supabase.decode(Data(json.utf8), as: UpcomingEvent.self)))
        }
        let together = SportLevel.line([try level("JV", "5:45 PM"), try level("C-squad", "5:45 PM")])
        XCTAssertEqual([together.names, together.time], ["JV, C-squad", "5:45 PM"])
        XCTAssertNil(SportLevel.line([try level("JV", "5:45 PM"), try level("C-squad", "4 PM")]).time)
        XCTAssertEqual(SportLevel.line([try level("JV", "2 PM"), try level("JV", "4 PM")]).names, "JV", "a doubleheader names it once")
        XCTAssertNil(SportLevel.line([try level("JV", "5:45 PM"), try level("C-squad", nil)]).time)
        XCTAssertNil(SportLevel.line([try level("JV", nil)]).time)
    }

    /// All, top down, as the mock: today's top game on the photo card, today's others, one News, yesterday's finals,
    /// each later day with its Events to watch, one more News, the Events to join.
    func testAllReadsTopDownAsTheMock() throws {
        XCTAssertEqual(words(try basketball().rows(.all, now: now)), [
            "photo g1",
            "Today / Wednesday", "photo g2", "small g3",
            "news n1",
            "Yesterday / Tuesday", "small s1",
            "Tomorrow / Thursday", "small g4",
            "Saturday / Jan 2", "photo g5", "event meet",
            "news n2",
            "Events", "event league",
        ])
    }

    /// With no game today, the page still opens on games with its days in order: the first News waits under the first
    /// coming day, and yesterday's finals stay on Scores.
    func testWithNoGameTodayThePageOpensOnGames() throws {
        var feed = try basketball()
        feed.games.removeAll { $0.day == "2026-12-30" }
        XCTAssertEqual(words(feed.rows(.all, now: now)), [
            "Tomorrow / Thursday", "small g4",
            "news n1",
            "Saturday / Jan 2", "photo g5", "event meet",
            "news n2",
            "Events", "event league",
        ])
    }

    /// Today's top game is the first in the live order (on now first, those over last), not the read's.
    func testTodaysTopGameFollowsTheLiveOrder() throws {
        let rows = try basketball().rows(.games, now: now) { $0.reversed() }
        XCTAssertEqual(Array(words(rows).prefix(4)), ["photo g3", "Today / Wednesday", "photo g2", "small g1"])
    }

    func testEachTabsRows() throws {
        let feed = try basketball()
        XCTAssertEqual(words(feed.rows(.games, now: now)), [
            "photo g1", "Today / Wednesday", "photo g2", "small g3", "Tomorrow / Thursday", "small g4",
            "Saturday / Jan 2", "photo g5", "event meet",
        ])
        XCTAssertEqual(words(feed.rows(.scores, now: now)),
                       ["Yesterday / Tuesday", "small s1", "Sunday / Dec 27", "small s2"], "finals are small cards")
        XCTAssertEqual(words(feed.rows(.news, now: now)), ["news n1", "news n2"])
        XCTAssertEqual(words(feed.rows(.events, now: now)), ["event league"])
        XCTAssertEqual(words(feed.rows(.teams, now: now)), [])
    }

    /// A sport with nothing by day opens on its Events (the mock's Soccer); its News waits under News.
    func testASportWithNoGamesOpensOnItsEvents() throws {
        var feed = try basketball()
        feed.games = []
        feed.scores = []
        feed.events = feed.joining
        XCTAssertEqual(words(feed.rows(.all, now: now)), ["Events", "event league"])
        XCTAssertEqual(SportFeed.tabs(feed), [.all, .news, .events, .teams])
    }

    func testTheTabsThatShow() throws {
        XCTAssertEqual(SportFeed.tabs(nil), [.all, .teams], "while it reads, or when it failed")
        XCTAssertEqual(SportFeed.tabs(try basketball()), SportFeed.Tab.allCases)
        XCTAssertEqual(SportFeed.tabs(SportFeed()), [.all, .teams])
        var meets = SportFeed()
        meets.events = try basketball().watching
        XCTAssertEqual(SportFeed.tabs(meets), [.all, .games, .teams], "a meet sport's meets are its Games")
    }

    /// The photo card for today's top game and each college or town game; the small card for the rest.
    func testThePhotoCardRule() throws {
        let feed = try basketball()
        let top = feed.top(now: now) { $0 }
        XCTAssertEqual(top?.id, "g1")
        XCTAssertEqual(feed.games.map { SportFeed.big($0, top: top) }, [true, true, false, false, true])
        XCTAssertNil(feed.top(now: now.addingTimeInterval(5 * 86_400)) { $0 }, "no game today, no top game")
    }

    func testTheDayWords() {
        XCTAssertEqual(SportFeed.dayWords("2026-12-30", now: now)?.day, "Today")
        XCTAssertEqual(SportFeed.dayWords("2026-12-29", now: now)?.after, "Tuesday")
        XCTAssertEqual(SportFeed.dayWords("2026-12-31", now: now)?.day, "Tomorrow")
        let later = SportFeed.dayWords("2027-01-04", now: now)
        XCTAssertEqual([later?.day, later?.after], ["Monday", "Jan 4"])
        XCTAssertNil(SportFeed.dayWords("not a day", now: now))
    }

    /// Every word a sport asks the read for is one `private.sport_words` answers: a sport added to `LocalSports.all`
    /// without its words in the migration would open with nothing.
    func testEverySportsWordsAreOnesTheReadAnswers() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        let sql = try String(contentsOf: root.appending(path: "supabase/migrations/20261230183122_sport_feed.sql"), encoding: .utf8)
        let list = try XCTUnwrap(sql.firstMatch(of: /w = any \(array\[([^\]]*)\]/)?.1)
        let answered = Set(list.matches(of: /'([a-z ]+)'/).map { String($0.1) })
        let asked = Set(LocalSports.all.flatMap(\.words))
        XCTAssertEqual(asked.subtracting(answered), [], "words the read would drop")
        XCTAssertEqual(LocalSports.words(of: "Swim & Dive"), ["swim", "swimming"])
        XCTAssertEqual(LocalSports.words(of: "Curling"), [])
    }
}
