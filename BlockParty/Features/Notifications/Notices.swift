//
//  Notices.swift
//  Block Party — what the bell beside your name holds (BP app docs/plans/school-activities, ticket 04):
//  an Event you follow (an activity starred, or its whole school) or are Going to that was
//  canceled, or moved more than 15 minutes or to another place, and one you hearted that was
//  canceled (BP app inside-cards 16; a heart never hears of a move) (`get_my_changes`). Nothing pops
//  up (Jesse, 2026-10-26: "dont pop up on screen unless pressed just move to notifications"): the
//  bell gets a dot, as the Friends tab does for a request, and its page lists them. The free Apple team can't send a
//  push; that is ticket 06. Grew out of ticket 12's alert for a called-off Event (watch-every-place).
//

import SwiftUI

/// One change on the page.
nonisolated struct Notice: Identifiable, Hashable {
    /// The Event as it stands now.
    let event: UpcomingEvent
    let changedAt: Date
    /// Where it stood before it moved; nil when it was canceled.
    let movedFrom: Was?
    /// What you follow that it is of ("Kennedy Volleyball"), and that school's logo; nil when
    /// you're only Going.
    let followed: String?
    let followedLogo: URL?

    nonisolated struct Was: Decodable, Hashable {
        let eventDate: String?
        let startTime: String?
        let location: String?
    }

    /// A cancel is keyed by its Event, as ticket 12 told it, so an Event already told there is
    /// seen; a move by its Event and when, so a second move is news again.
    var id: String { movedFrom == nil ? event.id : "\(event.id)@\(Int(changedAt.timeIntervalSince1970))" }

    var cancelled: Bool { movedFrom == nil }

    /// In bold at the front: what you follow, else the Event's own name.
    var name: String { followed ?? event.title }

    /// After the name: "Tonight's game vs Sartell moved to 7 PM." for what you follow (Jesse's
    /// words, 2026-10-26), "moved to Sat, Oct 31 · 7 PM." or "is canceled." after an Event's name.
    @MainActor func words(now: Date) -> String {
        let what = cancelled ? "is canceled." : "moved to \(movedTo(now: now))."
        guard followed != nil else { return what }
        return "\(subject(now: now)) \(what)"
    }

    /// "Tonight's game vs Sartell", "Thursday's Fall Concert", "The Nov 7 game vs Tech": the day it
    /// stood on before it moved.
    @MainActor private func subject(now: Date) -> String {
        let card = FeedCardItem(event)
        let thing: String
        if let other = event.game?.sides(followed: followed)?.other {
            thing = "game vs \(other.short)"
        } else {
            thing = card.title
        }
        guard let when = EventWhen(date: movedFrom?.eventDate ?? event.eventDate,
                                   time: movedFrom?.startTime ?? event.startTime, endAt: nil) else { return thing }
        if let word = when.dayWord(now) { return "\(word)'s \(thing)" }
        if (0..<7).contains(Town.days(from: now, to: when.start)) {
            return "\(Town.format(when.start, "EEEE"))'s \(thing)"
        }
        return "The \(Town.format(when.start, "MMMd")) \(thing)"
    }

    /// What it moved to: its new time alone on the same day, its new day and time, its new place,
    /// or both ("7 PM at Sartell High School").
    @MainActor private func movedTo(now: Date) -> String {
        let was = movedFrom
        let newDay = was?.eventDate != event.eventDate
        let oldMinutes = EventWhen.minutes(was?.startTime), newMinutes = EventWhen.minutes(event.startTime)
        let newTime = oldMinutes != nil && newMinutes != nil && oldMinutes != newMinutes
        let place = Self.nonempty(event.location)
        let newPlace = place != nil && Self.nonempty(was?.location) != nil && place != Self.nonempty(was?.location)
        var when: String?
        if newDay {
            when = FeedWhenLine(eventDate: event.eventDate, startTime: event.startTime, now: now)?.text
        } else if newTime, let newMinutes {
            when = Town.clock(minutes: newMinutes)
        }
        switch (when, newPlace ? place : nil) {
        case let (when?, place?): return "\(when) at \(place)"
        case let (when?, nil): return when
        case let (nil, place?): return place
        case (nil, nil): return FeedWhenLine(eventDate: event.eventDate, startTime: event.startTime, now: now)?.text ?? ""
        }
    }

    /// The round picture: the school's logo, else the Event's own picture.
    @MainActor var picture: URL? {
        if let followedLogo { return followedLogo }
        switch FeedCardItem(event).image {
        case .eventPhoto(let url), .placePhoto(let url, _, _, _): return url
        case .placeLogo(let picture): return picture.url
        case .fallback: return nil
        }
    }

    private static func nonempty(_ value: String?) -> String? {
        let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? nil : trimmed
    }
}

