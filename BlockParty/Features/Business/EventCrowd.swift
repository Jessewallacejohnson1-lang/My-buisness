//
//  EventCrowd.swift
//  Block Party — "Your Event drew N" (BP app docs/plans/business-accounts, ticket 28): once an Event is over, the
//  Place or Organizer page that put it on hears its Going count on the hello pill, once, and on the bell for 7 days. A
//  town record or the page's own record says so, with confetti in its logo's colours. Only the page's owner hears it;
//  neighbours who were Going get nothing (backlog 82). The server picks the Events and the records
//  (`my_event_crowds`); the words come from the shuffled decks in `references/event-attendance-pill/lines.md`.
//

import CoreGraphics
import Foundation
import UIKit

extension HelloItem {
    /// One Event's crowd, as the server read it.
    struct Crowd: Codable, Hashable {
        enum Record: String, Codable { case town, place }

        let eventId: String
        let title: String
        let going: Int
        /// The town's or the page's own best; nil for a plain thank-you.
        let record: Record?
        /// The page it's on: "place" (a registry id) or "page" (an Organizer page's id).
        let kind: String
        let target: String
        /// The page's name, for "{place}".
        let name: String
        /// The Event's photo, else its place's picture; nil with neither.
        let picture: URL?
        let photo: Bool
        /// When it was over.
        let ended: Date
        /// The pill's words, drawn from its deck once, when it was found.
        let line: String
        /// A record's confetti: its logo's colours, empty for Block Party's yellow and black. nil: no confetti.
        let confetti: [UInt32]?
    }
}

extension HelloItem.Crowd {
    /// Under this many Going, no pill (Jesse, 2026-12-19): Insights still has it.
    static let least = 10

    /// The bell's row: "**Rocktoberfest** set the Joetown record: 212 Going.", "**Fish Fry** was your biggest Event yet:
    /// 148 Going.", "64 neighbours were Going to **Trivia Night**." (the mock's rows).
    var row: (lead: String?, words: String) {
        switch record {
        case .town: (nil, "set the \(Town.townPage) record: \(going) Going.")
        case .place: (nil, "was your biggest Event yet: \(going) Going.")
        case nil: ("\(going) neighbours were Going to", ".")
        }
    }
}

// MARK: - The words

/// The decks of `references/event-attendance-pill/lines.md`, each shuffled and used up before a line comes back, never
/// the same line twice in a row, as the post pill's (`PostLines.draw`).
enum CrowdLines {
    enum Deck: String, CaseIterable {
        case town, place, plain
        case music, game, food, market, church, trivia, kids, fundraiser, learn, festival, race
    }

    /// "{n}" the Going count, "{event}" the Event's name, "{place}" the page's, "{town}" the town's own.
    static func lines(_ deck: Deck) -> [String] {
        switch deck {
        case .town: ["Most Going ever in {town}: {n}", "{event} set the {town} record: {n} Going",
                     "Biggest crowd ever on BlockParty. in {town}: {n}", "{n} Going. No Event in {town} has had more!",
                     "{town} has never seen a crowd like it: {n} Going", "Record! {n} neighbours Going to {event}"]
        case .place: ["Your biggest Event yet: {n} Going", "New {place} record: {n} Going", "{event} beat your best: {n} Going",
                      "Most Going you've ever had: {n}", "{n} Going. That's a {place} record!",
                      "Your best crowd yet: {n} Going to {event}"]
        case .plain: ["{n} neighbours were Going to {event}", "{event} drew {n} neighbours",
                      "That's a crowd: {n} Going to {event}", "{event}: {n} Going. Thanks for hosting!",
                      "{n} in {town} were Going to {event}", "{n} neighbours Going. Nice work!"]
        case .music: ["{n} Going for the music at {event}", "{n} neighbours Going to hear {event}"]
        case .game: ["{n} Going to cheer at {event}", "{n} fans Going to {event}"]
        case .food: ["{n} Going to eat at {event}. Hope there was plenty!", "{n} hungry neighbours Going to {event}"]
        case .market: ["{n} Going to shop {event}", "{n} neighbours Going to {event}. Busy tables!"]
        case .church: ["{n} Going to {event}. Thanks for opening your doors", "{n} neighbours Going to {event}"]
        case .trivia: ["{n} Going to {event}. Who won?", "{n} brains Going to {event}"]
        case .kids: ["{n} Going to {event}. Hope the kids had a blast!", "{n} Going to {event}, little ones too"]
        case .fundraiser: ["{n} Going to {event}, all for a good cause", "{n} neighbours Going to help at {event}"]
        case .learn: ["{n} Going to learn at {event}", "{n} curious neighbours Going to {event}"]
        case .festival: ["{n} Going to {event}. What a day for {town}!", "{n} Going. {town} showed up!"]
        case .race: ["{n} Going to run {event}", "{n} at the start line for {event}"]
        }
    }

