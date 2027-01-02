//
//  Models.swift
//  Block Party — data models, ported 1:1 from packages/core/src/types.ts.
//
//  Decoding uses .convertFromSnakeCase, so Swift camelCase ↔ DB snake_case
//  (event_date ↔ eventDate, image_url ↔ imageUrl, …).
//

import Foundation

/// A Group's or a post's review state. A Group is `pending` while its checks run (only its starter, members and the
/// invited see it), `rejected` (only its starter) or `closed` by its Admin (`clubs_status_check`).
nonisolated enum ClubStatus: String, Codable, Sendable { case pending, approved, rejected, closed }
/// A `club_events` row's kind: an Event, a trail, or a neighbour's post (BP app town-feed 29).
enum PostKind: String, Codable { case event, trail, post }

// MARK: - Public view models (some fields derived client-side)

struct ClubRow: Codable, Identifiable, Hashable {
    let id: String
    let submittedBy: String?
    let status: ClubStatus
    let name: String
    let host: String?
    let schedule: String?
    let location: String?
    let vibe: String?
    let description: String?
    let expectations: String?
    let createdAt: String
    /// The photo its starter picked, its Kind and whether it is Private: what the Review queue shows of a waiting
    /// Group (BP app break-it 16).
    var imageUrl: String? = nil
    var kind: String? = nil
    var kind2: String? = nil
    var `private`: Bool? = nil
    /// Who started it, first name and photo, as `list_held_groups` sends them to the admin, also for a starter the
    /// admin can't find (BP app break-it 56). Nil from any other read, and when their account is gone.
    var starter: ReviewPoster? = nil

    /// Its page as the Review queue opens it: what the row holds, still waiting, with nobody in it as far as the
    /// reviewer is told, so the page shows its picture, Kinds and About and nothing to join.
    var group: TownGroup {
        var group = TownGroup(id: id, name: name, kind: kind)
        group.kind2 = kind2
        group.schedule = schedule
        group.location = location
        group.about = description
        group.status = status
        group.imageUrl = imageUrl.flatMap(URL.init(string:))
        group.isPrivate = `private` ?? false
        if submittedBy != nil { group.created = createdAt }
        return group
    }
}

/// One group as `get_groups` sends it (supabase/migrations/*_groups.sql, BP app
/// docs/plans/rsvp-and-groups ticket 05): what the Search tab's Groups shelf and a Group page
/// show. Its pictures are worked out on the server: its own photos, never its meeting place's
/// (place-photos 13), and a logo for when there is none. A photo or meeting that doesn't decode
/// is left out; it never costs the group.
nonisolated struct TownGroup: Decodable, Hashable, Identifiable, Sendable {
    /// A get-together `get_groups` worked out from the group's meeting rules.
    struct Meeting: Decodable, Hashable, Sendable {
        let what: String
        /// The town day, "2026-10-20".
        let day: String
        /// "18:00"; nil when the group doesn't say.
        var time: String? = nil
        /// Only when it isn't the group's usual place.
        var place: String? = nil
        /// Read from the group's own calendar and outside St. Joseph (a St. Cloud club's other runs): it shows on
        /// the Group page, but the hello leaves it out.
        var away: Bool? = nil

        private enum CodingKeys: String, CodingKey { case what, day, time, place = "where", away }
    }

    let id: String
    var name: String
    var kind: String? = nil
    /// Its second Kind (start-a-group 11): set only beside a first.
    var kind2: String? = nil
    var schedule: String? = nil
    var location: String? = nil
    var about: String? = nil
    var pageUrl: String? = nil
    var photos: [PlacePicture] = []
    var logo: PlacePicture? = nil
    var meetings: [Meeting] = []
    var memberCount = 0
    var joined = false
    /// Approved, or for a Group a neighbour started (BP app start-a-group 02) pending or rejected; a word the app
    /// doesn't know reads as approved.
    var status = ClubStatus.approved
    /// "Sam": who invited you, while you aren't in it yet.
    var invitedBy: String? = nil
    /// The photo its starter picked; a Group from the town's list has none.
    var imageUrl: URL? = nil
    /// Private (start-a-group 03): to anyone not in it, no time, place, meetings or members; Ask to join.
    var isPrivate = false
    /// You asked to join this private Group (and kept "Asked" after a no).
    var asked = false
    /// Join requests waiting: the Admin's (its starter's) alone; nil for anyone else.
    var requests: Int? = nil
    /// Who adds Events (start-a-group 04): "admin" (Only me), "picked" (Members I pick) or "members".
    var eventsBy: String? = nil
    /// Private can't be turned off, told only to its Admin: started by someone under 18 (SPEC decision 5), or by
    /// someone who hasn't added a birthday.
    var alwaysPrivate = false
    /// When a neighbour started it, as `get_groups` sends it; nil for a Group from the town's list.
    var created: String? = nil
    /// Up to 3 members for its card on the Groups tab, friends first, then the newest in (BP app friends 17): none
    /// signed out, or for a private Group seen from outside.
    var faces: [GroupFace] = []

    /// You run it (start-a-group 04): its Admin, who edits, hands over and closes it. A turned-down Group has none.
    var isAdmin: Bool { requests != nil && status != .rejected }

    private enum CodingKeys: String, CodingKey {
        case id, name, kind, kind2, schedule, location, about, pageUrl, photos, logo, meetings, memberCount, joined,
             status, invitedBy, imageUrl, asked, requests, eventsBy, alwaysPrivate, created, faces
        case isPrivate = "private"
    }

    init(id: String, name: String, kind: String? = nil, photos: [PlacePicture] = [], logo: PlacePicture? = nil,
         meetings: [Meeting] = [], memberCount: Int = 0) {
        self.id = id
        self.name = name
        self.kind = kind
        self.photos = photos
        self.logo = logo
        self.meetings = meetings
        self.memberCount = memberCount
    }

    init(from decoder: Decoder) throws {
        struct Lenient<T: Decodable>: Decodable {
            let value: T?
            init(from decoder: Decoder) { value = try? T(from: decoder) }
        }
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        kind = try? c.decodeIfPresent(String.self, forKey: .kind)
        kind2 = try? c.decodeIfPresent(String.self, forKey: .kind2)
        schedule = try? c.decodeIfPresent(String.self, forKey: .schedule)
        location = try? c.decodeIfPresent(String.self, forKey: .location)
        about = try? c.decodeIfPresent(String.self, forKey: .about)
        pageUrl = try? c.decodeIfPresent(String.self, forKey: .pageUrl)
        photos = ((try? c.decodeIfPresent([Lenient<PlacePicture>].self, forKey: .photos)) ?? [])
            .compactMap(\.value).filter { $0.kind == .photo }
        logo = (try? c.decodeIfPresent(Lenient<PlacePicture>.self, forKey: .logo))?.value
        meetings = ((try? c.decodeIfPresent([Lenient<Meeting>].self, forKey: .meetings)) ?? []).compactMap(\.value)
        memberCount = (try? c.decodeIfPresent(Int.self, forKey: .memberCount)) ?? 0
        joined = (try? c.decodeIfPresent(Bool.self, forKey: .joined)) ?? false
        status = (try? c.decodeIfPresent(ClubStatus.self, forKey: .status)) ?? .approved
        invitedBy = try? c.decodeIfPresent(String.self, forKey: .invitedBy)
        imageUrl = (try? c.decodeIfPresent(String.self, forKey: .imageUrl)).flatMap { $0.flatMap(URL.init(string:)) }
        isPrivate = (try? c.decodeIfPresent(Bool.self, forKey: .isPrivate)) ?? false
        asked = (try? c.decodeIfPresent(Bool.self, forKey: .asked)) ?? false
        requests = try? c.decodeIfPresent(Int.self, forKey: .requests)
        eventsBy = try? c.decodeIfPresent(String.self, forKey: .eventsBy)
        alwaysPrivate = (try? c.decodeIfPresent(Bool.self, forKey: .alwaysPrivate)) ?? false
        created = try? c.decodeIfPresent(String.self, forKey: .created)
        faces = ((try? c.decodeIfPresent([Lenient<GroupFace>].self, forKey: .faces)) ?? []).compactMap(\.value)
    }
}

