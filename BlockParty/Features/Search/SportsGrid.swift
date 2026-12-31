//
//  SportsGrid.swift
//  Block Party — Search's Sports and Schools chips (BP app school-search 04, 10): "BlockParty. Sports" where Apple
//  Sports has its logo and "Sports", on the app's dark colours. Sports holds the sports in Apple's discs, three to a
//  row, this season's first; a sport opens its own feed (`SportPage`, school-search 15). Schools holds every local school's logo in
//  the same discs, colleges first, then high schools, then Kennedy; a disc opens the school's page (`TeamPage`). Each is
//  the page its Search tile pushes (BP app backlog 89).
//  Mocks: `references/school-search/sports-bp-mock-2.html` (version 8), `references/sports-first/mock.html`.
//

import SwiftUI

nonisolated extension SearchMetric {
    // The Sports chip (school-search 04): "BlockParty. Sports" where Apple Sports has its logo and "Sports", on the
    // app's dark colours. The mock Jesse picked (`references/school-search/sports-bp-mock-2.html`, version 8),
    // measured at 3x beside Apple Sports (`mobbin/1.jpg`), from a 59 pt safe area: the wordmark 35 pt tall and
    // "Sports" 34 pt, 9 pt apart on one baseline 26 pt down; the field 54-97, the chips 109-143, the first disc 167.
    static let sportsWordmark: CGFloat = 35.2
    /// The title's room above the field, and how far the wordmark sits up off that room's foot (tuned on the build so
    /// the baseline lands 26 pt down; 1 pt more once the word beside it went, backlog 44, so the wordmark stays put).
    static let sportsTitle: CGFloat = 37
    static let sportsTitleLift: CGFloat = 3.3
    static let sportsFieldTop: CGFloat = 17
    static let sportsFieldHeight: CGFloat = 43
    static let sportsFieldIconLead: CGFloat = 14
    static let sportsFieldIconGap: CGFloat = 8
    /// The magnifier and the prompt.
    static let sportsFieldGlyph: CGFloat = 17
    /// Apple's field and chips sit 8 pt in; the words over them keep the page's 16.
    static let sportsSide: CGFloat = 8
    static let sportsChipsTop: CGFloat = 9
    /// Every chip's glass is ink at 5%, the field's at 7%.
    static let sportsChipGlass: Double = 0.05
    static let sportsFieldGlass: Double = 0.07
    /// The warm-grey fade from the top, to paper by 440 pt, through its middle shade at 240 pt.
    static let sportsFade: CGFloat = 440
    static let sportsFadeMid: CGFloat = 240
    /// Apple's discs (`mobbin/1.jpg`): 80 pt, three to a row 154 pt apart (a 132 pt cell and 22 under it), the logo
    /// in a 45 pt box, the name 8 pt under the disc. The first sits 24 pt under the chips.
    static let discTop: CGFloat = 24
    static let disc: CGFloat = 80
    static let discLogo: CGFloat = 45
    static let discCell: CGFloat = 132
    static let discRowGap: CGFloat = 22
    static let discNameGap: CGFloat = 8
    static let discSkeletonName: CGFloat = 12
    /// A team's second line under its school (Boys, Girls): the mock's fainter grey, the secondary ink at 62%.
    static let discDetailInk: Double = 0.62
    /// A pressed disc sinks to the mock's 90%, its name holding still.
    static let discSink: CGFloat = 0.9
    /// Everything above every pill's content, from the safe area's top (search-titles 02).
    static let sportsHeadHeight: CGFloat = sportsTitle + sportsFieldTop + sportsFieldHeight + sportsChipsTop
        + chipsHeight + headBottom
}

/// Search's header for each pill: "BlockParty." and the pill's word over a round field and the pills, in Sports' dark
/// colours (school-search 04) or the Event calendar's light ones (five-tabs 10) on every other pill (BP app
/// search-titles 02). Every size is the Sports one's (`SearchMetric.sports*`); this holds the words and colours that differ.
struct SearchHead {
    /// The word after "BlockParty.".
    let word: String
    let prompt: String
    /// The prompt and the magnifier.
    let faint: Color
    let chipGlass: Glass
    /// The selected pill's words, the page's paper inside ink.
    let chipWordsOn: Color

    /// Each pill's: its word and prompt (Jesse, search-titles, 2026-11-15), Sports alone dark.
    static func of(_ chip: SearchChip) -> SearchHead {
        switch chip {
        case .all: light(word: "Search", prompt: "Search")
        case .calendar: light(word: "Calendar", prompt: "Events")
        case .businesses: light(word: "Businesses", prompt: "Businesses")
        case .sports: sports
        case .schools: schools
        case .events: light(word: "Events", prompt: "Events")
        }
    }

