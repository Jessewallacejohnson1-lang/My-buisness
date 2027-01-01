//
//  HelloDrop.swift
//  Block Party — the day's first open: a flat ink pill drops from under the Dynamic Island
//  with only your hello, then stretches to the screen's width with one plain fact about your
//  town (BP app docs/plans/hello-drop, ticket 01; the board on Figma "BP · Hello drop").
//

import SwiftUI

/// What the pill says: the hello, and the one message under it.
enum HelloDrop {
    /// What a tap on the message opens.
    enum Target: Hashable {
        case event(FeedCardItem)
        case group(TownGroup)
        /// Town on that day: the Town tab.
        case town
        /// A town news post, in Instagram or Facebook (hello-drop 03).
        case news(TownNews)
        /// A contact who just joined, or a friend who accepted: their page (hello-drop 04, 06).
        case person(Neighbor)
        /// A final's game by its id, from the Town feed's cards; once it has gone, `page`, its school's page, else Town
        /// (hello-drop 07, added-pill 03).
        case eventID(String, page: Game.Team? = nil)
        /// A count's Events: a tap opens the pill down into them (hello-drop 10).
        case events([Listed])
        /// A Place's page by its registry id: your Claim on it linked (business-accounts 04).
        case place(String)
        /// An email to Jesse: your Claim couldn't be confirmed (business-accounts 04).
        case mail(URL)
        /// Your post, up: its own page (BP app backlog 64).
        case post(String)
        /// Your post, not up: New post again, with why (backlog 64).
        case newPost
        /// Your post, turned down in Review: New post again with its words and photos (BP app break-it 55).
        case postAgain(HelloItem.Post)
        /// Your Event, turned down in Review: New post with Event on and what it said, to share it again (BP app
        /// break-it 03).
        case newEvent(HelloItem.Posted)
        /// Your Add your business request, turned down: Add your business at Find, to send a new one
        /// (business-accounts 21).
        case addBusiness
        /// Your Event's crowd: its Insights (business-accounts 28).
        case insights(HelloItem.Crowd)
    }

    /// One Event in a count's list (hello-drop 10): its picture, title, and when · where.
    struct Listed: Hashable, Identifiable {
        let item: FeedCardItem
        let picture: URL?
        /// The picture is a logo, drawn whole on white rather than filling the square; with no picture, `name`'s
        /// initials circle.
        var logo = false
        /// Whose initials show when there is no picture: what you follow, else its host, else its title.
        let name: String
        /// "6 PM · The Middy", another day's "Sat 6 PM", an untimed one's "Sunday".
        let line: String
        var id: String { item.id }

        init(_ event: DailyEvent, now: Date) {
            item = event.item
            if let name = event.item.followed {
                // What you follow (added-pill review): the Event's own photo, else whose picture as the "added" line
                // picks it without the follows (a game of your team shows your side's logo), else the name's
                // initials. Never its Place's photo or another host's picture.
                self.name = name
                if case .eventPhoto(let own) = event.item.image {
                    picture = own
                } else {
                    let found = HelloItem.Added.picture(of: name, in: [event.item], follows: nil)
                    picture = found?.url
                    logo = found.map { !$0.photo } ?? true
                }
            } else {
                // Anything else: its photo (its Place's too), else who puts it on.
                let host = event.item.hostMark.name
                name = host.isEmpty ? event.item.title : host
                if let photo = event.photo {
                    picture = photo
                } else {
                    let found = HelloItem.Added.picture(event.item)
                    picture = found?.url
                    logo = found.map { !$0.photo } ?? false
                }
            }
            let when = Town.day(event.starts) == Town.day(now) ? event.startTime(now: now)
                : event.timed ? "\(Town.format(event.starts, "EEE")) \(Town.clock(event.starts))"
                : Town.format(event.starts, "EEEE")
            let place = [event.item.location, event.item.hostMark.name].compactMap { $0 }.first { !$0.isEmpty }
            line = [when, place].compactMap { $0 }.joined(separator: " · ")
        }
    }

    struct Message: Hashable {
        let text: String
        let target: Target
        /// A team's final (hello-drop 03): its logo on the left, and on a win its colour behind and
        /// its colours in the confetti.
        var logo: URL? = nil
        /// The picture on the left is a photo, round and filled, not a logo on white.
        var photo = false
        var tint: UInt32? = nil
        var confetti: [UInt32]? = nil
        /// Whose picture it is: with none, or one that can't load, this name's initials circle (Jesse, 2026-12-28). nil:
        /// a final's, or no picture at all.
        var name: String? = nil
        /// `name` is a team or a school you follow: its letter in place of the circle, as a final's.
        var team = false
        /// Your post, up: after `HelloDropView.holdHello` the same pill turns into "Send it to friends?" with Send, which
        /// opens the post's share sheet (BP app backlog 72).
        var send: HelloItem.Post.Share? = nil

        /// On a team's white disc while its logo can't be drawn, so it's never empty (added-pill review): the line's own
        /// first letter, which names whose picture it is ("Johnnies beat Gusties").
        var initial: String { String(text.prefix(1)) }

        /// Its picture is a person's (a contact who joined, a request accepted), so it is the blank figure.
        var isPerson: Bool {
            if case .person = target { true } else { false }
        }

        /// What the pill draws of it from the network, as `HelloDropView` draws it (added-pill 05): a count's rows
        /// (the first `count`; three sit on the closed pill), else its photo round or its logo on the white disc. A
        /// row's photo is read at the open list's size, which serves the closed pill's smaller one too.
        func pictures(rows count: Int = .max) -> FeedPictures {
            var pictures = FeedPictures()
            if case .events(let rows) = target {
                let row = CGSize(width: HelloDropView.rowPhoto, height: HelloDropView.rowPhoto)
                for listed in rows.prefix(count) {
                    guard let url = listed.picture else { continue }
                    if listed.logo { pictures.logos.append(url) } else { pictures.photos.append(.init(url: url, box: row)) }
                }
            } else if let logo, logo != Town.logoURL {
                // The Town's own logo is in the app: nothing to read.
                let side = CGSize(width: HelloDropView.picture, height: HelloDropView.picture)
                if photo { pictures.photos.append(.init(url: logo, box: side)) } else { pictures.logos.append(logo) }
            }
            return pictures
        }
    }

