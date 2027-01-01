//
//  SmallCardsTests.swift
//  BlockPartyTests — the Town feed's small cards and Going section (BP app town-feed 87).
//

import Combine
import SwiftUI
import XCTest
@testable import BlockParty

final class SmallCardsTests: XCTestCase {
    private func card(_ id: String, _ image: FeedCardImageSource = .fallback) -> FeedCardItem {
        FeedCardItem(id: id, title: id, dateChip: "", metaLine: "", image: image, recurrence: nil,
                     goingCount: 0, goingAvatars: [], likeCount: 0, isLiked: false, isJoined: false)
    }

    private func own(_ id: String) -> FeedCardItem {
        card(id, .eventPhoto(URL(string: "https://example.com/\(id).jpg")!))
    }

    private func big(_ cards: [FeedCardItem]) -> [String] {
        let ids = SmallCards.big(cards.map { ($0.id, $0) })
        return cards.map(\.id).filter(ids.contains)
    }

    /// The first with its own photo is big, then none for the next five Events; one with no photo never is.
    func testOneBigInEverySix() {
        let cards = [card("a"), own("b"), own("c"), own("d"), own("e"), own("f"), own("g"), own("h"), card("i")]
        XCTAssertEqual(big(cards), ["b", "h"])
        XCTAssertEqual(big([card("a"), card("b")]), [])
    }

    /// Its place's cover or a scene of its kind is not its own photo; games are not counted.
    func testOnlyItsOwnPhotoOrFlyerIsBig() {
        let place = FeedCardImageSource.placePhoto(URL(string: "https://example.com/p.jpg")!, credit: nil)
        var cover = card("cover", place)
        cover.place = place
        cover.placeCover = true
        var scene = card("scene", place)
        scene.scene = true
        var flyer = card("flyer", place)
        flyer.whole = true
        XCTAssertEqual(big([cover, scene, flyer]), ["flyer"])

        var game = own("game")
        game.game = try? JSONDecoder().decode(Game.self, from: Data("""
            {"sport": "Football", "teams": [{"name": "SJU", "short": "SJU"}, {"name": "Gustavus", "short": "Gustavus"}]}
            """.utf8))
        XCTAssertNotNil(game.game)
        // A game is neither big here nor one of the six: "b", five Events after "a", is big again.
        let cards = [own("a"), card("1"), card("2"), game, card("3"), card("4"), card("5"), own("b")]
        XCTAssertEqual(big(cards), ["a", "b"])
    }

