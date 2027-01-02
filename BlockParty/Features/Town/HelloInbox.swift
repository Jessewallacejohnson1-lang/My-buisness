//
//  HelloInbox.swift
//  Block Party — the hello pill's memory (BP app docs/plans/hello-drop, ticket 05): each new
//  thing it has to say (a contact who joined, a friend request accepted, an Event from something
//  you follow, a followed team's final), kept on the phone so the pill says it once, on an open, at most 3 pills a day and an hour
//  apart, and the bell's page lists it for 7 days. The day's lines (your event today, the counts,
//  town news) are never items: the pill works them out each morning and the bell never shows them.
//

import Foundation

/// Something new for you: the pill says it once, and the bell's page keeps it 7 days.
struct HelloItem: Codable, Hashable, Identifiable {
    /// Every kind says how the pill and the bell show it (`message`, `row`), so a new kind
    /// without both doesn't build (Jesse, 2026-10-27).
    enum What: Codable, Hashable {
        /// A contact who joined (hello-drop 04), as they were when found.
        // ponytail: their relation is the one read then; a friend made since shows Add friend
        // on the row until their page is opened.
        case joined(Neighbor)
        /// A friend request you sent, accepted (hello-drop 06).
        case accepted(Neighbor)
        /// A followed team's final (hello-drop 03).
        case final(Final)
        /// New Events from something you follow, one item a day for each (hello-drop 07).
        case added(Added)
        /// Your own Event, shared from New event (BP app town-plus): live, or waiting for its check.
        case posted(Posted)
        /// Your own post, once its check answered (BP app backlog 64): up, or not.
        case post(Post)
        /// Your Claim, decided by Jesse or turned down by a rival's link (BP app business-accounts 04).
        case claim(Claim)
        /// Your Add your business request, turned down (BP app business-accounts 21).
        case request(Request)
        /// Your Event's Going count once it's over, a record or a thank-you (BP app business-accounts 28).
        case crowd(Crowd)
        /// The first Event you went to this week, over: a fun line about its kind (BP app backlog 83). The pill only:
        /// it never lists on the bell (`recent`).
        case attended(Attended)
    }

    /// "Cedar Street Salon & Spa is yours", or that it couldn't be confirmed: once on the pill, 7 days on the bell.
    struct Claim: Codable, Hashable {
        /// The Claim's id: one item for each decision.
        let id: String
        /// The Place's registry id, whose page a tap opens; nil for an Organizer's page.
        let entry: String?
        let place: String
        let logo: URL?
        let linked: Bool
        /// When it was decided.
        let at: Date
        /// `logo` is a photo, drawn round and filled; nil (saved before it) or false: a logo on white.
        var photo: Bool? = nil

        /// A turn-down's tap: an email to Jesse, naming the Place.
        var mail: URL {
            PhotoReport.mail(subject: "My claim on \(place)", body: "I run \(place). Here's how you can check:\n")
        }
    }

    /// "Your request to add Joe's Pizza wasn't approved", and why: once on the pill, 7 days on the bell. A tap opens
    /// Add your business at Find, to send a new one.
    struct Request: Codable, Hashable {
        /// The request's id: one item for each.
        let id: String
        let name: String
        /// Why, in the owner's words; nil when no reason was kept.
        let why: String?
        /// When it was turned down.
        let at: Date
    }

    /// "Your event is live": what New event shared, as the pill and the bell say it.
    struct Posted: Codable, Hashable {
        let eventId: String
        let title: String
        /// Its photo, round at the pill's left; nil without one.
        let photo: URL?
        /// Through the instant check, or Review said yes since (BP app break-it 03); false while it waits.
        var live: Bool
        /// When and where, as it went out, so its page opens from here: an Event more than two
        /// weeks out isn't on Town yet (shows_from), and the feed can't hand its card over.
        let eventDate: String
        let startTime: String
        let location: String
        /// Review turned it down (break-it 03); nil in one saved before, or still waiting.
        var turnedDown: Bool? = nil

        /// Waiting for Review: neither live nor turned down.
        var waiting: Bool { !live && turnedDown != true }

        /// Its Event page's card, made from what was sent.
        var card: FeedCardItem {
            FeedCardItem(UpcomingEvent(id: eventId, title: title, eventDate: eventDate, startTime: startTime,
                                       location: location, goingCount: 0, createdAt: "", imageUrl: photo?.absoluteString))
        }
    }

    /// "You posted", or "Your post didn't go up": a neighbour's post after its check (backlog 64).
    struct Post: Codable, Hashable {
        let id: String
        /// At the pill's left: as your Place its mark, else the post's first photo, else your picture.
        let picture: URL?
        /// `picture` is a photo, drawn round and filled; else a logo on white.
        let photo: Bool
        let up: Bool
        /// Up, the post's own line in place of "You posted" (backlog 72); nil in one saved before.
        var line: String? = nil
        /// Up, what the pill's Send hands the share sheet (backlog 72).
        var share: Share? = nil
        /// Who posted: with no picture, their initials circle, as other pills. nil in one saved before.
        var name: String? = nil
        /// Left waiting for Review by the instant check (BP app break-it 55): kept with no pill and no row, and asked
        /// about (`HelloInbox.freshen`). nil in one saved before.
        var waiting: Bool? = nil
        /// Its words and photos as they went up, kept while it waits, so one Review turns down opens New post with them.
        var words: String? = nil
        var photos: [URL]? = nil
        /// Its poll's choices and length, and only for Friends, kept the same way (backlog 158). nil in one saved before.
        var poll: PollDraft? = nil
        var friendsOnly: Bool? = nil

