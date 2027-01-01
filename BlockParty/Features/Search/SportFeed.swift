//
//  SportFeed.swift
//  Block Party — a sport's own feed (BP app school-search 15; Jesse, 2026-12-30: "i want it to open up like the town page
//  think as it as feed for that sport and at the top theirs tabs to filter to find exactly what your looking for", then
//  "yes build it but make it have a nice clean bp taste feel. use a diffrent calender icon"). A sport on Search's Sports
//  page opens on its coming games, by day, today's top game on the photo card; one News after today's games and one
//  after the later days; its other Events; its teams. Tabs at the top filter it: All, Games, Scores, News, Events, Teams,
//  each shown only with something in it (All and Teams always). Every card is the Town feed's own.
//  Mock: `references/sport-games/mock.html` (https://claude.ai/artifact/HSXdBV6nZ1FTFUFteBjTQ8).
//
//  Each coming varsity game's card also holds that day's JV, B-squad and C-squad games of the same two teams (BP app
//  school-search 17; Jesse, 2027-01-01: "make sure under sports it pulls jv and such under vrsitys card"): one line that
//  opens them in place, as a repeat's "+24 more dates" does (`SportLevels`).
//  Mock, A: `references/jv-under-varsity/mock.html` (https://claude.ai/artifact/6eh8gPxpvBGSuxUjDVTQnT).
//

import SwiftUI

/// One Event of a sport's feed as the card it draws: a game's level (0 pro, 1 college and town teams, 2 high school), and
/// for another Event whether it is one to watch (a meet, a tournament) or one to join.
struct SportCard: Equatable, Identifiable {
    let item: FeedCardItem
    /// The game on a photo, for the photo card (`FeedCardItem.onPhoto`).
    let photo: FeedCardItem
    var level = 1
    var watch = false
    /// A coming varsity game's lower games that day, JV first.
    var levels: [SportLevel] = []

    var id: String { item.id }
    var day: String { item.eventDate ?? "" }
    var isGame: Bool { item.game != nil }

    init(_ event: UpcomingEvent, level: Int = 1, watch: Bool = false, levels: [SportLevel] = []) {
        item = FeedCardItem(event)
        photo = item.onPhoto(event)
        self.level = level
        self.watch = watch
        self.levels = levels
    }
}

/// A game below varsity, under its varsity game's card: "JV", and the game its tap opens.
struct SportLevel: Equatable, Identifiable {
    let name: String
    let item: FeedCardItem

    var id: String { item.id }

    /// The line on the card: "JV, C-squad", each name once, and their time when they all start together.
    static func line(_ levels: [SportLevel]) -> (names: String, time: String?) {
        let times = Set(levels.map { $0.item.startTime ?? "" })
        let names = levels.map(\.name).reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }
        return (names.joined(separator: ", "), times.count == 1 ? times.first.flatMap { $0.isEmpty ? nil : $0 } : nil)
    }
}

/// `sport_feed`'s answer (`CommunityAPI.sportFeed`).
struct SportFeed: Equatable {
    /// Two-team games from today to 13 days on, by day, then level, then a followed team's, then start.
    var games: [SportCard] = []
    /// Finals from 10 days back to today, newest day first.
    var scores: [SportCard] = []
    /// Its other Events, soonest first.
    var events: [SportCard] = []
    var news: [TownNews] = []

    enum Tab: String, CaseIterable, Identifiable {
        case all = "All", games = "Games", scores = "Scores", news = "News", events = "Events", teams = "Teams"
        var id: Self { self }
    }

    /// One line of the feed, top down.
    enum Row: Identifiable {
        /// "Today / Wednesday": a day's words and what follows its slash.
        case day(String, String)
        /// "Events", "Teams".
        case head(String)
        case photo(SportCard)
        case small(SportCard)
        case event(SportCard)
        case news(TownNews)