/// nonisolated: a plain value the pure `nonisolated` rules build and compare
/// (`EventWhen`, `FeedCardItem`). Without this its synthesized Hashable is
/// MainActor-isolated and every nonisolated comparison trips the 0-warning bar.
nonisolated struct UpcomingEvent: Identifiable, Hashable {
    let id: String
    let title: String
    let eventDate: String
    let startTime: String?
    let location: String?
    var goingCount: Int
    let createdAt: String
    /// The organizer's own uploaded photo (club_events.image_url) — the truest
    /// "photo of this event", from its card; nil when none.
    var imageUrl: String? = nil
    /// The viewer's RSVP state. Defaulted so activities and profile callers that
    /// only need the event summary remain source-compatible.
    var rsvpd: Bool = false
    /// Every account's hearts, and whether the viewer gave one: the Event card's (inside-cards 16), so a heart
    /// shows the same from every door. A heart is a save: You's Liked lists them.
    var heartCount: Int = 0
    var hearted: Bool = false
    /// The organizing club, when this event belongs to one.
    var clubName: String? = nil
    /// The event category, with legacy/null rows falling back to the neutral icon.
    var category: EventCategory = .other
    /// When the event ends, parsed from `club_events.end_at`. Nil is the norm
    /// until that column ships — and it stays legitimate afterwards, because the
    /// column is nullable. Consumers must degrade to the start instant, never
    /// invent an end.
    var endAt: Date? = nil
    /// `club_events.all_day`. Defaults false, which is also what every row reads
    /// before the column exists.
    var isAllDay: Bool = false
    /// Who announced a found event (ADR-021), shown where a club's name would be.
    var sourceName: String? = nil
    /// Called off: its source's schedule dropped it (`club_events.cancelled_at`, BP app
    /// docs/plans/watch-every-place, ticket 12). Rows from before the reads said so are on.
    var cancelled: Bool = false
    /// The picture of where it happens, from the photos Block Party keeps itself
    /// (`public.place_picture`): nil for an event at no known place, and on rows read
    /// before the feeds sent it.
    var placePicture: PlacePicture? = nil
    /// Who puts it on, as a picture beside its name on the Town card: the logo of the place it was
    /// found on, else its photo (`private.host_picture`). nil for an unknown host, and on rows read
    /// before the feed sent it.
    var hostPicture: PlacePicture? = nil
    /// The businesses it was made with besides its host, in order (`club_events.collab_entry_ids`, BP app town-feed 58):
    /// an Instagram collab post's other authors. Empty for one host, and on a card read before it said so.
    var collabs: [EventCollab] = []
    /// Whose page the host's mark opens (the card's `host`, `private.card_host`, BP app codebase-health-3 10), so a tap opens
    /// it with no read. nil for a Group's Event (its card opens the Group), one with no host, and a card read before it
    /// carried one.
    var host: FollowRow? = nil
    /// The local teams that play in it (the card's `teams`, `private.event_teams`, BP app team-pages 15), the rows under
    /// its page's Host. Empty for none, and on a card read before it said so.
    var teams: [EventTeam] = []
    /// The organizer's own words (`club_events.description`), the Event page's About: nil for
    /// an event without them (a game), and on rows read before the feeds sent them.
    var description: String? = nil
    /// What it costs, as words a source said ("Free", "$22, $20 seniors, $15 students"; `club_events.price`, BP app
    /// inside-cards 14): the Event page's price line. nil when no source says, and the page shows nothing then.
    var price: String? = nil
    /// Who it's for by age as a source said it, "21+" or "Ages 6–14" (`club_events.ages`, BP app inside-cards 30): it
    /// leads the Event page's price line and ends the Town card's time line, like a LEGO box's "18+". nil shows nothing.
    var ages: String? = nil
    /// The last day to sign up, "2026-12-03" (`club_events.signup_by`, BP app watch-every-place 51): the Event page's line
    /// under the price. nil when no source says, and the page shows nothing then.
    var signupBy: String? = nil
    /// Where it is (the card's `lat`, `lng` and `no_place`, BP app inside-cards 19): its spot, at no one place, or nil
    /// when not known, on a row with no card or one read before the card said so. What its page's Map does.
    var spot: EventSpot? = nil
    /// A game between two teams (BP app docs/plans/game-card, ticket 01): its Town card shows
    /// the teams instead of a photo. nil for any other event, and on rows read before the feed
    /// sent it.
    var game: Game? = nil
    /// What it is in one to three words, the morning tagger's ("Lecture"; BP app event-card 05).
    /// nil until it's tagged, and on rows read before the feed sent it.
    var what: String? = nil
    /// The page it was found on (`club_events.source_url`, ADR-021), the Event page's link under
    /// About. Every Event read's card sends it; nil for a neighbour's own event.
    var sourceURL: URL? = nil
    /// Up to three of the caller's friends Going, newest Going first: every Event read's card sends them
    /// (`private.event_cards`; BP app you-tab 07, town-feed 28 and friends-on-event-page).
    var friendsGoing: [FeedFriend] = []
    /// A real happening (`private.is_live_kind`, town-feed 41): what "Now" and live mean on every screen.
    /// A row with no card to say so isn't (`init(from:)`, `TownPage`).
    var liveKind: Bool = true
    /// How its series repeats ("Every Tuesday"; `private.series_repeats`), the Event page's day row from every
    /// door (BP app inside-cards 23). nil for a one-off, no clear pattern, a called-off week, and a row with no card.
    var recurrence: String? = nil
    /// The part of a long Event on now, else its next: an artist talk at 3 PM (the Town feed's `card.part`, BP app
    /// happening-now 04). nil for most Events, and from every read but the Town feed's.
    var part: EventPart? = nil
    /// Its Interest id as the database writes it (`club_events.category`, one of `Interests.all`): the Event calendar's
    /// filter (BP app backlog 91). `category` keeps the older ten kinds. nil on a row with no category.
    var interest: String? = nil
    /// Only its poster's friends may see it (`club_events.friends_only`, BP app backlog 101): Share sends it only from its
    /// poster, one to one, with no website link. false on a card from before it said so.
    var friendsOnly = false
    /// You follow the whole school, and this is one sport's, band's or club's you never starred (the card's
    /// `one_activity`, BP app added-pill 09; Jesse, 2027-01-01): no hello pill or bell row says the school added it.
    var oneActivity = false
}