        /// Not up: New post again. Turned down in Review, with its words and photos (BP app break-it 55); by the instant
        /// check, with why while the phone still holds it (backlog 64).
        var again: HelloDrop.Target { words == nil ? .newPost : .postAgain(self) }

        /// The post as its card's share sends it (`SharePayload.post`).
        struct Share: Codable, Hashable {
            let words: String
            let name: String
            let photo: URL?
            let face: URL?
            /// The post itself, what a face in the people row sends (backlog 73); nil in one saved before.
            var postID: String? = nil
            var friendsOnly: Bool? = nil
            /// Its poll's choices (backlog 158); nil for a plain post, and in one saved before.
            var choices: [String]? = nil

            var payload: SharePayload {
                .post(words: words, name: name, photo: photo, face: face, choices: choices ?? [],
                      sends: postID.map { .init(id: $0, friendsOnly: friendsOnly ?? false, mine: true) })
            }
        }
    }

    /// "Clemens Library added an event": the newest of the day's, how many, and every one's id.
    struct Added: Codable, Hashable {
        /// What you follow it's of, as the Town feed names it: in bold on the bell.
        let name: String
        /// The Town day it reached you, for its id: one item a day for each name.
        let day: String
        let eventId: String
        let title: String
        let eventDate: String?
        let startTime: String?
        var count: Int
        /// Whose picture: what you follow's own (`picture(of:in:follows:)`), and whether it's a photo; nil leaves the
        /// name's initials circle.
        let picture: URL?
        let pictureIsPhoto: Bool
        /// The Event's own picture, the bell row's thumbnail.
        let photo: URL?
        /// Every new Event's id, the newest found first (added-pill 02). nil in one saved before: optional, so the
        /// pill's memory, read as one array, still loads.
        var eventIds: [String]?
        /// The page of what you follow as its Events showed it when found or merged (`page(of:in:)`, added-pill
        /// review): the bell's row opens it once they have left the Town feed. nil in one saved before, and when none
        /// was known.
        var page: Page?

        enum Page: Codable, Hashable {
            /// Your side's school in one of its games, opened as a final's school is.
            case school(id: String, name: String, logo: URL?)
            /// The Group putting one of them on, by its id.
            case group(id: String)
        }

        /// Of a team or a school, whose picture with no logo stays its letter, as a game's.
        var isTeam: Bool { if case .school? = page { true } else { false } }
    }

    /// A final as the pill says it.
    struct Final: Codable, Hashable {
        let eventId: String
        /// "Johnnies", in bold on the bell.
        let team: String
        /// "Johnnies beat Gusties 33–23".
        let text: String
        let logo: URL?
        let tint: UInt32?
        let confetti: [UInt32]?
        /// The team's own name and id, for its page; nil for a team with none (hello-drop 03).
        let page: Page?

        struct Page: Codable, Hashable {
            let id: String
            let name: String
            /// A town team's one sport, from its game (school-search 13): its page opens with no activities skeleton
            /// before Search has read. nil on an item kept before it.
            var oneSport: Bool? = nil
        }

        /// nil when it can't be worded.
        init?(_ final: TeamFinal) {
            guard let said = HelloDrop.final(final), let team = final.team else { return nil }
            eventId = final.eventId
            self.team = team.called
            text = said.text
            logo = said.logo
            tint = said.tint
            confetti = said.confetti
            page = team.hasPage ? team.id.map { Page(id: $0, name: team.name, oneSport: team.oneSport) } : nil
        }

        /// Its page, as Following opens it, a town team's one sport kept: the page reads the rest.
        var teamPage: Game.Team? {
            page.map { page in
                var team = Game.Team(followed: FollowRow(targetType: .team, targetId: page.id, name: page.name, kind: nil,
                                                         picture: logo?.absoluteString, pictureKind: nil))
                team.oneSport = page.oneSport ?? false
                return team
            }
        }
    }

    /// The bell's round picture: their photo, the team's logo on white, a place's photo, or the
    /// green tick (your own Event or post with no picture).
    enum Picture: Hashable {
        case photo(String?)
        /// A host's or Place's logo; nil, its initials circle.
        case logo(URL?)
        /// A team's logo; nil, its letter.
        case team(URL?)
        case place(URL?)
        case tick
        /// Your own Event with no picture, waiting for Review (BP app break-it 03): the tick read as "done".
        case clock
        /// Your own Event with no picture, turned down in Review (break-it 03).
        case turnedDown
    }

    let what: What
    /// When it happened, as near as the phone knows: a contact's join, else when it was found.
    // ponytail: a final is stamped when found, so after days away it reads "now"; keep the
    // game's time on the read if that matters.
    let at: Date
    /// The pill said it, or the bell's page showed it: the pill never says it again.
    var told = false

    var id: String {
        switch what {
        case .joined(let person): "joined:\(person.userId)"
        case .accepted(let person): "accepted:\(person.userId)"
        case .final(let final): "final:\(final.eventId)"
        case .added(let added): "added:\(added.name):\(added.day)"
        case .posted(let posted): "posted:\(posted.eventId)"
        case .post(let post): "post:\(post.id)"
        case .claim(let claim): "claim:\(claim.id):\(claim.linked ? "linked" : "turned_down")"
        case .request(let request): "request:\(request.id)"
        case .crowd(let crowd): Crowd.id(crowd.eventId)
        case .attended(let attended): "attended:\(attended.week)"
        }
    }

    /// Which the pill says first when two wait: yours, finals, a request accepted,
    /// who joined, then what you follow added.
    var rank: Int {
        switch what {
        case .posted, .post, .claim, .request, .crowd: 0
        case .final: 1
        case .accepted: 2
        case .joined: 3
        case .added: 4
        case .attended: 5
        }
    }