    /// The Event's kind deck, from its kind ("Trivia night", "Mass") and title; nil: the plain deck. First match wins.
    // ponytail: words in the kind and title; the tagger's interests join if a kind is missed often.
    static func deck(what: String?, title: String) -> Deck? {
        let text = " \(what ?? "") \(title) ".lowercased()
        let words = Set(text.split { !$0.isLetter && !$0.isNumber }.map(String.init))
        func any(_ list: [String]) -> Bool { list.contains { words.contains($0) } }
        if text.contains("fest") || any(["fair", "parade"]) { return .festival }
        if text.contains("trivia") { return .trivia }
        if any(["5k", "10k", "run", "race", "marathon", "triathlon"]) { return .race }
        if any(["game", "match", "meet", "tournament"]) { return .game }
        if text.contains("fundrais") || any(["benefit", "gala"]) { return .fundraiser }
        if any(["mass", "worship", "adoration", "liturgy", "prayer", "service", "vespers"]) { return .church }
        if any(["market", "bazaar", "sale"]) { return .market }
        if any(["kids", "children", "family", "storytime", "toddler", "teens"]) || text.contains("story time") {
            return .kids
        }
        if any(["concert", "music", "band", "choir", "orchestra", "ensemble", "jazz", "karaoke", "dj"]) { return .music }
        if any(["fry", "dinner", "breakfast", "brunch", "lunch", "supper", "potluck", "tasting", "pancake", "food"]) {
            return .food
        }
        if any(["class", "lecture", "talk", "workshop", "reading", "seminar"]) { return .learn }
        return nil
    }

    /// The pill's widest line: its words at 15 pt SemiBold on the smallest iPhone the app runs on (375 pt: 12 pt each
    /// side, 24 in, the 32 pt picture, 15 to the words, 24 past them), at the pill's 0.8 smallest scale.
    static let widest: CGFloat = (375 - 2 * 12 - 24 - 32 - 15 - 24) / 0.8

    static func width(_ line: String) -> CGFloat {
        (line as NSString).size(withAttributes: [.font: UIFont.systemFont(ofSize: 15, weight: .semibold)]).width
    }

    static let lastKey = "crowdLines.last"
    static func deckKey(_ deck: Deck) -> String { "crowdLines.deck.\(deck.rawValue)" }

    /// The line for this Event: its record's deck, else its kind's, else the plain one. The next line of the deck that
    /// fits the pill and isn't the last said; none fits, the deck's first without the Event's name.
    static func pick(record: HelloItem.Crowd.Record?, what: String?, title: String, going: Int, place: String,
                     phone: UserDefaults, fits: (String) -> Bool = { width($0) <= widest }) -> String {
        let deck: Deck = switch record {
        case .town: .town
        case .place: .place
        case nil: deck(what: what, title: title) ?? .plain
        }
        let all = lines(deck)
        func fill(_ i: Int) -> String {
            all[i].replacingOccurrences(of: "{n}", with: "\(going)").replacingOccurrences(of: "{event}", with: title)
                .replacingOccurrences(of: "{place}", with: place).replacingOccurrences(of: "{town}", with: Town.townPage)
        }
        let last = phone.string(forKey: lastKey)
        var left = (phone.array(forKey: deckKey(deck)) as? [Int] ?? []).filter { $0 < all.count }
        if left.isEmpty { left = Array(0..<all.count).shuffled() }
        let line: String
        if let at = left.firstIndex(where: { fill($0) != last && fits(fill($0)) }) {
            line = fill(left.remove(at: at))
        } else {
            line = fill(all.firstIndex { !$0.contains("{event}") } ?? 0)
        }
        phone.set(left, forKey: deckKey(deck))
        phone.set(line, forKey: lastKey)
        return line
    }
}

// MARK: - The confetti

