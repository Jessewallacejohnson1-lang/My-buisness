//
//  PostLines.swift
//  Block Party — what the pill says once your post is up (BP app backlog 72, `references/post-lines/SPEC.md`): the
//  kind of post that matches first (a first or milestone, a holiday, the weather, a game or town day, several photos,
//  the hour, the weekend, else the plain lines), and a line from that kind's own shuffled deck, every line used before
//  one comes back and never the same line twice in a row. Jesse, 2026-12-17: "make sure to use all if neccisary and
//  just shuffle for each type of post use BlockParty. and Joetown."
//

import Foundation

enum PostLines {
    /// Every kind, in the order they win (SPEC.md, Rules): backlog 72's, known without reading the post, and the
    /// post's own (backlog 74), which the post check names (`Kind.read`).
    enum Kind: String, CaseIterable {
        case sadNews, lostPet
        case found, givingAway, selling, question, offeringHelp
        case thanks, birthday, newBaby, graduation, movedHere, newHome, newBusiness
        case sky, nature, pet, food, aroundTown
        case firstPost, firstPhoto, firstPlace, tenth, hundredth, year
        case newYear, valentines, stPatricks, easter, mothersDay, fathersDay, memorialDay, fourth, summer, school
        case halloween, thanksgiving, christmasEve, christmas, newYearsEve
        case firstSnow, bigSnow, belowZero, thunder, firstWarm, hot, rain
        case homecoming, gameDay, townDay
        case severalPhotos
        case earlyMorning, lateNight
        case friday, saturday, sunday
        case plain

        /// The kinds the post check may name, by these same names (`moderate-post`'s KIND_RULE). Sad news and a lost
        /// pet win over every other kind, firsts too (Jesse, 2026-12-18); help comes before life news, and a photo's
        /// kind before several photos.
        static let read: Set<Kind> = Set(lastWords + help + lifeNews + photo)
        static let lastWords: [Kind] = [.sadNews, .lostPet]
        static let help: [Kind] = [.found, .givingAway, .selling, .question, .offeringHelp]
        static let lifeNews: [Kind] = [.thanks, .birthday, .newBaby, .graduation, .movedHere, .newHome, .newBusiness]
        static let photo: [Kind] = [.sky, .nature, .pet, .food, .aroundTown]

        /// The check's name for a post, when it is one of `read`.
        init?(read name: String?) {
            guard let kind = name.flatMap(Kind.init(rawValue:)), Self.read.contains(kind) else { return nil }
            self = kind
        }
    }

