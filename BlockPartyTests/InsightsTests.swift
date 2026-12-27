//
//  InsightsTests.swift
//  Block Party — the Insights screens' numbers and words (BP app business-accounts 11): the server's answer decodes,
//  the change from the period before shows "—" until there is one, the sort chips order the Content rows, and the
//  audience's words.
//

import XCTest
@testable import BlockParty

@MainActor
final class InsightsTests: XCTestCase {
    /// Bad Habit Brewing's real 30-day read (Dec 8, 2026), as the server sent it.
    private func badHabit(_ days: Int = 30) throws -> Insights {
        let url = try XCTUnwrap(Bundle.main.url(forResource: "insights-bad-habit", withExtension: "json"))
        let all = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        let one = try JSONSerialization.data(withJSONObject: XCTUnwrap(all["\(days)"]))
        return try Supabase.decode(one)
    }

    func testTheServersAnswerDecodesWithTheHandCountsNumbers() throws {
        let read = try badHabit()
        // The hand count (business-accounts assets/11-hand-query-bad-habit.sql), Nov 8 to Dec 7.
        XCTAssertEqual(read.now.views, 122)
        XCTAssertEqual(read.now.eventViews + read.now.newsViews, read.now.views)
        XCTAssertEqual(read.now.people, 4)
        XCTAssertEqual(read.now.netFollowers, 1)
        XCTAssertEqual(read.byDay.count, 30)
        XCTAssertEqual(read.byDay.map(\.views).reduce(0, +), read.now.views)
        XCTAssertNil(read.before, "the period before Nov 8 wasn't all counted")
        XCTAssertNil(read.audience, "one follower")
        XCTAssertEqual(InsightsWords.range(read), "Nov 8 – Dec 7")
        // The change's "vs": the same number of days, ending the day before (business-accounts 25).
        XCTAssertEqual(InsightsWords.before(read), "Oct 9 – Nov 7")
        XCTAssertEqual(InsightsWords.before(try badHabit(7)), "Nov 24 – Nov 30")
        XCTAssertEqual(try badHabit(7).byDay.count, 7)
        XCTAssertEqual(try badHabit(90).byDay.count, 90)
    }

    func testTheChangeShowsADashUntilThereIsAPeriodBefore() {
        XCTAssertNil(InsightsWords.change(10, nil))
        XCTAssertNil(InsightsWords.change(10, 0), "nothing to compare with")
        XCTAssertEqual(InsightsWords.change(15, 10), 50)
        XCTAssertEqual(InsightsWords.change(5, 10), -50)
        XCTAssertEqual(InsightsWords.change(10, 10), 0)
        XCTAssertEqual(InsightsWords.signed(1), "+1")
        XCTAssertEqual(InsightsWords.signed(0), "0")
        XCTAssertEqual(InsightsWords.signed(-2), "-2")
    }

    /// Followers' change counts all followers, as Instagram's (business-accounts 26): the mock's 196 → 214 is 9.2%.
    func testFollowersChangeCountsAllFollowers() throws {
        XCTAssertEqual(InsightsWords.followerChange(214, net: 18).map(InsightsWords.percent), "9.2%")
        XCTAssertNil(InsightsWords.followerChange(18, net: 18), "no followers when the period began")
        XCTAssertEqual(InsightsWords.followerChange(150, net: 50).map(InsightsWords.percent), "50%")
        let drop = try XCTUnwrap(InsightsWords.followerChange(196, net: -18))
        XCTAssertLessThan(drop, 0)
        XCTAssertEqual(InsightsWords.percent(drop), "8.4%")
        XCTAssertEqual(InsightsWords.percent(9.96), "10%", "rounds to 10, so whole")
    }

