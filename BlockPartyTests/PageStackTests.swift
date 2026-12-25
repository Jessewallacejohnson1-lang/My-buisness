//
//  PageStackTests.swift
//  The pages the shell pushes open inside an iPhone's stack (BP app backlog 136). An iPhone's main thread has 1008 KB of stack, the
//  simulator's 8 MB, so a page too tall for the phone opens here and closes the app there. This opens each page on the
//  shell's own stack and measures how deep the main thread went.
//

import SwiftUI
import XCTest
@testable import BlockParty

@MainActor
final class PageStackTests: XCTestCase {
    /// What a page may use here: well under the iPhone's 1008 KB, as iOS 27 on the phone goes deeper than this
    /// simulator's iOS.
    private nonisolated static let limit = 512
    /// A chat measured 600 KB on 2026-12-25 and has closed no app: it may not grow much.
    private nonisolated static let chatLimit = 700

    private let phoneName = "PageStackTests.\(UUID().uuidString)"
    private var window: UIWindow?

    override func tearDown() async throws {
        window?.isHidden = true
        window = nil
        UserDefaults(suiteName: phoneName)?.removePersistentDomain(forName: phoneName)
        try await super.tearDown()
    }

    func testAGroupYouRunFits() throws { try assertFits("a Group you run", TownGroup.sample(admin: "requests")) }
    func testAGroupYouAreInFits() throws { try assertFits("a Group you are in", TownGroup.sample(admin: "member")) }
    func testAGroupYouAreOutsideFits() throws { try assertFits("a Group you're outside", TownGroup.sample(admin: "outsider")) }
    func testAGameFits() throws { try assertFits("a game", event(game: game(photo: false), photo: false)) }
    func testAGameWithAPhotoFits() throws { try assertFits("a game with a photo", event(game: game(photo: true), photo: false)) }
    func testAnEventWithAPhotoFits() throws { try assertFits("an Event with a photo", event(game: nil, photo: true)) }
    func testAnEventWithNoPhotoFits() throws { try assertFits("an Event with no photo", event(game: nil, photo: false)) }
    func testANeighboursPageFits() throws { try assertFits("a neighbour", XCTUnwrap(Neighbor.samples.first)) }
    func testYourProfileFits() throws { try assertFits("your Profile", ProfileRoute()) }
    func testATeamsPageFits() throws { try assertFits("a team", XCTUnwrap(game(photo: false).teams.first)) }

    func testAPlacesPageFits() throws {
        var place = SearchItem(id: "p:1", kind: .restaurant, name: "Flour & Flower")
        place.sub = "Bakery"
        place.photos = [PlacePicture(url: try XCTUnwrap(Self.picture), kind: .photo)]
        try assertFits("a Place", PlaceRoute(item: place))
    }
    func testTheTownsPageFits() throws { try assertFits("the Town's page", TownPageKind.town) }
    func testTheCitysPageFits() throws { try assertFits("the City's page", TownPageKind.city) }
    func testANewsPageFits() throws {
        try assertFits("a News", NewsRoute(news: TownNews(id: "n", place: "The Wandering Cow", words: "Four scoops for $5 on Fridays.",
                                                          post: try XCTUnwrap(URL(string: "https://x.test/p")), leavesAt: .distantFuture)))
    }
    func testMessagesFits() throws { try assertFits("Messages", ChatRoute.messages) }
    func testAChatFits() throws { try assertFits("a chat", ChatRoute.person(try XCTUnwrap(Neighbor.samples.first)), under: Self.chatLimit) }
    func testAGroupChatFits() throws { try assertFits("a Group's chat", ChatRoute.groupChat(TownGroup.sample(admin: "member")), under: Self.chatLimit) }
    func testTheBellFits() throws { try assertFits("the bell", NotificationsRoute()) }
    func testTheEventCalendarFits() throws { try assertFits("the Event calendar", CalendarRoute(day: .now)) }
    func testGoingFits() throws { try assertFits("Going", GoingRoute()) }
    func testTodayFits() throws { try assertFits("Today", TodayRoute()) }
    func testFollowingFits() throws { try assertFits("Following", FollowingRoute()) }
    func testInsightsFits() throws { try assertFits("Insights", InsightsRoute()) }
    func testATagsPageFits() throws { try assertFits("a tag", TagRoute(tag: "pizza")) }
    func testASearchTilesPagesFit() throws {
        for chip in SearchChip.allCases where chip != .all { try assertFits("Search's \(chip.title)", chip) }
    }
    func testFriendsPagesFit() throws {
        for route in [FriendsRoute.contacts, .allFriends, .groups, .requests, .followers] { try assertFits("Friends \(route)", route) }
    }

    // MARK: Opening a page

    @Observable final class Path { var path = NavigationPath() }