    /// On the morning open, it comes after your own day (your event today, your group, friends
    /// going, tomorrow) rather than taking its line (`HelloDrop.message`).
    var waitsForYourDay: Bool {
        switch what {
        case .joined, .added, .attended: true
        case .final, .accepted, .posted, .post, .claim, .request, .crowd: false
        }
    }

    /// What you made with a tap: the pill says it at once, as the tap's answer, outside the 3 a
    /// day (hello-drop 05).
    var yours: Bool {
        switch what {
        case .posted, .post: true
        case .joined, .accepted, .final, .added, .claim, .request, .crowd, .attended: false
        }
    }

    /// Your post waiting for Review (BP app break-it 55): neither the pill nor the bell says it.
    var waitingPost: Bool {
        if case .post(let post) = what { post.waiting == true } else { false }
    }

    /// The neighbour it's about, for a block or an account change.
    var person: Neighbor? {
        switch what {
        case .joined(let person), .accepted(let person): person
        case .final, .added, .posted, .post, .claim, .request, .crowd, .attended: nil
        }
    }

    /// The pill's line; nil for an "added" one with
    /// none of its Events in `town`, the Town feed's Events as the screen shows them (added-pill 02). `town` has no
    /// default, so no caller drops an "added" line by leaving it out (added-pill review).
    func message(town: [DailyEvent], now: Date = Date()) -> HelloDrop.Message? {
        switch what {
        case .joined(let person): HelloDrop.joined(person)
        case .accepted(let person): HelloDrop.accepted(person)
        case .final(let final):
            // Its game's page while the Town feed has it, else its school's, else Town (hello-drop 10, added-pill 03).
            HelloDrop.Message(text: final.text, target: .eventID(final.eventId, page: final.teamPage), logo: final.logo,
                              tint: final.tint, confetti: final.confetti)
        case .added(let added):
            // Its Events still on the Town feed: the words count them and a tap opens them, more than one down on the
            // pill (added-pill 02); none left says nothing. One saved with no picture said photo by its old default:
            // the letter's white disc all the same.
            HelloDrop.opens(added.shown(in: town), now: now).map { count, target in
                HelloDrop.Message(text: "\(added.spoken) added \(count == 1 ? "an event" : "\(count) events")",
                                  target: target, logo: added.picture,
                                  photo: added.picture != nil && added.pictureIsPhoto,
                                  name: added.name, team: added.isTeam)
            }
        case .posted(let posted):
            HelloDrop.Message(text: posted.live ? NewEventCopy.live : posted.waiting ? NewEventCopy.waiting : NewEventCopy.notLive,
                              target: posted.live ? .event(posted.card) : posted.waiting ? .town : .newEvent(posted),
                              logo: posted.photo, photo: true)
        // Up, a tap opens it; not, New post again with why (backlog 64).
        case .post(let post):
            HelloDrop.Message(text: post.up ? post.line ?? NewPostCopy.posted : NewPostCopy.notPosted,
                              target: post.up ? .post(post.id) : post.again, logo: post.picture, photo: post.photo,
                              name: post.name, send: post.up ? post.share : nil)
        case .claim(let claim):
            claim.linked
                ? HelloDrop.Message(text: "\(claim.place) is yours", target: claim.entry.map { .place($0) } ?? .town,
                                    logo: claim.logo, photo: claim.photo == true, name: claim.place)
                : HelloDrop.Message(text: "We couldn't confirm you run \(claim.place)", target: .mail(claim.mail),
                                    logo: claim.logo, photo: claim.photo == true, name: claim.place)
        case .request(let request):
            HelloDrop.Message(text: "Your request to add \(request.name) wasn't approved", target: .addBusiness,
                              name: request.name)
        // A tap opens the Event's Insights; a record throws its logo's confetti.
        case .crowd(let crowd):
            HelloDrop.Message(text: crowd.line, target: .insights(crowd), logo: crowd.picture, photo: crowd.photo,
                              confetti: crowd.confetti, name: crowd.name)
        // Its photo at the left; a tap opens the Event's page.
        case .attended(let attended):
            HelloDrop.Message(text: attended.line, target: .event(attended.card), logo: attended.picture,
                              photo: attended.photo, name: attended.title)
        }
    }

    /// What a tap on the bell's row opens, as a value beside the pill's (`message`'s `target`; BP app codebase-health-5
    /// 02). The Opener opens both (`Opener.bellRow`, `open(hello:)`); the bell's page only asks.
    enum Bell: Hashable {
        /// What the pill's tap opens, opened the same way.
        case hello(HelloDrop.Target)
        /// Your own Event's page, not counted as a Town feed open (`NoticeEventRoute`).
        case event(FeedCardItem)
        /// The page of what you follow, or its Event, as the row's words name it; which, and whether either is known,
        /// is the Opener's to say (added-pill 04).
        case added(Added)
    }

    /// What its bell row opens; nil: nothing, and the row stays still. Not always what its pill opens: an "added" one,
    /// your Event waiting for Review and a linked Claim with no Place differ, kept as they were (codebase-health-5 02;
    /// its ticket's Answer has the table). A final and a post that didn't go up open what their pill opens (Jesse,
    /// 2026-12-27, codebase-health-5 15).
    var bell: Bell? {
        switch what {
        case .joined(let person), .accepted(let person): .hello(.person(person))
        // As its pill: its game's page while Town has it, then its school's page, then Town.
        case .final(let final): .hello(.eventID(final.eventId, page: final.teamPage))
        case .added(let added): .added(added)
        // Live: its page, wherever it sits on Town. Turned down in Review: New post with Event on, to share it again
        // (BP app break-it 03). Waiting: nothing, where the pill opens Town.
        case .posted(let posted): posted.live ? .event(posted.card) : posted.waiting ? nil : .hello(.newEvent(posted))
        // Up: its own page (backlog 64). Not up: New post again, as its pill.
        case .post(let post): .hello(post.up ? .post(post.id) : post.again)
        // Linked: your Place's page (business-accounts 04); an Organizer's page has no Place: nothing, where the pill
        // opens Town. Turned down: an email to Jesse.
        case .claim(let claim): claim.linked ? claim.entry.map { .hello(.place($0)) } : .hello(.mail(claim.mail))
        // Add your business at Find, to send a new one (business-accounts 21).
        case .request: .hello(.addBusiness)
        // Its Insights (business-accounts 28).
        case .crowd(let crowd): .hello(.insights(crowd))
        // The pill's alone: never listed (`HelloInbox.recent`).
        case .attended: nil
        }
    }