        var id: String {
            switch self {
            case .day(let day, let after): "day:\(day)/\(after)"
            case .head(let words): "head:\(words)"
            case .photo(let card), .small(let card), .event(let card): card.id
            case .news(let news): "news:\(news.id)"
            }
        }
    }

    /// Events to watch: under their days with the games.
    var watching: [SportCard] { events.filter(\.watch) }
    /// Events to join: under Events.
    var joining: [SportCard] { events.filter { !$0.watch } }

    /// The tabs with something in them, in order; All and Teams always. Nil (still reading, or the read failed): those two.
    static func tabs(_ feed: SportFeed?) -> [Tab] {
        guard let feed else { return [.all, .teams] }
        return Tab.allCases.filter { tab in
            switch tab {
            case .all, .teams: true
            case .games: !feed.games.isEmpty || !feed.watching.isEmpty
            case .scores: !feed.scores.isEmpty
            case .news: !feed.news.isEmpty
            case .events: !feed.joining.isEmpty
            }
        }
    }

    /// Today's top game, on the photo card at the top: the first of today's in `order`'s order (on now first, those over
    /// last, else the read's), `order` being `SportsGames.order` with the live scores.
    func top(now: Date, order: ([FeedCardItem]) -> [FeedCardItem]) -> SportCard? {
        let today = games.filter { $0.day == Town.day(now) }
        guard let first = order(today.map(\.item)).first else { return nil }
        return today.first { $0.id == first.id }
    }

    /// The photo card for today's top game and for each game of level 1 and up (college, town teams, pro), the small game
    /// card for the rest (Jesse's pick 2, round 2).
    static func big(_ card: SportCard, top: SportCard?) -> Bool { card.id == top?.id || card.level <= 1 }

    /// "Today / Wednesday", "Yesterday / Tuesday", "Tomorrow / Thursday", then "Friday / Jan 2", in the Town's time.
    static func dayWords(_ day: String, now: Date) -> (day: String, after: String)? {
        guard let date = Town.midnight(day) else { return nil }
        let weekday = Town.format(date, "EEEE")
        switch Town.days(from: now, to: date) {
        case 0: return ("Today", weekday)
        case -1: return ("Yesterday", weekday)
        case 1: return ("Tomorrow", weekday)
        default: return (weekday, Town.format(date, "MMMd"))
        }
    }

    /// The feed under `tab`, top down; Teams' discs come after it on All and alone on Teams. `order` puts today's games
    /// on now first and those over last (`SportsGames.order`).
    func rows(_ tab: Tab, now: Date, order: ([FeedCardItem]) -> [FeedCardItem] = { $0 }) -> [Row] {
        let top = self.top(now: now, order: order)
        let first: [Row] = top.map { [.photo($0)] } ?? []
        let today = Town.day(now)
        switch tab {
        case .all:
            // A sport with nothing by day opens on its Events (the mock's Soccer); its News waits under News.
            guard !games.isEmpty || !watching.isEmpty else { return eventRows(joining) }
            let yesterday = Town.day(Town.gregorian.date(byAdding: .day, value: -1, to: now) ?? now)
            let todays = dayRows(top: top, now: now, order: order) { $0 == today }
            let finals = dayRows(scores.filter { $0.day == yesterday }, top: nil, now: now, small: true)
            let later = dayRows(top: top, now: now, order: order) { $0 > today }
            // No game today: the page still opens on games, and keeps its days in order. The first News waits under the
            // first coming day; yesterday's finals stay on Scores.
            guard first.isEmpty && todays.isEmpty else {
                return first + todays + newsRow(0) + finals + later + newsRow(1) + eventRows(joining)
            }
            let next = later.dropFirst().firstIndex { if case .day = $0 { true } else { false } } ?? later.endIndex
            // One coming day: one News, never two side by side.
            let more = next < later.endIndex ? Array(later[next...]) + newsRow(1) : []
            return Array(later[..<next]) + newsRow(0) + more + eventRows(joining)
        case .games:
            return first + dayRows(top: top, now: now, order: order) { _ in true }
        case .scores:
            return dayRows(scores, top: nil, now: now, small: true)
        case .news:
            return news.map(Row.news)
        case .events:
            return joining.map(Row.event)
        case .teams:
            return []
        }
    }

