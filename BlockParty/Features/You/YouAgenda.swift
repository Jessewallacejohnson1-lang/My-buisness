//
//  YouAgenda.swift
//  Block Party — the You tab's Agenda: every Event the neighbour is Going to on the day
//  picked on the Calendar (BP app docs/plans/you-tab). Daily's Agenda cards, moved here
//  when the Agenda left Daily (Jesse, 2026-10-10), without the day rail beside them: the
//  Calendar above says the day.
//

import SwiftUI

enum AgendaMetric {
    /// MEASURED from Jesse's Reference for Daily's Agenda: Airbnb's trip day plan
    /// (`references/daily-agenda/airbnb-day-plan.jpg` in the BP app folder, an @3x 393pt
    /// screen). Each card: 80pt tall, a 64pt picture 8pt in, the text 16pt after it. The
    /// corners are tokens: the Reference's round 13.5 card and 10.5 picture read as
    /// `Radius.tile` and `Radius.button`, which are continuous and so look smaller than
    /// their numbers.
    static let row: CGFloat = 80
    static let photo: CGFloat = 64
    static let photoInset: CGFloat = 8
    static let textGap: CGFloat = 16
    /// Above and below the text, so a closed card's two lines sit centred on the photo
    /// as the Reference's one line does, and an open card grows only downward.
    static let textInset: CGFloat = 14
    /// Between the cards. Picked: the Reference's gap from the trip card above to its
    /// first row, since its rows never sit back to back.
    static let rowGap: CGFloat = 12
    /// Room the open card keeps on its right for the arrow.
    static let arrowRoom: CGFloat = 22
    /// The next plan's "In 2 days" pill, and the empty line's room above and below it over that
    /// card: the mock Jesse approved (you-tab 11, https://claude.ai/artifact/XqbVLhDiEH78VNfTz7NnDw),
    /// MEASURED in its render, 24.7pt from the label's ink to the line's and 16 on to the card.
    static let pill: CGFloat = 26
    static let pillSide: CGFloat = 10
    /// The suggestion's "Tomorrow" after its time: the mock Jesse said yes to (first-look 06), 6 after the time,
    /// 8 by 2 around the word.
    static let tagGap: CGFloat = 6
    static let tagSide: CGFloat = 8
    static let tagTop: CGFloat = 2
    static let lineAboveNext: CGFloat = 6
    static let lineBelowNext: CGFloat = 3
    /// Find Events under an empty list's line: Instagram's empty posts tab (BP app
    /// `references/you-empty-tabs/instagram-empty-posts-tab.jpg`, 1179 px = 393 pt), MEASURED: its button 42 pt
    /// tall, 16 pt under the grey line.
    static let findHeight: CGFloat = 42
    static let findAbove: CGFloat = 16
    /// Room the pager keeps above and below the cards so it doesn't cut off their shadow
    /// (`CardShadow`: a 10pt blur, 4pt down).
    static let shadowAbove: CGFloat = 6
    static let shadowBelow: CGFloat = 14
}

/// You's Agenda as pages, one per day in `pages`, that the finger swipes between (ticket 12):
/// Apple's paging scroll, as the Event page's photos page, so it follows the finger, flicks,
/// bounces at the ends and can be caught mid-slide. A page that settles picks its day, as a tap
/// on the Calendar does; a tap there jumps here at once. The pager is as tall as the day it
/// shows, and between two days its height follows the finger, so nothing below is cut off or
/// jumps (Jesse, ticket 12 Check-in 1).
struct AgendaPager<Page: View>: View {
    let pages: [Date]
    let day: Date
    let pick: (Date) -> Void
    /// How a page asked for from outside arrives: at once (nil, You's Calendar), or sliding (Search's months).
    var jump: Animation?
    @ViewBuilder let page: (Date) -> Page
    @State private var heights: [Date: CGFloat] = [:]
    @State private var travel: AgendaTravel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(pages: [Date], day: Date, pick: @escaping (Date) -> Void, jump: Animation? = nil,
         @ViewBuilder page: @escaping (Date) -> Page) {
        self.pages = pages
        self.day = day
        self.pick = pick
        self.jump = jump
        self.page = page
        _travel = State(initialValue: AgendaTravel(page: CGFloat(pages.firstIndex(of: day) ?? 0)))
    }