    /// Apple Sports' on the app's dark colours: a capsule of glass for the field, every pill glass, the prompt and
    /// magnifier in the dark ramp's grey.
    static let sports = SearchHead(
        word: "Sports", prompt: "Sports and teams", faint: Hue.inkSecondary,
        chipGlass: .regular.tint(Hue.ink.opacity(SearchMetric.sportsChipGlass)), chipWordsOn: Hue.paper)

    /// Sports' own, with its word (school-search 10).
    static let schools = SearchHead(
        word: "Schools", prompt: "Schools and teams", faint: sports.faint, chipGlass: sports.chipGlass,
        chipWordsOn: sports.chipWordsOn)

    /// The Event calendar's (five-tabs 10), now every light pill's: the Sports header's shape, a round field and the
    /// pills in Search's own light colours (Jesse: "make it a lighter theme").
    /// Its pills stay plain; its field is Sports' glass, as every pill's is (`SearchPage.field`).
    private static func light(word: String, prompt: String) -> SearchHead {
        SearchHead(word: word, prompt: prompt, faint: Hue.searchFaint, chipGlass: .identity, chipWordsOn: Hue.surface)
    }
}

/// "BlockParty." alone at the top left of every pill, where Apple Sports has its logo (school-search 04); the pill's
/// word after it went (BP app backlog 44, Jesse 2026-12-10: "i want the page words gone"). No yellow on the screen.
struct SportsTitle: View {
    /// The pill's word (Search, Calendar, Businesses, Sports or Events), for VoiceOver only.
    let word: String
    /// Where the wordmark starts: past your Profile's button on Search's head (you-tab 18), else the page's side.
    var lead: CGFloat = SearchMetric.side

    var body: some View {
        BlockPartyWordmark(height: SearchMetric.sportsWordmark)
            .foregroundStyle(Hue.ink)
            .padding(.leading, lead)
            .padding(.trailing, SearchMetric.side)
            .padding(.bottom, SearchMetric.sportsTitleLift)
            .frame(height: SearchMetric.sportsTitle, alignment: .bottomLeading)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Block Party \(word)")
            .accessibilityAddTraits(.isHeader)
    }
}

/// The Sports chip's ground: a warm grey at the top of the screen fading to the dark paper by 440 pt, the mock's
/// "darker fade" (Jesse, 2026-11-11), drawn from the screen's top wherever it shows.
struct SportsFade: View {
    private let top = Hue.sportsFadeTop
    private let mid = Hue.sportsFadeMid
    private let midAt = SearchMetric.sportsFadeMid
    private let height = SearchMetric.sportsFade

    var body: some View {
        LinearGradient(stops: [.init(color: top, location: 0),
                               .init(color: mid, location: midAt / height),
                               .init(color: Hue.paper, location: 1)],
                       startPoint: .top, endPoint: .bottom)
            .frame(height: height)
            // No smaller than offered, and no taller: a header's slice of it stays the header's height.
            .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity, alignment: .top)
            .background(Hue.paper)
            .clipped()
            // Only a picture: a gradient clipped to a header's slice still took every touch below it (five-tabs 13).
            .allowsHitTesting(false)
    }
}

/// The Schools chip (school-search 04, 10): every school's logo in Apple Sports' disc, three to a row, its short name
/// under it, colleges first; a disc opens the school's page. Shimmering discs while the schools are read.
struct SchoolsGrid: View {
    @Environment(SearchModel.self) private var model

    var body: some View {
        DiscGrid(loading: model.isLoading(.school)) {
            ForEach(model.schoolDiscs) { SchoolDisc(item: $0) }
        }
    }
}

/// The Sports chip (school-search 10, Jesse 2026-11-16: "i want sports on top then when you click into them you see
/// teams"): each sport the schools play in Apple Sports' disc, its symbol in the logo's 45 pt box, its name under it,
/// this season's first. A sport opens its own feed. Shimmering discs while the schools are read.
struct SportsGrid: View {
    @Environment(SearchModel.self) private var model

    var body: some View {
        // Today's games over the sports (BP app game-card 45).
        SportsGames()
        DiscGrid(loading: model.isLoading(.school)) {
            ForEach(model.sports) { sport in
                NavigationLink(value: sport) {
                    DiscCell(name: sport.name) {
                        SinkingDisc {
                            Image(systemName: sport.symbol)
                                .resizable()
                                .scaledToFit()
                                .foregroundStyle(Hue.ink)
                                .frame(width: SearchMetric.discLogo, height: SearchMetric.discLogo)
                        }
                    }
                }
                .buttonStyle(DiscPress())
                .accessibilityLabel(sport.name)
            }
        }
    }
}