/// A part of a long Event at a time its host wrote (`public.event_parts`, BP app happening-now 03), finished by the
/// server (`get_event_parts`): its end the host's, else an hour on. `live`: a real happening under 12 hours, the only
/// kind that reads "Now · Artist talk" or counts down.
nonisolated struct EventPart: Decodable, Hashable, Sendable {
    let title: String
    let start: Date
    let end: Date
    let live: Bool

    init(title: String, start: Date, end: Date, live: Bool = true) {
        self.title = title
        self.start = start
        self.end = end
        self.live = live
    }

    private enum Keys: String, CodingKey { case title, startsAt, endsAt, live }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Keys.self)
        guard let start = DateHelpers.timestamp(try c.decode(String.self, forKey: .startsAt)),
              let end = DateHelpers.timestamp(try c.decode(String.self, forKey: .endsAt))
        else { throw DecodingError.dataCorruptedError(forKey: .startsAt, in: c, debugDescription: "not a time") }
        self.init(title: try c.decode(String.self, forKey: .title), start: start, end: end,
                  live: try c.decode(Bool.self, forKey: .live))
    }
}

/// Where an event happens, as a picture (`public.place_picture`, BP app
/// docs/plans/place-photos): the place's own photo, or its logo when we have no photo of
/// it. Saved once in Block Party's Storage, so showing it costs no lookup (Jesse,
/// 2026-11-01, MEMORY.md).
nonisolated struct PlacePicture: Decodable, Hashable, Sendable {
    enum Kind: String, Decodable, Sendable { case photo, logo }

    let url: URL
    let kind: Kind
    /// A freely licensed photo's author and licence ("Tomruen · CC BY-SA 4.0"); nil for a
    /// photo from the place's own website, which is credited to that site.
    var credit: String? = nil
    /// The page the photo came from.
    var site: URL? = nil
    /// A logo's backdrop hue, as Search's (`SearchLogo`); nil for a black, white or grey one.
    var hue: Double? = nil
    /// The photo's size in pixels, so a card takes its shape before it loads (BP app
    /// docs/plans/event-card, ticket 01); nil for a logo.
    var width: Int? = nil
    var height: Int? = nil
    /// The place's other live photos, after this cover, as they came (ticket 02): read
    /// through `more`, so one that doesn't decode never costs the cover.
    var others: [Lenient]? = nil
    /// This is the place's cover, not a photo of the Event (`public.event_picture`, BP app town-feed
    /// 40): its Town card goes white, its page still shows it. nil on every other picture.
    var cover: Bool? = nil
    /// This is a flyer or event graphic: its words matter, so it shows whole rather than cropped (BP app
    /// event-photos 16). nil on every other picture.
    var whole: Bool? = nil
    /// The Event's flyer when this picture is something else, its own photo or a scene: its page swipes from this to
    /// the flyer (BP app town-feed 59). nil on every other picture. Boxed: a picture can't hold a picture by value.
    var flyerBox: Box? = nil
    /// That flyer also lists an Event with another title: the Event is part of its host's lineup (town-feed 59).
    var lineup: Bool? = nil
    /// The Event's other own photos after this one, in order: an exhibit's other pieces of its show, which its page
    /// swipes through (BP app event-photos 25). nil on every other picture.
    var morePieces: [Lenient]? = nil
    /// A photo of its place's kind of Event, not of this one (`place_photos.kind = 'scene'`): it shows on the card,
    /// but never makes it a big Town card (BP app town-feed 87). nil on every other picture.
    var scene: Bool? = nil
    /// A cover's place's logo, for the small card, which never shows a cover (BP app town-feed 102). nil when the place
    /// has none, and on every other picture.
    var logoBox: Box? = nil

    private enum CodingKeys: String, CodingKey {
        case url, kind, credit, site, hue, cover, whole, lineup, scene
        case width = "w", height = "h", others = "more", flyerBox = "flyer", morePieces = "pieces", logoBox = "logo"
    }

    /// The logo of the place this is a cover of, when it decodes.
    var logo: PlacePicture? { logoBox?.value }

    /// The Event's other pieces, in order, the ones that decode.
    var pieces: [PlacePicture] { morePieces?.compactMap(\.value) ?? [] }

    /// The flyer to swipe to, when it decodes.
    var flyer: PlacePicture? { flyerBox?.value }

    /// A picture inside a picture. One that doesn't decode is none.
    final class Box: Decodable, Hashable, @unchecked Sendable {
        let value: PlacePicture?
        init(_ value: PlacePicture?) { self.value = value }
        required init(from decoder: Decoder) { value = try? PlacePicture(from: decoder) }
        static func == (a: Box, b: Box) -> Bool { a.value == b.value }
        func hash(into hasher: inout Hasher) { hasher.combine(value) }
    }

    /// The place's other photos, in order, for a card to swipe to and its Event page to show.
    var more: [PlacePicture] { others?.compactMap(\.value) ?? [] }

    /// Width over height; nil without a size.
    var aspect: Double? {
        guard let width, let height, width > 0, height > 0 else { return nil }
        return Double(width) / Double(height)
    }

    /// What the photo's chip says: its author and licence, else the site's name without
    /// "www." or its ending ("krewemn", not "krewemn.com": Jesse, 2026-10-19, to keep the
    /// chip small). nil for a logo.
    var creditLine: String? {
        guard kind == .photo else { return nil }
        if let credit, !credit.isEmpty { return credit }
        return LinkSite(site)?.short
    }

    /// One that doesn't decode is no picture: a bad row never costs the feed.
    struct Lenient: Decodable, Hashable {
        let value: PlacePicture?
        init(from decoder: Decoder) { value = try? PlacePicture(from: decoder) }
    }
}

/// A row on a business's page in Search (`places.links`, BP app docs/plans/place-photos): its
/// website or one of its social pages. Strings, so a link the app doesn't know never costs the
/// place list; `BusinessPage.rows` keeps the ones it can draw.
nonisolated struct PlaceLink: Decodable, Hashable, Sendable {
    /// website, facebook or instagram.
    let kind: String
    let url: String
}