    // No `scrollPosition(id:)`: it holds the scroll on its page whenever the layout changes, and the
    // height changing under the finger made every swipe spring back to the first page.
    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: 0) {
                    ForEach(pages, id: \.self) { date in
                        page(date)
                            .padding(.horizontal, YouMetric.side)
                            .padding(.top, AgendaMetric.shadowAbove)
                            .padding(.bottom, AgendaMetric.shadowBelow)
                            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height in
                                // A card opening or closing: the pager grows on the card's own spring,
                                // so what's below moves with it. The first measure lands at once, and so does a
                                // page's first real one after standing in as nothing (Search's far days).
                                withAnimation((heights[date] ?? 0) == 0 || reduceMotion ? nil : Motion.bentoExpand) {
                                    heights[date] = height
                                }
                            }
                            .containerRelativeFrame(.horizontal)
                            // VoiceOver reads the day shown; the Calendar takes it to another.
                            .accessibilityHidden(date != day)
                            .id(date)
                    }
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.paging)
            .onScrollGeometryChange(for: CGFloat.self) { geometry in
                geometry.contentOffset.x / max(geometry.containerSize.width, 1)
            } action: { _, page in travel.page = page }
            // Only where it comes to rest: the ring and the tick follow the settled day, never a
            // page passing under the finger.
            .onScrollPhaseChange { _, phase in
                guard phase == .idle else { return }
                let settled = pages[min(max(Int(travel.page.rounded()), 0), pages.count - 1)]
                if settled != day { pick(settled) }
            }
            // A tapped day, and the day shown when a page comes or goes before it, jump at once.
            .onAppear { proxy.scrollTo(day, anchor: .leading) }
            .onChange(of: pages.firstIndex(of: day)) { withAnimation(jump) { proxy.scrollTo(day, anchor: .leading) } }
        }
        // The scroll itself stays as tall as its tallest page; only the frame around it follows the
        // finger. Resizing the scroll mid-flick threw it a quarter page past its page.
        .fixedSize(horizontal: false, vertical: true)
        .modifier(AgendaHeight(travel: travel, heights: pages.map { heights[$0] }))
        // The shadow room overlaps the gaps above and below, which keep their sizes.
        .padding(.top, -AgendaMetric.shadowAbove)
        .padding(.bottom, -AgendaMetric.shadowBelow)
    }
}

/// Where the pager is, in pages, written as the finger moves. Only `AgendaHeight` reads it, so
/// the swipe re-draws the height alone, not the pages or the You page.
@Observable
private final class AgendaTravel {
    var page: CGFloat

    init(page: CGFloat) { self.page = page }
}

/// The pager's height: the page shown, or between two, the share of each the finger has brought
/// in. Its own natural height (the tallest page) until every page has measured.
private struct AgendaHeight: ViewModifier {
    let travel: AgendaTravel
    let heights: [CGFloat?]

    func body(content: Content) -> some View {
        content.frame(height: height, alignment: .top).clipped()
    }

    private var height: CGFloat? {
        // Never empty: today always has a page.
        let page = min(max(travel.page, 0), CGFloat(heights.count - 1))
        let below = Int(page.rounded(.down)), above = min(below + 1, heights.count - 1)
        guard let low = heights[below], let high = heights[above] else { return nil }
        return low + (high - low) * (page - CGFloat(below))
    }
}