    /// "{n}" is the first name (a Place's name, posting as it), "{place}" the Place, "{town}" the town's own name.
    static func lines(_ kind: Kind) -> [String] {
        switch kind {
        case .sadNews: ["Your post is up, {n}", "Thinking of you, {n}."]
        case .lostPet: ["Hoping for good news, {n}", "Thinking of you, {n}"]
        case .found: ["That was thoughtful, {n}", "Nice of you to post, {n}"]
        case .givingAway: ["Passing it on, {n}", "That's generous, {n}"]
        case .selling: ["Happy selling, {n}!", "Good luck with it, {n}"]
        case .question: ["Good question, {n}", "Worth asking, {n}"]
        case .offeringHelp: ["Lending a hand, {n}!", "Thanks for pitching in, {n}"]
        case .thanks: ["Kind of you to share, {n}!", "Nice way to say thanks, {n}!"]
        case .birthday: ["Cheers to the birthday, {n}!", "Birthday joy shared, {n}!"]
        case .newBaby: ["Sweet news to share, {n}!", "Congrats on the baby, {n}!"]
        case .graduation: ["Congrats to the grad, {n}!", "Cap and gown day, {n}!"]
        case .movedHere: ["Welcome to {town}, {n}!"]
        case .newHome: ["New home, new chapter, {n}!"]
        case .newBusiness: ["A warm welcome, {n}!", "A new spot in town, {n}!"]
        case .sky: ["Nice sky, {n}!", "A sky worth sharing, {n}!"]
        case .nature: ["Out in nature, {n}!", "Fresh from outside, {n}!"]
        case .pet: ["Look who's here, {n}!", "Meet the pet, {n}!"]
        case .food: ["Dig in, {n}!", "Looks tasty, {n}!"]
        case .aroundTown: ["Around town, {n}!", "Love this spot, {n}!"]
        case .firstPost: ["Exciting first post, {n}!"]
        case .firstPhoto: ["Your first photo, {n}!", "First picture up, {n}!"]
        case .firstPlace: ["{place} is up, {n}!", "{place} posted, {n}!"]
        case .tenth: ["Your tenth post, {n}!", "You're a regular, {n}!"]
        case .hundredth: ["One hundred posts, {n}!", "Look at you, {n}! 100 posts"]
        case .year: ["Happy anniversary, {n}!", "{n}, a year on BlockParty."]
        case .newYear: ["Happy New Year, {n}!"]
        case .valentines: ["Happy Valentine's Day, {n}!"]
        case .stPatricks: ["Happy St. Patrick's Day, {n}!"]
        case .easter: ["Happy Easter, {n}!"]
        case .mothersDay: ["Happy Mother's Day, {n}!"]
        case .fathersDay: ["Happy Father's Day, {n}!"]
        case .memorialDay: ["A good Memorial Day, {n}"]
        case .fourth: ["Happy Fourth of July, {n}!"]
        case .summer: ["Summer's here, {n}!"]
        case .school: ["First day of school, {n}!"]
        case .halloween: ["Happy Halloween, {n}!"]
        case .thanksgiving: ["Happy Thanksgiving, {n}!"]
        case .christmasEve: ["Merry Christmas Eve, {n}!"]
        case .christmas: ["Merry Christmas, {n}!"]
        case .newYearsEve: ["Happy New Year's Eve, {n}!"]
        case .firstSnow: ["First snow is here, {n}!", "Fresh snow, fresh post, {n}!"]
        case .bigSnow: ["Big snow day, {n}. Posted!", "Look at all that snow, {n}!"]
        case .belowZero: ["Brr, it's cold out, {n}!", "Bundle up, {n}. Nice post!"]
        case .thunder: ["Thunder's rumbling, {n}!"]
        case .firstWarm: ["First warm day, {n}. Finally!", "Spring's showing up, {n}!"]
        case .hot: ["Hot enough for you, {n}?", "Stay cool out there, {n}!"]
        case .rain: ["Rainy day, good post, {n}!"]
        case .homecoming: ["Happy homecoming, {n}!"]
        case .gameDay: ["Big game, big post, {n}!", "Love a game day, {n}!", "Enjoy the game, {n}!", "It's game day, {n}!"]
        case .townDay: ["Big day in {town}, {n}!", "{n}, what a town day!", "Town day fun, {n}!", "{n}, enjoy the day!",
                        "A fine town day, {n}!"]
        case .severalPhotos: ["Lots to look at, {n}!", "Picture after picture, {n}!"]
        case .earlyMorning: ["Early bird, {n}!", "Up before everyone, {n}!", "Nice and early, {n}!", "Good morning, {n}!",
                             "Rise and shine, {n}!", "Nice start to the day, {n}!", "Morning post is up, {n}!",
                             "Posted before breakfast, {n}!", "Day's just starting, {n}!"]
        case .lateNight: ["Night owl post, {n}!", "Posted after dark, {n}!", "Night owl {n}, it's up!",
                          "Posted in the quiet, {n}!", "Late night post, {n}!", "Nice late one, {n}!",
                          "Night post is up, {n}!", "Quiet night, nice post, {n}!", "After-hours post, {n}!"]
        case .friday: ["Weekend's here, {n}!", "Have a good weekend, {n}!", "The weekend's yours, {n}!"]
        case .saturday: ["Happy Saturday, {n}!", "Enjoy your Saturday, {n}!", "Nice Saturday, {n}!",
                         "Hope the weekend's good, {n}"]
        case .sunday: ["Happy Sunday, {n}!", "Easy Sunday, {n}!", "Enjoy the rest of Sunday, {n}",
                       "Hope the weekend's good, {n}"]
        case .plain: ["Your post is up, {n}!", "Nice one, {n}!", "Thanks for sharing, {n}!", "Posted, {n}!"]
        }
    }