    /// A place's cover never fills the square: the host's logo does, as on its Event page; the host's logo goes before
    /// the place's; a place host's photo is its cover too (town-feed 100, Mission Nutrition at Holdingford High School).
    func testTheSquareNeverShowsAPlacesCover() {
        let coverURL = URL(string: "https://example.com/pressbox.webp")!
        let cover = FeedCardImageSource.placePhoto(coverURL, credit: nil)
        let hostLogo = URL(string: "https://example.com/mission.png")!
        var item = card("hydration", cover)
        item.place = cover
        item.placeCover = true
        item.host = FollowRow(targetType: .place, targetId: "m", name: "Mission Nutrition", kind: nil,
                              picture: hostLogo.absoluteString, pictureKind: "logo")
        XCTAssertNil(item.smallSquare.photo)
        XCTAssertEqual(item.smallSquare.logo, hostLogo)

        // A place host with only its photo shows it (Jesse, 2026-12-27, town-feed 102, Meyer Farm Project).
        let farm = URL(string: "https://example.com/farm.webp")!
        item.host = FollowRow(targetType: .place, targetId: "h", name: "Meyer Farm Project", kind: nil,
                              picture: farm.absoluteString, pictureKind: "photo")
        XCTAssertEqual(item.smallSquare.photo, farm)
        XCTAssertNil(item.smallSquare.logo)

        // The logo of the place it's at goes before the host's photo, and shows for a host with nothing.
        let obbink = URL(string: "https://example.com/obbink.png")!
        item.placeLogo = obbink
        XCTAssertNil(item.smallSquare.photo)
        XCTAssertEqual(item.smallSquare.logo, obbink)
        item.host = nil
        XCTAssertEqual(item.smallSquare.logo, obbink)
        item.placeLogo = nil
        XCTAssertNil(item.smallSquare.photo, "never the cover")
        XCTAssertNil(item.smallSquare.logo)

        // A Group with no picture of its own falls to its place's photo: that is a cover too.
        item.host = FollowRow(targetType: .club, targetId: "g", name: "Huskers Boosters", kind: nil,
                              picture: nil, pictureKind: nil)
        item.hostPicture = PlacePicture(url: coverURL, kind: .photo)
        XCTAssertNil(item.smallSquare.photo)

        // A neighbour's own photo still shows.
        let face = URL(string: "https://example.com/sam.jpg")!
        item.host = FollowRow(targetType: .profile, targetId: "s", name: "Sam", kind: nil,
                              picture: face.absoluteString, pictureKind: "photo")
        XCTAssertEqual(item.smallSquare.photo, face)

        // The place has only a logo: the host's logo still comes first.
        let schoolLogo = PlacePicture(url: URL(string: "https://example.com/huskers.png")!, kind: .logo)
        var logoOnly = card("logo", .placeLogo(schoolLogo))
        logoOnly.place = .placeLogo(schoolLogo)
        XCTAssertEqual(logoOnly.smallSquare.logo, schoolLogo.url)
        logoOnly.host = FollowRow(targetType: .place, targetId: "m", name: "Mission Nutrition", kind: nil,
                                  picture: hostLogo.absoluteString, pictureKind: "logo")
        XCTAssertEqual(logoOnly.smallSquare.logo, hostLogo)

        // Its own photo, a scene of its kind and its place's photo that is no cover still show.
        let own = card("own", .eventPhoto(URL(string: "https://example.com/own.jpg")!))
        XCTAssertEqual(own.smallSquare.photo, URL(string: "https://example.com/own.jpg"))
        // The host's logo waits behind it, for a photo that can't load.
        var hosted = own
        hosted.host = logoOnly.host
        XCTAssertEqual(hosted.smallSquare.photo, own.smallSquare.photo)
        XCTAssertEqual(hosted.smallSquare.logo, hostLogo)
        var scene = card("scene", cover)
        scene.place = cover
        scene.scene = true
        XCTAssertEqual(scene.smallSquare.photo, coverURL)
    }

    /// On a school's page an Event another school hosts shows the page's school, not the host (Jesse, 2026-12-28: "why
    /// does the nordic ski show apollo?", school-feed 07); its photo, its own school's and a business's logo stay.
    func testASchoolsPageShowsItsOwnLogoOnAnotherSchoolsMeet() {
        let apollo = URL(string: "https://example.com/apollo.webp")!, rocori = URL(string: "https://example.com/rocori.webp")!
        func page(_ logo: URL?) -> SmallCardSchool {
            SmallCardSchool(name: "ROCORI High School", logo: logo, label: nil, title: "", place: [])
        }
        var meet = card("Brainerd Nordic Invite", .placeLogo(PlacePicture(url: apollo, kind: .logo)))
        meet.host = FollowRow(targetType: .team, targetId: "apollo", name: "Apollo High School", kind: nil,
                              picture: apollo.absoluteString, pictureKind: "logo")
        XCTAssertEqual(meet.squareFace(on: page(rocori)).logo, rocori)
        XCTAssertEqual(meet.squareFace(on: page(rocori)).name, "ROCORI High School", "its initials when the logo can't load")
        XCTAssertEqual(meet.squareFace(on: page(nil)).logo, apollo, "a school with no logo keeps the host's")
        XCTAssertEqual(meet.squareFace(on: nil).logo, apollo, "off a school's page, the host's")
        XCTAssertEqual(meet.squareFace(on: nil).name, "Apollo High School")
        XCTAssertNil(meet.smallSquare.photo)

        meet.host = FollowRow(targetType: .place, targetId: "m", name: "Mission Nutrition", kind: nil,
                              picture: apollo.absoluteString, pictureKind: "logo")
        XCTAssertEqual(meet.squareFace(on: page(rocori)).logo, apollo, "a business is no other school")
    }