/// What an Agenda shows, on the You page and in You's Liked (ticket 04, inside-cards 16): two skeleton
/// cards while the first read is out, the retry when it failed, one line when there's
/// nothing, else the cards.
struct AgendaList: View {
    /// nil until the first read lands.
    let events: [DailyEvent]?
    let failed: Bool
    let empty: String
    /// What VoiceOver says over the skeleton.
    let loading: String
    let now: Date
    var withDay = false
    /// The friends Going on each card: the You Agenda's, not Liked's (ticket 07).
    var faces = false
    /// An empty today's next plan, under the line with how far off it is; a tap goes to its
    /// day through `pick` (You, ticket 11).
    var next: DailyEvent?
    /// With no next plan, the day's Event of the day to Attend (first-look 06).
    var suggestion: (event: DailyEvent, tomorrow: Bool)? = nil
    var pick: (DailyEvent) -> Void = { _ in }
    let retry: () -> Void
    let open: (FeedCardItem) -> Void
    /// A Group get-together's card opens its Group page (rsvp-and-groups 09).
    var openGroup: (TownGroup) -> Void = { _ in }
    /// An empty list's way out (you-tab 16): Find Events under the line, and under the day's card when one shows.
    var find: (() -> Void)? = nil
    /// On your color's glass (BP app backlog 133): white words, frosted fills.
    @Environment(\.pageGlass) private var glass

    var body: some View {
        if let events {
            if events.isEmpty {
                let offer = next == nil ? suggestion : nil
                let alone = next == nil && offer == nil
                VStack(spacing: AgendaMetric.rowGap) {
                    Text(empty)
                        .font(.sans(15))
                        .foregroundStyle(glass.greyWords)
                        .frame(maxWidth: .infinity)
                        .padding(.top, alone ? YouMetric.emptyLine : AgendaMetric.lineAboveNext)
                        .padding(.bottom, alone ? (find == nil ? YouMetric.emptyLine : 0) : AgendaMetric.lineBelowNext)
                    if let offer {
                        AgendaSuggestion(event: offer.event, tomorrow: offer.tomorrow, now: now, open: open)
                    }
                    if let next {
                        Button { pick(next) } label: {
                            AgendaCard(event: next, now: now, withDay: true, friends: [], open: false,
                                       pill: next.startsLabel(now: now))
                        }
                        .buttonStyle(.press(.squish))
                        // Every other card opens its Event; this one turns the Calendar. A working word.
                        .accessibilityHint("Shows that day")
                    }
                    if let find {
                        FindButton(title: "Find Events", action: find)
                            .padding(.horizontal, YouMetric.findSide - YouMetric.side)
                            .padding(.top, AgendaMetric.findAbove - AgendaMetric.rowGap)
                            .padding(.bottom, YouMetric.emptyLine)
                    }
                }
            } else {
                AgendaCards(events: events, now: now, withDay: withDay, faces: faces, open: open, openGroup: openGroup)
            }
        } else if failed {
            SectionFailedLine(side: 0, ink: glass.words, lineInk: glass.greyWords) { retry() }
        } else {
            VStack(spacing: AgendaMetric.rowGap) {
                ForEach(0..<YouMetric.skeletonCards, id: \.self) { _ in
                    SkeletonBlock(cornerRadius: Radius.tile).frame(height: AgendaMetric.row)
                }
            }
            .shimmering()
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(loading)
        }
    }
}

/// The cards, soonest first. A tap opens a card in place; a tap on the open card opens
/// its event page through `open`. One card is open at a time, and it is still open when
/// you come back from the page. The page owns the push, not these cards: leaving the
/// day's last Event from its page empties the day, and a push held here would close it.
struct AgendaCards: View {
    let events: [DailyEvent]
    let now: Date
    /// The time line says the day too ("Sat, Oct 17 · Noon"), for a list that spans days.
    var withDay = false
    var faces = false
    let open: (FeedCardItem) -> Void
    var openGroup: (TownGroup) -> Void = { _ in }
    /// A Group Calendar's day list for its Admin: a long press on one of the Group's own Events takes it off.
    var takeOff: TakeOff? = nil
    @State private var openID: String?
    /// Each game's newest score while this list shows it, as the Town card and the Event page have it (`LiveGames`), so
    /// a game's Agenda card and its page never disagree (backlog 47).
    @Environment(LiveGames.self) private var live: LiveGames?
    @State private var holder = "agenda-" + UUID().uuidString