    /// The games and Events to watch of the days `keep` picks, each day under its words, today's top game left out.
    private func dayRows(top: SportCard?, now: Date, order: ([FeedCardItem]) -> [FeedCardItem],
                      keep: (String) -> Bool) -> [Row] {
        var cards = (games + watching).filter { keep($0.day) && $0.id != top?.id }
        // Stable: by day alone, so each day keeps the read's order, today's in `order`'s.
        let ranked = Dictionary(order(cards.filter { $0.day == Town.day(now) }.map(\.item))
            .enumerated().map { ($1.id, $0) }, uniquingKeysWith: { first, _ in first })
        cards = cards.enumerated().sorted { a, b in
            (a.element.day, ranked[a.element.id] ?? a.offset) < (b.element.day, ranked[b.element.id] ?? b.offset)
        }.map(\.element)
        return dayRows(cards, top: top, now: now, small: false)
    }

    /// Cards under their days' words, in the order given.
    private func dayRows(_ cards: [SportCard], top: SportCard?, now: Date, small: Bool) -> [Row] {
        var rows: [Row] = [], last: String?
        for card in cards {
            if card.day != last, let words = Self.dayWords(card.day, now: now) { rows.append(.day(words.day, words.after)) }
            last = card.day
            rows.append(!card.isGame ? .event(card) : !small && Self.big(card, top: top) ? .photo(card) : .small(card))
        }
        return rows
    }

    private func newsRow(_ at: Int) -> [Row] { news.indices.contains(at) ? [.news(news[at])] : [] }

    private func eventRows(_ cards: [SportCard]) -> [Row] { cards.isEmpty ? [] : [.head("Events")] + cards.map(Row.event) }
}

/// What a sport's page reads: `sport_feed`, once on opening and on a pull. Every read goes through the injected client,
/// the app's one unless a test hands it a fake.
@MainActor @Observable
final class SportFeedModel {
    let words: [String]
    let api: CommunityAPI
    /// Nil while it reads; a failed read keeps what the page showed.
    private(set) var feed: SportFeed?
    /// The read failed with nothing to show: the page's grey line.
    private(set) var failed = false

    init(words: [String], supabase: Supabase? = nil) {
        self.words = words
        api = CommunityAPI(supabase ?? .app)
    }

    func load() async {
        if let read = try? await api.sportFeed(words) { feed = read }
        failed = feed == nil
    }
}

/// The mock's measures, 1 pt to the CSS pixel.
nonisolated enum SportFeedMetric {
    /// The tabs: 36 pt pills 8 apart, 14 pt in from their words, 16 in from the screen; 6 above them and 10 under. Each
    /// takes a tap 44 pt tall, 4 of the room above and under it.
    static let tab: CGFloat = 36
    static let tabTap: CGFloat = 44
    static let tabPad: CGFloat = 14
    static let tabGap: CGFloat = 8
    static let tabSide: CGFloat = 16
    static let tabsTop: CGFloat = 6 - (tabTap - tab) / 2
    static let tabsBottom: CGFloat = 10 - (tabTap - tab) / 2
    /// A day's words: 22 above, 4 under, 20 in.
    static let dayTop: CGFloat = 22
    static let dayBottom: CGFloat = 4
    /// The feed's top under the tabs.
    static let feedTop: CGFloat = 6
    /// The line of lower games: 28 and 6 under it on a small card, 40 under the photo card and 6 from it (school-search
    /// 17's mock).
    static let levels: CGFloat = 28
    static let levelsGap: CGFloat = 6
    static let levelsUnderPhoto: CGFloat = 40
    /// The tab swap: the old cards fade out over 0.14 s, the new fade in over the same.
    static let swapOut: Double = 0.14
}