    /// A line with its names in. No name: the line without it ("Early bird!", "A year on BlockParty.").
    static func fill(_ line: String, name: String?, place: String? = nil) -> String {
        var out = line.replacingOccurrences(of: "{town}", with: Town.townPage)
            .replacingOccurrences(of: "{place}", with: place ?? "")
        if let name, !name.isEmpty { return out.replacingOccurrences(of: "{n}", with: name) }
        if out.hasPrefix("{n}, ") {
            out.removeFirst(5)
            return out.prefix(1).uppercased() + out.dropFirst()
        }
        return out.replacingOccurrences(of: ", {n}", with: "").replacingOccurrences(of: " {n}", with: "")
    }

    // MARK: What the app knows about this post

    /// One of your own posts already up, as `club_events` keeps it.
    struct Own: Equatable {
        let created: Date
        let photo: Bool
        /// The Place or page it went up as; nil for you.
        let place: String?
    }

    /// One day's weather in the town, in °F and inches (`EventWeather.days`).
    struct WeatherDay: Equatable {
        /// `Town.day`: "2026-12-18".
        let day: String
        let snow: Double
        let low: Double
        let high: Double
        let storm: Bool
        let rain: Bool
    }

    /// Everything the kinds are worked out from. `own` and `weather` are nil while unread or when the read failed:
    /// those kinds are skipped, never guessed.
    struct Context {
        var now: Date
        var photos = 0
        /// Posting as a Place or page: its id and name.
        var place: (id: String, name: String)? = nil
        /// Your first name.
        var name: String? = nil
        var own: [Own]? = nil
        var weather: [WeatherDay]? = nil
        /// The Town feed's Events as the screen shows them.
        var town: [DailyEvent] = []
        /// The post's own kind, as the post check named it (backlog 74); nil when it named none.
        var read: Kind? = nil
    }

    /// Every kind that matches, in the order they win; a first or milestone carries the key that makes it once ever.
    static func kinds(_ c: Context) -> [(kind: Kind, once: String?)] {
        let read = c.read
        if let read, Kind.lastWords.contains(read) { return [(read, nil)] }
        var out: [(Kind, String?)] = firsts(c)
        if let read, Kind.help.contains(read) || Kind.lifeNews.contains(read) { out.append((read, nil)) }
        if let holiday = holiday(c.now) { out.append((holiday, nil)) }
        out += weather(c.weather ?? [], now: c.now).map { ($0, nil) }
        let today = Town.day(c.now)
        let games = c.town.filter { Town.day($0.starts) == today && !$0.isOver(c.now)
            && $0.item.game?.sides(followed: $0.item.followed) != nil }
        if games.contains(where: { $0.item.game?.occasion?.localizedCaseInsensitiveContains("homecoming") == true }) {
            out.append((.homecoming, nil))
        }
        if !games.isEmpty { out.append((.gameDay, nil)) }
        if c.town.contains(where: { Town.day($0.starts) == today && !$0.isOver(c.now) && festive($0.item) }) {
            out.append((.townDay, nil))
        }
        if let read, Kind.photo.contains(read), c.photos > 0 { out.append((read, nil)) }
        if c.photos > 1 { out.append((.severalPhotos, nil)) }
        let calendar = Town.gregorian
        let hour = calendar.component(.hour, from: c.now)
        let weekday = calendar.component(.weekday, from: c.now)
        if (2...6).contains(weekday), (5...8).contains(hour) { out.append((.earlyMorning, nil)) }
        if hour >= 22 || hour < 4 { out.append((.lateNight, nil)) }
        if weekday == 6, hour >= 17 { out.append((.friday, nil)) }
        if weekday == 7 { out.append((.saturday, nil)) }
        if weekday == 1 { out.append((.sunday, nil)) }
        out.append((.plain, nil))
        return out
    }