    struct TakeOff {
        let ids: Set<String>
        let ask: (FeedCardItem) -> Void
    }
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver

    var body: some View {
        VStack(spacing: AgendaMetric.rowGap) {
            ForEach(events.map(newest)) { event in
                Button { tap(event) } label: {
                    AgendaCard(event: event, now: now, withDay: withDay,
                               friends: faces ? event.item.friendsGoing : [], open: openID == event.id)
                }
                .buttonStyle(.press(AgendaCard.press(event)))
                .modifier(GroupCardMenu(event: event, takeOff: takeOff))
            }
        }
        .onAppear { live?.hold(holder, events.map(\.item)) }
        .onChange(of: events.map(\.item)) { _, items in live?.hold(holder, items) }
        .onDisappear { live?.hold(holder, []) }
    }

    /// The event with its game's newest score.
    private func newest(_ event: DailyEvent) -> DailyEvent {
        guard let game = live?.game(event.item) else { return event }
        var event = event
        event.item.game = game
        return event
    }

    /// A card's time: "Now" while it's on, "In 20 min" within the hour before (spoken "Starts in 20 minutes",
    /// BP app happening-now 07), else its time, or with `withDay` the Town card's when line from the organizer's
    /// own time ("Tonight · 7 PM"; an all-day Event shows only its day), and how VoiceOver reads it ("Saturday,
    /// October 17 at Noon"). Beside the next plan's pill it's always the date, so "Tomorrow" never shows twice,
    /// and never a countdown, which the pill already says.
    static func when(_ event: DailyEvent, now: Date, withDay: Bool, pill: String?) -> (text: String, spoken: String) {
        let row = event.row(now)
        if pill == nil, event.group == nil, case .soon(let soon) = row { return (soon.text, soon.spoken) }
        let on = if case .on = row { true } else { false }
        if withDay, !on,
           let line = FeedWhenLine(eventDate: event.item.eventDate, startTime: event.item.startTime,
                                   now: now, relative: pill == nil) {
            return (line.text, line.spoken)
        }
        let time = event.startTime(now: now), spoken = on ? FeedWhenLine.now.spoken : time
        // A Group get-together says whose it is: its title is only "Meeting" or "Bingo" (rsvp-and-groups 09).
        if let group = event.group { return ("\(time) · \(group.name)", "\(spoken), \(group.name)") }
        return (time, spoken)
    }

    /// What VoiceOver reads for a card, the words page's `agenda-friends-vo`: "Trivia Night,
    /// 7 PM, Anna and Ben are going", the Town card's friends line after the time, then what an
    /// open card adds.
    static func spoken(title: String, when: String, friends: [String], more: String) -> String {
        [title, when, RSVPWords.friendsLine(friends, bar: false), more]
            .compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: ", ")
    }

    /// VoiceOver reads the whole card at once, so its first tap opens the page.
    private func tap(_ event: DailyEvent) {
        if openID == event.id || voiceOver {
            if let group = event.group { openGroup(group) } else { open(event.item) }
        } else {
            withAnimation(reduceMotion ? nil : Motion.bentoExpand) { openID = event.id }
        }
    }
}