/// The tabs on the bar's own ground: the picked one ink with the paper's words, the rest the app's fill. A tap on the
/// picked one goes back to the top.
struct SportTabs: View {
    let tabs: [SportFeed.Tab]
    let picked: SportFeed.Tab
    let pick: (SportFeed.Tab) -> Void

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: SportFeedMetric.tabGap) {
                    ForEach(tabs) { tab in
                        Button { pick(tab) } label: {
                            Text(tab.rawValue)
                                .font(.sansSemibold(15))
                                .foregroundStyle(tab == picked ? Hue.surface : Hue.ink)
                                .padding(.horizontal, SportFeedMetric.tabPad)
                                .frame(height: SportFeedMetric.tab)
                                .background(Capsule().fill(tab == picked ? Hue.ink : Hue.fill))
                                .frame(height: SportFeedMetric.tabTap)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.press(.squish))
                        .accessibilityAddTraits(tab == picked ? .isSelected : [])
                        .id(tab)
                    }
                }
                .padding(.horizontal, SportFeedMetric.tabSide)
            }
            .onChange(of: picked) { _, tab in withAnimation(.smooth) { proxy.scrollTo(tab, anchor: .center) } }
        }
        .sensoryFeedback(.selection, trigger: picked)
        .padding(.top, SportFeedMetric.tabsTop)
        .padding(.bottom, SportFeedMetric.tabsBottom)
        .background(Hue.paper)
    }
}

/// The feed's rows as the Town feed draws them: today's top game and the bigger games on the photo card (on a photo, as
/// a school's page's), the rest on the small game card, a News as Nextdoor's card, an Event with its own photo as the
/// small card and one without as the small game card's row with the Event page's date tile.
struct SportFeedRows: View {
    let rows: [SportFeed.Row]
    let now: Date
    @Environment(LiveGames.self) private var live: LiveGames?
    /// The games whose lower games are open, by id: here, so a card scrolled away and back stays as it was left.
    @State private var opened: Set<String> = []

    var body: some View {
        ForEach(rows) { row in
            switch row {
            case .day(let day, let after):
                SportFeedHead(words: day, after: after)
            case .head(let words):
                SportFeedHead(words: words)
            case .photo(let card):
                VStack(spacing: 0) {
                    FeedEventCard(item: newest(card.photo), onShare: { share(card) }, inset: TownFeedMetric.cardInset)
                        .environment(\.gameUnderDay, underDay.contains(card.id))
                        .padding(.top, TownFeedMetric.cardGap)
                    if !card.levels.isEmpty {
                        SportLevels(levels: card.levels, open: open(card), height: SportFeedMetric.levelsUnderPhoto)
                            .padding(.top, SportFeedMetric.levelsGap)
                            .padding(.horizontal, SmallCardMetric.side)
                    }
                }
            case .small(let card):
                if let game = newest(card.item).game {
                    VStack(spacing: 0) {
                        SmallGameCard(item: newest(card.item), game: game, onShare: { share(card) }, timeOnly: true,
                                      anyDay: true, carriesMore: !card.levels.isEmpty)
                        if !card.levels.isEmpty {
                            SportLevels(levels: card.levels, open: open(card), height: SportFeedMetric.levels,
                                        bottom: SportFeedMetric.levelsGap)
                                // Under the card's words, past its picture.
                                .padding(.leading, SmallCardMetric.side + SmallGameMetric.picture + SmallCardMetric.gap)
                                .padding(.trailing, SmallCardMetric.side)
                        }
                    }
                }
            case .event(let card):
                if card.item.ownPicture {
                    SmallEventCard(item: card.item, now: now, onShare: { share(card) })
                } else {
                    SportEventRow(item: card.item, underDay: underDay.contains(card.id)) { share(card) }
                }
            case .news(let news):
                TownNewsCard(news: news, inset: TownFeedMetric.cardInset, nextdoor: true, opensPost: true)
                    .padding(.top, TownFeedMetric.cardGap)
            }
        }
    }

