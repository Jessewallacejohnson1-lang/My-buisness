//
//  FriendsPillsTests.swift
//  BlockPartyTests — the Friends tab's pills (BP app friends 11): which friends a Friends are going card's Message
//  reaches, the order of Chats and Going chats, and the day words on a card.
//

import XCTest
@testable import BlockParty

@MainActor
final class FriendsPillsTests: XCTestCase {

    private static func person(_ name: String, photo: String? = nil) -> Neighbor {
        Neighbor(userId: "id:" + name, displayName: name, avatarUrl: photo, since: nil, relation: .friends, mutualFriends: 0)
    }

    private static func chat(_ id: String, kind: Chat.Kind = .direct, minutesAgo: Double, unread: Bool,
                             card: FeedCardItem? = nil, now: Date) -> Chat {
        Chat(chatId: id, kind: kind, name: nil, others: [], lastKind: "text", lastBody: "hi", lastMine: false,
             lastSender: nil, lastAt: DateHelpers.timestampString(now.addingTimeInterval(-minutesAgo * 60)),
             unread: unread, request: false, waiting: false, event: card.map { ChatEvent(card: $0) }, lastHost: false,
             isHost: false, lights: unread, clubId: nil)
    }

    // MARK: Message on a Friends are going card

    func testMessageFindsFriendsByPhotoThenByAFirstNameOnlyOneHas() {
        let sam = Self.person("Sam Rivera", photo: "https://x/sam.jpg")
        let ana = Self.person("Ana Lee")
        let joe1 = Self.person("Joe Brandt"), joe2 = Self.person("Joe Kim")
        let going = [FeedFriend(name: "Samuel", photo: URL(string: "https://x/sam.jpg")),
                     FeedFriend(name: "Ana", photo: nil),
                     FeedFriend(name: "Joe", photo: nil)]
        let found = FriendsGoingMatch.friends(going, in: [sam, ana, joe1, joe2])
        // Sam by his photo though the card says another name; Ana by her first name; Joe is two friends, so neither.
        XCTAssertEqual(found.map(\.displayName), ["Sam Rivera", "Ana Lee"])
    }

    func testMessageReachesEachFriendOnce() {
        let sam = Self.person("Sam Rivera", photo: "https://x/sam.jpg")
        let going = [FeedFriend(name: "Sam", photo: URL(string: "https://x/sam.jpg")), FeedFriend(name: "Sam", photo: nil)]
        XCTAssertEqual(FriendsGoingMatch.friends(going, in: [sam]).count, 1)
        XCTAssertTrue(FriendsGoingMatch.friends(going, in: []).isEmpty)
    }

    // MARK: Chats

    func testChatsShowUnreadFirstThenNewest() {
        let now = Date()
        let chats = [Self.chat("old-read", minutesAgo: 300, unread: false, now: now),
                     Self.chat("new-read", minutesAgo: 1, unread: false, now: now),
                     Self.chat("old-unread", minutesAgo: 600, unread: true, now: now),
                     Self.chat("new-unread", minutesAgo: 5, unread: true, now: now)]
        XCTAssertEqual(ChatsList.ordered(chats).map(\.id), ["new-unread", "old-unread", "new-read", "old-read"])
    }

    // MARK: Going chats

    func testGoingChatsAreYourChatsAndTheEventsOpenedToYouUnreadFirstThenSoonest() {
        let now = Town.gregorian.startOfDay(for: Date()).addingTimeInterval(6 * 3600)
        let events = DailyEvent.suggestionSamples(on: now)
        // s2 10 AM, s3 noon, s5 5 PM, s6 6:30 PM, s7 7:30 PM.
        let listed = [Self.chat("c6", kind: .going, minutesAgo: 10, unread: false, card: events[5].item, now: now),
                      Self.chat("c7", kind: .going, minutesAgo: 10, unread: true, card: events[6].item, now: now),
                      Self.chat("friend", minutesAgo: 1, unread: true, now: now)]
        let going = [events[1], events[2], events[4], events[5]]
        // s3 asked and opened to you as its host; s2 not (under 18, or not answered yet); s6 already has its chat.
        let entries = GoingChatEntry.entries(listed: listed, going: going, open: [events[2].id: true])
        XCTAssertEqual(entries.map(\.id), [events[6].id, events[2].id, events[5].id])
        XCTAssertNil(entries[1].chat)
        XCTAssertTrue(entries[1].isHost)
        XCTAssertFalse(entries.contains { $0.id == events[1].id || $0.id == events[4].id })
    }

