//
//  TownFeedCache.swift
//  Block Party — the Town feed's offline copy.
//
//  The last list `get_town_feed` sent, kept on disk so a relaunch shows it at once,
//  even with no signal (BP app docs/plans/town-feed, ticket 11). Raw bytes,
//  read back through the same decoding as a live read:
//  a copy from before the function's columns changed just misses, never blocks.
//
//  The Event of the day's picks that top the feed are kept beside it, so the poster lands with
//  the list rather than pushing it down a moment later (BP app event-card 03). So are your Going and which
//  Events Fit you, for the sections under it (backlog 138).
//
//  It holds the person's Going, so signing out clears it.
//  One file rather than one per account: the first read can run before the session
//  is restored, and would look for the wrong account's file.
//
//  Application Support, not Caches: the system may evict Caches under pressure.
//

import Foundation

nonisolated enum TownFeedCache {
    /// The feed's list, the Event of the day's picks (`get_event_of_the_day`), your Going (`get_my_going`), the ids of
    /// the Events that Fit you (`EventCalendarModel`), where you left off (`LeftOff`), or where to centre each photo
    /// (`FeedCardImageLoader`).
    enum Kind: String, CaseIterable {
        case feed = "town-feed.json"
        case eventOfTheDay = "event-of-the-day.json"
        case going = "going.json"
        case fits = "fits.json"
        case leftOff = "left-off.json"
        case photoFocus = "photo-focus.json"
    }

    private static func file(_ kind: Kind) -> URL? {
        try? FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                     appropriateFor: nil, create: true)
            .appendingPathComponent(kind.rawValue)
    }

    /// The last list saved, or nil when there is none.
    static func load(_ kind: Kind = .feed) -> Data? {
        file(kind).flatMap { try? Data(contentsOf: $0) }
    }

    static func save(_ raw: Data, _ kind: Kind = .feed) {
        guard let file = file(kind) else { return }
        do {
            try raw.write(to: file, options: .atomic)
        } catch {
            // A failed write costs the offline copy, nothing else.
            Log.network("town feed cache write failed: \(error.localizedDescription)")
        }
    }

    static func remove(_ kind: Kind) {
        guard let file = file(kind) else { return }
        try? FileManager.default.removeItem(at: file)
    }

    static func clear() {
        for kind in Kind.allCases { remove(kind) }
        UserDefaults.standard.removeObject(forKey: postersKey)
    }

    private static let postersKey = "town.postersShown"

    /// Today's Events of the day that have had their one showing as the poster (BP app town-feed 41).
    static func postersShown(today: String = Town.day(Date())) -> [String] {
        let kept = UserDefaults.standard.stringArray(forKey: postersKey) ?? []
        return kept.first == today ? Array(kept.dropFirst()) : []
    }

    static func save(postersShown ids: [String], today: String = Town.day(Date())) {
        UserDefaults.standard.set([today] + ids, forKey: postersKey)
    }
}