    /// The bell's words before the bold name, when the row doesn't start with it: a turn-down's.
    var lead: String? {
        switch what {
        case .claim(let claim) where !claim.linked: "We couldn't confirm you run"
        case .request: "Your request to add"
        case .crowd(let crowd): crowd.row.lead
        default: nil
        }
    }

    /// The bell's row: who in bold, what happened, and the picture beside them. An "added" row counts what the pill
    /// counts, its Events in `town` (added-pill 07); `town` has no default, as `message(town:)`'s.
    func row(now: Date = Date(), town: [DailyEvent]) -> (name: String, words: String, picture: Picture) {
        switch what {
        case .joined(let person):
            (person.displayName, "joined BlockParty.", .photo(person.avatarUrl))
        case .accepted(let person):
            (person.displayName, "accepted your friend request.", .photo(person.avatarUrl))
        case .final(let final):
            (final.team, (final.text.hasPrefix(final.team + " ") ? String(final.text.dropFirst(final.team.count + 1))
                          : final.text) + ".", .team(final.logo))
        case .added(let added):
            (added.spoken, added.words(town: town, now: now),
             added.picture != nil && added.pictureIsPhoto ? .place(added.picture)
                : added.isTeam ? .team(added.picture) : .logo(added.picture))
        // Waiting a clock, turned down an x, live the tick, as the mock (BP app break-it 03).
        case .posted(let posted):
            posted.waiting
                ? ("You", "shared \(posted.title). It goes up once it's checked.", posted.photo.map { .place($0) } ?? .clock)
                : posted.live
                ? ("You", "shared \(posted.title).", posted.photo.map { .place($0) } ?? .tick)
                : ("Your event", "\(posted.title) didn't go up.", posted.photo.map { .place($0) } ?? .turnedDown)
        case .post(let post):
            (post.up ? "You" : "Your post", post.up ? "posted." : "didn't go up.",
             post.picture.map { post.photo ? Picture.place($0) : Picture.logo($0) } ?? Picture.tick)
        case .claim(let claim):
            (claim.place, claim.linked ? "is yours. You can post as it now." : ". Write to \(PhotoReport.address)",
             claim.photo == true ? .place(claim.logo) : .logo(claim.logo))
        // Why, under it; a new place has no logo yet: its initials circle.
        case .request(let request):
            (request.name, " wasn't approved." + (request.why.map { "\n\($0)" } ?? ""), .logo(nil))
        // The Event in bold, with its photo (the mock's rows).
        case .crowd(let crowd):
            (crowd.title, crowd.row.words, crowd.photo ? .place(crowd.picture) : .logo(crowd.picture))
        // Never listed (`recent`): the exhaustive switch asks for a row all the same.
        case .attended(let attended):
            (attended.title, attended.line, attended.photo ? .place(attended.picture) : .logo(attended.picture))
        }
    }
}

extension HelloItem.Added {
    /// The bell's short when (`EventWhen.short`): "Tonight 7 PM", "Tomorrow 6 PM", "Fri 6 PM", "Nov 20".
    func when(now: Date) -> String? {
        EventWhen.short(date: eventDate, time: startTime, now: now)
    }

    /// `name` as a person says it: "ROCORI Gymnastics" for the school's "ROCORI Gymnastics - Girls", where only girls
    /// play that sport in the app's titles too (added-pill 09's mock). Another sport keeps its words.
    var spoken: String {
        name.replacingOccurrences(of: #"(Gymnastics|Volleyball|Softball)( - Girls| \(girls\))$"#, with: "$1",
                                  options: .regularExpression)
    }

    /// Its Events' ids: every one found that day, else the one an item saved before kept.
    var ids: [String] { eventIds ?? [eventId] }

    /// Its Events on the Town feed now (`town`, as the screen shows it), each once: the one count the pill's line, the
    /// bell's row and the row's tap all go by (added-pill 07). The ids it keeps can be more: ones that left the feed,
    /// were hidden, or merged in after the pill read the feed.
    func shown(in town: [DailyEvent]) -> [DailyEvent] {
        let ids = Set(self.ids)
        var seen = Set<String>()
        return town.filter { ids.contains($0.item.id) && seen.insert($0.item.id).inserted }
    }

    /// The bell row's words: "added 6 events." for those still on the feed; one, as that Event; none left, no number,
    /// though a one-Event item still names its Event.
    func words(town: [DailyEvent], now: Date) -> String {
        let left = shown(in: town)
        if left.count > 1 { return "added \(left.count) events." }
        if let one = left.first?.item {
            return "added an event: \(one.title)"
                + (EventWhen.short(date: one.eventDate, time: one.startTime, now: now).map { ", \($0)" } ?? "") + "."
        }
        return ids.count == 1 ? "added an event: \(title)" + (when(now: now).map { ", \($0)" } ?? "") + "." : "added events."
    }

