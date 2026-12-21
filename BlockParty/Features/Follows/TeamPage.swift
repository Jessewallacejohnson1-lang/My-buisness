//
//  TeamPage.swift
//  Block Party — a local school's page (BP app hello-drop 03; school-activities 02; school-search 05).
//  Opened from a game card's host picture, a school Event's host, Profile's Following list or a
//  Notification. Jesse, 2026-10-25: Apple Sports' "Follow Your Favourites" in the school's own colours,
//  "keep apples fading". Jesse, 2026-11-11: closer to Apple Sports' league page, "compressing the top and
//  using glass", with the school's events back: glass back and Follow, a small logo and name that fold into
//  the bar as you scroll, the events card, then search and the activities in dark cards; each activity's
//  star slides its row up into Following. Mock (version 2): https://claude.ai/artifact/LeS4sSai7DLT7qTqGgTYx5
//  (`references/school-search/`). Jesse, 2026-12-17 (BP app school-feed 02, Mock 4): the page is a feed of the
//  school's Events under one small row, the name left and the logo right, and a row of chips (Follow, then
//  activities) in place of the events card, the search and the activity lists; the colour fade kept.
//

import SwiftUI

/// A school's page's sizes: the picked mock's, which it read off Apple Sports' league page
/// (references/school-search/mobbin/page/p5.jpg, 3x), from the safe area's top: the bar's 44 pt glass circles 16 pt
/// in, a 28 pt logo centred 73 pt down, the name's middle 108 pt down, the first card 128 pt down, 11 pt in from the
/// screen's sides; 52 pt rows 16 pt in, 12 pt between cards. (Re-measured, Apple's own card sits 10 pt in and its
/// name is 15 pt; the mock's numbers stand until Jesse says otherwise.)
nonisolated enum SchoolMetric {
    static let side: CGFloat = 11
    static let bar: CGFloat = 44
    static let barSide: CGFloat = 16
    /// Four times the mock's 28 pt (Jesse, 2026-11-13: "make the logo larger maybe 400 percent larger").
    static let logo: CGFloat = 112
    /// The bar's foot to the logo's top.
    static let logoTop: CGFloat = 15
    /// The bar's foot to the first card: the mock's 84 pt, plus what the logo grew.
    static let top: CGFloat = 84 + 112 - 28
    static let gap: CGFloat = 12
    static let rowHeight: CGFloat = 52
    static let rowPad: CGFloat = 16
    static let star: CGFloat = 24
    static let icon: CGFloat = 24
    /// The bar's folded title stays clear of Back and of Following (16 + 111 pt).
    static let titleInset: CGFloat = 128
    /// A card's top and foot inside its corners, and the segments' inset from its sides.
    static let cardPad: CGFloat = 6
    static let segmentInset: CGFloat = 9
    static let hairline: CGFloat = 0.5
}

/// Mock 4's sizes (BP app school-feed 02; `references/school-feed/brief.md`): a 58 pt row under the clock, folding to
/// the PageBar's 44 as the page scrolls; the chips 6 pt under it; the first card 172 pt from the top of the screen.
nonisolated enum SchoolFeedMetric {
    static let row: CGFloat = 58
    static let foldedRow: CGFloat = 44
    /// Back's 44 pt target, 6 pt in from the left, as the PageBar's.
    static let backInset: CGFloat = 6
    /// The name's left edge from the screen's.
    static let nameX: CGFloat = 52
    static let name: CGFloat = 22
    /// A long name shrinks to this, then takes two lines.
    static let nameSmall: CGFloat = 18
    static let foldedName: CGFloat = 17
    static let logo: CGFloat = 40
    static let foldedLogo: CGFloat = 28
    static let logoInset: CGFloat = 16
    static let chipsTop: CGFloat = 6
    static let chip: CGFloat = 34
    /// Above and under a chip, to make its 34 pt a 44 pt target.
    static let chipReach: CGFloat = 5
    static let chipGap: CGFloat = 8
    static let chipSide: CGFloat = 16
    /// A chip's words from its edges (picked: the mock's).
    static let chipPad: CGFloat = 14
    /// The chips' foot to the first card: 172 pt from the screen's top under a 62 pt clock.
    static let feedTop: CGFloat = 12
    static let star: CGFloat = 26
    /// Scrolled past this, the chips leave on a down scroll and come back on an up scroll, as the Town bar does.
    static let chipsStay: CGFloat = 40
    /// The scroll's top to the first card.
    static var top: CGFloat { row + chipsTop + chip + feedTop }
}