/// A post that names you with `@` or tags you (BP app town-feed 60): "**Marlene Ostendorf** mentioned you in a post."
/// Or comments (backlog 38): "**Ana** and **3 others** commented on your post.", "**Ana** replied to you.", one row per
/// post per kind, its newest comment's time moving it to the top. It opens the post, a comment row with its sheet up.
/// Read from the server on every visit, so a post deleted since is gone from the bell too. An @ of you in a comment on a
/// News is "replied to you." too, and opens that News with its comments up (BP app news 03).
nonisolated struct NamedNotice: Identifiable, Hashable {
    enum How: Hashable { case mentioned, tagged, commented, replied }

    /// The post it is on; nil on a News's comment row (`news`).
    let post: TownPost?
    var news: TownNews? = nil
    var how: How = .mentioned
    /// A comment row's newest writer; the poster on the others.
    var who: TownPost.Person? = nil
    var whoPhoto: URL? = nil
    /// Others who wrote besides `who`.
    var others = 0
    /// A comment row's newest comment.
    var at: Date? = nil

    /// A comment row is a new one with each new comment, so it lights the dot again.
    var id: String {
        switch how {
        case .mentioned, .tagged: "named:\(itemID)"
        case .commented, .replied: "\(how):\(itemID):\(Int(when.timeIntervalSince1970))"
        }
    }

    private var itemID: String { post?.id ?? news?.id ?? "" }
    var name: String { who?.name ?? post?.poster.name ?? "" }
    var photo: URL? { who == nil ? post?.posterPhoto : whoPhoto }
    var when: Date { at ?? post?.posted ?? news?.published ?? .distantPast }
    /// The row's thumbnail: the post's photo, or the News's.
    var thumbnail: URL? { post?.photo ?? news?.photo }
    var opensComments: Bool { how == .commented || how == .replied }

    /// "2 others" after "and", in semibold as the name; nil for one writer.
    var othersLabel: String? { others == 0 ? nil : others == 1 ? "1 other" : "\(others) others" }

    /// Instagram's words.
    var words: String {
        switch how {
        case .mentioned: "mentioned you in a post."
        case .tagged: "tagged you in a post."
        case .commented: "commented on your post."
        case .replied: "replied to you."
        }
    }
}

/// One row on the bell's page: an Event that changed, a post that names you, or something the hello pill said
/// (hello-drop 05).
enum BellRow: Identifiable {
    case change(Notice)
    case named(NamedNotice)
    case item(HelloItem)

    var id: String {
        switch self {
        case .change(let notice): "change:\(notice.id)"
        case .named(let named): named.id
        case .item(let item): item.id
        }
    }

    var at: Date {
        switch self {
        case .change(let notice): notice.changedAt
        case .named(let named): named.when
        case .item(let item): item.at
        }
    }

    /// All of them, newest first.
    static func merged(_ changes: [Notice], _ items: [HelloItem], named: [NamedNotice] = []) -> [BellRow] {
        (changes.map(BellRow.change) + named.map(BellRow.named) + items.map(BellRow.item)).sorted { $0.at > $1.at }
    }
}

@Observable
final class Notices {
    /// What the page lists, newest change first; nil until the first read answers.
    private(set) var list: [Notice]?
    /// The posts that name or tag you, newest first (town-feed 60); empty until their read answers.
    private(set) var named: [NamedNotice] = []
    /// The last read failed with nothing read before it: the page says so.
    private(set) var failed = false
    /// Seen by this account on this phone, by `Notice.id`: a second account on the phone has its own (backlog 20).
    private var seen: Set<String> = []
    /// Whose `seen` holds (nil for no account), once `seenRead`.
    private var seenBy: String?
    private var seenRead = false