    /// The shell's one stack and what it hands every page (RootView), over an empty first page.
    private struct Shell: View {
        let session: AppSession
        @Bindable var open: Path
        @State private var sync = CalendarSync()

        var body: some View {
            NavigationStack(path: $open.path) {
                Color.clear.toolbar(.hidden, for: .navigationBar).modifier(ShellPages(session: session))
            }
            .environment(\.hostOpener, session.opener.hostDoor)
            .environment(\.viewOnMap, session.opener.mapDoor)
            .environment(session.opener)
            .environment(session.profile)
            .environment(session.calendar)
            .environment(session.actions)
            .environment(\.feedViews, session.townFeed.views)
            .environment(session.liveGames)
            .environment(session.notices)
            .environment(session.friendsBook)
            .environment(session.chats)
            .environment(session.owner)
            .environment(session.townFeed)
            .environment(session.searchModel)
            .environment(sync)
            .environment(session.you)
            .environment(session.groups)
            .environment(session.eventOfTheDay)
            .environment(session.dayPicks)
            .environmentObject(AuthStore.shared)
        }
    }

    private func assertFits(_ name: String, _ value: some Hashable, under limit: Int = limit, line: UInt = #line) throws {
        let phone = try XCTUnwrap(UserDefaults(suiteName: phoneName))
        let client = Supabase(auth: FakeTokenProvider(), mode: .samples(refuse: false))
        let session = AppSession(profile: ProfileModel(supabase: client, phone: phone), supabase: client, phone: phone)
        let open = Path()
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.rootViewController = UIHostingController(rootView: Shell(session: session, open: open))
        window.makeKeyAndVisible()
        self.window = window
        turn(0.5)

        let used = Self.stackUsed {
            open.path.append(value)
            turn(1.5)
        }
        print("PageStack: \(name) \(used) KB")
        XCTAssertGreaterThan(used, 60, "\(name) never opened, so nothing was measured", line: line)
        XCTAssertLessThan(used, limit, "\(name) uses \(used) KB of stack; the iPhone has 1008 in all", line: line)
    }

    private func turn(_ seconds: TimeInterval) { RunLoop.main.run(until: Date().addingTimeInterval(seconds)) }

    /// How many KB of the main thread's stack `work` went down: the free stack under here is filled with one byte, and
    /// the lowest one changed is how deep it got.
    @inline(never) private static func stackUsed(by work: () -> Void) -> Int {
        let clear = 32 << 10, room = 6 << 20
        var mark: UInt64 = 0
        let here = withUnsafeMutablePointer(to: &mark) { UInt(bitPattern: $0) } & ~15
        let bottom = UnsafeMutableRawPointer(bitPattern: here - UInt(room))!
        memset(bottom, 0xA5, room - clear)
        work()
        let words = bottom.assumingMemoryBound(to: UInt64.self)
        var low = 0
        while low < (room - clear) / 8, words[low] == 0xA5A5_A5A5_A5A5_A5A5 { low += 1 }
        return (room - low * 8) >> 10
    }

    // MARK: Samples

    private static let picture = Bundle.main.url(forResource: "millstream-arts-festival", withExtension: "jpg")

    private func game(photo: Bool) -> Game {
        let photoJSON = photo ? #", "photo": {"url": "https://x.test/a.jpg", "kind": "photo"}"# : ""
        let line = #"{"uni": "4", "name": "A. Player", "pos": "G", "pts": 9, "reb": 3, "ast": 2, "fg": "3-9", "tp": "1-4"}"#
        let box = "{\"rows\": [\(line)], \"total\": \(line)}"
        let json = """
        {"sport": "Girls Basketball", "occasion": "Homecoming"\(photoJSON), "final": [61, 55],
         "plays": [{"id": "1", "text": "Layup by A. Player", "period": "Q4", "clock": "4:12", "side": 0, "score": [61, 55]}],
         "players": [\(box), \(box)],
         "teams": [{"name": "Apollo", "short": "Apollo"}, {"name": "Tech", "short": "Tech"}]}
        """
        return try! JSONDecoder().decode(Game.self, from: Data(json.utf8))
    }

    private func event(game: Game?, photo: Bool) -> FeedCardItem {
        var item = FeedCardItem(id: "page-stack", title: "Apollo vs Tech", dateChip: "", metaLine: "",
                                image: photo ? Self.picture.map { .eventPhoto($0) } ?? .fallback : .fallback,
                                recurrence: "Every Tuesday", hostName: "Apollo High School", goingCount: 4, goingAvatars: [],
                                likeCount: 2, isLiked: false, isJoined: false, eventDate: "2030-11-15", startTime: "7 PM",
                                location: "Apollo High School, St. Cloud",
                                description: "Doors open at 6. Bring a friend.", price: "From $7")
        item.game = game
        return item
    }
}