nonisolated extension PlaceLink {
    /// Never throws: one badly written link would fail the whole read of the places, Search's and the map's
    /// (BP app data-audit 08). Missing parts are empty, so `BusinessPage.rows` leaves the link out.
    init(from decoder: Decoder) throws {
        let row = try? decoder.container(keyedBy: CodingKeys.self)
        kind = (try? row?.decode(String.self, forKey: .kind)) ?? ""
        url = (try? row?.decode(String.self, forKey: .url)) ?? ""
    }

    private enum CodingKeys: String, CodingKey { case kind, url }
}

/// One row of `get_town_feed` (`supabase/migrations/*_town_feed*.sql`): an event (its card, which says how
/// it repeats), when it leaves the Town feed, why it's there (the recipe's top reason and the one name it
/// needs), for the admin the points behind its place, and its hearts (everyone's, and
/// whether you hearted it), which its card carries too: a feed kept from before the card had them
/// still shows them. Rows kept from before the recipe have no reason, and from before hearts, none.
nonisolated struct TownFeedRow: Hashable {
    let event: UpcomingEvent
    let leavesAt: Date
    var reason: String? = nil
    var reasonName: String? = nil
    var heartCount = 0
    var hearted = false
    /// The approved group putting it on, and whether the caller is in it (rsvp-and-groups 07).
    var groupID: String? = nil
    var inGroup = false
}

/// Town news in the Town feed (BP app town-feed 35): a place's special, deal or new thing, or town
/// news, in Block Party's words, with the post it came from to open. Its place's logo (else its
/// photo) is its avatar; with neither, the place's first letter.
nonisolated struct TownNews: Hashable, Identifiable, Sendable {
    let id: String
    let place: String
    /// Its one line of facts, else its title.
    let words: String
    let post: URL
    var picture: PlacePicture? = nil
    let leavesAt: Date
    /// When Block Party added it (the morning watch's read, not the post's own date); the hello pill
    /// says news added since your last open (hello-drop 03).
    var published: Date? = nil
    /// Its headline, over its picture on the Town card (found-posts); nil where only the words are known.
    var title: String? = nil
    /// The interest it shares with you, by id, for its ••• sheet's why line (news-menu); nil when none.
    var interest: String? = nil
    /// What your taps taught that lifted it (feed-learns 06), for the same line; nil when none.
    var learned: String? = nil
    /// Whether you hearted it, and every account's hearts, as the read sent them (inside-cards 22);
    /// `RealLifeActions` lays your taps over them.
    var hearted = false
    var heartCount = 0
    /// Its post's own photo and that photo's shape, width over height (BP app town-feed 53): with one, the Town photo
    /// card; nil keeps the white card.
    var photo: URL? = nil
    var photoAspect: Double? = nil
    /// Its photo is the post's own graphic, whose words already say the story: the Town card shows it with no
    /// headline of ours (BP app town-feed 77; Jesse, 2026-11-17).
    var photoIsFlyer = false
    /// Every picture of its post in order, its photo first, when it has several (town-feed 77): its page swipes them.
    var photos: [URL] = []
    /// The Town feed says draw it small though it has its photo: a Big News at your third look (BP app news 02).
    var small = false
    /// Its shown comments, as the read sent them (BP app news 03); its card's pill counts its thread once read.
    var comments = 0
    /// From a Newsroom, a news outlet or a public office (BP app post-card 02): it keeps the News card. Missing is false.
    var newsroom = false
    /// Area news (BP app area-news 04): the town or area its outlet's story happened in, which its card says in place of
    /// "News"; nil for the Town's own News.
    var town: String? = nil
    /// A live warning for the area (BP app friends 35): the Community tab draws it as the mock's warning card, on top.
    var warning: TownWarning? = nil

    /// A business's, a school's or a team's News with its own photo draws as a post, its Strip under the photo; a
    /// Newsroom's keeps the News card (BP app post-card 02).
    var drawsAsPost: Bool { !newsroom && photo != nil }

    /// A business's, a school's or a team's News with no photo of its own draws in the Town feed as a neighbour's
    /// no-photo post: the place's logo and name, its words cut at two lines, then the row (BP app post-card 03). A
    /// Newsroom's keeps news 02's small card.
    var drawsAsTextPost: Bool { !newsroom && photo == nil }

    /// The Town feed's large News card, with its photo; else the small one (BP app news 02, Nextdoor's local news).
    var large: Bool { photo != nil && !small }

    /// What the Town card sets as its title: the headline, else the facts stand in for it.
    var headline: String {
        let title = title?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return title.isEmpty ? words : title
    }

    /// The facts under the headline, only when they add something to it and its place's name
    /// (`NewsWords`). `words` stays whole for the hello pill and sharing.
    var facts: String? {
        words == headline || !NewsWords.adds(words, to: "\(headline) \(place)") ? nil : words
    }

    /// The headline over a no-photo post's facts, only when they don't already say it (BP app backlog 169): Kennedy's
    /// "Wednesday, Dec 23" needs its "Out Early".
    var lead: String? {
        guard let facts, NewsWords.adds(headline, to: "\(facts) \(place)") else { return nil }
        return headline
    }

    /// The words under a graphic with no headline over it (town-feed 77): its facts whole, as nothing above says
    /// them; nil when it has only its title.
    var flyerWords: String? { words == headline ? nil : words }
}

/// A Weather Service warning on now (BP app friends 35, mock `references/community-news/`): the area it is for and its
/// end, nil when the alert gave none.
nonisolated struct TownWarning: Hashable, Sendable {
    let area: String
    var ends: Date? = nil

    /// "Stearns County · Until 11 AM" today; "Until Fri 6 PM" another day; no end given: the area alone.
    func line(now: Date = .now, calendar: Calendar = .current) -> String {
        guard let ends else { return area }
        let format = DateFormatter()
        format.locale = Locale(identifier: "en_US_POSIX")
        format.timeZone = calendar.timeZone
        let hour = calendar.component(.minute, from: ends) == 0 ? "h a" : "h:mm a"
        format.dateFormat = calendar.isDate(ends, inSameDayAs: now) ? hour : "EEE \(hour)"
        return [area, "Until \(format.string(from: ends))"].filter { !$0.isEmpty }.joined(separator: " · ")
    }

    /// The sign, an SF Symbol by the warning's name (friends 35's list, first match wins).
    static func symbol(_ name: String) -> String {
        let name = name.lowercased()
        let signs: [([String], String)] = [
            (["fog"], "cloud.fog"), (["snow", "blizzard", "winter"], "cloud.snow"), (["ice", "freezing"], "cloud.sleet"),
            (["cold", "wind chill", "frost"], "thermometer.snowflake"), (["heat"], "thermometer.sun"),
            (["thunderstorm"], "cloud.bolt.rain"), (["tornado"], "tornado"), (["flood"], "water.waves"), (["wind"], "wind"),
            (["fire", "red flag"], "flame"),
        ]
        // Each from a word's start: "ice" is not in "police".
        return signs.first { $0.0.contains { name.range(of: "\\b\($0)", options: .regularExpression) != nil } }?.1
            ?? "exclamationmark.triangle"
    }
}