/// A sport's own feed (BP app school-search 15; Jesse, 2026-12-30: "open up like the town page"), on the app's white
/// like Town though the Sports page before it is dark: the PageBar and the tabs on its ground, then the feed
/// (`SportFeed`), then its teams from high school up in Apple Sports' discs (school-search 10, Jesse 2026-11-16: "any
/// teams highschool and up", "Circles, like sports"), every team A to Z, each opening its team's page. The teams draw at
/// once; the feed's part shimmers while it reads and says so in one grey line when it fails. Pull to read again.
struct SportPage: View {
    let sport: SportShelf
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(LiveGames.self) private var live: LiveGames?
    @State private var model: SportFeedModel
    @State private var tab = SportFeed.Tab.all
    /// The tab the feed shows: it follows `tab` once the old cards have faded.
    @State private var shown = SportFeed.Tab.all
    @State private var leaving = false
    @State private var swap: Task<Void, Never>?
    private static let top = "top"

    init(sport: SportShelf) {
        self.sport = sport
        _model = State(initialValue: SportFeedModel(words: LocalSports.words(of: sport.name)))
    }

    var body: some View {
        let tabs = SportFeed.tabs(model.feed)
        ScrollViewReader { proxy in
            ZStack(alignment: .top) {
                Hue.paper.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        Color.clear.frame(height: 0).id(Self.top)
                        TimelineView(.everyMinute) { context in
                            feed(now: context.date)
                        }
                        .opacity(leaving ? 0 : 1)
                    }
                    .padding(.top, PageMetric.bar + SportFeedMetric.tabs + SportFeedMetric.feedTop)
                    .padding(.bottom, SearchMetric.tabBarClearance)
                }
                // Its own task: SwiftUI cancels a refresh's task as the page it refreshes changes under it (TeamPage).
                .refreshable { await Task { await model.load() }.value }
                VStack(spacing: 0) {
                    PageBar(title: sport.name) { dismiss() }
                    SportTabs(tabs: tabs, picked: tab) { pick($0, proxy: proxy) }
                }
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .task { await model.load() }
        // A picked tab a read emptied goes back to All.
        .onChange(of: tabs) { _, tabs in
            if !tabs.contains(tab) { tab = .all; shown = .all }
        }
        // Live scores come in for its games while the page shows (`LiveGames`), and stop when it goes.
        .onAppear { live?.hold("sport", liveCards) }
        .onChange(of: liveCards) { _, cards in live?.hold("sport", cards) }
        .onDisappear { live?.hold("sport", []); swap?.cancel() }
    }

    private var liveCards: [FeedCardItem] { ((model.feed?.games ?? []) + (model.feed?.scores ?? [])).map(\.item) }

    @ViewBuilder
    private func feed(now: Date) -> some View {
        LazyVStack(alignment: .leading, spacing: 0) {
            if shown != .teams {
                if let feed = model.feed {
                    SportFeedRows(rows: feed.rows(shown, now: now) { SportsGames.order($0, live: live, at: now) }, now: now)
                } else if model.failed {
                    SectionFailedLine(side: SmallCardMetric.side) { await model.load() }
                        .padding(.top, SportFeedMetric.dayTop)
                } else {
                    SchoolFeedSkeleton(count: 3, onPaper: true)
                        .transition(.opacity)
                }
            }
            if shown == .all {
                SportFeedHead(words: SportFeed.Tab.teams.rawValue)
            }
            if shown == .all || shown == .teams {
                DiscGrid(loading: false) {
                    ForEach(sport.teams) { TeamDisc(team: $0) }
                }
            }
        }
        .animation(Motion.smooth, value: model.feed == nil)
    }

    /// A tap on another tab fades the old cards out, swaps them and fades the new in at the top; a tap on the picked one
    /// goes back to the top.
    private func pick(_ picked: SportFeed.Tab, proxy: ScrollViewProxy) {
        guard picked != tab else {
            withAnimation(reduceMotion ? nil : Motion.smooth) { proxy.scrollTo(Self.top, anchor: .top) }
            return
        }
        tab = picked
        swap?.cancel()
        withAnimation(.easeOut(duration: SportFeedMetric.swapOut)) { leaving = true }
        swap = Task {
            try? await Task.sleep(for: .seconds(SportFeedMetric.swapOut))
            guard !Task.isCancelled else { return }
            shown = picked
            proxy.scrollTo(Self.top, anchor: .top)
            withAnimation(.easeOut(duration: SportFeedMetric.swapOut)) { leaving = false }
        }
    }
}

/// Apple Sports' grid: three discs to a row, 24 pt under what's above, shimmering discs while it's read.
private struct DiscGrid<Cells: View>: View {
    let loading: Bool
    @ViewBuilder let cells: Cells