    /// A contact who joined, as the pill says it: their photo round at the left, when they have one.
    static func joined(_ person: Neighbor) -> Message {
        Message(text: "\(person.firstName) joined BlockParty", target: .person(person),
                logo: person.avatarUrl.flatMap(URL.init(string:)), photo: true)
    }

    /// A friend request you sent, accepted, as the pill says it: their photo round at the left.
    static func accepted(_ person: Neighbor) -> Message {
        Message(text: "\(person.firstName) accepted your friend request", target: .person(person),
                logo: person.avatarUrl.flatMap(URL.init(string:)), photo: true)
    }

    /// Your followed team's final as the pill says it; nil when it can't be worded.
    static func final(_ final: TeamFinal) -> Message? {
        guard let text = final.text, let team = final.team else { return nil }
        let colors = team.colors.isEmpty ? team.rgb.map { [$0] } ?? [] : team.colors
        return Message(text: text, target: .eventID(final.eventId), logo: team.logo,
                       tint: final.won ? colors.first : nil,
                       confetti: final.won ? colors : nil)
    }

    /// White words on a dark tint, ink on a light one (Cathedral's gold).
    nonisolated static func light(_ rgb: UInt32) -> Bool { TeamPage.luma(rgb) > 0.62 }

    /// The hello and the key kept for tomorrow's "never the same one two days running".
    struct Hello: Equatable {
        let text: String
        let key: String
    }

    /// Plain hellos only, never a phrase like "Good to see you" (Jesse, 2026-10-29).
    private static let anyTime = ["Hi", "Hey", "Hello"]

    /// Always the first name, never "neighbor"; someone who hasn't given one gets the hello alone (Jesse,
    /// 2026-11-15: "never use neighbor always use name"). A special day beats the time of day
    /// (a holiday, then `gameDay`: a team you follow plays today, hello-drop 09),
    /// which beats the any-time ones; those stand in when the time of day's would repeat
    /// yesterday's. `lastSeen` is nil on the very first open; `yesterday` is the last hello's key.
    static func hello(name: String?, now: Date, lastSeen: Date?, yesterday: String?, gameDay: Bool = false) -> Hello {
        let calendar = Town.calendar
        func said(_ words: String, _ key: String? = nil) -> Hello {
            Hello(text: name.map { "\(words), \($0)" } ?? words, key: key ?? words)
        }
        guard let lastSeen else { return said("Welcome to BlockParty") }
        if now.timeIntervalSince(lastSeen) >= 3 * 86_400 { return said("Welcome back") }
        if let holiday = holiday(now, calendar: calendar) { return said(holiday) }
        if gameDay, yesterday != "Happy game day" { return said("Happy game day") }
        let weekday = calendar.component(.weekday, from: now)
        if weekday == 6 || weekday == 7 || weekday == 1 {
            return said("Happy \(Town.format(now, "EEEE"))")
        }
        let hour = calendar.component(.hour, from: now)
        let timeOfDay = hour >= 22 || hour < 4 ? "Night owl"
            : hour < 11 ? "Morning"
            : hour < 17 ? "Afternoon"
            : "Evening"
        guard timeOfDay == yesterday else { return said(timeOfDay) }
        let day = calendar.ordinality(of: .day, in: .era, for: now) ?? 0
        return said(anyTime[day % anyTime.count])
    }

    /// The holidays a hello names, in the Town's calendar.
    private static func holiday(_ now: Date, calendar: Calendar) -> String? {
        let parts = calendar.dateComponents([.month, .day, .weekday], from: now)
        switch (parts.month, parts.day) {
        case (1, 1): return "Happy New Year"
        case (7, 4): return "Happy Fourth"
        case (10, 31): return "Happy Halloween"
        case (12, 25): return "Merry Christmas"
        // Thanksgiving: November's fourth Thursday.
        case (11, let day?) where parts.weekday == 5 && (22...28).contains(day): return "Happy Thanksgiving"
        default: return nil
        }
    }