    /// With no picture the card has its host's initials on one of the picked colors, the name's own every time, and
    /// never yellow (town-feed 102).
    func testTheInitialsCircleKeepsItsColorAndIsNeverYellow() {
        XCTAssertEqual(InitialsCircle.color(for: "Sacred Heart Church"), .pink)
        XCTAssertEqual(InitialsCircle.color(for: "Run Beer Repeat - Saint Cloud"), .blue)
        XCTAssertEqual(InitialsCircle.letters("Sacred Heart Church"), "SC")
        XCTAssertEqual(InitialsCircle.letters("Run Beer Repeat 🍺"), "RR", "never an emoji")
        XCTAssertEqual(InitialsCircle.letters("Bake Sale -"), "BS")
        XCTAssertEqual(InitialsCircle.color(for: ""), .red, "a name with nothing in it still has one")
        XCTAssertEqual(InitialsCircle(name: "", size: 32).top, Hue.fill, "a name not read yet is grey, not a wrong color")
        XCTAssertFalse(InitialsCircle.colors.contains(.yellow))
        XCTAssertEqual(InitialsCircle(name: "Sacred Heart Church", size: 32).letters, "SC")
        XCTAssertEqual(InitialsCircle(name: "Sacred Heart Church", size: 14).letters, "S", "two don't read that small")
        XCTAssertEqual(InitialsCircle.letterSize(14), 9, "one letter alone is large enough to read")
        XCTAssertEqual(InitialsCircle.letterSize(38), 17)
    }

    /// A cover brings its place's logo (`public.event_picture`); one that doesn't decode costs nothing.
    func testACoverBringsItsPlacesLogo() throws {
        let cover = try JSONDecoder().decode(PlacePicture.self, from: Data("""
            {"url": "https://x/cover.webp", "kind": "photo", "cover": true,
             "logo": {"url": "https://x/logo.webp", "kind": "logo", "hue": null}}
            """.utf8))
        XCTAssertEqual(cover.logo?.url, URL(string: "https://x/logo.webp"))
        let bad = try JSONDecoder().decode(PlacePicture.self, from: Data("""
            {"url": "https://x/cover.webp", "kind": "photo", "cover": true, "logo": {"kind": "logo"}}
            """.utf8))
        XCTAssertNil(bad.logo)
    }

    /// A logo out of signal is the initials circle, once, not a retry without end; the card's next time on screen reads
    /// it again (town-feed 102).
    @MainActor func testALogoThatFailedIsReadAgainWhenTheCardComesBack() async throws {
        let logos = POILogoCache.shared
        let logo = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).png")
        defer { try? FileManager.default.removeItem(at: logo) }
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        func comesOn() {
            window.rootViewController = UIHostingController(rootView: SmallCardPicture(photo: nil, logo: logo, name: "A B"))
            window.isHidden = false
            window.layoutIfNeeded()
        }
        func wait(_ done: () -> Bool) async throws {
            for _ in 0..<100 where !done() { try await Task.sleep(for: .milliseconds(50)) }
        }
        comesOn()
        try await wait { logos.failed.contains(logo) }
        XCTAssertTrue(logos.failed.contains(logo))
        var changes = 0
        let watch = logos.$failed.dropFirst().sink { _ in changes += 1 }
        try await Task.sleep(for: .milliseconds(500))
        XCTAssertEqual(changes, 0, "the circle asks for nothing")
        watch.cancel()