    /// New cards on the Town feed: each of something you follow, grouped by what it's of, the
    /// newest found first within. Following a school is not following its gymnastics, so one activity's Event
    /// counts only once it's starred (added-pill 09). `follows`: what you follow, as the Following list read it; nil
    /// before a read.
    static func found(_ cards: [FeedCardItem], now: Date, follows: [FollowRow]? = nil) -> [HelloItem.Added] {
        let fresh = cards.filter { !$0.cancelled && $0.followed != nil && !$0.oneActivity }
        let byName = Dictionary(grouping: fresh) { $0.followed ?? "" }
        return byName.keys.sorted().compactMap { name in
            let group = (byName[name] ?? []).sorted { ($0.createdAt ?? .distantPast) > ($1.createdAt ?? .distantPast) }
            guard let newest = group.first else { return nil }
            let own = url(newest.image)
            let picture = Self.picture(of: name, in: group, follows: follows)
            return HelloItem.Added(name: name, day: Town.day(now), eventId: newest.id, title: newest.title,
                                   eventDate: newest.eventDate, startTime: newest.startTime, count: group.count,
                                   picture: picture?.url, pictureIsPhoto: picture?.photo ?? false,
                                   // Not the same picture on both sides of the bell's row.
                                   photo: own == picture?.url ? nil : own, eventIds: group.map(\.id),
                                   page: Self.page(of: name, in: group))
        }
    }

    /// The same, with `picture` its own follow's (`followed(_:in:)`).
    func picturing(_ picture: (url: URL, photo: Bool)) -> HelloItem.Added {
        HelloItem.Added(name: name, day: day, eventId: eventId, title: title, eventDate: eventDate, startTime: startTime,
                        count: count, picture: picture.url, pictureIsPhoto: picture.photo,
                        photo: photo == picture.url ? nil : photo, eventIds: eventIds, page: page)
    }

    /// Whose picture, for what you follow (BP app added-pill 01; Jesse, 2026-12-01: "ROCORI's own logo every
    /// time"): the "added" line, its bell row, a count list's row and Daily's Following all ask here. In order: your
    /// own follow of that name; your side's logo in a game among `cards` (`Game.sides`, a starred activity's too);
    /// the host's logo, photo or face when the host is what you follow. nil: none known, and the name's first
    /// letter goes on the white disc. Never another school's or Place's picture: an away game read from the other
    /// school's calendar has that school as its host. `follows` nil: not read, or the read failed.
    static func picture(of name: String, in cards: [FeedCardItem], follows: [FollowRow]?) -> (url: URL, photo: Bool)? {
        if let own = followed(name, in: follows) { return own }
        if let logo = cards.lazy.compactMap({ $0.game?.sides(followed: name)?.mine.logo }).first { return (logo, false) }
        for card in cards where hosts(card, name) {
            if let picture = card.hostPicture { return (picture.url, picture.kind == .photo) }
            if let face = card.hostAvatar { return (face, true) }
        }
        // Posted as a Place (BP app business-accounts 15): no source name, so its card's host row names it, with the
        // mark the card shows.
        if let mark = cards.lazy.compactMap({ $0.host?.name == name ? $0.host?.face : nil }).first {
            return (mark.url, mark.kind == .photo)
        }
        return nil
    }

    /// The page of what you follow among `cards`, as the bell's row opens it: your side's school in one of its games
    /// when it has a page (a starred activity's too), else the Group putting on one it hosts (`hosts`). Never another
    /// school's, Place's or Group's. nil: none known.
    static func page(of name: String, in cards: [FeedCardItem]) -> Page? {
        if let school = cards.lazy.compactMap({ $0.game?.sides(followed: name)?.mine }).first(where: \.hasPage),
           let id = school.id {
            return .school(id: id, name: school.name, logo: school.logo)
        }
        return cards.first { hosts($0, name) && $0.groupID != nil }?.groupID.map { Page.group(id: $0) }
    }

    /// Your own follow of that name, as the Following list shows it: the Town feed names a school by the short name
    /// `my_follows` does ("ROCORI"), anything else by its own name, its picture as a host's (`FollowRow.face`). nil
    /// when it has no picture.
    static func followed(_ name: String, in follows: [FollowRow]?) -> (url: URL, photo: Bool)? {
        guard let face = follows?.first(where: { $0.name == name })?.face else { return nil }
        return (face.url, face.kind == .photo)
    }

    /// The host is what you follow: by its exact name, as a Group's Events carry it. The one rule the picture and the
    /// page (`HostOpener.followed`) both ask (added-pill review): a school's own calendar names it "ROCORI High
    /// School", which isn't ROCORI, so a school's own Events take its picture from your follow (step 1).
    static func hosts(_ card: FeedCardItem, _ name: String) -> Bool {
        card.hostName == name
    }

    /// Who puts it on, as a pill's picture: its host's, as its card's mark shows it (`FeedCardItem.hostMark`,
    /// codebase-health-3 25), else its place's, else its own photo. Whose picture for what you follow is
    /// `picture(of:in:follows:)`.
    static func picture(_ card: FeedCardItem) -> (url: URL, photo: Bool)? {
        if let hosted = card.hostMark.picture { return (hosted.url, hosted.kind == .photo) }
        let placeIsPhoto = if case .placeLogo = card.place { false } else { true }
        if let place = url(card.place) { return (place, placeIsPhoto) }
        return url(card.image).map { ($0, true) }
    }

    private static func url(_ image: FeedCardImageSource?) -> URL? {
        switch image {
        case .eventPhoto(let url), .placePhoto(let url, _, _, _): url
        case .placeLogo(let picture): picture.url
        case .fallback, nil: nil
        }
    }
}