    private let read: () async throws -> [Notice]
    private let readNamed: () async throws -> [NamedNotice]
    private let keep: UserDefaults
    /// The account on the phone now, nil for none.
    private let account: () -> String?
    /// Seen on this phone before each account kept its own, ticket 12's told Events among them: the first account
    /// to look takes it. With no account, the one place seen is kept.
    static let seenKey = "bp.cancelled.told"

    static func seenKey(_ account: String?) -> String { account.map { "\(seenKey).\($0)" } ?? seenKey }

    init(read: @escaping () async throws -> [Notice], named: @escaping () async throws -> [NamedNotice] = { [] },
         keep: UserDefaults = .standard, account: @escaping () -> String? = { nil }) {
        self.read = read
        self.readNamed = named
        self.keep = keep
        self.account = account
        readSeen()
    }

    /// This account's seen, read when the account isn't the one `seen` holds.
    private func readSeen() {
        let id = account()
        guard !seenRead || seenBy != id else { return }
        seenRead = true
        seenBy = id
        if let own = keep.stringArray(forKey: Self.seenKey(id)) {
            seen = Set(own)
            return
        }
        seen = Set(keep.stringArray(forKey: Self.seenKey) ?? [])
        if id != nil, !seen.isEmpty {
            keep.set(Array(seen).sorted(), forKey: Self.seenKey(id))
            keep.removeObject(forKey: Self.seenKey)
        }
    }

    /// Your changes from `get_my_changes` through `supabase`, the session's one client
    /// (`AppSession`), or under DEBUG `-notice-samples` the samples.
    convenience init(supabase: Supabase, keep: UserDefaults = .standard) {
        #if DEBUG
        if LaunchFlags.has(.noticeSamples) {
            self.init(read: { Notices.samples(now: Date()) }, named: { Notices.namedSamples(now: Date()) },
                      keep: UserDefaults(suiteName: "NoticeSamples") ?? .standard)
            return
        }
        #endif
        self.init(read: { try await CommunityAPI(supabase).getMyChanges() },
                  named: { try await CommunityAPI(supabase).getMyPostNotices() }, keep: keep,
                  account: { supabase.auth.userId })
    }

    /// The bell's dot: something on the page you haven't opened it to.
    var dot: Bool {
        (list?.contains { !seen.contains($0.id) } ?? false) || named.contains { !seen.contains($0.id) }
    }

    /// The quiet dot on the bell and on your picture at the top: a canceled or moved Event you follow or are Going to
    /// (school-activities 04), or something the hello pill hasn't said yet (hello-drop 05). Gone once the page opens.
    var somethingNew: Bool { dot || HelloInbox.shared.unseen(now: Date()) }

    /// The newest thing the dot is on for, for Search's top (BP app backlog 148): a change or a post you haven't opened
    /// the page to, or one of `items` (the bell's, `HelloInbox.recent`) the hello pill hasn't said.
    func newest(_ items: [HelloItem]) -> BellRow? {
        BellRow.merged((list ?? []).filter { !seen.contains($0.id) }, items.filter { !$0.told },
                       named: named.filter { !seen.contains($0.id) }).first
    }

    /// Reads again, changes and names together. A failed read keeps what it had and waits for the next.
    func refresh(now: Date = Date()) async {
        readSeen()
        async let changes = try? read()
        async let names = try? readNamed()
        let (fresh, freshNames) = await (changes, names)
        // The bell says people commented: the post's pill says so too (BP app break-it 29).
        CommentThread.read(posts: (freshNames ?? []).compactMap(\.post))
        CommentThread.read(news: (freshNames ?? []).compactMap(\.news))
        // Animated, so the bell's dot grows in rather than pops.
        withAnimation(.snappy) {
            if let freshNames { named = freshNames }
            if let fresh { list = Self.showing(fresh, now: now) }
        }
        failed = fresh == nil && list == nil
    }

    /// The page drew them: the dot goes. Not when their account has just left the phone with the page up: what it saw
    /// is nobody else's.
    func opened() {
        guard seenBy == account(), list != nil || !named.isEmpty else { return }
        seen.formUnion((list ?? []).map(\.id) + named.map(\.id))
        keep.set(Array(seen).sorted(), forKey: Self.seenKey(account()))
    }

    /// Signed out or another account: nothing until its own read.
    func reset() {
        list = nil
        named = []
        failed = false
        readSeen()
    }