    /// The rows under a day's words, which already say the day.
    private var underDay: Set<String> {
        var under = false, ids = Set<String>()
        for row in rows {
            switch row {
            case .day: under = true
            case .head: under = false
            default: if under { ids.insert(row.id) }
            }
        }
        return ids
    }

    /// The game's newest score while the page holds it (`LiveGames`).
    private func newest(_ item: FeedCardItem) -> FeedCardItem {
        guard let game = live?.game(item) else { return item }
        var item = item
        item.game = game
        return item
    }

    private func open(_ card: SportCard) -> Binding<Bool> {
        Binding { opened.contains(card.id) } set: { if $0 { opened.insert(card.id) } else { opened.remove(card.id) } }
    }

    private func share(_ card: SportCard) { ShareCenter.shared.present(.event(newest(card.item))) }
}

/// A varsity game's lower games, at its card's foot: one ink line, "JV, C-squad · 5:45 PM", whose tap opens a row for
/// each in place and folds them again, as a repeat's "+24 more dates" does (`PlaceEventList`). One alone is the line, and
/// its tap opens the game.
struct SportLevels: View {
    let levels: [SportLevel]
    @Binding var open: Bool
    /// The line's own height; its tap is 44 pt tall all the same.
    let height: CGFloat
    /// Under the line, and under the rows once they're open, to the divider.
    var bottom: CGFloat = 0
    @Environment(Opener.self) private var opener: Opener?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let folds = levels.count > 1
        VStack(alignment: .leading, spacing: 0) {
            Button {
                guard folds else { return show(levels[0]) }
                Haptics.selection()
                withAnimation(reduceMotion ? nil : Motion.bentoExpand) { open.toggle() }
            } label: {
                line(folds: folds)
            }
            .buttonStyle(.press(.dim))
            .accessibilityLabel(levels.flatMap { [$0.name, $0.item.startTime] }.compactMap { $0 }.joined(separator: ", "))
            .accessibilityHint(folds ? (open ? "Hides each game" : "Shows each game") : "")
            .padding(.bottom, bottom)
            if folds && open {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(levels) { level in
                        Button { show(level) } label: { FoldedRow(words: level.name, after: level.item.startTime) }
                            // Its shade stops at the divider, where the fold cuts the rows.
                            .buttonStyle(.press(.softRow(reach: CGSize(width: Press.rowReach.width, height: 0))))
                            .accessibilityLabel([level.item.title, level.item.startTime].compactMap { $0 }.joined(separator: ", "))
                    }
                }
                // Fades in place as the list grows under it, as a repeat's dates do.
                .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .bottom) { Rectangle().fill(Hue.hairline).frame(height: SmallCardMetric.divider) }
        // The rows show as the fold makes room for them, cut at the divider, never over the next card; the sides leave a
        // pressed row's shade its reach.
        .padding(.horizontal, Press.rowReach.width)
        .clipped()
        .padding(.horizontal, -Press.rowReach.width)
    }

    private func line(folds: Bool) -> some View {
        let words = SportLevel.line(levels)
        return HStack(spacing: PlaceEventsMetric.lineGap) {
            // On a narrow phone the names alone, whole on the lines they take (taste/town.md 2026-11-06); a level's own row
            // has its time.
            ViewThatFits(in: .horizontal) {
                if let time = words.time { Text("\(words.names) · \(time)").lineLimit(1) }
                Text(words.names).multilineTextAlignment(.leading)
            }
            .font(.sansSemibold(15))
            .foregroundStyle(Hue.ink)
            if folds {
                Image(systemName: "chevron.down")
                    .font(.sansSemibold(12))
                    .foregroundStyle(Hue.weekday)
                    .rotationEffect(.degrees(open ? 180 : 0))
            } else {
                // It opens the game, so it ends as the rows do (Jesse, 2027-01-01).
                Spacer(minLength: 0)
                FoldedRow.chevron
            }
        }
        .frame(maxWidth: .infinity, minHeight: height, alignment: .leading)
        .contentShape(TapArea())
    }

    private func show(_ level: SportLevel) { opener?.open(.event(level.item)) }
}