    // MARK: Day words

    func testACardSaysTodayADayOfTheWeekOrADate() {
        let morning = Town.gregorian.startOfDay(for: Date()).addingTimeInterval(6 * 3600)
        let trivia = DailyEvent.suggestionSamples(on: morning)[5]
        // The words are the list form's (its table: EventWordsTests); a card a week or more off says the date alone.
        XCTAssertEqual(FriendsChatWords.when(trivia, now: morning), trivia.ownWhen.listLine(morning, far: .dateAlone))

        var later = trivia
        later.when = nil
        later.starts = trivia.starts.addingTimeInterval(3 * 86_400)
        later.ends = later.starts.addingTimeInterval(3600)
        XCTAssertEqual(FriendsChatWords.when(later, now: morning), later.ownWhen.listLine(morning, far: .dateAlone))

        later.starts = trivia.starts.addingTimeInterval(10 * 86_400)
        later.ends = later.starts.addingTimeInterval(3600)
        XCTAssertEqual(FriendsChatWords.when(later, now: morning), Town.format(later.starts, "MMM d"))
    }

    // MARK: The tabs' pictures (friends 20)

    // MARK: The row and where it opens (BP app friends 30)

    /// An Event sent in a chat: its photo in its own shape, at most 4:5 tall; a logo keeps its strip (event-photos 39).
    func testAnEventInAChatTakesItsPhotosShape() throws {
        let url = try XCTUnwrap(URL(string: "https://x/a.jpg"))
        XCTAssertEqual(ChatMetric.eventPhotoHeight(.placePhoto(url, credit: nil, aspect: 2)), 125)
        XCTAssertEqual(ChatMetric.eventPhotoHeight(.placePhoto(url, credit: nil, aspect: 0.5)), 312.5, "no taller than 4:5")
        XCTAssertEqual(ChatMetric.eventPhotoHeight(.eventPhoto(url)), 250, "a photo of unknown shape is square")
        XCTAssertEqual(ChatMetric.eventPhotoHeight(.eventPhoto(url), decoded: 2), 125, "until it lands")
        XCTAssertEqual(ChatMetric.eventPhotoHeight(.placeLogo(PlacePicture(url: url, kind: .logo))), ChatMetric.eventPhoto)
        // Its place's cover isn't drawn, so it lends no shape either (town-feed 111).
        var gym = FeedCardItem(UpcomingEvent(id: "gym", title: "Floor Hockey", eventDate: "2027-01-05", startTime: "6 PM",
                                             location: "Gym", goingCount: 0, createdAt: "", imageUrl: url.absoluteString))
        XCTAssertEqual(ChatMetric.eventPhotoHeight(gym), 250, "its own photo")
        gym.place = gym.image
        gym.placeCover = true
        XCTAssertEqual(ChatMetric.eventPhotoHeight(gym), ChatMetric.eventPhoto, "the logo's strip")
    }

    /// Whole in its own shape, as big as its room beside the words, never over it (event-photos 39).
    func testAGoingChatsPictureKeepsItsShapeInItsRoom() {
        let room = FriendsCardMetric.picture
        for aspect: CGFloat in [0.4, 8.5 / 11, 1, 124.0 / 112, 1.5, 3] {
            let size = FriendsCardMetric.picture(aspect: aspect)
            XCTAssertEqual(size.width / size.height, aspect, accuracy: 0.001)
            XCTAssertLessThanOrEqual(size.width, room.width + 0.001)
            XCTAssertLessThanOrEqual(size.height, room.height + 0.001)
            XCTAssertTrue(abs(size.width - room.width) < 0.001 || abs(size.height - room.height) < 0.001, "fills one side")
        }
    }