/// Whether News's second line says something its headline doesn't (Jesse, 2026-11-06, BP app
/// inside-cards 07 and 12): at least 2 in 5 of its real words are new. It counts words and can't
/// read, and the numbers and lists were set on one day's 31 stories (`assets/07-words/rule.py`),
/// so tune them here.
nonisolated enum NewsWords {
    static let new = 2, of = 5
    /// Words that say nothing alone ("m" and "p" are what's left of "p.m.").
    static let filler: Set<String> = ["a", "an", "and", "are", "as", "at", "be", "been", "by", "can", "for", "from",
                                      "has", "have", "in", "into", "is", "it", "its", "of", "on", "or", "that", "the",
                                      "their", "this", "to", "up", "was", "were", "will", "with", "who", "m", "p"]
    /// Words that say the same thing ("wins", "gets" and "gives" are already their word, as plurals are).
    static let same = ["won": "win", "elected": "win", "received": "get"]
    static let months: Set<String> = ["january", "february", "march", "april", "june", "july", "august", "september",
                                      "sept", "october", "november", "december"]

    static func adds(_ line: String, to known: String) -> Bool {
        let said = Set(real(known)), words = real(line)
        return !words.isEmpty && words.count(where: { !said.contains($0) }) * of >= words.count * new
    }

    /// Lowercased, without "'s", split on anything but a to z and 0 to 9, filler out, a plural as its word, a date as its
    /// short one.
    static func real(_ text: String) -> [String] {
        text.lowercased().replacing("'s", with: "").replacing("’s", with: "")
            .split { !($0.isASCII && ($0.isLetter || $0.isNumber)) }
            .map(String.init)
            .filter { !filler.contains($0) }
            .map { same[$0] ?? date($0) ?? plural($0) }
    }

    /// "january" is "jan" and "1st" is "1", so "January 1st" says "Jan 1" (BP app backlog 169).
    private static func date(_ word: String) -> String? {
        if months.contains(word) { return String(word.prefix(3)) }
        let day = word.dropLast(2)
        guard !day.isEmpty, day.allSatisfy(\.isNumber), ["st", "nd", "rd", "th"].contains(word.suffix(2)) else { return nil }
        return String(day)
    }

    /// "classes" is "class" and "clubs" is "club"; "class" stays.
    private static func plural(_ word: String) -> String {
        guard word.count > 3, word.hasSuffix("s") else { return word }
        if word.hasSuffix("sses") { return String(word.dropLast(2)) }
        return word.hasSuffix("ss") ? word : String(word.dropLast())
    }
}

/// A neighbour's post in the Town feed (BP app town-feed 29, references/post-screen): their own words,
/// maybe photos (up to 10, all in the first one's shape) and a Place, who posted it and the friends they tagged. It stays
/// 7 days. Friends-only ones reach only the poster's friends: the server sends them to no one else.
nonisolated struct TownPost: Hashable, Identifiable, Sendable {
    struct Person: Hashable, Sendable {
        let id: String
        let name: String
    }

    let id: String
    let poster: Person
    var posterPhoto: URL? = nil
    /// Their words; empty for a photo alone. An edit the check let up changes them (town-feed 44).
    var words: String
    var photo: URL? = nil
    /// The photo's shape, width over height, inside Instagram's limits (4:5 to 1.91:1); nil when
    /// unknown.
    var aspect: Double? = nil
    /// Its photos after the first, in the poster's order (town-feed 46), each shown in the first one's shape.
    var morePhotos: [URL] = []
    var place: String? = nil
    var tagged: [Person] = []
    /// The `@` names in its words still good for you, each with its page (BP app town-feed 60).
    var atNames: [AtName] = []
    /// Only the poster's friends see it.
    var friendsOnly = false
    let posted: Date
    let leavesAt: Date
    var heartCount = 0
    var hearted = false
    /// The comments everyone sees on it (BP app backlog 38): what its pill says, the same rule its sheet lists by.
    var comments = 0
    /// From you or someone you follow (friends follow each other), as the feed's row says: the Block
    /// Party tab's Following shows it (daily-tab 23).
    var followed = false
    /// Posted as a Place or an Organizer's page (BP app business-accounts 09): the page its name and picture open.
    /// `poster` is then that page's name, never the person's.
    var host: FollowRow? = nil
    /// You run that Place: your Edit and Delete.
    var runs = false
    /// Its poll, when it is one (BP app backlog 95): the words are the question.
    var poll: TownPoll? = nil

    /// "Jesse is with Sam Lee at Sal's.", Facebook's line, or the name alone.
    var line: String { Self.line(name: poster.name, with: tagged.map(\.name), at: place) }

    /// The name line New post and its card share: "Jesse is with Sam Lee and 2 others at Sal's."
    static func line(name: String, with friends: [String], at place: String?) -> String {
        var place = place?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if place == name { place = "" }  // a Place at itself (business-accounts 09): its name alone
        let with = switch friends.count {
        case 0: ""
        case 1: " is with \(friends[0])"
        case 2: " is with \(friends[0]) and \(friends[1])"
        default: " is with \(friends[0]) and \(friends.count - 1) others"
        }
        if with.isEmpty && place.isEmpty { return name }
        return name + (with.isEmpty ? " is" : with) + (place.isEmpty ? "" : " at \(place)") + "."
    }

    /// With a photo it draws as the post card, as a business's News does (BP app post-card 04); with none, Facebook's post.
    var drawsAsPostCard: Bool { photo != nil }

    /// Every photo, the first first: what the card swipes through.
    var photos: [URL] { (photo.map { [$0] } ?? []) + morePhotos }

    /// The card's shape for the photo: its own, inside the limits; 4:5 when unknown.
    var photoAspect: Double {
        guard let aspect, aspect.isFinite, aspect > 0 else { return 4.0 / 5.0 }
        return min(max(aspect, 4.0 / 5.0), 1.91)
    }
}