        let dot = UIGraphicsImageRenderer(size: CGSize(width: 4, height: 4)).image { $0.fill(CGRect(x: 0, y: 0, width: 4, height: 4)) }
        try XCTUnwrap(dot.pngData()).write(to: logo)
        window.rootViewController = nil
        comesOn()
        try await wait { logos.images[logo] != nil }
        XCTAssertNotNil(logos.images[logo])
        window.isHidden = true
    }

    /// An Event with no photo in the Event calendar's and a Place page's lists is its host's initials, never an empty grey
    /// square (Jesse, 2026-12-28, town-feed 106).
    @MainActor func testAnEventWithNoPhotoIsNeverAnEmptySquare() throws {
        var item = card("Pancake breakfast")
        item.hostName = "Fire Department"
        let event = DailyEvent(item: item, starts: Date(), ends: Date().addingTimeInterval(3600))
        XCTAssertNil(event.photo)
        let shot = try XCTUnwrap(ImageRenderer(content: EventSquare(event: event, size: 56, corner: 8)).cgImage)
        XCTAssertEqual(shot.width, 56)
        var pixel = [UInt8](repeating: 0, count: 4)
        let context = try XCTUnwrap(CGContext(data: &pixel, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                                              space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        // Near the circle's left edge, clear of the letters.
        context.draw(shot, in: CGRect(x: -4, y: -28, width: 56, height: 56))
        XCTAssertGreaterThan(Int(pixel[0...2].max()!) - Int(pixel[0...2].min()!), 60, "a colour, not grey: \(pixel)")
        // Nor on Going chats, Messages and Send an Event (event-photos 39).
        let face = try XCTUnwrap(ImageRenderer(content: ChatEventFace(card: item, size: 56)).cgImage)
        context.clear(CGRect(x: 0, y: 0, width: 1, height: 1))
        context.draw(face, in: CGRect(x: -4, y: -28, width: 56, height: 56))
        XCTAssertGreaterThan(Int(pixel[0...2].max()!) - Int(pixel[0...2].min()!), 60, "a colour, not grey: \(pixel)")
    }

    /// Only the Town feed cuts an Event's picture to fill its square: every other list shows it whole, its two ends too
    /// (Jesse, 2026-12-31, event-photos 39).
    @MainActor func testOnlyTheTownFeedCutsAnEventsPicture() throws {
        let url = try XCTUnwrap(URL(string: "https://example.com/banner-\(UUID().uuidString).jpg"))
        // Three times as wide as tall: blue, with a red end a middle cut loses.
        let banner = try XCTUnwrap(UIGraphicsImageRenderer(size: CGSize(width: 300, height: 100)).image {
            UIColor.blue.setFill()
            $0.fill(CGRect(x: 0, y: 0, width: 300, height: 100))
            UIColor.red.setFill()
            $0.fill(CGRect(x: 0, y: 0, width: 60, height: 100))
        }.cgImage)
        XCTAssertNil(FeedCardImageLoader.shared.shape(of: url))
        FeedCardImageLoader.shared.showing(url, banner)
        defer { FeedCardImageLoader.shared.gone(url, banner) }
        XCTAssertEqual(FeedCardImageLoader.shared.shape(of: url), 3, "a photo sent with no shape takes the one it decoded to")
        func leftEdgeIsRed(_ view: some View) throws -> Bool {
            let shot = try XCTUnwrap(ImageRenderer(content: view).cgImage)
            var pixel = [UInt8](repeating: 0, count: 4)
            let context = try XCTUnwrap(CGContext(data: &pixel, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                                                  space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            context.draw(shot, in: CGRect(x: -4, y: -40, width: 80, height: 80))
            return pixel[0] > 200 && pixel[2] < 60
        }
        let square = SmallCardPicture(photo: url, logo: nil, name: "A B")
        XCTAssertTrue(try leftEdgeIsRed(square), "whole")
        XCTAssertFalse(try leftEdgeIsRed(square.environment(\.cutsPictures, true)), "cut around its middle")
        let event = DailyEvent(item: card("Banner", .eventPhoto(url)), starts: Date(), ends: Date().addingTimeInterval(3600))
        XCTAssertTrue(try leftEdgeIsRed(EventSquare(event: event, size: 80, corner: 8)), "whole")
    }

    /// An Event with only its place's cover shows its host's logo in a list, never the cover (Jesse, 2026-12-31, town-feed
    /// 110: January Youth Floor Hockey wore Kennedy's Trunk or Treat photo). Its own photo and a scene still show.
    func testAPlacesCoverIsNeverAnEventsSquare() {
        let place = FeedCardImageSource.placePhoto(URL(string: "https://example.com/p.jpg")!, credit: nil)
        var item = card("January Youth Floor Hockey", place)
        item.place = place
        item.placeCover = true
        item.placeLogo = URL(string: "https://example.com/school-logo.webp")
        let square = { DailyEvent(item: $0, starts: Date(), ends: Date().addingTimeInterval(3600)).squarePhoto }
        XCTAssertNil(square(item), "the school's cover")
        XCTAssertEqual(item.squareLogo, item.placeLogo, "a logo in its place")
        item.placeCover = false
        item.scene = true
        XCTAssertEqual(square(item), URL(string: "https://example.com/p.jpg"), "a scene of its kind")
        XCTAssertEqual(square(own("a")), URL(string: "https://example.com/a.jpg"), "its own photo")
    }

    /// Nor in the other spots that drew it (Jesse, 2027-01-01, town-feed 111): the Event calendar's day circle has no photo
    /// of it, and a hello pill, its list and the Event page's small map show a logo. The other maps keep it.
    func testAPlacesCoverLeavesTheCalendarThePillsAndTheSmallMap() throws {
        let gym = try XCTUnwrap(URL(string: "https://example.com/p.jpg"))
        let logo = try XCTUnwrap(URL(string: "https://example.com/school-logo.webp"))
        let place = FeedCardImageSource.placePhoto(gym, credit: nil)
        var item = card("January Youth Floor Hockey", place)
        item.place = place
        item.placeCover = true
        item.placeLogo = logo
        let now = Date(), today = EventCalendar.calendar.startOfDay(for: now)
        let event = { DailyEvent(item: $0, starts: now, ends: now.addingTimeInterval(3600)) }
        XCTAssertNil(EventCalendar.dayPhotos([today: [event(item)]], today: today)[today], "its number alone")
        XCTAssertEqual(EventCalendar.dayPhotos([today: [event(item), event(own("a"))]], today: today)[today],
                       URL(string: "https://example.com/a.jpg"), "the day's other Event's photo")
        XCTAssertEqual(event(item).pillPicture?.url, logo)
        XCTAssertEqual(event(item).pillPicture?.photo, false)
        let listed = HelloDrop.Listed(event(item), now: now)
        XCTAssertEqual(listed.picture, logo)
        XCTAssertTrue(listed.logo)
        XCTAssertEqual(TodayBubble.picture(of: item, cover: false)?.url, logo)
        XCTAssertEqual(TodayBubble.picture(of: item, cover: false)?.isLogo, true)
        XCTAssertEqual(TodayBubble.picture(of: item)?.url, gym, "the other maps keep it")
        item.placeLogo = nil
        XCTAssertNil(event(item).pillPicture, "no logo anywhere: initials, never the cover")
        XCTAssertNil(TodayBubble.picture(of: item, cover: false), "the red pin")
        XCTAssertEqual(event(own("a")).pillPicture?.url, URL(string: "https://example.com/a.jpg"), "its own photo stays")
    }

    /// Nor in its Going chat (Jesse, 2027-01-01, town-feed 111): the row, the bar and the sheet draw this square.
    @MainActor func testAPlacesCoverLeavesTheGoingChat() throws {
        let gym = try XCTUnwrap(URL(string: "https://example.com/gym-\(UUID().uuidString).jpg"))
        let grey = try XCTUnwrap(UIGraphicsImageRenderer(size: CGSize(width: 100, height: 100)).image {
            UIColor.gray.setFill()
            $0.fill(CGRect(x: 0, y: 0, width: 100, height: 100))
        }.cgImage)
        FeedCardImageLoader.shared.showing(gym, grey)
        defer { FeedCardImageLoader.shared.gone(gym, grey) }
        let place = FeedCardImageSource.placePhoto(gym, credit: nil)
        var item = card("January Youth Floor Hockey", place)
        item.hostName = "Fire Department"
        func isColored(_ item: FeedCardItem) throws -> Bool {
            let shot = try XCTUnwrap(ImageRenderer(content: ChatEventFace(card: item, size: 56)).cgImage)
            var pixel = [UInt8](repeating: 0, count: 4)
            let context = try XCTUnwrap(CGContext(data: &pixel, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                                                  space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            context.draw(shot, in: CGRect(x: -4, y: -28, width: 56, height: 56))
            return Int(pixel[0...2].max()!) - Int(pixel[0...2].min()!) > 60
        }
        XCTAssertFalse(try isColored(item), "a photo of the Event shows: the grey one")
        item.place = place
        item.placeCover = true
        XCTAssertTrue(try isColored(item), "its place's cover doesn't: the host's initials")
    }

    /// A logo keeps its white ground on a dark page: an Event page's More this week (town-feed 106).
    @MainActor func testALogoKeepsItsWhiteGroundOnADarkPage() async throws {
        let logo = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).png")
        defer { try? FileManager.default.removeItem(at: logo) }
        let navy = UIGraphicsImageRenderer(size: CGSize(width: 40, height: 40)).image {
            UIColor(red: 0, green: 0, blue: 0.4, alpha: 1).setFill()
            $0.fill(CGRect(x: 0, y: 0, width: 40, height: 40))
        }
        try XCTUnwrap(navy.pngData()).write(to: logo)
        var item = card("Lions Membership Meeting")
        item.placeLogo = logo
        let event = DailyEvent(item: item, starts: Date(), ends: Date().addingTimeInterval(3600))
        XCTAssertEqual(item.squareLogo, logo)
        let square = EventSquare(event: event, size: 56, corner: 8, ground: .white.opacity(0.12), loading: Hue.ink)
            .environment(\.colorScheme, .dark)
        let shot = try XCTUnwrap(ImageRenderer(content: square).cgImage)
        var pixel = [UInt8](repeating: 0, count: 4)
        let context = try XCTUnwrap(CGContext(data: &pixel, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                                              space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        // Inside the left edge, beside the logo.
        context.draw(shot, in: CGRect(x: -3, y: -28, width: 56, height: 56))
        XCTAssertGreaterThan(Int(pixel[0...2].min()!), 240, "white, not the dark page's surface: \(pixel)")
    }

    /// A game whose host has no logo of its own is its first team's logo there, not initials (town-feed 106).
    func testAGameWithNoPhotoIsItsTeamsLogo() throws {
        var item = card("Lumberjacks Hockey vs North Iowa Bulls")
        XCTAssertNil(item.squareLogo)
        item.game = try JSONDecoder().decode(Game.self, from: Data("""
            {"sport": "Hockey", "teams": [
              {"id": "a", "name": "Granite City Lumberjacks", "short": "Lumberjacks", "logo": "https://x/jacks.webp"},
              {"id": "b", "name": "North Iowa Bulls", "short": "North Iowa Bulls", "logo": "https://x/bulls.webp"}]}
            """.utf8))
        XCTAssertEqual(item.squareLogo, URL(string: "https://x/jacks.webp"))
        // Never the logo of the building it is played in (BP app watch-every-place 83).
        let gym = PlacePicture(url: URL(string: "https://x/gym.png")!, kind: .logo)
        var away = card("Albany Boys Basketball vs Sartell", .placeLogo(gym))
        away.place = .placeLogo(gym)
        XCTAssertEqual(away.smallSquare.logo, gym.url, "any other Event's place's logo stays")
        away.game = item.game
        XCTAssertEqual(away.smallSquare.logo, URL(string: "https://x/jacks.webp"))
    }

    /// Going sits under the poster, and an Event shown there leaves the list below.
    func testGoingSitsUnderThePosterAndLeavesTheListBelow() {
        let entries = [card("a"), card("b"), card("c")].map { TownFeedEntry(card: $0, leavesAt: .distantFuture) }
        XCTAssertEqual(TownFeedItem.town(entries, eventOfTheDay: nil, going: [card("b")]).map(\.id),
                       ["going", "event:a", "event:c"])
        XCTAssertEqual(TownFeedItem.town(entries, eventOfTheDay: nil, going: []).map(\.id),
                       ["event:a", "event:b", "event:c"])
    }
}