struct TeamPage: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(RealLifeActions.self) private var actions
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var model: TeamPageModel
    /// The activity whose chip is picked: the feed shows its Events alone.
    @State private var picked: String?
    @State private var teamPage: TeamSeasonRoute?
    @State private var fold = SchoolFoldBox()
    @State private var chipsShown = true

    init(team: Game.Team) {
        _model = State(initialValue: TeamPageModel(team: team))
    }

    private var team: Game.Team { model.team }
    private var profile: TeamProfile? { model.profile }

    var body: some View {
        // On the minute, so a page left open past midnight moves its big card and chips to the new day.
        TimelineView(.everyMinute) { context in
            page(now: context.date)
        }
        // A refresh that took a picked activity's last coming Event takes its pick too: no chip is left to clear it.
        .onChange(of: model.feed.map { SchoolEvents.chips($0.coming, now: .now) } ?? []) { _, ids in
            // More goes too once every activity has something coming.
            if let picked, picked == SchoolEvents.moreID ? more(now: .now).isEmpty : !ids.contains(picked) {
                self.picked = nil
            }
        }
    }

    private func page(now: Date) -> some View {
        let colors = schoolColors
        return ScrollView(showsIndicators: false) {
            LazyVStack(alignment: .leading, spacing: TownFeedMetric.cardGap) {
                if picked == SchoolEvents.moreID {
                    // More: each activity with nothing coming, a row that opens its page (school-feed 03).
                    VStack(spacing: 0) {
                        ForEach(more(now: now).compactMap(activity), id: \.id) { pickedRow($0, colors) }
                    }
                } else {
                    if let activity = activity(picked) {
                        pickedRow(activity, colors)
                    }
                    feed(now: now)
                }
            }
            .animation(Motion.smooth, value: model.feed == nil)
            .animation(Motion.smooth, value: model.failed)
            .padding(.top, SchoolFeedMetric.top)
            .padding(.bottom, 40)
            .background(alignment: .top) { Self.fade(colors) }
        }
        .onScrollGeometryChange(for: CGFloat.self) { geometry in
            geometry.contentOffset.y + geometry.contentInsets.top
        } action: { old, new in
            scrolled(from: old, to: new)
        }
        // Its own task: SwiftUI cancelled the refresh's task as the page it refreshed changed under it
        // (measured: every read ended "cancelled" 0.4 s in).
        .refreshable { await Task { await model.load(actions) }.value }
        .background(colors.deep.ignoresSafeArea())
        .overlay(alignment: .top) {
            SchoolFeedBar(fold: fold, name: title, logo: profile?.logo.flatMap(URL.init(string:)) ?? team.logo,
                          initial: team.initial, ground: colors.deep, chipsShown: chipsShown, back: { dismiss() }) {
                chips(colors, now: now)
            }
        }
        // Light words on the school's colour.
        .environment(\.colorScheme, .dark)
        .toolbar(.hidden, for: .navigationBar)
        .navigationDestination(item: $teamPage) { TeamSeasonPage(route: $0) }
        .task { await model.load(actions) }
        // The clock goes white over the school's colour, as iOS inks it over any dark page (Jesse,
        // 2026-10-25: this page only). Every hold on a black clock (`holdsClock`) is let go
        // here; the Town feed takes it back when they show again.
        .onAppear { AppearanceStore.shared.releaseClock() }
    }

    private var title: String { profile?.name ?? team.name }

    /// The school's colour lit at the top of the screen, its own colour 160 pt down and its deep shade
    /// 560 pt down (the mock's 0, 220 and 620 from the screen's top), the light colour carrying on up
    /// under a pull. The Schools step's pop-up too (onboarding 61).
    static func fade(_ colors: SchoolColors) -> some View {
        LinearGradient(stops: [.init(color: colors.lit, location: 340 / 960),
                               .init(color: colors.top, location: 560 / 960),
                               .init(color: colors.deep, location: 1)],
                       startPoint: .top, endPoint: .bottom)
            .frame(height: 960)
            .padding(.top, -400)
    }

    /// The fold follows the finger both ways; the chips stay near the top, then leave on a down scroll and come back
    /// on an up scroll (the Town bar's spring).
    private func scrolled(from old: CGFloat, to new: CGFloat) {
        fold.progress = min(1, max(0, new / SchoolFeedMetric.row))
        let shown = new < SchoolFeedMetric.chipsStay || (new < old ? true : new > old ? false : chipsShown)
        guard shown != chipsShown else { return }
        withAnimation(reduceMotion ? .easeOut(duration: 0.18) : .spring(response: 0.34, dampingFraction: 0.9)) {
            chipsShown = shown
        }
    }

    private func activity(_ id: String?) -> TeamProfile.Activity? {
        id.flatMap { id in profile?.activities.first { $0.id == id } }
    }

    // MARK: - Chips

    /// The activities with nothing coming, More's rows; none until the feed has loaded.
    private func more(now: Date) -> [String] {
        guard let feed = model.feed, let profile else { return [] }
        return SchoolEvents.more(profile.activities.map(\.id), chips: SchoolEvents.chips(feed.coming, now: now))
    }

    /// Follow, then one chip per activity with Events coming, soonest next Event first, then More.
    @ViewBuilder
    private func chips(_ colors: SchoolColors, now: Date) -> some View {
        let ids = model.feed.map { SchoolEvents.chips($0.coming, now: now) } ?? []
        ScrollViewReader { reader in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: SchoolFeedMetric.chipGap) {
                    if let id = team.id ?? profile?.id {
                        SchoolFollowChip(target: FollowTarget(type: .team, id: id), name: title)
                    }
                    ForEach(ids.compactMap(activity), id: \.id) { activity in
                        chip(activity.id, SchoolEvents.name(activity.name), colors)
                    }
                    if !more(now: now).isEmpty {
                        chip(SchoolEvents.moreID, "More", colors)
                            .accessibilityLabel("More activities")
                    }
                }
                .padding(.horizontal, SchoolFeedMetric.chipSide)
                // The row's end, past the side margin: where a picked More scrolls to.
                .overlay(alignment: .trailing) { Color.clear.frame(width: 1, height: 1).id(SchoolEvents.moreEnd) }
                // Drawn 34 pt, 44 pt to the finger: the room above and under is the scroll's own.
                .padding(.vertical, SchoolFeedMetric.chipReach)
            }
            .frame(height: SchoolFeedMetric.chip + 2 * SchoolFeedMetric.chipReach)
            .padding(.vertical, -SchoolFeedMetric.chipReach)
            // A picked chip cut at the edge comes whole into view, its x with it.
            .onChange(of: picked) { _, id in
                guard let id else { return }
                // More is the last chip: to the row's end, its x and side margin in view (a plain scroll left it 7 pt cut).
                // Once the row has grown by the chip's x (Motion.select's 0.32 s): sooner, More stayed 7 pt cut.
                Task { @MainActor in
                    if id == SchoolEvents.moreID { try? await Task.sleep(for: .seconds(0.32)) }
                    // A chip picked in the meantime keeps its own scroll.
                    guard picked == id else { return }
                    withAnimation(reduceMotion ? nil : Motion.smooth) {
                        reader.scrollTo(id == SchoolEvents.moreID ? SchoolEvents.moreEnd : id)
                    }
                }
            }
        }
    }

    private func chip(_ id: String, _ name: String, _ colors: SchoolColors) -> some View {
        let on = picked == id
        return Button {
            withAnimation(reduceMotion ? .easeInOut(duration: 0.15) : Motion.select) {
                picked = on ? nil : id
            }
        } label: {
            HStack(spacing: 6) {
                Text(name)
                    .font(.sansSemibold(15))
                    .lineLimit(1)
                if on {
                    Image(systemName: "xmark")
                        .font(.glyph(11, weight: .bold))
                        .accessibilityHidden(true)
                }
            }
            .foregroundStyle(on ? colors.top : Hue.nameOnDark)
            .padding(.horizontal, SchoolFeedMetric.chipPad)
            .frame(height: SchoolFeedMetric.chip)
            .background(Capsule().fill(on ? Hue.nameOnDark : .clear))
            .overlay(Capsule().strokeBorder(Hue.nameOnDark.opacity(on ? 0 : 0.24), lineWidth: 1))
            .contentShape(Rectangle().inset(by: -SchoolFeedMetric.chipReach))
        }
        .buttonStyle(.press(.squish))
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    /// A picked activity's title opens its own page, a sport's its team page (school-feed 03); its star follows it.
    private func pickedRow(_ activity: TeamProfile.Activity, _ colors: SchoolColors) -> some View {
        HStack(spacing: 12) {
            Button {
                teamPage = TeamSeasonRoute(activity: activity, team: team)
            } label: {
                HStack(spacing: 6) {
                    Text(SchoolEvents.name(activity.name))
                        .appleFont(18, weight: .semibold)
                        .foregroundStyle(Hue.nameOnDark)
                        .lineLimit(1)
                    Image(systemName: "chevron.right")
                        .font(.sans(17))
                        .foregroundStyle(Hue.nameOnDark.opacity(0.5))
                        .accessibilityHidden(true)
                }
                .frame(minHeight: PageMetric.tapMin)
                .contentShape(Rectangle())
            }
            .buttonStyle(.press(.dim))
            .accessibilityHint("Opens its page")
            Spacer(minLength: 0)
            ActivityStar(target: FollowTarget(type: .activity, id: activity.id), name: activity.name,
                         look: .disc(colors.star), diameter: SchoolFeedMetric.star)
        }
        .padding(.horizontal, SmallCardMetric.side)
        .transition(.opacity)
    }

    // MARK: - Feed

    @ViewBuilder
    private func feed(now: Date) -> some View {
        if let feed = model.feed {
            let coming = feed.coming.filter(shown)
            let past = feed.past.filter(shown)
            let order = (coming + past).map(\.id)
            ForEach(coming) { card($0, now: now, order: order) }
            if !past.isEmpty {
                Text("Past")
                    .appleFont(18, weight: .semibold)
                    .foregroundStyle(Hue.nameOnDark)
                    .frame(minHeight: PageMetric.tapMin)
                    .padding(.horizontal, SmallCardMetric.side)
                    .padding(.top, 6)
                    .accessibilityAddTraits(.isHeader)
                ForEach(past) { card($0, now: now, order: order) }
            }
            if coming.isEmpty && past.isEmpty {
                quiet("No events yet")
            }
        } else if model.failed {
            quiet(SchoolEvents.tryAgain)
        } else {
            SchoolFeedSkeleton()
                .transition(.opacity)
        }
    }

    private func shown(_ card: SchoolFeed.Card) -> Bool { picked == nil || card.activity == picked }

    /// A row whose card isn't read yet holds the loading card's shape and, on screen, reads it with the rows after it
    /// (school-feed 06): on its own task, as one SwiftUI cancels when the row scrolls off would cancel the read.
    @ViewBuilder
    private func card(_ card: SchoolFeed.Card, now: Date, order: [String]) -> some View {
        if let event = card.event {
            self.card(card, event, now: now)
        } else {
            SchoolFeedSkeleton(count: 1)
                .onAppear { Task { await model.fill(from: card.id, order: order) } }
        }
    }

    @ViewBuilder
    private func card(_ card: SchoolFeed.Card, _ event: UpcomingEvent, now: Date) -> some View {
        let item = FeedCardItem(event)
        if SchoolEvents.big(card, now: now) {
            FeedEventCard(item: Self.onPhoto(item, event), onShare: { ShareCenter.shared.present(.event(item)) },
                          inset: TownFeedMetric.cardInset, schoolGame: true)
        } else {
            SmallEventCard(item: item, now: now, onShare: { ShareCenter.shared.present(.event(item)) },
                           school: SmallCardSchool(
                               label: SchoolEvents.label(title: item.title, activity: activity(card.activity)?.name),
                               title: SchoolEvents.title(item.title),
                               place: SchoolEvents.place(SmallEventCard.place(item), school: title)))
        }
    }

    /// A game today always on a photo (Jesse, 2026-12-17: "always choose the image as card background"): its team's
    /// action photo, else the photo the Town feed picks for it.
    private static func onPhoto(_ item: FeedCardItem, _ event: UpcomingEvent) -> FeedCardItem {
        var item = item
        item.game = item.game?.onPhoto(event.placePicture?.kind == .photo ? event.placePicture : nil)
        return item
    }

    private func quiet(_ words: String) -> some View {
        Text(words)
            .font(.sans(15))
            .foregroundStyle(Hue.nameOnDark.opacity(0.6))
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, SchoolMetric.rowPad)
            .padding(.vertical, 24)
            .transition(.opacity)
    }

    struct SchoolColors {
        /// The top of the screen, its colour lit a little (the mock's #2A3C7A over Kennedy's #1B2859).
        let lit: Color
        let top: Color
        let deep: Color
        let star: Color
        /// The bar's glass buttons (the mock's).
        let glass: Color
    }

    private var schoolColors: SchoolColors {
        Self.colors(profile?.colors?.compactMap(Game.Team.rgb(hex:)) ?? team.colors)
    }

    /// The school's first colour fading to a deep shade of it, and its second for a starred star; a school
    /// with no colours yet is ink. The Schools step's pop-up too (onboarding 61).
    static func colors(_ raw: [UInt32]) -> SchoolColors {
        let hexes = darkFirst(raw)
        let top = hexes.first.map { Color(hex: $0) } ?? Hue.poster
        let star = hexes.dropFirst().first.map { Color(hex: $0) } ?? Hue.nameOnDark
        // The mock's top (#2A3C7A) and glass tint (#465FB4) are Kennedy's #1B2859 brightened about 1.45 and
        // 2 times; the tint at 60% shows through Liquid Glass about as the mock's 45% did through its blur.
        let lit = hexes.first.map { Color(hex: brighter($0, by: 1.45)) } ?? top
        let glass = hexes.first.map { Color(hex: brighter($0, by: 2)) } ?? Hue.nameOnDark
        return SchoolColors(lit: lit, top: top, deep: top.mix(with: Hue.nameShadow, by: 0.62), star: star,
                            glass: glass.opacity(0.6))
    }

    /// A school's colours with a dark one leading: a light first colour (Cathedral's gold) fades to olive, so its
    /// darkest colour leads instead and the light one comes second, filling the star (Jesse, 2026-10-25).
    static func darkFirst(_ hexes: [UInt32]) -> [UInt32] {
        guard let first = hexes.first, light(first), let darkest = hexes.min(by: { luma($0) < luma($1) }),
              !light(darkest) else { return hexes }
        return [darkest, first]
    }

    /// A 0xRRGGBB colour with each channel multiplied by `factor`, up to full.
    nonisolated static func brighter(_ rgb: UInt32, by factor: Double) -> UInt32 {
        [16, 8, 0].reduce(0) { sum, shift in
            sum | UInt32(min(255, (Double(rgb >> shift & 0xFF) * factor).rounded())) << shift
        }
    }

    /// How light a 0xRRGGBB colour reads, 0 to 1 (Rec. 601 weights).
    nonisolated static func luma(_ rgb: UInt32) -> Double {
        (0.299 * Double(rgb >> 16 & 0xFF) + 0.587 * Double(rgb >> 8 & 0xFF) + 0.114 * Double(rgb & 0xFF)) / 255
    }

    /// Too light for white words to sit on.
    static func light(_ rgb: UInt32) -> Bool { luma(rgb) > 0.6 }

    /// An SF Symbol for what it is, from its name; a sport with none gets the generic one.
    static func symbol(_ activity: TeamProfile.Activity) -> String {
        let name = activity.name.lowercased()
        let byWord: [(String, String)] = [
            ("basketball", "basketball"), ("volleyball", "volleyball"), ("soccer", "soccerball"),
            ("football", "football"), ("baseball", "baseball"), ("softball", "baseball"), ("hockey", "hockey.puck"),
            ("tennis", "tennisball"), ("golf", "figure.golf"), ("swim", "figure.pool.swim"),
            ("cross country", "figure.run"), ("track", "figure.run"), ("ski", "figure.skiing.crosscountry"),
            ("wrestl", "figure.wrestling"), ("gymnast", "figure.gymnastics"), ("lacrosse", "figure.lacrosse"),
            ("dance", "figure.dance"), ("bowling", "figure.bowling"), ("trap", "scope"), ("clay", "scope"),
            ("band", "music.note"), ("orchestra", "music.note"), ("choir", "music.mic"), ("music", "music.note"),
            ("theat", "theatermasks"), ("drama", "theatermasks"), ("play", "theatermasks"), ("musical", "theatermasks"),
            ("robot", "gearshape.2"), ("math", "function"), ("knowledge", "brain.head.profile"),
            ("speech", "text.bubble"), ("debate", "text.bubble"), ("art", "paintpalette"), ("chess", "checkerboard.rectangle"),
        ]
        if let hit = byWord.first(where: { name.contains($0.0) }) { return hit.1 }
        switch activity.kind {
        case "sport": return "sportscourt"
        case "arts": return "paintpalette"
        default: return "person.3"
        }
    }

    /// A row's grey line: its next Event's day and time; else when it meets, "Fridays · 8 AM" (nothing-scheduled 03,
    /// Apple Sports' "Off Season" line); else "No events yet". Only an Event opens the row.
    static func line(_ activity: TeamProfile.Activity) -> String {
        activity.next.map { when($0) } ?? activity.meets?.lazy.compactMap(\.words).first ?? "No events yet"
    }

    /// "Tue, Oct 27 · 6 PM": its day and time, as the row says it.
    static func when(_ next: TeamProfile.Activity.Next) -> String {
        [day(next.date), next.time].compactMap { $0 }.joined(separator: " · ")
    }

    /// "2026-10-31" as "Sat, Oct 31".
    static func day(_ date: String) -> String? {
        guard let townDay = DateHelpers.townDay(date) else { return nil }
        return day(townDay)
    }

    /// A Town day as "Sat, Oct 31".
    static func day(_ date: Date) -> String { dayFormatter.string(from: date) }

    /// Display only (text on screen), built once: "Sat, Oct 31" on the Town's clock.
    private static let dayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = Town.timeZone
        f.dateFormat = "EEE, MMM d"
        return f
    }()
}