    /// Firsts and milestones, from your own posts as the same you (yourself, or the same Place).
    private static func firsts(_ c: Context) -> [(Kind, String?)] {
        guard let own = c.own else { return [] }
        let who = c.place?.id
        let mine = own.filter { $0.place == who }
        var out: [(Kind, String?)] = []
        if let who {
            if mine.isEmpty { out.append((.firstPlace, "firstPlace:\(who)")) }
        } else if mine.isEmpty {
            out.append((.firstPost, "firstPost"))
        } else if c.photos > 0, !mine.contains(where: \.photo) {
            out.append((.firstPhoto, "firstPhoto"))
        }
        let key = who ?? "you"
        if mine.count + 1 == 10 { out.append((.tenth, "tenth:\(key)")) }
        if mine.count + 1 == 100 { out.append((.hundredth, "hundredth:\(key)")) }
        if let first = mine.map(\.created).min(),
           let year = Town.gregorian.date(byAdding: .year, value: 1, to: first), Town.day(year) == Town.day(c.now) {
            out.append((.year, "year:\(key)"))
        }
        return out
    }

    /// A town day: an Event today whose name or kind says festival, fair or parade (the Festivals interest).
    static func festive(_ item: FeedCardItem) -> Bool {
        let words = "\(item.title) \(item.what ?? "")".lowercased()
        return words.contains("fest") || words.split { !$0.isLetter }.contains { $0 == "fair" || $0 == "parade" }
    }

    /// The holiday today is, in the Town's calendar.
    static func holiday(_ now: Date) -> Kind? {
        let calendar = Town.gregorian
        let parts = calendar.dateComponents([.year, .month, .day, .weekday], from: now)
        guard let year = parts.year, let month = parts.month, let day = parts.day, let weekday = parts.weekday
        else { return nil }
        /// The day of the month of its `n`th `weekday` (1 Sunday … 7 Saturday).
        func nth(_ n: Int, _ weekday: Int) -> Int {
            let first = calendar.date(from: DateComponents(year: year, month: month, day: 1)).map {
                calendar.component(.weekday, from: $0)
            } ?? 1
            return 1 + (weekday - first + 7) % 7 + 7 * (n - 1)
        }
        let easter = easter(year)
        switch (month, day) {
        case (1, 1): return .newYear
        case (2, 14): return .valentines
        case (3, 17): return .stPatricks
        case (easter.month, easter.day): return .easter
        case (5, nth(2, 1)): return .mothersDay
        case (5, _) where weekday == 2 && day + 7 > 31: return .memorialDay
        case (6, nth(3, 1)): return .fathersDay
        case (6, 21): return .summer
        case (7, 4): return .fourth
        // The Tuesday after Labor Day, September's first Monday.
        case (9, nth(1, 2) + 1): return .school
        case (10, 31): return .halloween
        case (11, nth(4, 5)): return .thanksgiving
        case (12, 24): return .christmasEve
        case (12, 25): return .christmas
        case (12, 31): return .newYearsEve
        default: return nil
        }
    }

    /// Easter Sunday (the Gregorian computus).
    static func easter(_ year: Int) -> (month: Int, day: Int) {
        let a = year % 19, b = year / 100, c = year % 100, d = b / 4, e = b % 4
        let f = (b + 8) / 25, g = (b - f + 1) / 3, h = (19 * a + b - d - g + 15) % 30
        let i = c / 4, k = c % 4, l = (32 + 2 * e + 2 * i - h - k) % 7, m = (a + 11 * h + 22 * l) / 451
        return ((h + l - 7 * m + 114) / 31, (h + l - 7 * m + 114) % 31 + 1)
    }

    /// Today's weather kinds, in the SPEC's order: the first snow since July 1, 6 in of snow or more, a low under 0 °F,
    /// a thunderstorm, the first day over 60 °F since January 1, a high over 90 °F, rain.
    static func weather(_ days: [WeatherDay], now: Date) -> [Kind] {
        let today = Town.day(now)
        guard let t = days.first(where: { $0.day == today }) else { return [] }
        let year = Town.gregorian.component(.year, from: now)
        let month = Town.gregorian.component(.month, from: now)
        let july = String(format: "%04d-07-01", month >= 7 ? year : year - 1)
        let january = String(format: "%04d-01-01", year)
        let before = days.filter { $0.day < today }
        var out: [Kind] = []
        if t.snow > 0, !before.contains(where: { $0.day >= july && $0.snow > 0 }) { out.append(.firstSnow) }
        if t.snow >= 6 { out.append(.bigSnow) }
        if t.low < 0 { out.append(.belowZero) }
        if t.storm { out.append(.thunder) }
        if t.high > 60, !before.contains(where: { $0.day >= january && $0.high > 60 }) { out.append(.firstWarm) }
        if t.high > 90 { out.append(.hot) }
        if t.rain { out.append(.rain) }
        return out
    }