/// A post's poll as its card reads it (BP app backlog 95, `private.post_poll`): 2 to 6 choices, when it ends, your vote,
/// and the counts per choice once you may see them (you voted, you posted it, or it has ended).
nonisolated struct TownPoll: Hashable, Sendable, Decodable {
    let choices: [String]
    let endsAt: Date
    /// The choice you voted for; nil until you vote.
    var mine: Int?
    /// Votes per choice, in the choices' order; nil while the counts are hidden from you.
    var votes: [Int]?

    /// Nextdoor's lengths (Jesse, 2026-12-22: "yes to all 3"): 1 day, 3 days, a week; 3 days at the start.
    static let lengths = [1, 3, 7]
    static let startLength = 3
    /// 2 to 6 choices (Nextdoor), each up to 80 letters (the database's check).
    static let fewest = 2
    static let most = 6
    static let choiceLimit = 80
    /// Nextdoor's question: 250 letters at most.
    static let questionLimit = 250

    init(choices: [String], endsAt: Date, mine: Int? = nil, votes: [Int]? = nil) {
        self.choices = choices
        self.endsAt = endsAt
        self.mine = mine
        self.votes = votes
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Keys.self)
        choices = try c.decode([String].self, forKey: .choices)
        guard let ends = DateHelpers.timestamp(try c.decode(String.self, forKey: .endsAt)), choices.count >= Self.fewest else {
            throw DecodingError.dataCorruptedError(forKey: .endsAt, in: c, debugDescription: "no end or too few choices")
        }
        endsAt = ends
        mine = try c.decodeIfPresent(Int.self, forKey: .mine)
        let counts = try c.decodeIfPresent([Int].self, forKey: .votes)
        votes = counts?.count == choices.count ? counts : nil
    }

    private enum Keys: String, CodingKey { case choices, endsAt, mine, votes }

    func ended(_ now: Date) -> Bool { now >= endsAt }
    /// A tap votes: you haven't, and it still runs. Who posted it sees the counts from the start and votes too (backlog
    /// 158). One that ended with its counts hidden still takes the tap: the database answers with the final results.
    func takesVote(_ now: Date) -> Bool { mine == nil && (votes == nil || !ended(now)) }
    var total: Int { votes?.reduce(0, +) ?? 0 }

    /// Each choice's share, whole percents; 0 for all with no votes yet.
    var percents: [Int] {
        guard let votes, total > 0 else { return choices.map { _ in 0 } }
        return votes.map { Int((Double($0) * 100 / Double(total)).rounded()) }
    }

    /// The line under the choices: "2 days left" before you vote, "24 votes · 2 days left" once the counts show,
    /// "24 votes · Final results" once it ends.
    func tally(_ now: Date) -> String {
        let when = ended(now) ? "Final results" : Self.left(endsAt.timeIntervalSince(now))
        guard votes != nil else { return when }
        return "\(total) \(total == 1 ? "vote" : "votes") · \(when)"
    }

    /// "3 days left" from a new 3-day poll: days to the nearest once a day or more is left, then hours, then minutes.
    static func left(_ seconds: TimeInterval) -> String {
        let minutes = max(Int((seconds / 60).rounded(.up)), 1)
        let days = minutes >= 1440 ? Int((Double(minutes) / 1440).rounded()) : 0
        let hours = minutes >= 60 ? Int((Double(minutes) / 60).rounded()) : 0
        if days > 0 { return days == 1 ? "1 day left" : "\(days) days left" }
        if hours > 0 { return hours == 1 ? "1 hour left" : "\(hours) hours left" }
        return minutes == 1 ? "1 minute left" : "\(minutes) minutes left"
    }
}

/// One line of `get_town_feed`, in its order: an Event, news (town-feed 35), or a neighbour's post
/// (town-feed 29).
nonisolated enum TownFeedLine: Hashable {
    case event(TownFeedRow)
    case news(TownNews)
    case post(TownPost)
}

/// One line of a round of the mix past the Town feed's line (`get_town_more`, town-feed 92): an Event the phone
/// holds, the list's or a later one, again, or a later ad (`news`, town-feed 108). An unknown kind is never drawn.
nonisolated struct TownMoreRow: Decodable, Hashable, Sendable {
    enum Kind: String, Decodable, Sendable { case again, news, unknown }
    let kind: Kind
    let id: String
}

nonisolated extension TownMoreRow {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        kind = (try? c.decode(Kind.self, forKey: .kind)) ?? .unknown
        id = try c.decode(String.self, forKey: .id)
    }

    private enum CodingKeys: String, CodingKey { case kind, id }
}

/// A friend Going to an Event, as the Town feed names them: first name, and their photo when
/// they have one in our bucket. Only friends who show their plans to friends (town-feed 28).
nonisolated struct FeedFriend: Hashable, Sendable {
    let name: String
    let photo: URL?
}

// MARK: - Social layer (follow / like / comment / feed) — Today tab remake.
// New tables (town_follows, event_likes, event_comments) live on the shared
// Supabase project; see docs/superpowers/specs/2026-07-11-today-tab-remake-design.md §5.

/// What a follow points at: a club, a community member's town_profile, or a Place
/// (`public.places`, BP app docs/plans/follows ticket 02), a local team, or one of its activities
/// (`team_activities`, BP app school-activities 02), or the City's or the Town's own page and one of
/// the City's boards (`town_pages`, `city_boards`, follows 04).
nonisolated enum FollowTargetType: String, Codable, Sendable {
    case club, profile, place, team, activity, page, board

    /// A school's or one of its teams': with no logo it keeps its letter, as on a game's card.
    var isTeam: Bool { self == .team || self == .activity }
}

struct FollowTarget: Hashable, Codable {
    let type: FollowTargetType
    let id: String
}

/// One upcoming Event as Popular and Follow 3 read it (`CommunityAPI.upcomingTags`): what it's about,
/// and whose it is: its Place's registry entry, the schools (`teams.id`) it's a game or activity of,
/// and the source it came from, which a Town page names.
struct UpcomingTags: Equatable {
    var interests: [String]
    var place: String? = nil
    var teams: [String] = []
    var source: String? = nil
}

/// A school of the Town's own (`teams.local`), followed by its `uuid`.
struct LocalSchool: Decodable, Equatable {
    let id: String
    let uuid: String
    let name: String
    /// "Sartell High School", where `name` is the team's "Sartell".
    let schoolName: String?
    let logoUrl: String?
    /// What Search reads besides (school-search 01): the name as neighbours say it ("Saint Ben's"), what they call
    /// its teams ("Bennies"), its other names ("CSB") and its colours. Onboarding's read leaves them out.
    var shortName: String? = nil
    var nickname: String? = nil
    var aliases: [String]? = nil
    var colors: [String]? = nil
    /// A town or junior team's town ("St. Joseph" for the Joes, BP app school-search 12); nil for a school.
    var town: String? = nil

    /// Its crest bare on the page, as a business logo, its shadow a near-neutral shade: schools carry no logo hue.
    /// A team's crest keeps the tilt glow (`SearchLogo.lit`).
    var crest: SearchLogo? {
        logoUrl.flatMap(URL.init(string:)).map {
            SearchLogo(placeId: "team-\(uuid)", row: .init(url: $0, hue: 0, chroma: false, lit: true))
        }
    }
}

/// One activity a local school lists (`team_activities`): what typing in Search finds (school-search 01).
nonisolated struct SchoolActivity: Decodable, Equatable {
    let id: String
    /// Its school's `teams.id`.
    let teamId: String
    let name: String
}

/// An activity's next event (`activities_next`): its day under the activity in Search (school-search 06).
nonisolated struct ActivityNext: Decodable, Equatable {
    let id: String
    let date: String
    let time: String?
}

/// One of the Town's pages (`town_pages`): the Town's own, its City's, a campus calendar's.
struct TownPageRow: Decodable, Equatable {
    let id: String
    let slug: String
    let name: String
    let kind: String?
    let sourceName: String?
    let picture: String?
    let pictureKind: String?
    /// Its spot in line in Follow 3 (`town_pages.follow_spot`); nil for most.
    var followSpot: FollowSpot? = nil
    /// The page it is a part of (`town_pages.part_of`): the college's Music is a part of CSB SJU. nil for most.
    var partOf: String? = nil
}