/// Apple's search field drawn in the body, since a school's page has no bar to put `.searchable` in: the
/// mock's glass capsule. The Schools step's pop-up too (onboarding 61).
struct SchoolSearchField: View {
    @Binding var query: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.glyph(15, weight: .medium))
                .foregroundStyle(Hue.nameOnDark.opacity(0.6))
            TextField("", text: $query, prompt: Text("Search activities").foregroundStyle(Hue.nameOnDark.opacity(0.55)))
                .font(.sans(17))
                .foregroundStyle(Hue.nameOnDark)
                .autocorrectionDisabled()
                .submitLabel(.search)
            if !query.isEmpty {
                Button { query = "" } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(Hue.nameOnDark.opacity(0.55))
                        .frame(width: PageMetric.tapMin, height: PageMetric.tapMin)
                        .contentShape(Rectangle())
                }
                .padding(.trailing, -10)
                .accessibilityLabel("Clear")
            }
        }
        .padding(.horizontal, 14)
        .frame(height: SchoolMetric.bar)
        .glassEffect(.regular, in: Capsule())
    }
}

/// A school's rows in the list's own shape while it loads, as Apple Sports' list draws them.
struct SchoolRowsSkeleton: View {
    /// The school page's rows have an icon; the Schools step's sheet's have none.
    var icon = true

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(0..<6, id: \.self) { _ in
                HStack(spacing: icon ? 12 : 16) {
                    SkeletonCircle(diameter: SchoolMetric.star)
                    if icon { SkeletonCircle(diameter: SchoolMetric.icon) }
                    SkeletonLine(widthFraction: 0.6, height: 16)
                }
                .frame(height: SchoolMetric.rowHeight)
            }
        }
        .padding(.horizontal, SchoolMetric.rowPad)
        .opacity(0.25)
        .shimmering()
        // One on its own is a row further down still on its way: VoiceOver says so rather than skipping it.
        .accessibilityHidden(count > 1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Loading")
        .schoolCard()
        .padding(.top, SchoolMetric.gap)
    }
}