/// A record's confetti from the page's logo (Jesse, 2026-12-19: "make the confetti colors of business or organizer if
/// they have a colorful logo or just do black and yellow if they do not"): `references/event-attendance-pill/palette.py`
/// in Swift. Up to 3 strong colours, most used first, the logo's own black after them; none: empty, the hello pill's own
/// yellow and black.
enum LogoConfetti {
    static func colors(_ image: CGImage, most: Int = 3) -> [UInt32] {
        // Drawn at 256, then each 4 x 4 block averaged to 64 x 64: a box shrink, so a share near a line (Bad Habit
        // Brewing's black, 12%) comes out as palette.py's proof did, whatever the logo's own size.
        let side = 64, big = side * 4
        var large = [UInt8](repeating: 0, count: big * big * 4)
        let drew: Bool = large.withUnsafeMutableBytes { raw in
            guard let context = CGContext(data: raw.baseAddress, width: big, height: big, bitsPerComponent: 8,
                                          bytesPerRow: big * 4, space: CGColorSpaceCreateDeviceRGB(),
                                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            context.interpolationQuality = .high
            context.draw(image, in: CGRect(x: 0, y: 0, width: big, height: big))
            return true
        }
        guard drew else { return [] }
        var pixels = [UInt8](repeating: 0, count: side * side * 4)
        for y in 0..<side {
            for x in 0..<side {
                for c in 0..<4 {
                    var sum = 0
                    for dy in 0..<4 { for dx in 0..<4 { sum += Int(large[((y * 4 + dy) * big + x * 4 + dx) * 4 + c]) } }
                    pixels[(y * side + x) * 4 + c] = UInt8(sum / 16)
                }
            }
        }
        var buckets: [Int: [(Double, Double, Double)]] = [:]
        var dark = 0, total = 0
        for p in stride(from: 0, to: pixels.count, by: 4) {
            let a = Double(pixels[p + 3])
            guard a >= 128 else { continue }
            total += 1
            // Premultiplied: back to the logo's own colour.
            let r = Double(pixels[p]) / a, g = Double(pixels[p + 1]) / a, b = Double(pixels[p + 2]) / a
            let (h, l, s) = hls(r, g, b)
            if l < 0.3, s < 0.3 { dark += 1; continue }
            // White and grey are never confetti.
            if s < 0.45 || !(l > 0.2 && l < 0.75) { continue }
            buckets[Int((h * 8).rounded(.toNearestOrEven)) % 8, default: []].append((r, g, b))
        }
        let strong = buckets.values.filter { Double($0.count) >= 0.08 * Double(total) }
            .sorted { $0.count > $1.count }.prefix(most)
        guard !strong.isEmpty else { return [] }
        var out = strong.map { v -> UInt32 in
            func mean(_ c: KeyPath<(Double, Double, Double), Double>) -> UInt32 {
                UInt32(min(255, (v.reduce(0) { $0 + $1[keyPath: c] } / Double(v.count) * 255).rounded(.down)))
            }
            return mean(\.0) << 16 | mean(\.1) << 8 | mean(\.2)
        }
        // A logo's own black joins its colours.
        if Double(dark) >= 0.12 * Double(total) { out.append(0x111111) }
        return out
    }

    /// Python's `colorsys.rgb_to_hls`.
    static func hls(_ r: Double, _ g: Double, _ b: Double) -> (h: Double, l: Double, s: Double) {
        let high = max(r, g, b), low = min(r, g, b)
        let l = (high + low) / 2
        guard high != low else { return (0, l, 0) }
        let s = l <= 0.5 ? (high - low) / (high + low) : (high - low) / (2 - high - low)
        let rc = (high - r) / (high - low), gc = (high - g) / (high - low), bc = (high - b) / (high - low)
        let h = r == high ? bc - gc : g == high ? 2 + rc - bc : 4 + gc - rc
        return ((h / 6).truncatingRemainder(dividingBy: 1) + ((h / 6) < 0 ? 1 : 0), l, s)
    }
}

// MARK: - The read

extension ClaimAPI {
    /// Your Events over in the bell's last 7 days with 10 Going or more (`my_event_crowds`), each with its line and,
    /// for a record, its logo's confetti. `known`: ids the pill already holds, drawn no new line for.
    func crowds(known: Set<String>, phone: UserDefaults = .standard,
                logo: (URL) async -> CGImage? = { await LogoConfetti.image($0) }) async throws -> [HelloItem.Crowd] {
        struct Row: Decodable {
            let eventId: String, title: String, what: String?, going: Int, ended: String, kind: String, target: String
            let name: String, image: String?, photo: Bool?, record: String?
        }
        let rows: [Row] = try Supabase.decode(await db.rpc("my_event_crowds"))
        var crowds: [HelloItem.Crowd] = []
        var marks: [String: PlacePicture?] = [:]
        for row in rows where row.going >= HelloItem.Crowd.least && !known.contains(HelloItem.Crowd.id(row.eventId)) {
            let record = row.record.flatMap(HelloItem.Crowd.Record.init(rawValue:))
            if marks[row.target] == nil { marks[row.target] = try? await Self.mark(db, kind: row.kind, target: row.target) }
            let mark = marks[row.target] ?? nil
            var confetti: [UInt32]?
            if record != nil {
                // A photo isn't a logo: Block Party's own yellow and black.
                var drawn: CGImage?
                if let mark, mark.kind == .logo { drawn = await logo(mark.url) }
                confetti = drawn.map { LogoConfetti.colors($0) } ?? []
            }
            let picture = row.image.flatMap(URL.init(string:))
            crowds.append(HelloItem.Crowd(
                eventId: row.eventId, title: row.title, going: row.going, record: record, kind: row.kind,
                target: row.target, name: row.name, picture: picture ?? mark?.url,
                photo: picture != nil ? row.photo ?? true : mark?.kind == .photo,
                ended: DateHelpers.timestamp(row.ended) ?? Date(),
                line: CrowdLines.pick(record: record, what: row.what, title: row.title, going: row.going,
                                      place: row.name, phone: phone),
                confetti: confetti))
        }
        return crowds
    }
}

extension HelloItem.Crowd {
    /// Its pill's id: one per Event, once.
    static func id(_ eventId: String) -> String { "crowd:\(eventId)" }
}

extension LogoConfetti {
    /// The logo, read once for its colours; nil when it can't be.
    static func image(_ url: URL) async -> CGImage? {
        guard let (data, _) = try? await URLSession.shared.data(from: url) else { return nil }
        return UIImage(data: data)?.cgImage
    }
}