    /// The first day the weather read needs: the season's July 1, or January 1 when that is earlier.
    static func weatherFrom(_ now: Date) -> Date {
        let calendar = Town.gregorian
        let year = calendar.component(.year, from: now)
        let month = calendar.component(.month, from: now)
        return calendar.date(from: DateComponents(year: month >= 7 ? year : year - 1, month: month >= 7 ? 1 : 7, day: 1))
            ?? now
    }

    // MARK: The line

    static let lastKey = "postLines.last"
    static let saidKey = "postLines.said"
    static func deckKey(_ kind: Kind) -> String { "postLines.deck.\(kind.rawValue)" }

    /// The line for this post: the first kind that has one which isn't the last line said. A first or milestone is
    /// said once ever on this phone, as the hello's firsts are.
    static func pick(_ c: Context, phone: UserDefaults) -> String {
        var said = Set(phone.stringArray(forKey: saidKey) ?? [])
        let last = phone.string(forKey: lastKey)
        let name = c.place?.name ?? c.name
        for (kind, once) in kinds(c) {
            if let once, said.contains(once) { continue }
            let filled = { Self.fill(lines(kind)[$0], name: kind == .firstPlace ? c.name : name, place: c.place?.name) }
            guard let line = draw(kind, phone: phone, avoid: last, fill: filled) else { continue }
            if let once {
                said.insert(once)
                phone.set(Array(said).sorted(), forKey: saidKey)
            }
            phone.set(line, forKey: lastKey)
            return line
        }
        return fill(lines(.plain)[0], name: name)
    }

    /// The next line of a kind's shuffled deck: all of them before any comes back, and never `avoid`, a new deck
    /// included; nil when its only line is `avoid`.
    static func draw(_ kind: Kind, phone: UserDefaults, avoid: String?, fill: (Int) -> String) -> String? {
        draw(count: lines(kind).count, key: deckKey(kind), phone: phone, avoid: avoid, fill: fill)
    }

    /// Any deck of `count` lines kept on the phone at `key`: the week's first Event's too (`AttendedLines`).
    static func draw(count: Int, key: String, phone: UserDefaults, avoid: String?, fill: (Int) -> String) -> String? {
        var left = (phone.array(forKey: key) as? [Int] ?? []).filter { $0 < count }
        if left.isEmpty { left = Array(0..<count).shuffled() }
        if fill(left[0]) == avoid {
            if left.count > 1 {
                left.swapAt(0, 1)
            } else if count > 1 {
                // The deck's last is the one just said by another kind: it goes to the back of a fresh deck.
                left = Array(0..<count).filter { $0 != left[0] }.shuffled() + [left[0]]
            } else {
                return nil
            }
        }
        let line = fill(left.removeFirst())
        phone.set(left, forKey: key)
        return line
    }
}

// MARK: - Reads

extension PostLines {
    /// What the pill's line reads while the post falls and its check runs: a test hands it fakes.
    struct Reads {
        /// Your posts already up, all but this one (its id): approved meanwhile, it would count twice.
        var own: @MainActor (_ leaving: String) async -> [Own]? = { _ in nil }
        var weather: @MainActor () async -> [WeatherDay]? = { nil }
        var town: @MainActor () -> [DailyEvent] = { [] }
        var name: @MainActor () -> String? = { nil }
        var now: @MainActor () -> Date = { Date() }
        var phone: UserDefaults = .standard
    }

    /// The reads started as the check starts, filled in as they land: the line is picked from whatever is in when
    /// the pill drops, so it never holds up the check.
    @MainActor final class Found {
        var own: [Own]?
        var weather: [WeatherDay]?

        init(_ reads: Reads, post: String) {
            Task { self.own = await reads.own(post) }
            Task { self.weather = await reads.weather() }
        }
    }
}