/// One card: the event's square photo, when it starts, and the title on one line.
/// Open, the title runs in full, the time runs to the end, the place shows, and an
/// arrow says another tap goes further.
private struct AgendaCard: View {
    let event: DailyEvent
    let now: Date
    let withDay: Bool
    /// Friends Going, the Town card's faces at the right of a closed card (ticket 07); an open
    /// card's arrow takes their place (Jesse, ticket 07 Check-in 1).
    let friends: [FeedFriend]
    let open: Bool
    /// How far off it is ("In 2 days"), at the right in place of the faces: the next plan's
    /// card (ticket 11).
    var pill: String?
    /// A grey pill after the time ("Tomorrow"), and room kept at the right for Attend: the suggestion (first-look 06).
    var tag: String? = nil
    var room: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// On your color's glass (BP app backlog 133): white words, frosted fills.
    @Environment(\.pageGlass) private var glass

    var body: some View {
        if let game = AgendaGameCard.game(of: event) {
            AgendaGameCard(event: event, game: game, now: now, when: when, friends: friends, open: open,
                           pill: pill, tag: tag, room: room, until: until)
        } else {
            plain
        }
    }

    private var plain: some View {
        let started = event.isNow(now)
        let card = RoundedRectangle(cornerRadius: Radius.tile, style: .continuous)
        return HStack(alignment: .top, spacing: AgendaMetric.textGap) {
            if let group = event.group {
                Color.clear
                    .frame(width: AgendaMetric.photo, height: AgendaMetric.photo)
                    .overlay { PhotoOr(event.photo, whole: 0) { YouGroupPicture(group: group, side: AgendaMetric.photo) } }
                    .pictureGrows()
                    .clipShape(RoundedRectangle(cornerRadius: Radius.button, style: .continuous))
            } else {
                EventSquare(event: event, size: AgendaMetric.photo, corner: Radius.button, ground: glass.tile, loading: Hue.ink)
            }
            // Opening only adds below: the time and the title's first line stay put.
            VStack(alignment: .leading, spacing: 0) {
                // The Town card's "Happening now" pill while it's on (BP app happening-now 08).
                ZStack(alignment: .leading) {
                    if started {
                        HappeningNow(item: event.item, onPicture: false).transition(.opacity)
                    } else {
                        HStack(spacing: AgendaMetric.tagGap) {
                            Text(when.text)
                                .font(.sans(13))
                                .foregroundStyle(glass.greyWords)
                            if let tag {
                                Text(tag)
                                    .font(.sansSemibold(12))
                                    .foregroundStyle(glass.greyWords)
                                    .padding(.horizontal, AgendaMetric.tagSide)
                                    .padding(.vertical, AgendaMetric.tagTop)
                                    .background(Capsule().fill(glass.tile))
                            }
                        }
                        .padding(.trailing, room)
                        .transition(.opacity)
                    }
                }
                .animation(reduceMotion ? nil : Motion.smooth, value: started)
                title
                if open {
                    VStack(alignment: .leading, spacing: 0) {
                        // A get-together's end isn't known: never an invented one (rsvp-and-groups 09).
                        if let until { Text(until) }
                        if let place = event.item.location { Text(place) }
                    }
                    .font(.sans(13))
                    .foregroundStyle(glass.greyWords)
                    .padding(.trailing, AgendaMetric.arrowRoom)
                    .transition(.opacity)
                }
            }
            .multilineTextAlignment(.leading)
            .padding(.vertical, AgendaMetric.textInset)
            .frame(maxWidth: .infinity, minHeight: AgendaMetric.photo, alignment: .topLeading)
            if let pill {
                // Centred on the photo, as far in from the card's edge as the faces.
                Text(pill)
                    .font(.sansSemibold(13))
                    .foregroundStyle(glass.words)
                    .lineLimit(1)
                    .fixedSize()
                    .padding(.horizontal, AgendaMetric.pillSide)
                    // Grows with a larger text size rather than spilling out.
                    .frame(minHeight: AgendaMetric.pill)
                    .background(Capsule().fill(glass.tile))
                    .frame(height: AgendaMetric.photo)
                    .padding(.trailing, AgendaMetric.textGap - AgendaMetric.photoInset)
            }
        }
        .padding(AgendaMetric.photoInset)
        .overlay(alignment: .trailing) {
            Image(systemName: "chevron.right")
                .font(.sansSemibold(13))
                .foregroundStyle(glass.greyWords)
                .padding(.trailing, AgendaMetric.textGap)
                .opacity(open ? 1 : 0)
                .scaleEffect(open ? 1 : 0.6)
        }
        .overlay(alignment: .trailing) {
            // A read that brings other friends fades the faces over, never pops them.
            if !friends.isEmpty {
                FriendFaces(friends: friends, ring: glass?.gap ?? Hue.surface)
                    .id(friends)
                    .transition(.opacity)
                    .padding(.trailing, AgendaMetric.textGap)
                    .opacity(open ? 0 : 1)
            }
        }
        .animation(reduceMotion ? nil : Motion.smooth, value: friends)
        // The lines an opening card adds start at their final place; this keeps them
        // inside the card while it grows to reach them.
        .clipShape(card)
        .background {
            if glass == nil {
                card.fill(Hue.surface)
                    .modifier(CardShadow())
                    .overlay { card.strokeBorder(Hue.hairline, lineWidth: 0.5) }
            } else {
                // Frosted on glass, as a neighbour's Going card: white at 10%, a white rim at 18%, no lift.
                card.fill(Hue.glassInk.opacity(GlassMetric.card))
                    .overlay { card.strokeBorder(Hue.glassInk.opacity(GlassMetric.cardRim), lineWidth: 0.5) }
            }
        }
        .contentShape(card)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(AgendaCards.spoken(title: event.item.title,
                                               when: [when.spoken, pill, tag].compactMap { $0 }.joined(separator: ", "),
                                               friends: friends.map(\.name), more: more))
    }