    /// The ones not over by `now`, in the read's order.
    static func showing(_ notices: [Notice], now: Date) -> [Notice] {
        notices.filter { YouCalendar.event(from: $0.event).map { $0.ends > now } ?? true }
    }

    /// Instagram's sections: Today, Yesterday, Last 7 days, then Earlier (an Event you're Going
    /// to, canceled weeks ago), by when it changed or was found.
    static func sections(_ rows: [BellRow], now: Date) -> [(title: String, rows: [BellRow])] {
        let titles = ["Today", "Yesterday", "Last 7 days", "Earlier"]
        let grouped = Dictionary(grouping: rows) { row -> Int in
            switch Town.days(from: row.at, to: now) {
            case ...0: 0
            case 1: 1
            case 2..<7: 2
            default: 3
            }
        }
        return grouped.keys.sorted().map { (titles[$0], grouped[$0] ?? []) }
    }

    #if DEBUG
    /// INVENTED: Marlene's sample post naming you with `@`, 5 minutes old (town-feed 60's mock).
    static func namedSamples(now: Date) -> [NamedNotice] {
        guard case .post(let post)? = TownFixtures.postSamples(now: now, posted: 5 * 60).first?.item else { return [] }
        return [NamedNotice(post: post)]
    }

    /// INVENTED: the mock's changes (BP app references/moved-alert), with Kennedy's and Apollo's real
    /// logos from Block Party's Storage and a bundled photo. Every game, time and word is made up.
    static func samples(now: Date) -> [Notice] {
        let day = Town.gregorian.startOfDay(for: now)
        func date(_ days: Int) -> String {
            Town.day(Town.gregorian.date(byAdding: .day, value: days, to: day) ?? day)
        }
        let logos = "https://lxdgwhvqjqmqliobwjpi.supabase.co/storage/v1/object/public/places/st-joseph/"
        let kennedy = URL(string: logos + "kennedy-community-school/logo-134f1f56.webp")
        let apollo = URL(string: logos + "apollo-high-school/logo-c0d84cbf01.webp")
        func game(_ sport: String, _ teams: [String]) -> Game? {
            let list = teams.map { #"{"name":"\#($0)","short":"\#($0)"}"# }.joined(separator: ",")
            return try? JSONDecoder().decode(Game.self, from: Data(#"{"sport":"\#(sport)","teams":[\#(list)]}"#.utf8))
        }
        func event(_ id: String, _ title: String, _ days: Int, _ time: String, _ place: String,
                   game: Game? = nil, photo: String? = nil) -> UpcomingEvent {
            var event = UpcomingEvent(id: id, title: title, eventDate: date(days), startTime: time, location: place,
                                      goingCount: 0, createdAt: "")
            event.game = game
            event.imageUrl = photo.flatMap { Bundle.main.url(forResource: $0, withExtension: "jpg")?.absoluteString }
            return event
        }
        let hour: TimeInterval = 3600
        return [
            Notice(event: event("n1", "Kennedy Volleyball vs Sartell", 0, "7 PM", "Kennedy Community School",
                                game: game("Volleyball", ["Kennedy", "Sartell"])),
                   changedAt: now - 2 * hour,
                   movedFrom: .init(eventDate: date(0), startTime: "6 PM", location: "Kennedy Community School"),
                   followed: "Kennedy Volleyball", followedLogo: kennedy),
            Notice(event: event("n2", "Fall Concert", 1, "7 PM", "Apollo High School"),
                   changedAt: now - 5 * hour, movedFrom: nil, followed: "Apollo Choir", followedLogo: apollo),
            Notice(event: event("n3", "Music in Millstream Park", 5, "7 PM", "Millstream Park",
                                photo: "millstream-arts-festival"),
                   changedAt: now - 26 * hour,
                   movedFrom: .init(eventDate: date(4), startTime: "6 PM", location: "Millstream Park"),
                   followed: nil, followedLogo: nil),
            Notice(event: event("n4", "Kennedy Volleyball vs Sartell", 3, "7 PM", "Sartell High School",
                                game: game("Volleyball", ["Kennedy", "Sartell"])),
                   changedAt: now - 96 * hour,
                   movedFrom: .init(eventDate: date(3), startTime: "7 PM", location: "Kennedy Community School"),
                   followed: "Kennedy Volleyball", followedLogo: kennedy),
        ]
    }
    #endif
}