    var body: some View {
        Group {
            if loading {
                grid {
                    ForEach(0..<9, id: \.self) { _ in
                        VStack(spacing: SearchMetric.discNameGap) {
                            SkeletonCircle(diameter: SearchMetric.disc)
                            SkeletonLine(height: SearchMetric.discSkeletonName)
                                .frame(width: SearchMetric.disc * 0.8)
                        }
                        .frame(maxWidth: .infinity, minHeight: SearchMetric.discCell, alignment: .top)
                    }
                }
                .shimmering()
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Loading")
                .transition(.opacity)
            } else {
                grid { cells }
                    .transition(.opacity)
            }
        }
        // The shimmering discs cross-fade into the discs (design.md, Loading).
        .animation(Motion.smooth, value: loading)
        // 24 pt from the chips' foot to the first disc.
        .padding(.top, SearchMetric.discTop - (SearchMetric.chipsHeight - SearchMetric.chipHeight) / 2
                 - SearchMetric.headBottom)
    }

    private func grid(@ViewBuilder _ cells: () -> some View) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 3), spacing: SearchMetric.discRowGap) {
            cells()
        }
        .padding(.horizontal, SearchMetric.sportsSide)
    }
}

/// A disc and the words under it, in the grid's cell: the name in the secondary ink, and a fainter second line.
private struct DiscCell<Disc: View>: View {
    let name: String
    var detail = ""
    @ViewBuilder let disc: Disc

    var body: some View {
        VStack(spacing: SearchMetric.discNameGap) {
            disc
            VStack(spacing: 0) {
                Text(name)
                    .font(.sansSemibold(13))
                    .foregroundStyle(Hue.inkSecondary)
                if !detail.isEmpty {
                    Text(detail)
                        .font(.sansSemibold(13))
                        .foregroundStyle(Hue.inkSecondary.opacity(SearchMetric.discDetailInk))
                }
            }
            .multilineTextAlignment(.center)
            .lineLimit(2)
        }
        .frame(maxWidth: .infinity, minHeight: SearchMetric.discCell, alignment: .top)
        .contentShape(Rectangle())
    }
}

/// One team on a sport's page: its school's logo in the disc, the school and what tells the team apart under it.
private struct TeamDisc: View {
    let team: SportTeam
    @Environment(SearchModel.self) private var model

    var body: some View {
        if let opens = team.item.team {
            NavigationLink(value: opens) {
                DiscCell(name: team.school, detail: team.variant) {
                    SinkingDisc { LogoInDisc(item: team.item) }
                }
            }
            .buttonStyle(DiscPress())
            .simultaneousGesture(TapGesture().onEnded { model.remember(team.item.id) })
            .accessibilityLabel(([team.school, team.item.name] + [team.town].compactMap { $0 }).joined(separator: ", "))
        }
    }
}


/// One school on the Schools chip: its logo fitted in Apple's 45 pt box on an 80 pt disc of the fill, its short
/// name under it in the secondary ink. A press sinks the disc alone, as the mock's does.
private struct SchoolDisc: View {
    let item: SearchItem
    @Environment(SearchModel.self) private var model

    var body: some View {
        if let team = item.team {
            NavigationLink(value: team) {
                DiscCell(name: team.short) {
                    SinkingDisc { LogoInDisc(item: item) }
                }
            }
            .buttonStyle(DiscPress())
            .simultaneousGesture(TapGesture().onEnded { model.remember(item.id) })
            .accessibilityLabel(item.name)
        }
    }
}

/// A school's logo fitted in Apple's 45 pt box.
private struct LogoInDisc: View {
    let item: SearchItem

    var body: some View {
        LogoDisc(logo: item.logo?.url, initial: item.initial, logoSide: SearchMetric.discLogo,
                 letter: .sansSemibold(20), disc: false)
            .frame(width: SearchMetric.discLogo, height: SearchMetric.discLogo)
    }
}

/// The disc under the finger: sinks on the app's press timing while the finger is down.
private struct SinkingDisc<Content: View>: View {
    @ViewBuilder let content: Content
    @Environment(\.discPressed) private var pressed
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        content
            .frame(width: SearchMetric.disc, height: SearchMetric.disc)
            .background(Hue.fill, in: Circle())
            .scaleEffect(pressed && !reduceMotion ? SearchMetric.discSink : 1)
            .animation(Press.animation(down: pressed, reduceMotion: reduceMotion), value: pressed)
    }
}

/// Tells the disc inside that the finger is down; the cell itself holds still.
private struct DiscPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.environment(\.discPressed, configuration.isPressed)
    }
}

private extension EnvironmentValues {
    @Entry var discPressed = false
}