/// The items found, and when the pill last dropped. The pill and the bell's page read the one.
@MainActor @Observable
final class HelloInbox {
    static let shared: HelloInbox = {
        #if DEBUG
        // `-notice-samples`: the mock's items beside the bell's sample changes.
        if LaunchFlags.has(.noticeSamples) {
            let inbox = HelloInbox(keep: UserDefaults(suiteName: "NoticeSamples") ?? .standard)
            inbox.items = samples(now: Date())
            return inbox
        }
        // `-hello-later`: a clean phone, so the run's own pills are the only ones counted.
        if HelloDrop.later || HelloDrop.debugCrowd != nil {
            UserDefaults(suiteName: "HelloLater")?.removePersistentDomain(forName: "HelloLater")
            return HelloInbox(keep: UserDefaults(suiteName: "HelloLater") ?? .standard)
        }
        #endif
        return HelloInbox()
    }()

    /// At most 3 pills a day, at least an hour apart (Jesse, 2026-10-27).
    static let perDay = 3
    static let apart: TimeInterval = 3600
    /// The bell keeps an item 7 days, its "Last 7 days".
    static let days = 7

    /// Oldest first.
    private(set) var items: [HelloItem]
    /// Your own live Events' cards as the database has them (inside-cards 29), by id: their heart, count and
    /// map spot. Read while the pill or the bell shows them, never kept on the phone.
    private(set) var cards: [String: FeedCardItem] = [:]
    /// What you follow, as the Following list read it (added-pill 01): an "added" item's picture is its own
    /// follow's. Read by the pill once a session and by the bell's page on each visit, never kept on the phone;
    /// nil before a read that worked.
    private(set) var follows: [FollowRow]?
    /// How many times another account came (`forgetAccount`): a follows read that began under an earlier one is
    /// dropped (added-pill review).
    private(set) var accountChanges = 0
    /// When the pill dropped, oldest first: the last day's.
    private var pills: [Date]
    private let keep: UserDefaults
    static let itemsKey = "helloDrop.inbox"
    static let pillsKey = "helloDrop.pills"
    /// The Town feed's cards at the last look (hello-drop 07).
    static let seenKey = "helloDrop.feedSeen"

    /// Read back from the phone, less any past 7 days.
    // ponytail: pruned at launch and on each find; an app left open a week keeps an old one till then.
    init(keep: UserDefaults = .standard, now: Date = Date()) {
        self.keep = keep
        // One by one, so an item of a kind since taken out (a first or milestone, backlog 82) drops alone.
        items = (keep.data(forKey: Self.itemsKey).flatMap { try? JSONDecoder().decode([Kept].self, from: $0) } ?? [])
            .compactMap(\.item)
            .filter { Town.days(from: $0.at, to: now) < Self.days }
        pills = (keep.array(forKey: Self.pillsKey) as? [Double] ?? []).map(Date.init(timeIntervalSince1970:))
    }

    /// Something found, `at` when it happened. One already here, said or not, stays as it was;
    /// any past 7 days go.
    func add(_ what: HelloItem.What, at: Date = Date(), now: Date? = nil) {
        let now = now ?? at
        let item = HelloItem(what: what, at: at)
        items.removeAll { Town.days(from: $0.at, to: now) >= Self.days }
        if !items.contains(where: { $0.id == item.id }), Town.days(from: at, to: now) < Self.days { items.append(item) }
        save()
    }

    /// Asks Review's answer for each of your Events and posts still waiting (BP app break-it 03, 55), then reads each of
    /// your live Events' cards again (inside-cards 29), so its door opens with them on the first frame: as it's shared,
    /// each time the bell's page opens, and on each open and alert (`AppSession.pushArrived`). A decided Event is said
    /// again once, live or turned down; a post only turned down, as "Your post didn't go up", and one let up goes, as
    /// before. One deleted while it waited goes. A read that fails keeps what was there.
    func freshen(status: ([String]) async -> [String: String]? = { await CommunityAPI(.app).eventStatuses($0) },
                 read: (String) async -> FeedCardItem? = { await CommunityAPI(.app).eventCard(id: $0) }) async {
        let waiting = items.compactMap { item -> String? in
            switch item.what {
            case .posted(let posted) where posted.waiting: posted.eventId
            case .post(let post) where post.waiting == true: post.id
            default: nil
            }
        }
        // Only rows still waiting change: another freshen meanwhile may have said it already. A decided one moves to
        // the top, stamped now.
        if !waiting.isEmpty, let statuses = await status(waiting) {
            var decided: [HelloItem] = []
            items = items.compactMap { item in
                if case .post(var post) = item.what, post.waiting == true, waiting.contains(post.id) {
                    switch statuses[post.id.lowercased()] {
                    case "rejected": post.waiting = nil
                    case "approved", nil: return nil
                    default: return item
                    }
                    decided.append(HelloItem(what: .post(post), at: Date()))
                    return nil
                }
                guard case .posted(var posted) = item.what, posted.waiting, waiting.contains(posted.eventId) else { return item }
                switch statuses[posted.eventId.lowercased()] {
                case "approved": posted.live = true
                case "rejected": posted.turnedDown = true
                case nil: return nil
                default: return item
                }
                decided.append(HelloItem(what: .posted(posted), at: Date()))
                return nil
            }
            items += decided
            save()
        }
        for item in items {
            // Your live Events, and the week's first Event you went to, so its page opens with its Going (backlog 83).
            let id: String? = switch item.what {
            case .posted(let posted) where posted.live: posted.eventId
            case .attended(let attended) where !item.told: attended.eventId
            default: nil
            }
            guard let id, let card = await read(id) else { continue }
            cards[id] = card
        }
    }