/// What has an Event or News in the app, coming or past (`follow_items`, BP app onboarding 79): a Place by its
/// registry entry, a Town page by the source it names.
struct FollowItems: Decodable, Equatable {
    var entries: Set<String> = []
    var sources: Set<String> = []
}

/// A local team's page (`team_page`, hello-drop 03).
struct TeamProfile: Decodable, Hashable {
    let id: String
    let name: String
    let short: String
    let logo: String?
    let colors: [String]?
    let games: [Game]
    /// Every activity the school lists, in its order (school-activities 02); empty from an older read.
    var activities: [Activity] = []

    private enum CodingKeys: String, CodingKey { case id, name, short, logo, colors, games, activities }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        short = try c.decode(String.self, forKey: .short)
        logo = try c.decodeIfPresent(String.self, forKey: .logo)
        colors = try c.decodeIfPresent([String].self, forKey: .colors)
        games = try c.decode([Game].self, forKey: .games)
        activities = (try? c.decodeIfPresent([Activity].self, forKey: .activities)) ?? []
    }

    /// One of the school's activities: "Girls Soccer", its note ("St. Cloud Crush co-op"), whether
    /// you follow it, its next event, nil until one is read ("No events yet"), and when it meets, as its school's
    /// page says it (nothing-scheduled 03; nil when it doesn't, and from an older read).
    struct Activity: Decodable, Hashable, Identifiable {
        let id: String
        let name: String
        let note: String?
        let kind: String
        let following: Bool
        let next: Next?
        let meets: [MeetingRule]?

        struct Next: Decodable, Hashable {
            let title: String
            let date: String
            let time: String?
        }
    }

    struct Game: Decodable, Hashable, Identifiable {
        let id: String
        let sport: String?
        let date: String
        let time: String?
        let location: String?
        let other: String
    }
}

/// A final one of your followed teams played (`my_team_finals`). `mine` is its side in `game.teams`.
struct TeamFinal: Decodable, Hashable {
    let eventId: String
    let game: Game
    let mine: Int

    var team: Game.Team? { game.teams.indices.contains(mine) ? game.teams[mine] : nil }
    var other: Game.Team? { game.teams.indices.contains(1 - mine) ? game.teams[1 - mine] : nil }
    var won: Bool { game.winner == mine }

    /// "Johnnies beat Gusties 33–23", "Johnnies lost to Gusties 23–33", "Johnnies tied Gusties 7–7",
    /// "Bennies beat Macalester 5–4 on penalties" ("in a shootout" in hockey): your team's score first, each by its nickname when it has one.
    var text: String? {
        guard let final = game.final, let team, let other else { return nil }
        let score = game.shootout.map { "\($0.score[mine])–\($0.score[1 - mine]) \(game.settledBy)" } ?? "\(final[mine])–\(final[1 - mine])"
        guard let winner = game.winner else { return "\(team.called) tied \(other.called) \(score)" }
        return winner == mine ? "\(team.called) beat \(other.called) \(score)" : "\(team.called) lost to \(other.called) \(score)"
    }
}

#if DEBUG
extension TeamFinal {
    /// `-hello-final`: Saint John's 33–23 over Gustavus, or the other way round; with `-town-shootout`, 1–1 and won
    /// 5–4 on penalties (game-card 15).
    static func sample(won: Bool) -> TeamFinal {
        let score = LaunchFlags.has(.townShootout)
            ? #"[1, 1], "live": {"score": [1, 1], "period": "OT", "shootout": {"score": [5, 4], "who": "SJU"}}"#
            : won ? "[33, 23]" : "[23, 33]"
        // Saint John's logo colours, as hex without the mark (colour literals stay in Hue).
        let red = "BC0E33", blue = "02A2E2"
        let json = """
        {"event_id": "debug", "mine": 0, "game": {"sport": "Football", "occasion": null, "final": \(score),
          "teams": [{"name": "Saint John's", "short": "Saint John's",
                     "logo": "https://lxdgwhvqjqmqliobwjpi.supabase.co/storage/v1/object/public/places/teams/saint-johns/logo-36d1a2aa13.png",
                     "color": "#\(red)", "local": true, "id": "65ff8993-eb57-4c99-bdf9-94e8523ce960", "colors": ["#\(red)", "#\(blue)"],
                     "nickname": "Johnnies"},
                    {"name": "Gustavus Adolphus", "short": "Gustavus", "logo": null, "color": null, "nickname": "Gusties"}]}}
        """
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return try! decoder.decode(TeamFinal.self, from: Data(json.utf8))
    }
}
#endif

/// What a page shows of a Place or person it can follow (`follow_card`): whether you follow it,
/// how many do (nil for a person, who never shows a count), and up to three of your friends who
/// follow it, with how many in all.
struct FollowCard: Decodable, Equatable {
    struct Friend: Decodable, Equatable {
        let name: String
        let avatarUrl: String?
    }

    let following: Bool
    let followers: Int?
    let friends: [Friend]
    let friendsCount: Int
}

/// A place's name over its photo (`public.place_names`, BP app follows 02): its own lettering, a white
/// picture tinted to read on the photo, or, where its letters couldn't be cut, its logo in its own colours.
struct PlaceName: Hashable, Sendable {
    let url: URL
    /// The logo, untinted, rather than lettering.
    let emblem: Bool
}

/// A business an Event was made with besides its host (the card's `collabs`, BP app town-feed 58): its place, name
/// and picture, what its logo on the card shows and what a pick from the card's menu opens.
nonisolated struct EventCollab: Decodable, Hashable, Sendable {
    /// `places.id`, a Place's follow target.
    let id: String
    let name: String
    var picture: PlacePicture? = nil

    private enum CodingKeys: String, CodingKey { case id, name, picture }

    init(id: String, name: String, picture: PlacePicture? = nil) {
        self.id = id
        self.name = name
        self.picture = picture
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        picture = try c.decodeIfPresent(PlacePicture.Lenient.self, forKey: .picture)?.value
    }

    /// Its page, as the Event page's host row and Search open a Place.
    var row: FollowRow {
        FollowRow(targetType: .place, targetId: id, name: name, kind: nil,
                  picture: picture?.url.absoluteString, pictureKind: picture?.kind.rawValue)
    }

    /// One that doesn't decode is left out, never the card.
    struct Lenient: Decodable {
        let value: EventCollab?
        init(from decoder: Decoder) { value = try? EventCollab(from: decoder) }
    }
}

