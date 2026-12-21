//
//  SchoolEvents.swift
//  Block Party — a school's page as a feed of its Events (BP app school-feed 02; Jesse, 2026-12-16: "a page for
//  schools that is like a Town feed", 2026-12-17: "dont do big crads for games unless there special games or there
//  happening today"): what `school_feed` sends, the chips it gives and the words each card says. Mock 4:
//  `references/school-feed/mock-4.png`, https://claude.ai/artifact/AYSGZKg29cpPrMc6krACCE.
//

import SwiftUI

/// A school's Events as Town cards (`school_feed`): coming soonest first, yesterday's finals on top, then the 30 days
/// before today newest first, each with the activity it is for. The server's order; the app never re-sorts it.
/// Every row comes at once, but only the first ones with their card (BP app school-feed 06): the rest are read as
/// they come on screen (`TeamPageModel.fill`).
nonisolated struct SchoolFeed {
    struct Card: Identifiable {
        let id: String
        /// Its activity's id (`team_activities.id`), the chips' key.
        let activity: String?
        /// Its day ("2026-11-12"), known before its card is read.
        let day: String
        /// Its Town card; nil until read.
        var event: UpcomingEvent?

        init(id: String, activity: String?, day: String, event: UpcomingEvent? = nil) {
            self.id = id
            self.activity = activity
            self.day = day
            self.event = event
        }

        init(event: UpcomingEvent, activity: String?) {
            self.init(id: event.id, activity: activity, day: event.eventDate, event: event)
        }
    }

    var coming: [Card]
    var past: [Card]

    /// The cards it holds.
    var events: [UpcomingEvent] { (coming + past).compactMap(\.event) }

    /// Puts each card in its row where the row has none yet. A row in `asked` whose card didn't come is left out, as a
    /// card the app can't read always was.
    mutating func fill(_ events: [UpcomingEvent], asked: Set<String> = []) {
        let byID = Dictionary(events.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        func fill(_ rows: [Card]) -> [Card] {
            rows.compactMap { row in
                guard row.event == nil else { return row }
                var row = row
                row.event = byID[row.id]
                return row.event == nil && asked.contains(row.id) ? nil : row
            }
        }
        coming = fill(coming)
        past = fill(past)
    }
}

nonisolated enum SchoolEvents {
    /// What the page says when its read failed (offline), and what to do about it.
    static let tryAgain = "Couldn't load right now. Pull down to try again."

    /// A title as the card says it: the middle-school tag dropped, as the mock does, since a school's own page
    /// says its level. Every other level's tag stays.
    static func title(_ title: String) -> String {
        title.hasSuffix(" · MS") ? String(title.dropLast(5)) : title
    }

    /// One chip per activity with an Event from today on, soonest next Event first (the feed's order).
    static func chips(_ coming: [SchoolFeed.Card], now: Date) -> [String] {
        var seen = Set<String>()
        return coming.compactMap { card in
            guard let activity = card.activity, !before(card, now: now), seen.insert(activity).inserted else { return nil }
            return activity
        }
    }

    /// The More chip's key: picked, it lists the activities with nothing coming (school-feed 03).
    static let moreID = "more"
    /// The chip row's end, which a picked More scrolls into view.
    static let moreEnd = "more-end"

    /// The activities with no chip (nothing coming), in the school's order: what More lists.
    static func more(_ all: [String], chips: [String]) -> [String] {
        all.filter { !chips.contains($0) }
    }

    /// Before today: yesterday's final, which `school_feed` puts on top.
    static func before(_ card: SchoolFeed.Card, now: Date) -> Bool {
        Town.midnight(card.day).map { Town.days(from: now, to: $0) < 0 } ?? false
    }

    /// A game gets the big photo card today, and yesterday's final on top in its Final state; every other card is
    /// small (Jesse, 2026-12-17). A Big game joins them once the app knows which games are Big.
    static func big(_ card: SchoolFeed.Card, now: Date) -> Bool {
        guard let game = card.event?.game, let day = Town.midnight(card.day) else { return false }
        switch Town.days(from: now, to: day) {
        case 0: return true
        case -1: return game.final != nil
        default: return false
        }
    }

    /// An activity as its chip and title row say it: "Boys Basketball 6-8" is "Boys Basketball", "PTO (Kennedy
    /// Community School Parent Teacher Organization)" is "PTO", "Boys/Girls Nordic Skiing" is "Nordic Skiing".
    static func name(_ activity: String) -> String {
        let name = activity
            .replacingOccurrences(of: #"\s*\(.*\)"#, with: "", options: .regularExpression)
            .replacingOccurrences(of: #"\s+(Grade\s+)?\d+(-\d+)?$"#, with: "", options: .regularExpression)
            .replacingOccurrences(of: #"^Boys/Girls\s+"#, with: "", options: .regularExpression)
            .trimmingCharacters(in: .whitespaces)
        // The league's "Hockey - Girls" as a person says it: "Girls Hockey".
        return name.isEmpty ? activity : TeamSeasonWords.sportName(name)
    }

    /// The card's grey top line: its activity, only when the title doesn't already name it ("Robotics" over
    /// "Rum River Middle School Rumble"; nothing over "Knowledge Bowl" or "Boys Basketball vs North").
    static func label(title: String, activity: String?) -> String? {
        guard let activity else { return nil }
        let shown = name(activity)
        let said = title.lowercased()
        let words = shown.lowercased().split { !$0.isLetter }.map(String.init).filter { $0.count > 2 && !plain.contains($0) }
        // By its first four letters: "Swim" names "Boys Swimming".
        return words.contains { said.contains($0.prefix(4)) } ? nil : shown
    }

    /// Words that name no activity on their own.
    private static let plain: Set<String> = ["boys", "girls", "team", "club", "and", "the", "competitive", "middle", "school"]

    /// The card's place line on its school's page: a place at the school itself is its room ("Kennedy Community
    /// School Kennedy Gym" is "Kennedy Gym") or nothing; anywhere else, as the Town card says it, then without its last
    /// "School" ("Buffalo Lake-Hector-Stewart High"): the line is never cut, and one too long left a pin alone.
    static func place(_ tries: [String], school: String) -> [String] {
        guard let first = tries.first, first.localizedCaseInsensitiveContains(school) else {
            let short = tries.last?.replacingOccurrences(of: #"\s+School$"#, with: "", options: .regularExpression)
            return tries + [short].compactMap { $0 }.filter { !tries.contains($0) }
        }
        let rest = first.replacingOccurrences(of: school, with: "", options: .caseInsensitive)
            .trimmingCharacters(in: CharacterSet(charactersIn: ",").union(.whitespaces))
        // What follows the school's name after a comma is its town or street, not a room.
        return rest.isEmpty || first.range(of: school + ",", options: .caseInsensitive) != nil ? [] : [rest]
    }
}

/// How far the page's top has folded into its bar, 0 at rest to 1, from the scroll's offset: the top's own height
/// and 6 pt, as the mock's 90 pt was for its 84 pt top, so the name reaches the bar as it fades. The logo and name
/// shrink to 75% toward their foot and fade; the bar's title comes in over the last 30%, following the finger both
/// ways.
nonisolated enum SchoolFold {
    static let distance: CGFloat = SchoolMetric.top + 6

    static func progress(_ offset: CGFloat) -> CGFloat { min(1, max(0, offset / distance)) }

    static func topScale(_ progress: CGFloat) -> CGFloat { 1 - 0.25 * progress }

    static func titleOpacity(_ progress: CGFloat) -> CGFloat { min(1, max(0, (progress - 0.7) / 0.3)) }
}

/// The fold, in a box of its own so the scroll can write it every frame and only the top and the bar
/// read it (the Town bar's `BarTravel`).
@Observable
final class SchoolFoldBox {
    var progress: CGFloat = 0
}

/// The school page's one hairline: between the segments and the days, and between an activity's rows (the mock's
/// 0.5 pt of light at 12%).
struct SchoolRule: View {
    var body: some View {
        Rectangle().fill(Hue.nameOnDark.opacity(0.12)).frame(height: SchoolMetric.hairline)
    }
}

extension View {
    /// A card on a school's page: Apple Sports' dark see-through card with 30 pt corners over the
    /// school's colour, a hairline of light round its edge (the mock's). Not `shown`, its ground fades away.
    func schoolCard(shown: Bool = true) -> some View {
        let shape = RoundedRectangle(cornerRadius: Radius.schoolCard, style: .continuous)
        return background(Hue.nameShadow.opacity(shown ? 0.42 : 0), in: shape)
            .overlay(shape.strokeBorder(Hue.nameOnDark.opacity(shown ? 0.1 : 0), lineWidth: SchoolMetric.hairline))
    }
}