    /// What you follow, read: each "added" item kept takes its own follow's picture, so the pill and the bell show
    /// the same one. One with no picture there keeps the one it was found with.
    func know(follows rows: [FollowRow]) {
        follows = rows
        var changed = false
        for index in items.indices {
            guard case .added(let added) = items[index].what, let own = HelloItem.Added.followed(added.name, in: rows),
                  own.url != added.picture || own.photo != added.pictureIsPhoto else { continue }
            items[index] = HelloItem(what: .added(added.picturing(own)), at: items[index].at, told: items[index].told)
            changed = true
        }
        if changed { save() }
    }

    /// The card an Event's door opens: the Town feed's, else the one read for it, else the one it came with.
    func card(_ id: String, feed: [FeedCardItem], or made: FeedCardItem) -> FeedCardItem {
        feed.first { $0.id == id } ?? cards[id] ?? made
    }

    /// Today's contacts check: anyone kept who isn't in it any more is a friend now, asked, or
    /// blocked, so neither the pill nor the bell names them as new (taste/town.md, 2026-10-26).
    func keepJoined(_ still: Set<String>) {
        let before = items.count
        items.removeAll { if case .joined(let person) = $0.what { !still.contains(person.userId) } else { false } }
        if items.count != before { save() }
    }

    /// The one the pill says next: the highest kind, the oldest of it first.
    var next: HelloItem? {
        items.filter { !$0.told && !$0.waitingPost }.min { $0.rank < $1.rank }
    }

    /// The bell's rows, newest first. The week's first Event is the pill's alone (Jesse, backlog 83).
    func recent(now: Date) -> [HelloItem] {
        items.filter {
            if case .attended = $0.what { return false }
            if $0.waitingPost { return false }
            return Town.days(from: $0.at, to: now) < Self.days
        }.reversed()
    }

    /// The bell's dot: a row the pill hasn't said and the page hasn't shown. Only its own rows: the page never lists
    /// the week's first Event, so a dot for it would stay on after a visit (you-tab 20).
    func unseen(now: Date) -> Bool { recent(now: now).contains { !$0.told } }

    /// Someone blocked: nothing about them stays (FriendsBook: a block leaves every list at once).
    func forget(_ userId: String) {
        let before = items.count
        items.removeAll { $0.person?.userId == userId }
        if items.count != before { save() }
    }

    /// The Friends page showed these acceptances: the pill never says them after.
    func tellAccepted(_ userIds: Set<String>) {
        var changed = false
        for index in items.indices where !items[index].told {
            if case .accepted(let person) = items[index].what, userIds.contains(person.userId) {
                items[index].told = true
                changed = true
            }
        }
        if changed { save() }
    }

    /// Another account: the last one's acceptances and followed Events go, and the feed is looked
    /// at afresh.
    // ponytail: contacts who joined and finals stay the phone's.
    func forgetAccount() {
        items.removeAll {
            switch $0.what {
            case .accepted, .added, .posted, .post, .claim, .request, .crowd, .attended: true
            case .joined, .final: false
            }
        }
        follows = nil
        accountChanges += 1
        keep.removeObject(forKey: Self.seenKey)
        save()
    }

    /// The Town feed's cards, as they land: a card of something you follow that wasn't on the feed
    /// at the last look is new (hello-drop 07), however long ago it was found, so an Event posted a
    /// month out is said the day it reaches the feed. The first look only notes the feed, so nothing
    /// already there is said; DEBUG `-hello-seen-days N` takes the cards found in the last N days
    /// as not yet seen.
    func look(at cards: [FeedCardItem], now: Date = Date()) {
        guard !cards.isEmpty else { return }
        let stored = keep.stringArray(forKey: Self.seenKey)
        var seen = Set(stored ?? [])
        let debugSince = HelloDrop.debugSeen(now: now)
        if let debugSince { seen.subtract(cards.filter { ($0.createdAt ?? .distantPast) > debugSince }.map(\.id)) }
        // Only what's on the feed now, so the list stays the feed's size.
        keep.set(cards.map(\.id), forKey: Self.seenKey)
        // One saved before its Events were known to be one activity's (added-pill 09) goes, its bell row with it.
        let quiet = Set(cards.filter(\.oneActivity).map(\.id))
        let kept = items.filter { if case .added(let added) = $0.what { !quiet.isSuperset(of: added.ids) } else { true } }
        if kept.count < items.count {
            items = kept
            save()
        }
        guard stored != nil || debugSince != nil else { return }
        for added in HelloItem.Added.found(cards.filter { !seen.contains($0.id) }, now: now, follows: follows) {
            let id = HelloItem(what: .added(added), at: now).id
            if let index = items.firstIndex(where: { $0.id == id }) {
                // More the same day, not yet said: one item, the newest, every Event's id, and the picture and the
                // page picked again over them all (added-pill 02); with none known now, the earlier one's.
                // ponytail: once said, the rest of that day's are left for the feed to show.
                guard !items[index].told, case .added(let earlier) = items[index].what else { continue }
                var both = added
                both.eventIds = added.ids + earlier.ids.filter { !added.ids.contains($0) }
                both.count = both.ids.count
                both.page = HelloItem.Added.page(of: added.name, in: cards.filter { both.ids.contains($0.id) })
                    ?? earlier.page
                let picture = HelloItem.Added.picture(of: added.name, in: cards.filter { both.ids.contains($0.id) },
                                                      follows: follows)
                    ?? earlier.picture.map { (url: $0, photo: earlier.pictureIsPhoto) }
                items[index] = HelloItem(what: .added(picture.map { both.picturing($0) } ?? both), at: now)
                save()
            } else {
                add(.added(added), at: now)
            }
        }
    }