    /// Going chats lead with the Event's picture whoever is Going (Jesse, 2027-01-01, event-photos 43); Chats, and an
    /// Event with no picture, keep the heap of faces.
    func testAGoingChatsPictureComesBeforeItsFaces() {
        func card(photo: String?, friends: [FeedFriend]) -> FeedCardItem {
            var card = FeedCardItem(UpcomingEvent(id: "g1", title: "Trivia", eventDate: "2033-12-06", startTime: "7:00 PM",
                                                  location: "Minnesota St", goingCount: 1, createdAt: "2033-11-01T12:00:00Z",
                                                  imageUrl: photo, rsvpd: true))
            card.friendsGoing = friends
            return card
        }
        let sam = FeedFriend(name: "Sam", photo: URL(string: "https://x/sam.jpg"))
        let pictured = card(photo: "https://x/a.jpg", friends: [sam])
        XCTAssertTrue(FriendsChatWords.pictureLeads(pictured, going: true))
        XCTAssertFalse(FriendsChatWords.pictureLeads(pictured, going: false), "Chats: the faces")
        var cover = pictured
        cover.place = cover.image
        cover.placeCover = true
        XCTAssertFalse(FriendsChatWords.pictureLeads(cover, going: true), "its place's cover is no picture of it: the faces")
        XCTAssertFalse(FriendsChatWords.pictureLeads(card(photo: nil, friends: [sam]), going: true), "no picture: the faces")
        XCTAssertTrue(FriendsChatWords.pictureLeads(card(photo: nil, friends: []), going: true), "no picture, no faces: its stand-in")

        let ana = FeedFriend(name: "Ana", photo: nil)
        XCTAssertEqual(FriendsChatWords.smallFaces(card(photo: "https://x/a.jpg", friends: [ana, sam])), [sam], "no blank face")
        XCTAssertEqual(FriendsChatWords.smallFaces(card(photo: nil, friends: [sam])), [], "the heap has them")
    }

    func testGoingChatsHasNoTabUntilYouAreGoing() {
        XCTAssertEqual(FriendsPill.tabs(starred: [], going: false), [.community, .chats, .friends, .groups])
        XCTAssertEqual(FriendsPill.tabs(starred: ["a"], going: false), [.community, .chats, .friends, .groups, .program("a")])
        XCTAssertEqual(FriendsPill.tabs(starred: ["a"], going: true),
                       [.community, .chats, .friends, .groups, .going, .program("a")], "Going chats before the programs")
    }

    func testTheTabOpensOnCommunityAndStaysOnTheTabTappedWhileTheRowHasIt() {
        let row = FriendsPill.tabs(starred: ["a"], going: true)
        XCTAssertEqual(FriendsPill.resting(tapped: nil, tabs: row), .community, "nothing tapped: Community")
        for tab in row { XCTAssertEqual(FriendsPill.resting(tapped: tab, tabs: row), tab) }
        let bare = FriendsPill.tabs(starred: [], going: false)
        XCTAssertEqual(FriendsPill.resting(tapped: .going, tabs: bare), .community, "your last Event is over")
        XCTAssertEqual(FriendsPill.resting(tapped: .program("a"), tabs: bare), .groups, "a program unstarred")
    }

    func testEachMainTabShowsMockEsPictureAndFriendsOutlineGoesLightInDark() throws {
        func drawn(_ picture: ImageResource, _ style: UIUserInterfaceStyle) throws -> Data {
            let image = try XCTUnwrap(UIImage(resource: picture).imageAsset?.image(with: UITraitCollection(userInterfaceStyle: style)))
            XCTAssertEqual(image.size, CGSize(width: 26, height: 22))
            return UIGraphicsImageRenderer(size: image.size).pngData { _ in image.draw(at: .zero) }
        }
        for pill in [FriendsPill.chats, .friends, .groups, .community, .going] {
            let picture = try XCTUnwrap(pill.picture, "\(pill) has no picture")
            // Lines inside a colour stay ink in dark mode; only Friends' outlined person sits on the page and goes light.
            let changes = try drawn(picture, .light) != drawn(picture, .dark)
            // Community's outline and glow marks leave the clay too, so they go light as Friends' does (friends 23).
            XCTAssertEqual(changes, pill == .friends || pill == .community, "\(pill)")
        }
        XCTAssertNil(FriendsPill.starred.picture)
    }
}