    /// What the closed title leaves on its right for the faces: their width and their inset from
    /// the card's edge. The text already stops the card's inset short of that edge, so that much
    /// is left between the title and the faces.
    private var facesRoom: CGFloat {
        guard !friends.isEmpty else { return room }
        // `FriendFaces`, set in from the card's edge as far as the arrow, so they sit where it comes in.
        let step = FriendFaces.side - FriendFaces.overlap
        let faces = FriendFaces.side + step * CGFloat(min(friends.count, 3) - 1)
        return faces + AgendaMetric.textGap
    }

    private var when: (text: String, spoken: String) {
        AgendaCards.when(event, now: now, withDay: withDay, pill: pill)
    }

    /// A card with no photo on it keeps its squish (framed-card 04): a game never shows one (backlog 47).
    static func press(_ event: DailyEvent) -> Press {
        AgendaGameCard.game(of: event) == nil && (event.squarePhoto != nil || YouGroupPicture.isPhoto(event.group))
            ? .picture(corner: Radius.tile) : .squish
    }

    /// "Until 9 PM" (or "Until 1 AM", tonight's small hours), or "Until Sat" / "Until Dec 14" when its last day is
    /// another day than it starts (`EventWhen.lastDay`), as the map and Search say it (Jesse, 2026-12-02, BP app
    /// backlog 20). A get-together's end isn't known: none.
    private var until: String? {
        guard event.timed, event.group == nil else { return nil }
        let when = EventWhen(start: event.starts, end: event.when?.end ?? event.ends, timed: true)
        return "Until " + when.until(event.starts)
    }

    /// What the open card adds, and VoiceOver always reads: "Until 11 AM, Lake Wobegon
    /// Trailhead". "Until" is a working word, from the mockup Jesse picked; he writes
    /// the final ones.
    private var more: String {
        [until, event.item.location]
            .compactMap { $0 }.joined(separator: ", ")
    }

    /// The title, cut to one line until the card opens. The whole title fades in over
    /// the cut one while its frame grows down from the first line. It always leaves the
    /// arrow its room, so no width changes mid-spring and the words never reflow.
    private var title: some View {
        let text = Text(event.item.title).font(.sansSemibold(15)).foregroundStyle(glass.words)
        return ZStack(alignment: .topLeading) {
            text.lineLimit(1).padding(.trailing, facesRoom).opacity(open ? 0 : 1)
            text.fixedSize(horizontal: false, vertical: true)
                .padding(.trailing, AgendaMetric.arrowRoom)
                .frame(height: open ? nil : 0, alignment: .top)
                .clipped()
                .opacity(open ? 1 : 0)
        }
    }
}