/// A day's words, the day in ink and the slash and what follows in the weekday's grey ("Today / Wednesday"), or a
/// part's head ("Events", "Teams").
struct SportFeedHead: View {
    let words: String
    var after: String?

    var body: some View {
        Group {
            if let after {
                Text("\(Text(words).foregroundStyle(Hue.ink)) \(Text("/ \(after)").foregroundStyle(Hue.weekday))")
                    .accessibilityLabel("\(words), \(after)")
            } else {
                Text(words).foregroundStyle(Hue.ink)
            }
        }
        .font(.sansBold(20))
        .lineLimit(1)
        .accessibilityAddTraits(.isHeader)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, SmallCardMetric.side)
        .padding(.top, SportFeedMetric.dayTop)
        .padding(.bottom, SportFeedMetric.dayBottom)
    }
}

/// An Event with no photo of its own (Jesse's pick A, 2026-12-30): the small game card's row with the Event page's date
/// tile in the picture's place, the month in red over the day, then the title and its day, time and place on one line.
/// It holds still under a finger as every Town card does; a tap opens the Event page, a hold Apple's menu with Share.
struct SportEventRow: View {
    let item: FeedCardItem
    /// Under a day's words: the line leaves the weekday out.
    var underDay = false
    let onShare: () -> Void
    @Environment(Opener.self) private var opener: Opener?
    @State private var menuPresented = false

    var body: some View {
        HStack(alignment: .top, spacing: SmallCardMetric.gap) {
            Group {
                if let tile = EventPage.dateTile(item) {
                    EventDateTile(month: tile.month, day: tile.day)
                        .scaleEffect(SmallGameMetric.picture / EventLook.musicTile)
                }
            }
            .frame(width: SmallGameMetric.picture, height: SmallGameMetric.picture)
            .padding(.bottom, SmallGameMetric.bottom)
            VStack(alignment: .leading, spacing: 0) {
                Text(item.title)
                    .font(.sansBold(17))
                    .foregroundStyle(Hue.ink)
                    .lineLimit(1)
                    .frame(minHeight: SmallGameMetric.titleLine)
                // Whole on the lines it takes, never cut (taste/town.md 2026-11-06).
                Text(Self.line(item, underDay: underDay))
                    .font(.sansSemibold(15))
                    .foregroundStyle(Hue.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(minHeight: SmallGameMetric.statusLine)
            }
            .frame(maxWidth: .infinity, minHeight: SmallGameMetric.picture, alignment: .leading)
            .padding(.bottom, SmallGameMetric.bottom)
            .overlay(alignment: .bottom) {
                Rectangle().fill(Hue.hairline).frame(height: SmallCardMetric.divider)
            }
            .padding(.trailing, SmallCardMetric.side)
        }
        .padding(.top, SmallGameMetric.top)
        .padding(.leading, SmallCardMetric.side)
        .contentShape(Rectangle())
        .onTapGesture { opener?.open(.event(item)) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(item.title), \(Self.line(item, underDay: underDay))")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { opener?.open(.event(item)) }
        .modifier(TownCardHold(id: item.id, hostName: item.hostName, why: item.why, share: onShare,
                               story: { SharePayload.event(item).story }, report: item.why == nil ? nil : $menuPresented,
                               event: item))
        .modifier(FeedCardMenuSheet(isPresented: $menuPresented, item: item, report: item.image.report(place: item.whereLine)))
    }

    /// "Tue · 7 PM · Kennedy Community School"; under a day's words "7 PM · Kennedy Community School".
    static func line(_ item: FeedCardItem, underDay: Bool = false) -> String {
        [underDay ? nil : item.when.map { Town.format($0.start, "EEE") }, item.startTime, item.location]
            .compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
    }
}