    func testTheSortChipsOrderTheRowsAndTiesKeepTheServersOrder() throws {
        func item(_ id: String, day: String, views: Int, hearts: Int = 0, going: Int = 0) -> Insights.Item {
            Insights.Item(id: id, kind: "event", title: id, day: day, time: nil, image: nil, views: views, viewsAll: views,
                          peopleAll: 1, hearts: hearts, comments: 0, shares: 0, going: going, opens: 0)
        }
        let items = [item("a", day: "2026-11-01", views: 9), item("b", day: "2026-12-01", views: 3, hearts: 2),
                     item("c", day: "2026-11-15", views: 3, going: 1)]
        XCTAssertEqual(InsightsSort.views.sorted(items).map(\.id), ["a", "b", "c"])
        XCTAssertEqual(InsightsSort.latest.sorted(items).map(\.id), ["b", "c", "a"])
        XCTAssertEqual(InsightsSort.hearts.sorted(items).map(\.id), ["b", "a", "c"])
        XCTAssertEqual(InsightsSort.going.sorted(items).map(\.id), ["c", "a", "b"])
        XCTAssertEqual(InsightsSort.comments.sorted(items).map(\.id), ["a", "b", "c"])
    }

    func testAnEventsWhenAndTheBusiestHours() {
        let event = Insights.Item(id: "x", kind: "event", title: "Shop Small Market", day: "2026-11-28", time: "1:00 PM",
                                  image: nil, views: 1, viewsAll: 11, peopleAll: 2, hearts: 0, comments: 0, shares: 0,
                                  going: 0, opens: 2)
        XCTAssertEqual(InsightsWords.when(event).replacingOccurrences(of: "\u{202F}", with: " "), "Sat, Nov 28 · 1 PM")
        let vague = Insights.Item(id: "y", kind: "event", title: "Bonfire", day: "2026-11-28", time: "after dark",
                                  image: nil, views: 1, viewsAll: 1, peopleAll: 1, hearts: 0, comments: 0, shares: 0,
                                  going: 0, opens: 0)
        XCTAssertEqual(InsightsWords.when(vague), "Sat, Nov 28 · after dark", "as written")
        XCTAssertEqual(InsightsWords.day("2026-11-28"), "Nov 28")
        XCTAssertEqual(InsightsWords.busiest([2, 1, 1, 3, 6, 8, 9, 7]), "6 to 9 PM")
        XCTAssertEqual(InsightsWords.busiest([0, 0, 0, 0, 0, 0, 0, 5]), "9 PM to 12 AM")
        XCTAssertEqual(InsightsWords.busiest([0, 0, 0, 5, 0, 0, 0, 0]), "9 AM to 12 PM")
        XCTAssertNil(InsightsWords.busiest([0, 0, 0, 0, 0, 0, 0, 0]))
        // The busiest days too (business-accounts 20): Sunday first from the server, Monday first in words.
        let evening = [2, 1, 1, 3, 6, 8, 9, 7]
        XCTAssertEqual(InsightsWords.busiest(evening, days: [1, 0, 2, 0, 3, 9, 8]), "Fri and Sat, 6 to 9 PM")
        XCTAssertEqual(InsightsWords.busiest(evening, days: [9, 1, 0, 0, 0, 0, 8]), "Sat and Sun, 6 to 9 PM")
        XCTAssertEqual(InsightsWords.busiest(evening, days: [0, 0, 4, 0, 0, 0, 0]), "Tue, 6 to 9 PM", "one day with views")
        XCTAssertEqual(InsightsWords.busiest(evening, days: [0, 5, 5, 5, 0, 0, 0]), "Mon and Tue, 6 to 9 PM", "a tie: earlier")
        XCTAssertEqual(InsightsWords.busiest(evening, days: [0, 0, 0, 0, 0, 0, 0]), "6 to 9 PM")
    }

    func testFollowersGrowthEndsAtTodaysCountAndFollowsWaitFor100() throws {
        let audience = Insights.Audience(follows: 3, unfollows: 1, followsByDay: [1, 0, -1, 2], ages: [], women: nil,
                                         men: nil, activeTimes: [], activeDays: [])
        XCTAssertEqual(InsightsWords.growth(audience, followers: 110), [109, 109, 108, 110])
        // Under 100 followers the Net followers line lies flat: one follower could be pointed at.
        let read = try badHabit()
        XCTAssertEqual(InsightsMetric.netFollowers.series(read), Array(repeating: 0, count: 30))
        XCTAssertEqual(InsightsMetric.views.series(read), read.byDay.map(\.views))
    }
}