/// Something you follow, in Profile's Following list (`my_follows`), or an Event's host
/// (the card's `host`): its name, a Place's Google type, and its picture, a photo or a logo.
nonisolated struct FollowRow: Decodable, Identifiable, Hashable, Sendable {
    let targetType: FollowTargetType
    let targetId: String
    let name: String
    let kind: String?
    let picture: String?
    let pictureKind: String?

    var id: String { targetId }
    var target: FollowTarget { FollowTarget(type: targetType, id: targetId) }

    /// `picture_kind` for the Town's own page, which has no picture of its own: the app's Town logo (`Town.logo`).
    static let townKind = "town"

    /// Its picture, chosen one way wherever a host or a follow shows (BP app codebase-health-3 21): a logo when its kind
    /// says "logo", the Town's own page the app's Town logo, any other picture a photo. nil: none, and the first letter
    /// shows (a person's, the blank picture).
    var face: PlacePicture? {
        if pictureKind == Self.townKind { return PlacePicture(url: Town.logoURL, kind: .logo) }
        guard let url = picture.flatMap(URL.init(string:)) else { return nil }
        return PlacePicture(url: url, kind: pictureKind == "logo" ? .logo : .photo)
    }
}

// MARK: - Insert inputs

struct NewEventInput {
    /// Made by the phone, so a retried insert can't post the Event twice (BP app town-plus).
    var id: String? = nil
    var title: String
    var eventDate: String      // YYYY-MM-DD
    var startTime: String      // display string e.g. "7pm"
    var location: String
    var description: String?
    var imageUrl: String?
    var category: String = EventCategory.other.rawValue   // club_events.category text
    /// Filter's picks (BP app town-feed 52): `club_events.for_gender` ("female", "male") and `ages` ("18+").
    var forGender: String? = nil
    var ages: String? = nil
    /// The places after the first (BP app town-feed 54): `club_events.more_places`.
    var morePlaces: [String] = []
    /// End time's end (BP app backlog 93): `club_events.end_at`, ISO 8601; nil with no end.
    var endAt: String? = nil
    /// New event's Friends (backlog 93): `club_events.friends_only`.
    var friendsOnly = false
    /// A repeating Event's link, the same on each of its dates (backlog 100): `club_events.series_id`; nil for a one-off.
    var series: String? = nil
}

/// A friend or a place named with `@` in a post's words (BP app town-feed 60): the name as the words show it, and
/// whose it is, so a place that renames still links. The check keeps it only for a friend or an open place.
nonisolated struct AtName: Codable, Hashable, Sendable {
    enum Kind: String, Codable, Sendable { case user, place }
    let kind: Kind
    /// `town_profiles.user_id` or `places.id`.
    let id: String
    let name: String

    /// As it sits in the words: "@Sam Rivera".
    var typed: String { "@" + name }

    /// One that doesn't decode is left out, never the post.
    struct Lenient: Decodable {
        let value: AtName?
        init(from decoder: Decoder) { value = try? AtName(from: decoder) }
    }
}

/// A neighbour's post as New post sends it (BP app town-feed 29).
nonisolated struct NewPostInput: Equatable {
    /// Made by the phone, so a retried insert can't post it twice.
    let id: String
    let words: String
    var imageURL: String? = nil
    /// Width over height, inside 4:5 to 1.91:1.
    var aspect: Double? = nil
    /// Photos 2 to 10, in the order picked (town-feed 46).
    var morePhotos: [String] = []
    var place: String? = nil
    var friendsOnly = false
    /// Friends' ids, in the order tagged.
    var tagged: [String] = []
    /// The `@` names still in its words, in the order picked (town-feed 60).
    var atNames: [AtName] = []
    /// Posted as your Place (BP app business-accounts 09); nil: as yourself.
    var asPlace: PostingAs? = nil
}

/// Who a post or an Event goes up as when not yourself (BP app business-accounts 09): the Place you run, by its registry
/// id, or the Organizer's page you run, by its id. Only someone who runs it may (the database's rules ask).
nonisolated struct PostingAs: Hashable, Sendable {
    enum Kind: Hashable, Sendable { case place, page }
    let kind: Kind
    /// `places.entry_id`, or `town_pages.id`.
    let id: String
    let name: String
    /// Its picture as its Town card's mark shows it (`OwnerModel.mark`, BP app business-accounts 15); nil: its letter.
    var mark: PlacePicture? = nil

    /// The row's column for it.
    var column: String { kind == .place ? "as_place" : "as_page" }
}

struct NewTrailInput {
    var title: String
    var location: String
    var length: String?
    var difficulty: String?
    var description: String?
    var imageUrl: String?
}

// MARK: - Town profile (this community app's per-user identity; separate from the
// wellness app's `profiles` table). Decoded with convertFromSnakeCase.
struct TownProfile: Decodable {
    let userId: String
    let displayName: String?
    let avatarUrl: String?
    let interests: [String]
    let onboardedAt: String?
    /// "Show my plans to friends" (town-feed 28): nil when the read didn't carry it.
    var plansToFriends: Bool? = nil
    /// "Show me to neighbors going" (inside-cards 36): nil when the read didn't carry it.
    var plansToNeighbors: Bool? = nil
    /// "Suggest me to people I may know" (daily-tab 22): nil when the read didn't carry it.
    var suggestMe: Bool? = nil
    /// Profile's bio (BP app references/profile-remake).
    var bio: String? = nil
    /// When the row was made: "Neighbor since" for an account that never onboarded.
    var createdAt: String? = nil
    /// Your links (BP app friends 10, you-tab 19): nil when you have none, or the read didn't carry it.
    var instagramUrl: String? = nil
    var facebookUrl: String? = nil
    var linkedinUrl: String? = nil
    var links: [ProfileSite: URL] { ProfileSite.links(instagram: instagramUrl, facebook: facebookUrl, linkedin: linkedinUrl) }
    /// Your birthday, private to you ("2001-10-24"): nil for none, or when the read didn't carry it.
    var birthday: String? = nil
    /// The color you picked (onboarding 73), by its lowercase name: nil for none, or when the read didn't carry it.
    var color: String? = nil
}

/// A profile's page beyond its name and photo (`get_profile`): the bio, how many
/// friends, the groups they're in, for a friend the Events you're both Going to, and how many
/// they follow.
struct ProfileExtras: Decodable, Equatable {
    var bio: String? = nil
    var friends = 0
    var groupIds: [String] = []
    var bothGoing: [String] = []
    /// Places, people, teams and pages they follow, as you may see them (BP app
    /// references/profile-middle). Nil from a `get_profile` without it: a plain number would make
    /// that whole answer fail to read, bio and friends with it.
    var following: Int? = nil
    /// People following them whom you may find (BP app backlog 34). Nil from a `get_profile` without it.
    var followers: Int? = nil
    /// Their links (BP app friends 10, you-tab 19), as the server lets you see them: under 18, only friends do.
    var instagramUrl: String? = nil
    var facebookUrl: String? = nil
    var linkedinUrl: String? = nil
    var links: [ProfileSite: URL] { ProfileSite.links(instagram: instagramUrl, facebook: facebookUrl, linkedin: linkedinUrl) }
    /// The color they picked (onboarding 73), which their Profile's glass wears (BP app backlog 133): nil for none, or
    /// from a `get_profile` without it.
    var color: String? = nil
}
