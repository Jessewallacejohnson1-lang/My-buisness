//
//  EventCardTests.swift
//  The Event card (BP app codebase-health-2, tickets 02 and 03): the Town feed, Daily's Event of the day, Liked
//  and the bell each send it alone, beside only their own, and read it through the one Event decoder, so an
//  Event shows its found link, host picture and score from every tab. The Going read's card is
//  `YouCalendarTests.testTheGoingReadsEventCardDecodesFullAndBare`; what each read sends is supabase/tests/
//  (town_feed, my_going, moved_notices).
//

import XCTest
@testable import BlockParty

@MainActor
final class EventCardTests: XCTestCase {

    /// A found volleyball match, its live score coming in, as `private.event_cards` sends it.
    private let card = """
    {"id":"e1","title":"Saint Benedict Volleyball vs Sartell","event_date":"2026-11-05","start_time":"7 PM",
     "location":"Clemens Gym","image_url":"https://x/flyer.jpg","category":"sports",
     "club_name":"Bennie Volleyball Boosters","source_name":"CSB Athletics","end_at":null,"all_day":false,
     "created_at":"2026-10-01T12:00:00+00:00","going_count":2,"going":true,"heart_count":3,"hearted":true,
     "cancelled":false,
     "place_picture":{"url":"https://x/gym.webp","kind":"photo","credit":null,"site":"https://csbsju.edu/","more":[]},
     "host_picture":{"url":"https://x/csb-logo.webp","kind":"logo","hue":20},
     "description":"Senior night.","what":"Volleyball match",
     "source_url":"https://gobennies.com/sports/volleyball/schedule",
     "game":{"sport":"Volleyball","occasion":"Senior night","final":null,"plays":null,
             "live":{"score":[2,1],"period":"Set 4","clock":null,"complete":false},
             "teams":[{"name":"Saint Benedict","short":"CSB"},{"name":"Sartell","short":"Sartell"}]},
     "friends_going":[{"name":"Anna","photo":"https://x/anna.jpg"}],"recurrence":"Every Thursday"}
    """

    /// The card's facts, wherever it came from.
    private func assertIsTheCard(_ event: UpcomingEvent, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(event.title, "Saint Benedict Volleyball vs Sartell", file: file, line: line)
        XCTAssertEqual(event.clubName, "Bennie Volleyball Boosters", file: file, line: line)
        XCTAssertEqual(event.sourceURL, URL(string: "https://gobennies.com/sports/volleyball/schedule"), file: file, line: line)
        XCTAssertEqual(event.hostPicture?.url, URL(string: "https://x/csb-logo.webp"), file: file, line: line)
        XCTAssertEqual(event.placePicture?.url, URL(string: "https://x/gym.webp"), file: file, line: line)
        XCTAssertEqual(event.game?.live?.score, [2, 1], "the score comes with the card", file: file, line: line)
        XCTAssertEqual(event.recurrence, "Every Thursday", "the repeat comes with the card (inside-cards 23)",
                       file: file, line: line)
        XCTAssertEqual(event.description, "Senior night.", file: file, line: line)
        XCTAssertEqual(event.what, "Volleyball match", file: file, line: line)
        XCTAssertEqual(event.goingCount, 2, file: file, line: line)
        XCTAssertTrue(event.rsvpd, file: file, line: line)
        XCTAssertEqual(event.heartCount, 3, "every account's hearts ride the card (inside-cards 16)", file: file, line: line)
        XCTAssertTrue(event.hearted, "and yours", file: file, line: line)
    }

