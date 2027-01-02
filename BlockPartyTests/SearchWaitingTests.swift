//
//  SearchWaitingTests.swift
//  BlockPartyTests — the one thing that waits under Search's field (`SearchWaiting`, BP app backlog 148): the order, the
//  X until the town's midnight, and the bell row it takes.
//

import XCTest
@testable import BlockParty

@MainActor
final class SearchWaitingTests: XCTestCase {

    private let kim = Neighbor(userId: "kim", displayName: "Kim Thao", avatarUrl: nil, since: nil, relation: .stranger,
                               mutualFriends: 0)
    private var notice: BellRow { .item(HelloItem(what: .accepted(kim), at: town(28, 9))) }

    /// December 2026, in the town's own time.
    private func town(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        Town.gregorian.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
    }

    private func event(_ id: String, photo: Bool = true) -> DailyEvent {
        let item = FeedCardItem(UpcomingEvent(id: id, title: id, eventDate: "2026-12-29", startTime: "7 PM", location: "Town",
                                              goingCount: 0, createdAt: "",
                                              imageUrl: photo ? "https://example.com/\(id).jpg" : nil))
        return DailyEvent(item: item, starts: town(29, 19), ends: town(29, 21))
    }

    func testOneThingAtATimeInJessesOrder() {
        func next(_ requests: [Neighbor], _ notice: BellRow?, _ going: [DailyEvent], _ suggested: [Neighbor]) -> Int? {
            SearchWaiting.next(requests: requests, notice: notice, going: going, suggested: suggested)?.rank
        }
        XCTAssertEqual(next([kim], notice, [event("a")], [kim]), 0, "a friend request")
        XCTAssertEqual(next([], notice, [event("a")], [kim]), 1, "then a notification")
        XCTAssertEqual(next([], nil, [event("a")], [kim]), 2, "then a friend who is going")
        XCTAssertEqual(next([], nil, [], [kim]), 3, "then suggested friends")
        XCTAssertNil(next([], nil, [], []), "nothing: the tiles have the page")
    }

    func testAFriendsEventWithAPictureComesBeforeOneWithout() {
        func going(_ events: [DailyEvent]) -> String? {
            SearchWaiting.next(requests: [], notice: nil, going: events, suggested: [])?.id
        }
        XCTAssertEqual(going([event("bare", photo: false), event("soon"), event("later")]), "going:soon")
        XCTAssertEqual(going([event("bare", photo: false)]), "going:bare")
        // Its place's cover is no picture of it (town-feed 111).
        var gym = event("gym").item
        gym.place = gym.image
        gym.placeCover = true
        let covered = DailyEvent(item: gym, starts: town(29, 19), ends: town(29, 21))
        XCTAssertEqual(going([covered, event("later")]), "going:later")
        XCTAssertEqual(going([covered]), "going:gym")
    }

    /// The X on a friend's Event leaves nothing in its place until the town's midnight, and never hides a request.
    func testTheXHoldsUntilTomorrow() {
        let kept = SearchWaiting.going(event("a")).putAway(by: "sam", now: town(28, 14))
        func next(_ requests: [Neighbor] = [], as account: String? = "sam", at now: Date) -> Int? {
            SearchWaiting.next(requests: requests, notice: nil, going: [event("a")], suggested: [kim],
                               below: SearchWaiting.below(kept, account: account, now: now))?.rank
        }
        XCTAssertNil(next(at: town(28, 14)), "nor do suggested friends take its place")
        XCTAssertNil(next(at: town(28, 23, 59)))
        XCTAssertEqual(next(at: town(29, 0)), 2, "tomorrow")
        XCTAssertEqual(next([kim], at: town(28, 15)), 0, "someone asked since")
        XCTAssertEqual(next(as: "luke", at: town(28, 15)), 2, "another account's page is its own")
        XCTAssertEqual(SearchWaiting.below("", account: nil, now: town(28, 14)), .max)
    }

    /// The bell row is the newest the dot is on for: nothing the page or the hello pill has shown.
    func testOnlyWhatIsNewWaits() async {
        let keep = UserDefaults(suiteName: "SearchWaitingTests")!
        addTeardownBlock { UserDefaults().removePersistentDomain(forName: "SearchWaitingTests") }
        let change = Notice(event: UpcomingEvent(id: "hike", title: "Hike", eventDate: "2099-01-01", startTime: "7 PM",
                                                 location: "Town", goingCount: 0, createdAt: ""),
                            changedAt: town(28, 8), movedFrom: nil, followed: nil, followedLogo: nil)
        let notices = Notices(read: { [change] }, keep: keep)
        XCTAssertNil(notices.newest([]), "nothing read yet")
        await notices.refresh(now: town(28, 10))
        XCTAssertEqual(notices.newest([])?.id, "change:hike")
        var item = HelloItem(what: .accepted(kim), at: town(28, 9))
        XCTAssertEqual(notices.newest([item])?.id, item.id, "the newer of the two")
        item.told = true
        XCTAssertEqual(notices.newest([item])?.id, "change:hike", "the pill said it")
        notices.opened()
        XCTAssertNil(notices.newest([item]), "the bell's page was opened")
    }
}