    /// The first true one, top down: your event today, your group meets today, friends going
    /// today, a team you follow plays today, something else you follow has an Event today, your event tomorrow, the news waiting in the pill's memory that comes after your own
    /// day (a contact who joined, what you follow added: `HelloItem.waitsForYourDay`), new since
    /// your last open, then today's, the weekend's (Thu to Sun) and the week's count. A count that
    /// would say `yesterday`'s words gives way to the next one down (hello-drop 08). nil when the
    /// Town has nothing coming this week, or every count would repeat. `going` is your Going,
    /// `groups` the Groups you're in (`GroupsModel.yours`), `town` the Town feed's cards as the screen shows them.
    static func message(now: Date, lastSeen: Date?, going: [DailyEvent], groups: [TownGroup],
                        town: [DailyEvent], news: [TownNews] = [], waiting: Message? = nil,
                        yesterday: String = "") -> Message? {
        let calendar = Town.gregorian
        let today = Town.day(now)
        let tomorrow = Town.day(calendar.date(byAdding: .day, value: 1, to: now) ?? now)
        let mine = going.filter { !$0.isOver(now) }
        func when(_ starts: Date) -> String { calendar.component(.hour, from: starts) >= 17 ? "tonight" : "today" }

        if let event = mine.filter({ Town.day($0.starts) == today }).min(by: { $0.starts < $1.starts }) {
            let at = event.timed && !event.isOn(now) ? " at \(clock(event.starts))" : ""
            return Message(text: "\(event.item.title) is today\(at)", target: .event(event.item))
        }
        let meetings = groups.compactMap { group in
            group.meetings.first { $0.day == today && $0.away != true }.map { (group, $0) }
        }
        if let (group, meeting) = meetings.first {
            let minutes = EventWhen.minutes(meeting.time)
            let starts = minutes.flatMap { calendar.date(bySettingHour: $0 / 60, minute: $0 % 60, second: 0, of: now) }
            let text = starts.map { "\(group.name) meets \(when($0)) at \(clock($0))" } ?? "\(group.name) meets today"
            return Message(text: text, target: .group(group))
        }
        let todays = town.filter { Town.day($0.starts) == today && !$0.isOver(now) }
        if let event = todays.filter({ !$0.item.friendsGoing.isEmpty }).min(by: { $0.starts < $1.starts }) {
            let friends = event.item.friendsGoing
            let others = friends.count - 1
            let who = others == 0 ? "\(friends[0].name) is"
                : "\(friends[0].name) and \(others) friend\(others == 1 ? "" : "s") are"
            return Message(text: "\(who) going \(when(event.starts))", target: .event(event.item))
        }
        // What you follow, today (hello-drop 09): a team's game first, then anything else of yours.
        let followed = todays.filter { $0.item.followed != nil }.sorted { $0.starts < $1.starts }
        func at(_ event: DailyEvent) -> String {
            " \(when(event.starts))" + (event.timed && !event.isOn(now) ? " at \(clock(event.starts))" : "")
        }
        if let (event, (mine, other)) = followed.lazy.compactMap({ event in
            Self.sides(event).map { (event, $0) } }).first {
            return Message(text: "\(mine.called) vs \(other.called)\(at(event))", target: .event(event.item), logo: mine.logo)
        }
        if let event = followed.first(where: { Self.sides($0) == nil }) {
            let picture = HelloItem.Added.picture(event.item)
            return Message(text: "\(event.item.title)\(at(event))", target: .event(event.item), logo: picture?.url,
                           photo: picture?.photo ?? false, name: picture == nil ? nil : event.item.followed)
        }
        if let event = mine.filter({ Town.day($0.starts) == tomorrow }).min(by: { $0.starts < $1.starts }) {
            return Message(text: "\(event.item.title) is tomorrow", target: .event(event.item))
        }
        if let waiting { return waiting }
        // The town's top news for you, new since your last open, in the feed's own order.
        if let lastSeen, let post = news.first(where: { ($0.published ?? .distantPast) > lastSeen }) {
            // The picture says who posted it, so the words stand alone beside it (Jesse, 2026-10-23).
            let text = post.picture == nil ? "\(post.place): \(post.words)" : post.words
            return Message(text: text, target: .news(post), logo: post.picture?.url,
                           photo: post.picture?.kind == .photo, name: post.picture == nil ? nil : post.place)
        }
        // The counts, top down, each about different events than the ones above it (Friday's week is
        // its weekend; Sunday's weekend is today); the first that isn't yesterday's words is said.
        var counts: [(message: Message, events: Set<String>)] = []
        func count(_ events: [DailyEvent], _ words: (Int) -> String) {
            let ids = Set(events.map(\.item.id))
            guard !counts.contains(where: { $0.events == ids }),
                  let (number, target) = opens(events, now: now) else { return }
            counts.append((Message(text: words(number), target: target), ids))
        }
        if let lastSeen {
            let overnight = Town.day(lastSeen) == Town.day(calendar.date(byAdding: .day, value: -1, to: now) ?? now)
            count(town.filter { ($0.item.createdAt ?? .distantPast) > lastSeen }) {
                "\($0) new event\($0 == 1 ? "" : "s") \(overnight ? "overnight" : "since you were last here")"
            }
        }
        count(todays) { "\($0) thing\($0 == 1 ? "" : "s") happening today" }
        // The days left of this week, today to Sunday, and its weekend, Friday to Sunday.
        let weekday = calendar.component(.weekday, from: now)
        // Sunday's week is today and the six days after it, so a quiet Sunday still names Monday on.
        let left = weekday == 1 ? 6 : 8 - weekday
        let days = (0...left).compactMap { calendar.date(byAdding: .day, value: $0, to: now) }
        let weekend = Set(days.prefix { calendar.component(.weekday, from: $0) != 2 }
            .filter { [6, 7, 1].contains(calendar.component(.weekday, from: $0)) }.map(Town.day))
        let week = Set(days.map(Town.day))
        let upcoming = town.filter { !$0.isOver(now) }
        if [5, 6, 7, 1].contains(weekday) {
            count(upcoming.filter { weekend.contains(Town.day($0.starts)) }) { "\($0) event\($0 == 1 ? "" : "s") this weekend" }
        }
        count(upcoming.filter { week.contains(Town.day($0.starts)) }) { "\($0) event\($0 == 1 ? "" : "s") this week" }
        return counts.map(\.message).first { $0.text != yesterday }
    }

    /// What a tap on a line about these Events opens, and how many: each Event once, soonest first; one opens straight
    /// to it, more open the pill down into them (hello-drop 10). nil for none.
    static func opens(_ events: [DailyEvent], now: Date) -> (count: Int, target: Target)? {
        var seen = Set<String>()
        let listed = events.sorted { $0.starts < $1.starts }.filter { seen.insert($0.item.id).inserted }
        guard let first = listed.first else { return nil }
        let target: Target = listed.count == 1 ? .event(first.item) : .events(listed.map { Listed($0, now: now) })
        return (listed.count, target)
    }

    /// A team you follow plays today and hasn't finished: the hello says "Happy game day" (hello-drop 09).
    static func gameDay(now: Date, town: [DailyEvent]) -> Bool {
        town.contains { sides($0) != nil && Town.day($0.starts) == Town.day(now) && !$0.isOver(now) }
    }