/// The school's small logo over its name, folding toward its foot and fading as the page scrolls under the
/// bar (Apple Sports' league page). Its own view, so only it and the bar's title redraw as the scroll moves. The
/// Schools step's pop-up holds it still.
struct SchoolTop: View {
    let fold: SchoolFoldBox
    let logo: URL?
    let initial: String
    let name: String

    var body: some View {
        let progress = fold.progress
        VStack(spacing: 9) {
            LogoDisc(logo: logo, initial: initial, logoSide: SchoolMetric.logo, letter: .sansSemibold(60), fits: true, disc: false)
                .frame(width: SchoolMetric.logo, height: SchoolMetric.logo)
            Text(name)
                .font(.displaySemi(17))
                .foregroundStyle(Hue.nameOnDark)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .padding(.top, SchoolMetric.logoTop)
        .frame(maxWidth: .infinity)
        .frame(height: SchoolMetric.top, alignment: .top)
        .scaleEffect(SchoolFold.topScale(progress), anchor: .bottom)
        .opacity(1 - progress)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

/// The school's short name in the bar once the top has folded into it.
struct SchoolBarTitle: View {
    let fold: SchoolFoldBox
    let title: String

    var body: some View {
        let shown = SchoolFold.titleOpacity(fold.progress)
        Text(title)
            .font(.displaySemi(17))
            .foregroundStyle(Hue.nameOnDark)
            .lineLimit(1)
            .padding(.horizontal, SchoolMetric.titleInset)
            .opacity(shown)
            .offset(y: 8 * (1 - shown))
            .accessibilityHidden(true)
    }
}

/// Behind the bar: nothing at rest, the deep shade over a blur once the top has folded.
struct SchoolBarGround: View {
    let fold: SchoolFoldBox
    let color: Color

    var body: some View {
        Rectangle()
            .fill(.ultraThinMaterial)
            .overlay(color.opacity(0.55))
            .opacity(fold.progress)
    }
}

/// The school's own Follow in the bar: the word in the school's tinted glass, white once you follow
/// (the mock, Jesse 2026-11-11). Follow's rules otherwise: one tap each way, a refused one turns back
/// with the shake, and an account that isn't signed up gets sign-up.
struct SchoolFollow: View {
    let target: FollowTarget
    let name: String
    let tint: Color
    /// A high school's or younger team's page (BP app team-pages 07): a star in the bar's glass circle in Follow's place,
    /// the glass this colour once starred; nil keeps the word. The same activity follow the school page's star makes.
    var star: Color? = nil

    @Environment(RealLifeActions.self) private var actions
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var tappedAt = 0

    var body: some View {
        let following = actions.follow(target).isFollowing
        let failures = actions.followFailureCount(target)
        Button {
            tappedAt = failures
            actions.toggleFollow(target)
        } label: {
            if let star {
                Image(systemName: following ? "star.fill" : "star")
                    .font(.glyph(20, weight: .semibold))
                    .foregroundStyle(following ? Hue.onBrandDisc : Hue.nameOnDark)
                    .contentTransition(reduceMotion ? .opacity : .symbolEffect(.replace))
                    .symbolEffect(.bounce, value: reduceMotion ? false : following)
                    .frame(width: SchoolMetric.bar, height: SchoolMetric.bar)
                    .glassEffect((following ? Glass.regular.tint(star) : .regular.tint(tint)).interactive(), in: Circle())
            } else {
                SchoolFollowLabel(following: following, tint: tint)
            }
        }
        .buttonStyle(.plain)
        .turnBackShake(failures: failures, shakes: !reduceMotion && tappedAt != failures)
        .animation(.easeInOut(duration: reduceMotion ? 0.15 : RealLifeActions.flip), value: following)
        .accessibilityLabel(star == nil ? "\(following ? "Following" : "Follow"), \(name)" : "Star \(name)")
        .accessibilityAddTraits(following ? .isSelected : [])
        .onAppear { actions.followOpened(target) }
        .onDisappear { actions.followClosed(target) }
    }
}

/// Follow on a school's bar: the word in the school's tinted glass, white once you follow. The Schools step's pop-up
/// too (onboarding 61).
struct SchoolFollowLabel: View {
    let following: Bool
    let tint: Color

    var body: some View {
        Text(following ? "Following" : "Follow")
            .font(.displaySemi(16))
            .foregroundStyle(following ? Hue.onBrandDisc : Hue.nameOnDark)
            .padding(.horizontal, FollowMetric.glassPad)
            .frame(height: SchoolMetric.bar)
            .glassEffect((following ? Glass.regular.tint(Hue.nameOnDark) : .regular.tint(tint)).interactive(),
                         in: Capsule())
    }
}

/// Apple Sports' star in its circle, filled in the school's colour once followed: a school page's row and the Schools
/// step's pop-up (onboarding 61).
struct ActivityStarDisc: View {
    let following: Bool
    let fill: Color
    /// The circle: 24 pt in a row, 26 on a school feed's title row (Mock 4).
    var diameter = SchoolMetric.star

    var body: some View {
        Image(systemName: following ? "star.fill" : "star")
            .font(.glyph(13, weight: .semibold))
            .foregroundStyle(following ? Hue.onBrandDisc : Hue.nameOnDark)
            .frame(width: diameter, height: diameter)
            .background(Circle().fill(following ? fill : Hue.nameOnDark.opacity(0.16)))
    }
}

/// An activity's star, on its school's page and in Search's typed results (school-search 01): one tap follows or
/// unfollows the activity, a refused one turns back with the shake, and with no account it does nothing.
struct ActivityStar: View {
    enum Look {
        /// Apple Sports' circle on the school's page, filled in this colour once you follow it.
        case disc(Color)
        /// Bare on Search's page as the mock drew it, this colour once you follow it.
        case bare(Color)
    }

    let target: FollowTarget
    let name: String
    let look: Look
    /// The disc's size (`ActivityStarDisc`).
    var diameter = SchoolMetric.star

    @Environment(RealLifeActions.self) private var actions
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var tappedAt = 0

    var body: some View {
        let following = actions.follow(target).isFollowing
        let failures = actions.followFailureCount(target)
        Button {
            tappedAt = failures
            actions.toggleFollow(target)
        } label: {
            glyph(following)
                .frame(width: PageMetric.tapMin, height: box.height)
                .contentShape(Rectangle())
        }
        .buttonStyle(.press(.squish))
        .padding(.horizontal, -(PageMetric.tapMin - box.width) / 2)
        .turnBackShake(failures: failures, shakes: !reduceMotion && tappedAt != failures)
        .accessibilityLabel("Follow \(name)")
        .accessibilityAddTraits(following ? .isSelected : [])
        .onAppear { actions.followOpened(target) }
        .onDisappear { actions.followClosed(target) }
    }

    /// The star's room in its row, and the tap's height.
    private var box: CGSize {
        switch look {
        case .disc: CGSize(width: diameter, height: PageMetric.tapMin)
        case .bare: CGSize(width: SearchMetric.star, height: SearchMetric.row)
        }
    }

    @ViewBuilder
    private func glyph(_ following: Bool) -> some View {
        let symbol = following ? "star.fill" : "star"
        switch look {
        case .disc(let fill):
            ActivityStarDisc(following: following, fill: fill, diameter: diameter)
        case .bare(let fill):
            Image(systemName: symbol)
                .font(.glyph(SearchMetric.starGlyph, weight: .regular))
                .foregroundStyle(following ? fill : Hue.searchFaint)
                // Swapped at once: an animated swap cross-fades through a grey blob (swift-traps).
                .transaction { $0.animation = nil }
        }
    }

    /// The bare star's colour on Search's paper: the school page's star colour (`TeamPage.darkFirst`'s second),
    /// unless that is too light for paper too, then its leading dark colour; nil with none, for ink.
    static func onPaper(_ colors: [UInt32]) -> UInt32? {
        let hexes = TeamPage.darkFirst(colors)
        return [hexes.dropFirst().first, hexes.first].compactMap { $0 }.first { !TeamPage.light($0) }
    }
}

/// A school's top row (Mock 4): Back, the school's name in Font Dubai and its logo bare at the right, folding from 58 pt
/// to the PageBar's 44 as the page scrolls (the name in Inter Tight, the logo 28 pt) onto a blur of the school's
/// colour; the chips under it. Its own view, so only it redraws as the scroll moves.
struct SchoolFeedBar<Chips: View>: View {
    let fold: SchoolFoldBox
    let name: String
    let logo: URL?
    let initial: String
    let ground: Color
    let chipsShown: Bool
    let back: () -> Void
    @ViewBuilder let chips: Chips

    var body: some View {
        let p = fold.progress
        let logoSide = SchoolFeedMetric.logo - (SchoolFeedMetric.logo - SchoolFeedMetric.foldedLogo) * p
        VStack(spacing: SchoolFeedMetric.chipsTop) {
            HStack(spacing: 0) {
                Button(action: back) {
                    Image(systemName: "chevron.left")
                        .font(.glyph(20, weight: .semibold))
                        .foregroundStyle(Hue.nameOnDark)
                        .frame(width: PageMetric.tapMin, height: PageMetric.tapMin)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.press(.squish))
                .accessibilityLabel("Back")
                .padding(.leading, SchoolFeedMetric.backInset)
                ZStack(alignment: .leading) {
                    SchoolFeedName(name: name)
                        .opacity(1 - p)
                    Text(name)
                        .font(.displaySemi(SchoolFeedMetric.foldedName))
                        .foregroundStyle(Hue.nameOnDark)
                        .lineLimit(1)
                        .opacity(p)
                        .accessibilityHidden(true)
                }
                .padding(.leading, SchoolFeedMetric.nameX - SchoolFeedMetric.backInset - PageMetric.tapMin)
                .frame(maxWidth: .infinity, alignment: .leading)
                LogoDisc(logo: logo, initial: initial, logoSide: logoSide, letter: .display(20), fits: true, disc: false,
                         lift: .page)
                    .frame(width: logoSide, height: logoSide)
                    .padding(.leading, 12)
                    .padding(.trailing, SchoolFeedMetric.logoInset)
                    .accessibilityHidden(true)
            }
            .frame(height: SchoolFeedMetric.row - (SchoolFeedMetric.row - SchoolFeedMetric.foldedRow) * p)
            .zIndex(1)
            if chipsShown {
                chips
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .padding(.bottom, chipsShown ? SchoolFeedMetric.chipsTop : 0)
        .clipped()
        .background { SchoolBarGround(fold: fold, color: ground).ignoresSafeArea(edges: .top) }
    }
}

/// The name at rest: Font Dubai 22 on one line; too long, 18; longer still, 18 on two lines.
private struct SchoolFeedName: View {
    let name: String

    var body: some View {
        ViewThatFits(in: .horizontal) {
            line(SchoolFeedMetric.name)
            line(SchoolFeedMetric.nameSmall)
            Text(name)
                .font(.display(SchoolFeedMetric.nameSmall))
                .foregroundStyle(Hue.nameOnDark)
                .lineLimit(2)
        }
        .accessibilityAddTraits(.isHeader)
    }

    private func line(_ size: CGFloat) -> some View {
        Text(name)
            .font(.display(size))
            .foregroundStyle(Hue.nameOnDark)
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: false)
    }
}

/// Follow, the first chip: the app's Follow in white with ink words on the school's colour, "Following" on white 16%.
/// One tap follows the whole school; a refused tap turns back with the shake; no account, sign-up.
private struct SchoolFollowChip: View {
    let target: FollowTarget
    let name: String

    @Environment(RealLifeActions.self) private var actions
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var tappedAt = 0

    var body: some View {
        let following = actions.follow(target).isFollowing
        let failures = actions.followFailureCount(target)
        Button {
            tappedAt = failures
            actions.toggleFollow(target)
        } label: {
            Text(following ? "Following" : "Follow")
                .font(.displaySemi(15))
                .foregroundStyle(following ? Hue.nameOnDark : Hue.onBrandDisc)
                .lineLimit(1)
                .padding(.horizontal, FollowMetric.pagePad)
                .frame(height: SchoolFeedMetric.chip)
                .background(Capsule().fill(following ? Hue.nameOnDark.opacity(0.16) : Hue.nameOnDark))
                .contentShape(Rectangle().inset(by: -SchoolFeedMetric.chipReach))
        }
        .buttonStyle(.press(.squish))
        .turnBackShake(failures: failures, shakes: !reduceMotion && tappedAt != failures)
        .animation(.easeInOut(duration: reduceMotion ? 0.15 : RealLifeActions.flip), value: following)
        .accessibilityLabel("\(following ? "Following" : "Follow"), \(name)")
        .accessibilityAddTraits(following ? .isSelected : [])
        .onAppear { actions.followOpened(target) }
        .onDisappear { actions.followClosed(target) }
    }
}

/// The feed's small cards in their own shape while it loads, light on the school's colour; one for a row whose card is
/// on its way.
private struct SchoolFeedSkeleton: View {
    var count = 5

    var body: some View {
        VStack(spacing: TownFeedMetric.cardGap) {
            ForEach(0..<count, id: \.self) { _ in
                SmallCardLayout(divider: SmallCardSchool.divider) {
                    SkeletonBlock(cornerRadius: SmallCardMetric.corner)
                } words: {
                    SkeletonLine(widthFraction: 0.7, height: 16)
                        .padding(.top, SmallCardMetric.titleTop)
                    SkeletonLine(widthFraction: 0.45, height: 14)
                        .padding(.top, SmallCardMetric.titleBottom)
                }
            }
        }
        .opacity(0.25)
        .shimmering()
        // One on its own is a row further down still on its way: VoiceOver says so rather than skipping it.
        .accessibilityHidden(count > 1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Loading")
    }
}
