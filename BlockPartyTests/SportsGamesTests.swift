//
//  SportsGamesTests.swift
//  Today's games on Search's Sports page (BP app game-card 45): each chip's white pill says the start time, "Live" while
//  the game is on ("Live" and the score when one comes in), or "Final"; games on now come first and finished ones last, the read's order kept between. The list
//  behind the pill heads those on now, then each level, those over at the foot of theirs.
//

import SwiftUI
import XCTest
@testable import BlockParty

final class SportsGamesTests: XCTestCase {
    private func game(final: [Int]? = nil) -> Game {
        let finalJSON = final.map { "[\($0[0]), \($0[1])]" } ?? "null"
        let json = """
        {"sport": "Boys Basketball", "final": \(finalJSON),
         "teams": [{"name": "Sartell", "short": "Sartell"}, {"name": "Tech", "short": "Tech"}]}
        """
        return try! JSONDecoder().decode(Game.self, from: Data(json.utf8))
    }

    private func card(_ title: String, at time: String, final: [Int]? = nil) -> FeedCardItem {
        var card = FeedCardItem(id: title, title: title, dateChip: "", metaLine: "", image: .fallback, recurrence: nil,
                                goingCount: 0, goingAvatars: [], likeCount: 0, isLiked: false, isJoined: false)
        card.eventDate = "2026-12-08"
        card.startTime = time
        card.game = game(final: final)
        return card
    }

    /// 7:30 PM in St. Joseph on 2026-12-08.
    private var evening: Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = Town.timeZone
        return calendar.date(from: DateComponents(year: 2026, month: 12, day: 8, hour: 19, minute: 30))!
    }

    /// While a row on Search loads, its shapes run past the screen's edge but never widen the page: Sports opened 568 pt
    /// wide, its Back arrow off the screen, and jumped into place once the games landed (Jesse, 2026-12-29).
    @MainActor
    func testARowStillLoadingIsNoWiderThanTheScreen() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "SportsGamesTests"))
        let model = SearchModel(supabase: Supabase(auth: FakeTokenProvider(), send: FakeServer().send), defaults: defaults)
        XCTAssertNil(model.games)
        func width(_ view: some View) -> CGFloat {
            UIHostingController(rootView: view).sizeThatFits(in: CGSize(width: 402, height: 2000)).width
        }
        XCTAssertEqual(width(SportsGames().environment(model)), 402)
        for kind in [SearchItem.Kind.event, .business] { XCTAssertEqual(width(ShelfSkeleton(kind: kind)), 402, "\(kind)") }
    }

    @MainActor
    func testThePillSaysTheTimeNowOrFinal() {
        let later = card("Later", at: "9 PM"), on = card("On", at: "7 PM"), over = card("Over", at: "4 PM", final: [61, 58])
        XCTAssertEqual(GameChip.status(later, game: later.game!, at: evening).text, "9 PM")
        XCTAssertNil(GameChip.status(later, game: later.game!, at: evening).dot)
        XCTAssertEqual(GameChip.status(on, game: on.game!, at: evening).text, "Live")
        XCTAssertEqual(GameChip.status(on, game: on.game!, at: evening).dot, Hue.now)
        XCTAssertEqual(GameChip.status(over, game: over.game!, at: evening).text, "Final")
        XCTAssertEqual(GameChip.spoken(on, game: on.game!, at: evening), "Sartell vs Tech, Boys Basketball, Live")
    }

    @MainActor
    func testGamesOnNowComeFirstAndFinishedOnesLast() {
        let games = [card("Followed, later", at: "9 PM"), card("Over", at: "4 PM", final: [61, 58]),
                     card("On", at: "7 PM"), card("Later", at: "9:15 PM")]
        XCTAssertEqual(SportsGames.order(games, live: nil, at: evening).map(\.title),
                       ["On", "Followed, later", "Later", "Over"])
    }

    @MainActor
    func testTheListGivesOnNowThenEachLevelWithThoseOverAtItsFoot() {
        let games = [card("College later", at: "9 PM"), card("High school over", at: "4 PM", final: [61, 58]),
                     card("High school on", at: "7 PM"), card("High school later", at: "9:15 PM"),
                     card("Middle school later", at: "8 PM")]
        let levels = ["College later": 1, "High school over": 2, "High school on": 2, "High school later": 2,
                      "Middle school later": 3]
        let sections = GamesTodayPage.sections(games, levels: levels, live: nil, at: evening)
        XCTAssertEqual(sections.map(\.title), ["Live", "College", "High school", "Middle school"])
        XCTAssertEqual(sections.map { $0.items.map(\.title) },
                       [["High school on"], ["College later"], ["High school later", "High school over"],
                        ["Middle school later"]])
    }
}