    /// A game of a team you follow: your side and theirs; nil for any other card.
    private static func sides(_ event: DailyEvent) -> (mine: Game.Team, other: Game.Team)? {
        event.item.game?.sides(followed: event.item.followed)
    }

    /// "4", "7:30": the hour alone, as the board words it ("Rocktoberfest is today at 4").
    private static func clock(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = Town.timeZone
        formatter.dateFormat = Town.gregorian.component(.minute, from: date) == 0 ? "h" : "h:mm"
        return formatter.string(from: date)
    }

    /// Where the pill keeps the day it last dropped, and when the app last left the screen.
    static let dayKey = "helloDrop.day"
    static let lastSeenKey = "helloDrop.lastSeen"

    /// Onboarding's Done island said the welcome (BP app onboarding 24): no pill today, none within
    /// the hour, and tomorrow's open is an ordinary one, not a first.
    static func saidWelcome(now: Date = Date()) {
        UserDefaults.standard.set(Town.day(now), forKey: dayKey)
        UserDefaults.standard.set(now.timeIntervalSince1970, forKey: lastSeenKey)
        HelloInbox.shared.dropped(now: now)
    }

    /// Whether this launch shows it at all: on a phone, the day's first open; under DEBUG,
    /// `-hello-drop` shows it on every launch, and any other launch flag (screenshots, UI
    /// tests) never does, so other runs' frames stay as they were.
    static var allowed: Bool {
        #if DEBUG
        // A New event proof (`-new-event-photo`) records the pill its Share drops.
        forced || later || debugFinal != nil || debugCrowd != nil || debugAttended != nil
            || !LaunchFlags.any || LaunchFlags.has(.newEventPhoto)
        #else
        return true
        #endif
    }

    /// DEBUG `-hello-seen-days N`: N days before `now`, as if the last open was then; nil without it.
    static func debugSeen(now: Date) -> Date? {
        #if DEBUG
        if let days = LaunchFlags.value(.helloSeenDays).flatMap({ Double($0) }) {
            return now.addingTimeInterval(-days * 86_400)
        }
        #endif
        return nil
    }

    static var forced: Bool {
        LaunchFlags.has(.helloDrop) || LaunchFlags.has(.helloWelcome)
    }

    /// DEBUG `-hello-later`: a later open, the day's hello already said. 8 s after launch a
    /// sample final and a sample contact who joined are found at once: the final drops, and the
    /// contact waits behind the bell for the hour between pills (hello-drop 05).
    static var later: Bool {
        LaunchFlags.has(.helloLater)
    }

    /// DEBUG `-hello-welcome`: the very first open's welcome, whatever this phone has seen.
    static var forcedWelcome: Bool {
        LaunchFlags.has(.helloWelcome)
    }

    /// DEBUG `-hello-crowd town|place|plain`: your Events' crowds are read 14 s after launch, that one first.
    static var debugCrowd: String? {
        LaunchFlags.value(.helloCrowd)
    }

    /// DEBUG `-hello-attended <kind>`: the week's first Event you went to drops 8 s after launch (backlog 83).
    static var debugAttended: String? {
        LaunchFlags.value(.helloAttended)
    }

    /// DEBUG `-hello-final win|loss`: Saint John's final against Gustavus drops 8 s after launch.
    static var debugFinal: Bool? {
        LaunchFlags.value(.helloFinal).map { $0 == "win" }
    }
}

/// When the day's hello drops and how far back the finals read looks, apart from the pill so the
/// rules can be tested. Its memory is the phone's, as the pill's is.
struct HelloSchedule {
    let store: UserDefaults
    let inbox: HelloInbox
    static let finalsKey = "helloDrop.finalsSince"

    init(store: UserDefaults = .standard, inbox: HelloInbox) {
        self.store = store
        self.inbox = inbox
    }

    /// The day's first open, by the Town's midnight, while the pill may drop (3 a day, an hour
    /// apart); `forced` (DEBUG `-hello-drop`) every time. A yes marks the day said and, unless
    /// forced, the pill dropped.
    func shouldShow(now: Date, forced: Bool = false) -> Bool {
        let today = Town.day(now)
        guard forced || (store.string(forKey: HelloDrop.dayKey) != today && inbox.mayDrop(now: now)) else { return false }
        store.set(today, forKey: HelloDrop.dayKey)
        if !forced { inbox.dropped(now: now) }
        return true
    }

    /// Where the finals read starts: an hour back from when the last one began, since the finals
    /// job stamps a final when its run starts and saves it minutes later, so a read in between
    /// would step past it (the inbox stops repeats); 36 hours back before any.
    func finalsSince(now: Date) -> Date {
        let last = store.double(forKey: Self.finalsKey)
        return last > 0 ? Date(timeIntervalSince1970: last - 3600) : now.addingTimeInterval(-36 * 3600)
    }

    /// A finals read that began at `start` came back.
    func finalsRead(at start: Date) {
        store.set(start.timeIntervalSince1970, forKey: Self.finalsKey)
    }
}

/// The pill itself, over the whole shell. It drops on the day's first open, holds the hello
/// 1.2 s, stretches to the message, stays 4 s and goes back up. A swipe up sends it away
/// early and a tap opens what the message names. A later open drops it straight to something
/// new from its memory (`HelloInbox`): at most 3 pills a day, an hour apart (hello-drop 05).
struct HelloDropView: View {
    /// What it says next, and the reads behind it.
    let pill: HelloPill
    let open: @MainActor (HelloDrop.Target) -> Void
    /// Onboarding's Done pill is up on the hello pill's spot: what arrives waits under it, and drops once it goes
    /// (BP app backlog 20).
    var held = false

    private enum Step { case hidden, hello, message }

