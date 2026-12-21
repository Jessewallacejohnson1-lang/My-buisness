//
//  AttendedLines.swift
//  Block Party — the week's first Event you went to (BP app backlog 83, `references/weekly-attended-line/`): once it's
//  over, the hello pill says one fun line about its kind ("Hope the band played your song!") with its photo at the
//  left, at most once a week, Monday to Sunday. Never a count, never "in a row", never a row on the bell (Jesse,
//  2026-12-21: "yes to all"). The kind is the crowd pill's (`CrowdLines.deck`); each kind's lines are a shuffled deck,
//  every line used before one comes back and never the same line twice in a row (`PostLines.draw`).
//

import Foundation

extension HelloItem {
    /// The week's first Event you went to, as the pill says it.
    struct Attended: Codable, Hashable {
        /// The Town day its week starts, a Monday ("2026-12-21"): one item a week.
        let week: String
        let eventId: String
        let title: String
        /// Its photo (its place's when it has none of its own), else who puts it on.
        let picture: URL?
        /// `picture` is a photo, round and filled; else a logo on white.
        let photo: Bool
        /// The pill's words, drawn from its kind's deck once, when it was found.
        let line: String
        /// When and where, so a tap opens its page: it is over, so the Town feed no longer has its card.
        let eventDate: String?
        let startTime: String?
        let location: String?

        init(_ event: DailyEvent, week: String, line: String) {
            self.week = week
            eventId = event.item.id
            title = event.item.title
            if let own = event.photo {
                picture = own
                photo = true
            } else {
                let found = HelloItem.Added.picture(event.item)
                picture = found?.url
                photo = found?.photo ?? false
            }
            self.line = line
            eventDate = event.item.eventDate
            startTime = event.item.startTime
            location = event.item.location
        }

        /// Its Event page's card, made from what was kept.
        var card: FeedCardItem {
            // You were Going; its count and faces come with its own card, read as the pill shows it (`freshen`).
            FeedCardItem(UpcomingEvent(id: eventId, title: title, eventDate: eventDate ?? "", startTime: startTime,
                                       location: location, goingCount: 1, createdAt: "",
                                       imageUrl: photo ? picture?.absoluteString : nil, rsvpd: true))
        }
    }
}

enum AttendedLines {
    /// Lines by the crowd pill's kinds; a record's deck isn't a kind of Event and takes the plain lines.
    static func lines(_ deck: CrowdLines.Deck) -> [String] {
        switch deck {
        case .music: ["Hope the band played your song!", "Still humming it?", "Hope a song got stuck in your head!",
                      "Hope the music was good and loud!"]
        case .game: ["Hope your team won!", "Hope you cheered loud!", "Hope it came down to the wire!",
                     "Hope you had a good seat!"]
        case .food: ["Hope you saved room for dessert!", "Hope you went back for seconds!", "Hope you left full!",
                     "Hope it was tasty!"]
        case .market: ["Find any treasures?", "Hope you found something good!", "Hope your bag came home full!"]
        case .church: ["Hope it was a peaceful one", "Glad you were there", "Hope it lifted you up"]
        case .trivia: ["Hope you knew the last answer!", "Did your team take it?", "Hope you got the hard ones!"]
        case .kids: ["Hope the kids had a blast!", "Hope the little ones loved it!", "Hope everyone came home tired!"]
        case .fundraiser: ["Thanks for showing up for a good cause", "Good on you for going!",
                           "Every bit helps. Thanks for going!"]
        case .learn: ["Hope you learned something new!", "Hope it got you thinking!", "Learn anything good?"]
        case .festival: ["Hope you had a blast!", "Hope you caught the best of it!", "What a day out!"]
        case .race: ["Hope you had a good run!", "Hope you finished strong!", "Rest those legs!"]
        case .plain, .town, .place: ["Hope you had a good time!", "Glad you went!", "Hope it was a fun one!",
                                     "Hope it was worth the trip!"]
        }
    }

    /// An Event's kind: a game is a game, else its kind and title as the crowd pill reads them, else plain. A game or a
    /// race only from its kind, never from a title: "Meet Santa" is no game, "Fun Run Sign-up" no race (review).
    static func deck(_ item: FeedCardItem) -> CrowdLines.Deck {
        if item.game != nil { return .game }
        let deck = CrowdLines.deck(what: item.what, title: item.title) ?? .plain
        guard deck == .game || deck == .race else { return deck }
        return CrowdLines.deck(what: item.what, title: "") == deck ? deck : .plain
    }

    static let lastKey = "attendedLines.last"
    static func deckKey(_ deck: CrowdLines.Deck) -> String { "attendedLines.deck.\(deck.rawValue)" }

    /// The next line of its kind's deck, never the last one said.
    static func pick(_ deck: CrowdLines.Deck, phone: UserDefaults) -> String {
        let all = lines(deck)
        let line = PostLines.draw(count: all.count, key: deckKey(deck), phone: phone,
                                  avoid: phone.string(forKey: lastKey), fill: { all[$0] }) ?? all[0]
        phone.set(line, forKey: lastKey)
        return line
    }

    /// Town midnight on the Monday of `now`'s week.
    static func monday(of now: Date) -> Date {
        var calendar = Town.gregorian
        calendar.firstWeekday = 2
        return calendar.dateInterval(of: .weekOfYear, for: now)?.start ?? calendar.startOfDay(for: now)
    }

    /// The week starting `week` (a Monday)'s first Event you went to: Going, not called off, and over by `now`, the one
    /// over first.
    static func first(_ going: [DailyEvent], week: Date, now: Date) -> DailyEvent? {
        let next = Town.gregorian.date(byAdding: .day, value: 7, to: week) ?? week
        let first = going.filter { !$0.item.cancelled && $0.group == nil && $0.starts >= week && $0.starts < next
            && $0.ends <= now }.min { $0.ends < $1.ends }
        // Last week's only the day after it was over: an Event days old isn't fun news.
        guard let first, next > now || now.timeIntervalSince(first.ends) < 86_400 else { return nil }
        return first
    }

    /// The weeks whose first Event may still be said, oldest first: last week's and this week's, less those said.
    static func open(now: Date, said: [String]) -> [Date] {
        let this = monday(of: now)
        let last = Town.gregorian.date(byAdding: .day, value: -7, to: this) ?? this
        return [last, this].filter { !said.contains(Town.day($0)) }
    }

    /// The weeks said on this phone, the last few: an item leaves the pill's memory after 7 days, the week's word
    /// stays. The phone's, not the account's, as the pill's other memories are.
    static let saidKey = "attendedLines.said"
    static func said(_ week: String, phone: UserDefaults) {
        phone.set(Array(((phone.stringArray(forKey: saidKey) ?? []) + [week]).suffix(4)), forKey: saidKey)
    }
}