    /// The pill said it; `false` when the app went away before it could be read.
    func tell(_ id: String, _ told: Bool = true) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        items[index].told = told
        save()
    }

    /// The bell's page showed them all: the pill says none of them now.
    func toldAll() {
        guard next != nil else { return }
        // The week's first Event never lists on the bell, so a visit there hasn't shown it (backlog 83 review).
        for index in items.indices {
            if case .attended = items[index].what { continue }
            items[index].told = true
        }
        save()
    }

    /// Fewer than 3 pills today, and the last one, any day, an hour ago or more: so 11:50 PM and
    /// 12:05 AM aren't two.
    func mayDrop(now: Date) -> Bool {
        pills.filter { Town.day($0) == Town.day(now) }.count < Self.perDay
            && pills.last.map { now.timeIntervalSince($0) >= Self.apart } ?? true
    }

    func dropped(now: Date) {
        pills = (pills + [now]).filter { now.timeIntervalSince($0) < 86_400 }
        keep.set(pills.map(\.timeIntervalSince1970), forKey: Self.pillsKey)
    }

    /// One saved item, or nil when it no longer reads.
    private struct Kept: Decodable {
        let item: HelloItem?
        init(from decoder: Decoder) throws { item = try? HelloItem(from: decoder) }
    }

    private func save() {
        keep.set(try? JSONEncoder().encode(items), forKey: Self.itemsKey)
    }

    #if DEBUG
    /// INVENTED: the mock's items (BP app references/pill-notifications), with Saint John's real
    /// logo. Every name and score is made up.
    static func samples(now: Date) -> [HelloItem] {
        let sam = Neighbor(userId: "sample-sam", displayName: "Sam Rivera", avatarUrl: nil, since: nil,
                           relation: .stranger, mutualFriends: 0)
        var items: [HelloItem] = []
        if let final = HelloItem.Final(TeamFinal.sample(won: true)) {
            items.append(HelloItem(what: .final(final), at: now - 5 * 3600, told: true))
        }
        items.append(HelloItem(what: .joined(sam), at: now - 2 * 3600))
        let kate = Neighbor(userId: "sample-kate", displayName: "Kate Moore", avatarUrl: nil, since: nil,
                            relation: .friends, mutualFriends: 0)
        items.insert(HelloItem(what: .accepted(kate), at: now - 3 * 86_400, told: true), at: 0)
        let photo = Bundle.main.url(forResource: "bad-habit-brewing", withExtension: "jpg")
        let friday = Town.day(Town.gregorian.date(byAdding: .day, value: 2, to: now) ?? now)
        // `-whole-flyer <url>` with `-town-samples`: the row opens the first sample, its flyer the thumbnail (BP app
        // event-photos 18), as no live Event a place you follow added can be counted on.
        let flyer = TownFixtures.wholeFlyer?.url
        let pint = HelloItem.Added(name: "Bad Habit Brewing", day: Town.day(now), eventId: flyer == nil ? "sample-pint" : "e1",
                                   title: "Pint Night", eventDate: friday, startTime: "6 PM", count: 1,
                                   picture: photo, pictureIsPhoto: true, photo: flyer ?? photo)
        items.insert(HelloItem(what: .added(pint), at: now - 4 * 86_400, told: true), at: 0)
        // Your own Events with no picture (BP app break-it 03): one waiting for Review, one it let up, one it turned down.
        for (id, title, live, down, ago) in [("sample-quiz", "Trivia Night", false, nil, 120.0),
                                             ("sample-swap", "Seed Swap", true, nil, 3 * 3600.0),
                                             ("sample-sale", "Yard Sale", false, true, 5 * 3600.0)] {
            let posted = HelloItem.Posted(eventId: id, title: title, photo: nil, live: live, eventDate: friday,
                                          startTime: "18:00", location: "Bad Habit Brewing", turnedDown: down)
            items.append(HelloItem(what: .posted(posted), at: now - ago, told: true))
        }
        // A final whose team has no page and whose game Town hasn't got, and a post that didn't go up: each row opens
        // what its pill opens, Town and New post (BP app codebase-health-5 15), this post turned down in Review with
        // its words and photo (break-it 55).
        if let final = try? JSONDecoder().decode(HelloItem.Final.self, from: Data(
            #"{"eventId": "sample-gone", "team": "Gusties", "text": "Gusties beat Tommies 3–1"}"#.utf8)) {
            items.append(HelloItem(what: .final(final), at: now - 6 * 86_400, told: true))
        }
        items.append(HelloItem(what: .post(HelloItem.Post(id: "sample-post", picture: photo, photo: true, up: false,
                                                          words: "Burger night at Sal's. Who's in?",
                                                          photos: photo.map { [$0] })),
                               at: now - 6 * 86_400 - 3600, told: true))
        items.sort { $0.at < $1.at }
        return items
    }
    #endif
}

extension HelloItem.Post {
    /// What the pill shows of a post the check answered, or keeps of one it left `waiting` for Review (break-it 55).
    init(_ sent: PostOutbox.Sent, up: Bool, line: String? = nil, waiting: Bool = false) {
        id = sent.id
        self.up = up
        self.line = line
        if waiting {
            self.waiting = true
            words = sent.draft.words
            photos = sent.photoURLs
            poll = sent.draft.poll
            friendsOnly = sent.draft.friendsOnly
        }
        if up {
            share = Share(words: sent.draft.words, name: sent.name, photo: sent.photoURL,
                          face: sent.asPlace ? sent.mark?.url : sent.picture, postID: sent.id,
                          friendsOnly: sent.draft.friendsOnly, choices: sent.draft.poll?.kept)
        }
        if sent.asPlace {
            picture = sent.mark?.url
            photo = sent.mark?.kind == .photo
        } else {
            picture = sent.photoURL ?? sent.picture
            photo = true
        }
        name = sent.name
    }
}