    @State private var step = Step.hidden
    @State private var hello = ""
    @State private var said: HelloDrop.Message?
    @State private var dragY: CGFloat = 0
    /// A finger rests on the pill's line; it lets go once the finger drags it away.
    @GestureState private var down = false
    /// A count's line, tapped: the pill is open down into its Events (hello-drop 10).
    @State private var expanded = false
    @State private var run: Task<Void, Never>?
    /// Your post's line has held: the same pill now offers to send it (BP app backlog 72).
    @State private var offering = false
    @State private var confetti = 0
    /// A final's confetti colours (empty: BP's).
    @State private var confettiColors: [UInt32] = []
    @Environment(\.scenePhase) private var scenePhase
    /// The launch plays over the app first (`LaunchHost`): the pill waits for it, or it dropped,
    /// spoke and used up the day's hello under the yellow (review, 2026-11-01).
    private let launch = LaunchStage.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// The pill's top sits 6 pt above the safe area's: 56 pt on a 16 Pro, just under its island.
    static let aboveSafeTop: CGFloat = 6
    /// Instagram's toast, measured on Jesse's 2026-11-21 screenshot at 3x (BP app references/hello-pill-list):
    /// 56 tall, its 32 pt picture 24 in from the left, 15 to the words, 24 past them.
    static let height: CGFloat = 56
    static let lead: CGFloat = 24
    static let gap: CGFloat = 15
    static let picture: CGFloat = 32
    static let logoSide: CGFloat = 24
    /// A count's three photos overlap by this much, each with a white ring (the approved Figma L1).
    static let stackOverlap: CGFloat = 12
    static let stackRing: CGFloat = 1.5
    static let chevronSize: CGFloat = 13
    static let chevronInset: CGFloat = 22
    /// The white layer under the glass: closed 50%, open 78%, from the approved Figma (L1, L2).
    static let underlay: Double = 0.5
    static let openUnderlay: Double = 0.78
    /// A win's team colour under its tinted glass: picked on BP Build so white words stay readable (hello-drop 10).
    static let tintUnderlay: Double = 0.75
    /// The open list (Figma L2): 60 pt rows, 44 pt photos, the whole pill at most 560 pt tall.
    static let rowHeight: CGFloat = 60
    static let rowPhoto: CGFloat = 44
    static let rowLogo: CGFloat = 34
    static let rowGap: CGFloat = 12
    static let rowSide: CGFloat = 8
    static let listInset: CGFloat = 6
    static let listBottom: CGFloat = 10
    static let listMax: CGFloat = 560
    /// More than any phone's safe area top: hidden, the pill waits this far above it.
    static let offscreen: CGFloat = 100
    static let side: CGFloat = 12
    /// The offer's Send (BP app backlog 72): Follow's 32 pt list pill, 16 pt each side of its word, 12 pt after the
    /// words and 12 pt in from the pill's right edge (the tick pill's 12 pt past its ball).
    static let sendHeight: CGFloat = 32
    static let sendPad: CGFloat = 16
    static let sendGap: CGFloat = 12
    static let sendTarget: CGFloat = 44
    static let holdHello: Duration = .seconds(1.2)
    /// 4 s; 10 s with VoiceOver on, so there's time to reach it and open it. DEBUG
    /// `-hello-drop-hold` keeps it 10 s too, so a recorded tap lands on the message.
    static var stay: Duration {
        if UIAccessibility.isVoiceOverRunning { return .seconds(10) }
        #if DEBUG
        if LaunchFlags.has(.helloDropHold) { return .seconds(10) }
        #endif
        return .seconds(4)
    }

    var body: some View {
        ZStack(alignment: .top) {
            HelloConfetti(burst: confetti, colors: confettiColors)
                .ignoresSafeArea()
                .allowsHitTesting(false)
            // Open, a tap anywhere else closes it.
            if expanded {
                Color.clear
                    .contentShape(Rectangle())
                    .ignoresSafeArea()
                    .onTapGesture { dismiss() }
                    .accessibilityHidden(true)
            }
            if step != .hidden {
                capsule
                    .padding(.top, topGap)
                    .offset(y: dragY)
                    // Up past the screen's top and back the same way.
                    .transition(reduceMotion ? .opacity
                        : .offset(y: -(Self.offscreen + (expanded ? Self.listMax : Self.height))))
            }
        }
        .frame(maxWidth: .infinity, alignment: .top)
        .task {
            #if DEBUG
            if HelloDrop.debugCrowd != nil {
                UserDefaults.standard.set(Town.day(Date()), forKey: HelloDrop.dayKey)
                try? await Task.sleep(for: .seconds(14))
                await pill.readClaims()
                return
            }
            if let kind = HelloDrop.debugAttended {
                UserDefaults.standard.set(Town.day(Date()), forKey: HelloDrop.dayKey)
                try? await Task.sleep(for: .seconds(8))
                // The Town feed's Events, once they're in: 10 s at most.
                for _ in 0..<20 {
                    if let item = pill.sampleAttended(kind), let next = pill.say(item) {
                        run = Task { await show(next, fromHello: false) }
                        return
                    }
                    try? await Task.sleep(for: .milliseconds(500))
                }
                return
            }
            if let won = HelloDrop.debugFinal {
                try? await Task.sleep(for: .seconds(8))
                if let final = HelloItem.Final(TeamFinal.sample(won: won)),
                   let next = pill.say(HelloItem(what: .final(final), at: Date())) {
                    run = Task { await show(next, fromHello: false) }
                }
                return
            }
            if HelloDrop.later {
                UserDefaults.standard.set(Town.day(Date()), forKey: HelloDrop.dayKey)
                try? await Task.sleep(for: .seconds(8))
                for item in HelloInbox.samples(now: Date()) where item.rank > 0 { HelloInbox.shared.add(item.what) }
                return
            }
            #endif
            if !start() { await later() }
        }
        .onChange(of: launch.finished) { _, done in
            if done, HelloDrop.debugFinal == nil, !start() { Task { await later() } }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active, HelloDrop.debugFinal == nil, !start() {
                Task { await later() }
            }
            if phase == .background, pill.wentAway() { dismiss() }
        }
        // Something found while the app is open drops when it may: a first you made at once.
        .onChange(of: pill.waiting?.id) { _, next in
            if next != nil { dropNext() }
        }
        .onChange(of: held) { _, held in
            if !held, !start() { dropNext() }
        }
    }