    /// One activity of a school followed whole (added-pill 09) reaches the card the hello pill reads; a card that doesn't
    /// say so is none, as every other read's and one kept from before.
    func testACardSaysItIsOneActivitys() throws {
        let marked = card.replacingOccurrences(of: #""recurrence":"Every Thursday"}"#,
                                               with: #""recurrence":"Every Thursday","one_activity":true}"#)
        XCTAssertNotEqual(marked, card)
        let json = """
        [{"id":"e1","leaves_at":"2026-11-06T04:00:00+00:00","kind":"event","reason":"follow","reason_name":"CSB","card":\(marked)},
         {"id":"e2","leaves_at":"2026-11-06T04:00:00+00:00","kind":"event","reason":"follow","reason_name":"CSB",
          "card":\(card.replacingOccurrences(of: #""id":"e1""#, with: #""id":"e2""#))}]
        """
        let items = try CommunityAPI.townFeedRows(from: Data(json.utf8)).map(TownFeed.card)
        XCTAssertEqual(items.map(\.oneActivity), [true, false])
    }

    /// Two businesses, one Event (BP app town-feed 58): the card names the business it was made with, a broken one is
    /// left out and never the card, a card from before names none, and a pick opens it as a Place's page.
    func testACardNamesTheBusinessesItWasMadeWith() throws {
        let made = card.replacingOccurrences(of: #""recurrence":"Every Thursday"}"#, with: #""recurrence":"Every Thursday","collabs":[{"id":"p2","entry_id":"milk-and-honey-ciders","name":"Milk & Honey Ciders","picture":{"url":"https://x/mh.webp","kind":"logo"}},{"name":"No id"}]}"#)
        XCTAssertNotEqual(made, card)
        let json = """
        [{"id":"e1","leaves_at":"2026-11-06T04:00:00+00:00","kind":"event","card":\(made)},
         {"id":"e2","leaves_at":"2026-11-06T04:00:00+00:00","kind":"event","card":\(card.replacingOccurrences(of: #""id":"e1""#, with: #""id":"e2""#))}]
        """
        let rows = try CommunityAPI.townFeedRows(from: Data(json.utf8))
        XCTAssertEqual(rows.map(\.event.id), ["e1", "e2"])
        let item = TownFeed.card(rows[0])
        XCTAssertEqual(item.collabs.map(\.name), ["Milk & Honey Ciders"])
        XCTAssertEqual(item.collabs.first?.picture?.url, URL(string: "https://x/mh.webp"))
        XCTAssertEqual(item.collabs.first?.row.target, FollowTarget(type: .place, id: "p2"), "its page is a Place's")
        XCTAssertEqual(TownFeed.card(rows[1]).collabs, [], "one host: no stack")
        XCTAssertEqual(HostStack.side, HostMarkDisc.side * 4 / 3, accuracy: 0.001,
                       "Instagram's step: a third of a mark each way (8 of 24 pt)")
    }

    /// The card carries its host (codebase-health-3 10): a host says whose page its mark opens; null, a card from before
    /// it said (codebase-health-3 22) and a host that doesn't read are none, never a lost Event. The Event page's rows come
    /// from the card, its host first, each business once.
    func testACardCarriesItsHost() throws {
        let with = { (host: String) in
            self.card.replacingOccurrences(of: #""recurrence":"Every Thursday"}"#, with: #""recurrence":"Every Thursday","host":"# + host + "}")
        }
        let decode = { (json: String) in try Supabase.decode(Data(json.utf8), as: UpcomingEvent.self) }
        let page = try decode(with(#"{"target_type":"page","target_id":"p1","name":"CSB Athletics","kind":"College","picture":"https://x/csb-logo.webp","picture_kind":"logo"}"#))
        XCTAssertEqual(page.host, FollowRow(targetType: .page, targetId: "p1", name: "CSB Athletics", kind: "College",
                                            picture: "https://x/csb-logo.webp", pictureKind: "logo"))
        assertIsTheCard(page)
        let none = try decode(with("null"))
        XCTAssertNil(none.host, "a Group's Event or one with no host")
        let before = try decode(card)
        XCTAssertNil(before.host, "a card from before it said")
        let odd = try decode(with(#"{"target_type":"spaceship","target_id":"x","name":"?"}"#))
        XCTAssertNil(odd.host, "a host that doesn't read is none")
        assertIsTheCard(odd)

        var item = FeedCardItem(page)
        XCTAssertEqual(item.host?.target, FollowTarget(type: .page, id: "p1"))
        item.collabs = [EventCollab(id: "p1", name: "CSB Athletics"), EventCollab(id: "p2", name: "Milk & Honey Ciders")]
        XCTAssertEqual(EventHostRow.carried(item).map(\.id), ["p1", "p2"], "its host, then each business once")
        XCTAssertEqual(EventHostRow.carried(FeedCardItem(before)), [], "a card from before: no host row, no read")
        XCTAssertEqual(EventHostRow.carried(FeedCardItem(none)), [])
        item.groupID = "g1"
        XCTAssertEqual(EventHostRow.carried(item), [], "a Group's Event: its page is the Group's")
    }

    /// The card carries the local teams that play (BP app team-pages 15): each a row under the page's Host, in the card's
    /// order. One that doesn't read is left out, a card from before has none, a town team that is the Host has no second
    /// row, and a Group's Event has none.
    func testACardCarriesTheTeamsThatPlay() throws {
        let sartell = #"{"id":"a1","name":"Swim & Dive - Boys","town":null,"team":{"id":"t1","slug":"sartell","name":"Sartell High School","short":"Sartell","logo":"https://x/s.png","colors":["1A4EA2"]}}"#
        let joes = #"{"id":"a2","name":"Baseball","town":"St. Joseph","team":{"id":"t2","slug":"st-joseph-joes","name":"St. Joseph Joes","short":"Joes","logo":null,"colors":null}}"#
        let host = #"{"target_type":"team","target_id":"t2","name":"St. Joseph Joes","kind":"team","picture":null,"picture_kind":null}"#
        let json = card.replacingOccurrences(of: #""recurrence":"Every Thursday"}"#,
                                             with: #""recurrence":"Every Thursday","teams":["# + sartell + #",{"id":"odd"},"# + joes + "]}")
        XCTAssertNotEqual(json, card)
        let event = try Supabase.decode(Data(json.utf8), as: UpcomingEvent.self)
        XCTAssertEqual(event.teams.map(\.id), ["a1", "a2"], "the one that doesn't read is left out, never the card")
        assertIsTheCard(event)

        var item = FeedCardItem(event)
        XCTAssertEqual(EventTeam.rows(item).map(\.id), ["a1", "a2"])
        XCTAssertEqual(EventTeam.rows(item).map(\.target),
                       [FollowTarget(type: .activity, id: "a1"), FollowTarget(type: .team, id: "t2")],
                       "a school's sport is followed alone, a town team as the team it is")
        item.host = try Supabase.decode(Data(host.utf8), as: FollowRow.self)
        XCTAssertEqual(EventTeam.rows(item).map(\.id), ["a1"], "a town team that is the Host is there once")
        item.groupID = "g1"
        XCTAssertEqual(EventTeam.rows(item), [], "a Group's Event: its page is the Group's")
        XCTAssertEqual(FeedCardItem(try Supabase.decode(Data(card.utf8), as: UpcomingEvent.self)).teams, [], "a card from before")
    }

    /// A team's row (team-pages 15): the school's short name and the game's sport without its level; at a meet the team
    /// page's own title; a town team by its name. A star for a high school, Follow for a college and a town team.
    func testATeamsRowSaysItsSchoolAndSport() {
        let row = { (slug: String, short: String, activity: String, town: String?) in
            EventTeam(id: "a", name: activity, town: town,
                      team: TeamSeason.School(id: "t", slug: slug, name: "\(short) School", short: short, logo: nil, colors: nil))
        }
        let rocori = row("rocori", "ROCORI", "Swimming & Diving - Boys", nil)
        XCTAssertEqual(rocori.title(sport: "Boys Swim"), "ROCORI Boys Swim")
        XCTAssertEqual(rocori.title(sport: "Boys Swim · JV"), "ROCORI Boys Swim")
        XCTAssertEqual(rocori.title(sport: nil), "ROCORI Boys Swimming & Diving", "a meet")
        XCTAssertFalse(rocori.follows)
        XCTAssertEqual(rocori.route.activity.id, "a")
        XCTAssertEqual(rocori.route.team.id, "t")

        let johnnies = row("saint-johns", "Saint John's", "Basketball", nil)
        XCTAssertEqual(johnnies.title(sport: "Basketball"), "Saint John's Basketball")
        XCTAssertTrue(johnnies.follows)

        let norsemen = row("st-cloud-norsemen", "Norsemen", "Hockey", "St. Cloud")
        XCTAssertEqual(norsemen.title(sport: "Hockey"), "Norsemen School", "its own name, no sport after it")
        XCTAssertTrue(norsemen.follows)
        XCTAssertTrue(norsemen.school.oneSport)
    }

    /// One rule for a host's picture (codebase-health-3 21): a logo when its kind says so, the Town's own page the Town
    /// logo, any other picture a photo, none the first letter. The card's mark, the white card's and the Event page's
    /// rows all ask it.
    func testAHostsPictureIsALogoAPhotoOrItsLetter() {
        let host = { (picture: String?, kind: String?) in
            FollowRow(targetType: .place, targetId: "h", name: "Bad Habit Brewing", kind: nil, picture: picture, pictureKind: kind)
        }
        let logo = host("https://x/bad-habit.webp", "logo").face
        XCTAssertEqual(logo?.kind, .logo)
        XCTAssertEqual(logo?.url, URL(string: "https://x/bad-habit.webp"))
        XCTAssertEqual(host("https://x/brewery.jpg", "photo").face?.kind, .photo)
        XCTAssertEqual(host("https://x/brewery.jpg", nil).face?.kind, .photo, "a picture of no kind: a photo")
        XCTAssertNil(host(nil, "logo").face, "no picture: the first letter")
        XCTAssertNil(host(nil, nil).face)
        let town = host(nil, FollowRow.townKind).face
        XCTAssertEqual(town?.url, Town.logoURL, "the Town's own page: the app's Town logo")
        XCTAssertEqual(town?.kind, .logo)
    }

    /// The card's mark shows the host its tap opens (Jesse, 2026-12-04: "yes to both"): its picture and name, not the
    /// card's own host picture, found by another name. A host with no picture, or a card that carries none, keeps the
    /// card's own.
    func testTheCardsMarkIsTheHostItOpens() throws {
        let decode = { (host: String) in
            try Supabase.decode(Data(self.card.replacingOccurrences(of: #""recurrence":"Every Thursday"}"#,
                                                                    with: #""recurrence":"Every Thursday","host":"# + host + "}").utf8),
                                as: UpcomingEvent.self)
        }
        let opens = FeedCardItem(try decode(#"{"target_type":"place","target_id":"p9","name":"Clemens Gym","kind":null,"picture":"https://x/gym-logo.webp","picture_kind":"logo"}"#))
        XCTAssertEqual(opens.hostMark.picture?.url, URL(string: "https://x/gym-logo.webp"), "the page the tap opens")
        XCTAssertEqual(opens.hostMark.name, "Clemens Gym", "its name, for the letter and VoiceOver")

        let bare = FeedCardItem(try decode(#"{"target_type":"place","target_id":"p9","name":"Clemens Gym","kind":null,"picture":null,"picture_kind":null}"#))
        XCTAssertEqual(bare.hostMark.picture?.url, URL(string: "https://x/csb-logo.webp"), "a host with no picture: the card's")
        XCTAssertEqual(bare.hostMark.name, "Bennie Volleyball Boosters")

        var before = FeedCardItem(try Supabase.decode(Data(card.utf8), as: UpcomingEvent.self))
        XCTAssertEqual(before.hostMark.picture?.kind, .logo, "a card that carries no host: its own logo")
        before.hostAvatar = URL(string: "https://x/anna.jpg")
        XCTAssertEqual(before.hostMark.picture, PlacePicture(url: URL(string: "https://x/anna.jpg")!, kind: .photo),
                       "a neighbour's photo first, as the samples draw it")
        before.hostPicture = nil
        before.hostAvatar = nil
        XCTAssertNil(before.hostMark.picture, "nothing: the first letter")
    }

    /// The Town feed's Event rows are their card; the feed's own extras (reason, hearts, leaving time) stay
    /// the row's, and the old `saved` column builds before inside-cards 16 read is passed over. An Event row with no card, or one that doesn't decode, is left out, never the feed; news and
    /// posts carry no card.
    func testTheTownFeedsRowsReadTheirCard() throws {
        let json = """
        [{"id":"e1","title":null,"recurrence":null,"leaves_at":"2026-11-06T04:00:00+00:00","reason":"friend",
          "reason_name":"Anna","score":null,"heart_count":5,"hearted":true,"saved":true,"club_id":null,
          "in_club":false,"kind":"event","poster":null,"card":\(card)},
         {"id":"e2","title":null,"recurrence":null,"leaves_at":"2026-11-07T04:00:00+00:00","kind":"event",
          "card":{"title":"Quiz night"}},
         {"id":"e3","title":null,"recurrence":"Every Saturday","leaves_at":"2026-11-08T04:00:00+00:00","kind":"event",
          "card":null},
         {"id":"n1","title":"Road work on Minnesota St","location":null,"image_url":null,"source_name":"City",
          "created_at":"2026-11-02T15:00:00+00:00","recurrence":null,"leaves_at":"2026-11-09T15:00:00+00:00",
          "kind":"news","source_url":"https://x/road","card":null}]
        """
        let lines = try CommunityAPI.townFeedLines(from: Data(json.utf8))
        XCTAssertEqual(lines.count, 2, "the Event and the news; the two Events without a card are left out")
        let rows = try CommunityAPI.townFeedRows(from: Data(json.utf8))
        XCTAssertEqual(rows.map(\.event.id), ["e1"], "news never becomes an Event")

        assertIsTheCard(rows[0].event)
        XCTAssertEqual([rows[0].reason, rows[0].reasonName], ["friend", "Anna"])
        XCTAssertEqual(rows[0].heartCount, 5)
        XCTAssertEqual(rows[0].leavesAt, DateHelpers.timestamp("2026-11-06T04:00:00+00:00"))
        let page = TownFeed.card(rows[0])
        XCTAssertEqual(page.sourceURL, URL(string: "https://gobennies.com/sports/volleyball/schedule"))
        XCTAssertEqual(page.hostPicture?.kind, .logo)
        XCTAssertEqual(page.game?.live?.score, [2, 1])
        XCTAssertEqual(page.friendsGoing.map(\.name), ["Anna"], "the card's friends ride the card")
        XCTAssertEqual(page.recurrence, "Every Thursday", "the repeat is the card's, not the row's")
        XCTAssertEqual([page.likeCount], [5], "the row's hearts, as a feed kept from before the card had them shows")
        XCTAssertTrue(page.isLiked)
    }

    /// Daily's Event of the day had no found link or host picture of its own: its card brings them to the
    /// Event page it opens.
    func testTheEventOfTheDayBringsItsLinkWithTheCard() throws {
        let json = """
        [{"id":"e1","recurrence":null,"leaves_at":"2026-11-06T04:00:00+00:00","reason":"today","reason_name":null,
          "score":null,"heart_count":0,"hearted":false,"saved":false,"club_id":null,"in_club":false,
          "card":\(card)}]
        """
        let row = try XCTUnwrap(CommunityAPI.townFeedRows(from: Data(json.utf8)).first)
        assertIsTheCard(row.event)
        let daily = try XCTUnwrap(DailyEvent(row: row))
        XCTAssertEqual(daily.item.sourceURL, URL(string: "https://gobennies.com/sports/volleyball/schedule"))
        XCTAssertEqual(daily.item.hostPicture?.url, URL(string: "https://x/csb-logo.webp"))
    }

    /// Liked's rows are their card alone, hearted as the card says, Going only where the card says so (inside-cards
    /// 16). A row whose card doesn't decode is left out, never the list.
    func testLikedReadsTheCard() throws {
        let notGoing = card.replacingOccurrences(of: #""going":true"#, with: #""going":false"#)
        let json = """
        [{"card":\(notGoing)}, {"card":{"title":"Quiz night"}}, {"card":null}]
        """
        let likes = try CommunityAPI.myGoingRows(from: Data(json.utf8))
        XCTAssertEqual(likes.map(\.id), ["e1"])
        let event = try XCTUnwrap(likes.first)
        XCTAssertEqual(event.sourceURL, URL(string: "https://gobennies.com/sports/volleyball/schedule"))
        XCTAssertEqual(event.game?.live?.score, [2, 1])
        XCTAssertFalse(event.rsvpd, "the card says not Going")
        let page = FeedCardItem(event)
        XCTAssertEqual([page.likeCount], [3])
        XCTAssertTrue(page.isLiked, "the Event page opened from Liked shows the heart as yours")
        XCTAssertEqual(page.sourceURL, URL(string: "https://gobennies.com/sports/volleyball/schedule"))
    }

    /// A card kept from before it carried the heart still decodes, saying none.
    func testACardWithoutTheHeartSaysNone() throws {
        let old = card.replacingOccurrences(of: #""heart_count":3,"hearted":true,"#, with: "")
        XCTAssertNotEqual(old, card)
        let event = try XCTUnwrap(CommunityAPI.myGoingRows(from: Data("[{\"card\":\(old)}]".utf8)).first)
        XCTAssertEqual([event.heartCount], [0])
        XCTAssertFalse(event.hearted)
    }

    /// The bell's rows are their card, its game with the live score, beside what changed, where it moved from
    /// and what you follow that it is of. A row whose card doesn't decode is left out, never the bell.
    func testTheBellReadsTheCardWithItsScore() throws {
        let json = """
        [{"card":{"title":"Quiz night"},"changed_at":"2026-11-02T16:00:00+00:00","moved_from":null,
          "followed":null,"followed_logo":null},
         {"card":\(card),"changed_at":"2026-11-02T15:00:00+00:00",
          "moved_from":{"event_date":"2026-11-05","start_time":"6 PM","location":"Clemens Gym"},
          "followed":"CSB Volleyball","followed_logo":"https://x/csb.png"}]
        """
        let notices = try CommunityAPI.changeRows(from: Data(json.utf8))
        XCTAssertEqual(notices.map(\.event.id), ["e1"])
        let notice = try XCTUnwrap(notices.first)
        assertIsTheCard(notice.event)
        XCTAssertEqual(notice.movedFrom?.startTime, "6 PM")
        XCTAssertEqual(notice.followed, "CSB Volleyball")
        XCTAssertEqual(notice.changedAt, DateHelpers.timestamp("2026-11-02T15:00:00+00:00"))
        XCTAssertEqual(FeedCardItem(notice.event).sourceURL, URL(string: "https://gobennies.com/sports/volleyball/schedule"))
    }

    /// An Event sent in a chat, and a Going chat's Event, are their card: their Event page says how it repeats
    /// (BP app inside-cards 23). A card from before the repeat says none.
    func testAChatsEventSaysHowItRepeats() throws {
        let json = """
        [{"id":"1","client_id":"E","sender_id":"sam","kind":"event","body":null,"photo_path":null,"photo_w":null,
          "photo_h":null,"card":\(card),"created_at":"2026-11-03T18:00:00+00:00"}]
        """
        let message = try XCTUnwrap(ChatAPI.messages(from: Data(json.utf8)).first)
        guard case .event(let item) = message.content else { return XCTFail("an Event message") }
        XCTAssertEqual(item?.recurrence, "Every Thursday")
        XCTAssertEqual(try Supabase.decode(Data(card.utf8), as: ChatEvent.self).card?.recurrence, "Every Thursday")
        let before = card.replacingOccurrences(of: #","recurrence":"Every Thursday""#, with: "")
        XCTAssertNil(try Supabase.decode(Data(before.utf8), as: ChatEvent.self).card?.recurrence)
    }

    /// A card's date chip, from the one formatter made once (tab-lag 02): the day as the card shows it, and
    /// nothing for a date that isn't one.
    func testTheDateChip() {
        XCTAssertEqual(FeedCardItem.dateChip(from: "2026-11-18"), "WED NOV 18")
        XCTAssertEqual(FeedCardItem.dateChip(from: "2027-01-01"), "FRI JAN 1")
        XCTAssertEqual(FeedCardItem.dateChip(from: nil), "")
        XCTAssertEqual(FeedCardItem.dateChip(from: "Nov 18"), "")
    }
}