/// An empty day's one suggestion, under "Nothing planned" when no next plan shows (first-look 06): the day's Event
/// of the day as an Agenda card, Attend at its right. A tap opens its page; Attend makes it a plan, so the day fills
/// and the card goes.
private struct AgendaSuggestion: View {
    let event: DailyEvent
    let tomorrow: Bool
    let now: Date
    let open: (FeedCardItem) -> Void
    @Environment(RealLifeActions.self) private var actions
    @State private var attendWidth: CGFloat = 0
    /// The card's own button is down: the card moves with Attend on it.
    @State private var pressed = false

    var body: some View {
        Button { open(event.item) } label: {
            AgendaCard(event: event, now: now, withDay: false, friends: [], open: false,
                       tag: tomorrow ? "Tomorrow" : nil, room: attendWidth + AgendaMetric.textGap)
        }
        .buttonStyle(PressReport(down: $pressed))
        .overlay(alignment: .trailing) {
            if let words = actions.rsvp(event.item) {
                AttendPill(item: event.item, words: words, onInvite: { ShareCenter.shared.present(.event(event.item)) },
                           white: true)
                    .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { attendWidth = $0 }
                    .padding(.trailing, AgendaMetric.textGap - AgendaMetric.photoInset)
            }
        }
        .press(AgendaCard.press(event), down: pressed)
    }
}

/// A long press on a Group get-together's card takes it off your Agenda (rsvp-and-groups 09: the
/// Group page has no switch, Jesse 2026-11-13). Apple's own menu. An Event's card has one only on a Group Calendar,
/// for its Admin: Remove event (start-a-group, SPEC decision 8).
private struct GroupCardMenu: ViewModifier {
    let event: DailyEvent
    let takeOff: AgendaCards.TakeOff?

    func body(content: Content) -> some View {
        // It lifts in its own round corners.
        menu(content.contentShape(.contextMenuPreview, RoundedRectangle(cornerRadius: Radius.tile, style: .continuous)))
    }

    @ViewBuilder private func menu(_ content: some View) -> some View {
        if let group = event.group, let meeting = event.meeting {
            content.contextMenu {
                // A working line.
                Button("Remove from Agenda", systemImage: "calendar.badge.minus", role: .destructive) {
                    GroupAgenda.shared.remove(group, meeting)
                }
            }
        } else if event.group == nil, let takeOff, takeOff.ids.contains(event.item.id) {
            content.contextMenu {
                Button("Remove event", systemImage: "trash", role: .destructive) { takeOff.ask(event.item) }
            }
        } else {
            content
        }
    }
}

/// An empty tab's one button on You (you-tab 16): the app's ink pill across the width, Instagram's "Create" under its
/// empty posts tab, 36 pt from the screen's sides (`YouMetric.findSide`).
struct FindButton: View {
    let title: String
    let action: () -> Void
    /// On your color's glass (BP app backlog 133): white words, frosted fills.
    @Environment(\.pageGlass) private var glass

    var body: some View {
        Button {
            Haptics.selection()
            action()
        } label: {
            Text(title)
                .font(.displaySemi(15))
                .foregroundStyle(glass == nil ? Hue.surface : Hue.ink)
                .lineLimit(1)
                .frame(maxWidth: .infinity, minHeight: AgendaMetric.findHeight)
                .background(glass.words, in: Capsule())
                // 42 pt drawn, 44 pt to the finger.
                .contentShape(Rectangle().inset(by: (AgendaMetric.findHeight - PageMetric.tapMin) / 2))
        }
        .buttonStyle(.press(.squish))
    }
}