    /// Under a Dynamic Island (a safe area top over 50 pt) it rides 6 pt into the safe area's
    /// top; on a phone with a notch or a home button, where that is the status bar, 8 pt under it.
    private var topGap: CGFloat { Self.safeTop > 50 ? -Self.aboveSafeTop : 8 }

    /// The phone's safe area top: over 50 pt under a Dynamic Island, the status bar's otherwise.
    static var safeTop: CGFloat {
        (UIApplication.shared.connectedScenes.first as? UIWindowScene)?.keyWindow?.safeAreaInsets.top ?? 62
    }

    /// Liquid Glass, as Instagram's "Switched to" toast (hello-drop 10): clear, dark words, hugging its
    /// picture and words; a count's list opens it wider and down, more frosted.
    private var capsule: some View {
        VStack(spacing: 0) {
            line
                .frame(height: Self.height)
                .contentShape(Rectangle())
                .onTapGesture { tapped() }
                .gesture(drag)
                .simultaneousGesture(DragGesture(minimumDistance: 0, coordinateSpace: .global)
                    .updating($down) { value, down, _ in
                        down = abs(value.translation.height) < 4 && abs(value.translation.width) < 10
                    })
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(step == .message ? .isButton : [])
                .accessibilityValue(rows == nil ? "" : expanded ? "Open" : "Closed")
                .accessibilityActions {
                    if offering, let send = said?.send {
                        Button(NewPostCopy.send) {
                            ShareCenter.shared.present(send.payload)
                            dismiss()
                        }
                    }
                }
            if expanded, let rows {
                list(rows)
                    // A list that fits doesn't scroll, so a swipe up on its rows sends the pill away too.
                    .gesture(drag, including: fits(rows) ? .all : .subviews)
                    .transition(.opacity)
            }
        }
        .accessibilityAddTraits(expanded ? .isModal : [])
        .frame(maxWidth: expanded ? .infinity : nil)
        .foregroundStyle(words)
        .background { glass }
        .clipShape(shape)
        .dimsWithPage(in: shape)
        .shadow(color: .black.opacity(0.12), radius: 14, y: 8)
        // The closed pill sinks under a finger when it opens something; Send, on it, has its own press.
        .press(.squish, down: down && step == .message && !expanded && !offering)
        .padding(.horizontal, Self.side)
    }

    /// What the closed pill says: the hello, or a line with its picture.
    private var line: some View {
        ZStack {
            if step == .hello {
                Text(hello)
                    .font(.sansSemibold(17))
                    .padding(.horizontal, Self.lead)
                    // Gone before the message comes in, so the two never show at once.
                    .transition(.asymmetric(insertion: .opacity,
                                            removal: .opacity.animation(.easeOut(duration: 0.12))))
            }
            if step == .message, let said {
                // A long count drops its photos to one, then none, before its words cut off; any other
                // line keeps its picture and cuts off at the width (taste/town.md 2026-10-26).
                ViewThatFits(in: .horizontal) {
                    lineWords(said, photos: 3).fixedSize(horizontal: true, vertical: false)
                    if rows != nil {
                        lineWords(said, photos: 1).fixedSize(horizontal: true, vertical: false)
                        lineWords(said, photos: 0)
                    } else {
                        lineWords(said, photos: 3)
                    }
                }
                .padding(.leading, Self.lead)
                .padding(.trailing, offering ? Self.sendGap : Self.lead)
                .frame(maxWidth: expanded ? .infinity : nil)
                .overlay(alignment: .trailing) {
                    if expanded { chevron("chevron.up").padding(.trailing, Self.chevronInset) }
                }
                .transition(.asymmetric(insertion: .opacity.animation(.easeIn(duration: 0.2).delay(0.12)),
                                        removal: .opacity))
            }
        }
    }

    /// Words out in 0.12 s, the new ones in over 0.2 s after them: the hello's change, and the offer's (backlog 72).
    private static let swap = AnyTransition.asymmetric(insertion: .opacity.animation(.easeIn(duration: 0.2).delay(0.12)),
                                                       removal: .opacity.animation(.easeOut(duration: 0.12)))

    /// A line's picture, words and, for a count, its chevron; `photos` 0 leaves the picture out. Offering, the words
    /// ask to send your post and Send follows them.
    private func lineWords(_ said: HelloDrop.Message, photos: Int) -> some View {
        HStack(spacing: Self.gap) {
            if !expanded, photos > 0 { picture(said, photos: photos) }
            words(offering ? NewPostCopy.ask : said.text)
                .font(.sansSemibold(15))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .id(offering)
                .transition(Self.swap)
            if rows != nil, !expanded { chevron("chevron.down") }
            if offering, let send = said.send {
                sendButton(send)
                    .padding(.leading, Self.sendGap - Self.gap)
                    .transition(Self.swap)
            }
        }
    }

    /// A line's words; "BlockParty." ending one is the logo art (taste.md 2026-11-18; BP app backlog 72).
    @ViewBuilder
    private func words(_ text: String) -> some View {
        if text.hasSuffix(Self.appName), text.count > Self.appName.count {
            HStack(spacing: Self.logoGap) {
                Text(text.dropLast(Self.appName.count).trimmingCharacters(in: .whitespaces))
                BlockPartyWordmark(height: Self.logoHeight)
            }
        } else {
            Text(text)
        }
    }

    /// The logo in a 15 pt line: cap height to descender, as the words' (picked), a space's width before it.
    private static let appName = "BlockParty."
    private static let logoHeight: CGFloat = 14
    private static let logoGap: CGFloat = 4

    /// Ink, its word white: it opens the post's share sheet, as every share does (taste.md 2026-11-19).
    private func sendButton(_ send: HelloItem.Post.Share) -> some View {
        Button {
            ShareCenter.shared.present(send.payload)
            dismiss()
        } label: {
            Text(NewPostCopy.send)
                .font(.displaySemi(15))
                .foregroundStyle(Hue.surface.onLightCanvas)
                .padding(.horizontal, Self.sendPad)
                .frame(height: Self.sendHeight)
                .background(Hue.ink.onLightCanvas, in: Capsule())
                // 44 pt to the finger, 32 pt to the eye: a tap just off it still sends, not opens the post.
                .padding(.vertical, (Self.sendTarget - Self.sendHeight) / 2)
                .contentShape(Rectangle())
        }
        .buttonStyle(.press(.squish))
    }

    /// The picture at the line's left: a person or a news photo round, a logo on its white disc (with none, the
    /// initials circle of whose line it is), a count's first Events overlapping, three at most (hello-drop 10).
    @ViewBuilder
    private func picture(_ said: HelloDrop.Message, photos: Int) -> some View {
        if let rows {
            HStack(spacing: -Self.stackOverlap) {
                ForEach(Array(rows.prefix(photos).enumerated()), id: \.element.id) { index, row in
                    HelloRowPicture(row: row, size: Self.picture, logoSide: Self.logoSide)
                        .frame(width: Self.picture, height: Self.picture)
                        .clipShape(Circle())
                        .overlay { Circle().stroke(Hue.surface.onLightCanvas, lineWidth: Self.stackRing) }
                        .zIndex(Double(3 - index))
                }
            }
            .accessibilityHidden(true)
        } else if said.logo != nil || said.name != nil {
            Group {
                if said.photo, let logo = said.logo {
                    Avatar(logo, size: Self.picture,
                           blank: said.isPerson ? .figure : said.name.map { .initials($0) } ?? .initial("", font: 12))
                } else if let name = said.name, !said.team {
                    LogoDisc(logo: said.logo, name: name, size: Self.picture, logoSide: Self.logoSide)
                } else {
                    // A team's letter while its logo can't be drawn: never an empty disc.
                    LogoDisc(logo: said.logo, initial: said.initial, logoSide: Self.logoSide, letter: .sansSemibold(12))
                }
            }
            .frame(width: Self.picture, height: Self.picture)
        }
    }

    /// Every row shows without scrolling.
    private func fits(_ rows: [HelloDrop.Listed]) -> Bool {
        CGFloat(rows.count) * Self.rowHeight <= Self.listMax - Self.height - Self.listBottom
    }

    private func chevron(_ name: String) -> some View {
        Image(systemName: name)
            .font(.glyph(Self.chevronSize, weight: .semibold))
            .opacity(0.45)
            .accessibilityHidden(true)
    }

    /// A count's Events, soonest first: photo, title, when · where. It stops at `listMax` and scrolls inside.
    private func list(_ rows: [HelloDrop.Listed]) -> some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(rows) { row in
                    Button {
                        open(.event(row.item))
                        dismiss()
                    } label: {
                        HelloListRow(row: row)
                    }
                    // Round inside the pill's own corners, on its light glass, or white on a dark team's tint.
                    .buttonStyle(.press(.softRow(white: words == .white, corner: Radius.helloList - Self.listInset, reach: .zero)))
                    .environment(\.colorScheme, .light)
                    .accessibilityLabel("\(row.item.title), \(row.line)")
                }
            }
            .padding(.horizontal, Self.listInset)
        }
        .frame(height: min(CGFloat(rows.count) * Self.rowHeight, Self.listMax - Self.height - Self.listBottom))
        .scrollBounceBehavior(.basedOnSize)
        .scrollEdgeEffectStyle(.soft, for: .bottom)
        .padding(.bottom, Self.listBottom)
    }

    /// The pill's glass on a white layer, so it can't flip dark over a dark photo (the tab bar's
    /// rule); thicker open, so six lines of small words stay easy to read. A win tints it.
    private var glass: some View {
        // A win's layer is its team's colour, so white words keep their contrast on the tinted glass.
        shape
            .fill(said?.tint.map { Color(hex: $0).opacity(Self.tintUnderlay) }
                  ?? Hue.surface.onLightCanvas.opacity(expanded ? Self.openUnderlay : Self.underlay))
            .glassEffect(said?.tint.map { Glass.regular.tint(Color(hex: $0)) } ?? .regular, in: shape)
    }

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: expanded ? Radius.helloList : Self.height / 2, style: .continuous)
    }

    /// Ink on the glass; white on a dark team's tint.
    private var words: Color {
        said?.tint.map { HelloDrop.light($0) } == false ? .white : Hue.ink.onLightCanvas
    }

    /// The count's Events, when the line on the pill is one.
    private var rows: [HelloDrop.Listed]? {
        if case .events(let rows)? = said?.target { rows } else { nil }
    }

    /// A count opens down into its Events, or closes when open; any other line opens what it names.
    private func tapped() {
        guard step == .message, let said else { return }
        if rows != nil {
            if expanded { dismiss(); return }
            // Open, it stays until a tap outside or a swipe up.
            run?.cancel()
            withAnimation(reduceMotion ? Motion.smooth : Motion.sheet) { expanded = true }
            return
        }
        open(said.target)
        dismiss()
    }

    private var drag: some Gesture {
        // In the screen's points: the pill moves with the finger, so its own would shift under it, and the pill jumped
        // back down on every other step of a push up.
        DragGesture(minimumDistance: 4, coordinateSpace: .global)
            .onChanged { value in
                // Up follows the finger; down only stretches a little, then stops.
                let y = value.translation.height
                dragY = y < 0 ? y : y / 6
                // Held on the message, it stays; held on the hello, the message still comes.
                if step == .message { run?.cancel() }
            }
            .onEnded { value in
                // Let go still raised and heading up: away. Brought back down: it stays.
                if value.translation.height < -12, value.predictedEndTranslation.height < -30 {
                    dismiss()
                } else {
                    withAnimation(Motion.card) { dragY = 0 }
                    if step == .message, !expanded { run = Task { await finish(after: Self.stay) } }
                }
            }
    }
}

/// One Event in the open pill: its photo (a logo whole on white), title, and when · where (hello-drop 10).
private struct HelloListRow: View {
    let row: HelloDrop.Listed

    var body: some View {
        HStack(spacing: HelloDropView.rowGap) {
            HelloRowPicture(row: row, size: HelloDropView.rowPhoto, logoSide: HelloDropView.rowLogo)
            .frame(width: HelloDropView.rowPhoto, height: HelloDropView.rowPhoto)
            .clipShape(RoundedRectangle(cornerRadius: Radius.helloRowPhoto, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(row.item.title)
                    .font(.sansSemibold(15))
                    .lineLimit(1)
                Text(row.line)
                    .font(.sans(13))
                    .opacity(0.55)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, HelloDropView.rowSide)
        .frame(height: HelloDropView.rowHeight)
        .contentShape(Rectangle())
    }
}

/// An Event's picture in the pill: its photo filling the frame, or its logo whole on white, or with neither its
/// initials circle.
private struct HelloRowPicture: View {
    let row: HelloDrop.Listed
    let size: CGFloat
    let logoSide: CGFloat

    var body: some View {
        if let url = row.picture {
            if row.logo {
                Hue.surface.onLightCanvas
                    .overlay { LogoDisc(logo: url, name: row.name, size: size, logoSide: logoSide, fits: true, disc: false) }
            } else {
                Hue.fill
                    .overlay { FeedCardURLPhoto(url: url, loadingFill: Hue.fill) }
            }
        } else {
            InitialsCircle(name: row.name, size: size)
        }
    }
}

extension HelloDropView {

    /// The day's first open says the hello once, as the day's first pill; false when this open
    /// isn't it (a later open, or the last pill under an hour ago).
    @discardableResult
    private func start() -> Bool {
        // The pill's yes last: it marks the day said.
        guard HelloDrop.allowed, launch.finished, !held, HelloDrop.debugFinal == nil,
              !HelloDrop.later, step == .hidden, run == nil, let morning = pill.morning() else { return false }
        hello = morning.hello
        run = Task {
            // DEBUG `-hello-drop` waits 8 s, so a recording that starts after launch (eyes.py
            // settles 6 s) sees it drop.
            if HelloDrop.forced { try? await Task.sleep(for: .seconds(8)) }
            withAnimation(reduceMotion ? Motion.smooth : Motion.sheet) { step = .hello }
            AccessibilityNotification.Announcement(morning.hello).post()
            // The very first open: "Welcome to Block Party" with confetti (hello-drop 02).
            if morning.first {
                if !reduceMotion { confetti += 1 }
                Haptics.success()
            }
            try? await Task.sleep(for: Self.holdHello)
            let next = await pill.afterHello()
            // A swipe during the hello: its dismiss is already sending the pill up.
            guard !Task.isCancelled else { return }
            guard let next else { dismiss(); return }
            await show(next, fromHello: true)
        }
        return true
    }

    /// A later open: something new waiting drops, then the reads look for more.
    private func later() async {
        guard HelloDrop.allowed else { return }
        dropNext()
        await pill.readLater()
    }

    /// Whatever the pill says next, once it may come down. Not from the background: leaving
    /// un-tells an item, and dropping it then would mark it told, unseen.
    private func dropNext() {
        guard HelloDrop.allowed, launch.finished, !held, HelloDrop.debugFinal == nil,
              scenePhase != .background, step == .hidden, run == nil, let next = pill.drop() else { return }
        run = Task { await show(next, fromHello: false) }
    }

    /// One answer on the pill, from the hello or straight down: its line, a win with its team's confetti.
    private func show(_ next: HelloPill.Say, fromHello: Bool) async {
        // Its picture in memory first, 0.5 s at most, so it comes down drawn (added-pill 05); sent away meanwhile,
        // it stays away, and its item stays new (added-pill review). Down, it's told.
        await pill.waitForPicture(next)
        guard !Task.isCancelled else { return }
        pill.shown()
        let comeIn = reduceMotion ? Motion.smooth : fromHello ? Motion.bentoExpand : Motion.sheet
        switch next {
        case .line(let message):
            said = message
            withAnimation(comeIn) { step = .message }
            AccessibilityNotification.Announcement(message.text).post()
            // Your post's line holds, then the same pill turns into the offer, and stays its 4 s (backlog 72).
            if message.send != nil {
                try? await Task.sleep(for: Self.holdHello)
                guard !Task.isCancelled else { return }
                withAnimation(reduceMotion ? Motion.smooth : Motion.bentoExpand) { offering = true }
                AccessibilityNotification.Announcement(NewPostCopy.ask).post()
            }
            if let colors = message.confetti {
                try? await Task.sleep(for: .seconds(0.3))
                confettiColors = colors
                if !reduceMotion { confetti += 1 }
                Haptics.success()
            }
        }
        await finish(after: Self.stay)
    }

    private func finish(after wait: Duration) async {
        try? await Task.sleep(for: wait)
        guard !Task.isCancelled else { return }
        dismiss()
    }

    /// Back up the way it came, from wherever the finger left it.
    private func dismiss() {
        run?.cancel()
        withAnimation(reduceMotion ? Motion.smooth : Motion.sheet) {
            step = .hidden
        } completion: {
            dragY = 0
            expanded = false
            said = nil
            offering = false
            run = nil
            pill.gone()
            confettiColors = []
            // One found while this pill was up comes next, when it may.
            dropNext()
        }
    }
}
