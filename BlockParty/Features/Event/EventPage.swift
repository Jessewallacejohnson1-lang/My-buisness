//
//  EventPage.swift
//  Block Party — the Event page: the single event behind a card.
//
//  Apple Invites' top (BP app docs/plans/inside-cards, ticket 17; Jesse, 2026-11-06: "copy apples invites
//  top", "copy all of it"): the picture runs from the screen's top and melts into its own colour, near-black
//  at the foot, under a big centred title and the facts in a light tint of that colour; two big round-ended
//  buttons (Map and the page it was found on), the host's row with Follow, and About in Apple's font. A
//  flyer stays whole, and with no photo the page is Apple Music's concert page (inside-cards 39): the host's
//  picture in a big circle with a glossy date tile, the title, Website and the Going chat, About, the date card,
//  then Luma's Location with our map, the host, Schedule and who's going, on the host's colour at Apple Music's
//  darkness.
//  The sizes are `EventLook`'s, off Apple's and Luma's screens. The Attend bar is Meetup's floating
//  capsule (rsvp-and-groups 02) holding friends' faces, the send and a white "Attend?" (`EventBar`, ticket 18).
//
//  A game's page keeps its own look (ticket 21): its teams' colours (`GameMatchup`), the round white buttons
//  and the facts as Meetup's rows (`Metric`, measured off Fresha's venue page; a business page in Search
//  shares those).
//
//  Every list pushes this onto the shell's stack; the system bar stays hidden.
//
//  PRODUCT RULE: never render a zero count or a placeholder. Every row below is
//  optional and simply absent when the data is: no description, no About; no
//  place, no Map; no link, no Website; no photo, Apple Music's page.
//
//  Map (inside-cards 19): with a spot it opens a small map right below, pushing the page down, and a tap on that
//  raises the full map over the page, flying in to the Event's bubble and card; closing lands back here as it was.
//  With no spot known, Apple Maps at the place; at no one place (Online), no Map button. All from the card
//  (`EventMapRoute`), so Map does the same whenever it's tapped, offline too.
//

import CoreLocation
import EventKitUI
import SwiftUI

struct EventPage: View {
    let item: FeedCardItem

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    /// Going and Heart, shared with the card behind the page (`RealLifeActions`).
    @Environment(RealLifeActions.self) private var actions
    /// Every game's newest score, from whatever tab opened the page (codebase-health-2 08); nil in previews.
    @Environment(LiveGames.self) private var live: LiveGames?
    /// The Town feed's cards, for More this week (first-look 08): no read of its own.
    @Environment(TownFeed.self) private var townFeed: TownFeed?
    /// The page's hold on Live games while it's open, its own, so two pages of one Event let go one at a time.
    @State private var liveHolder = "page:" + UUID().uuidString
    /// `actions.heartFailureCount` when the heart was last tapped: equal means a tap since the
    /// last failed turn back, so its shake stops (as the RSVP pill's, `RSVPArea`).
    @State private var heartTappedAt = 0
    /// Pictures whose bitmaps are on screen. Until then the page shows the skeleton, and a photo's
    /// credit waits for its photo.
    @State private var shownPhotos: Set<URL> = []
    /// Pictures that could not be loaded. The next takes their place, so a failure never holds a
    /// skeleton on screen.
    @State private var failedPhotos: Set<URL> = []
    /// The page's colour, read from its picture once the picture is here (`EventLook.dominant`); nil until
    /// then, when the page is `Hue.gameNight` and the colour fades in. Called off, grey with the photo.
    @State private var pageColor: UInt32?
    /// The no-photo page's host picture failed to load (`face`).
    @State private var faceFailed = false
    /// A pale picture (mean brightness over 60%): its melt ends sooner.
    @State private var pale = false
    /// Each later picture's colour, when the page swipes from the Event's own photo through an exhibit's other pieces
    /// (event-photos 25) to its flyer (town-feed 59), as each lands.
    @State private var pageColors: [URL: UInt32] = [:]
    /// How far the hero is swiped: 0 on its own photo, 1 on the next picture, and so on.
    @State private var heroSwipe: CGFloat = 0
    /// Which picture the hero rests on.
    @State private var heroPage: Int? = 0
    /// Two fingers have lifted the picture (`pinchToZoom`): the buttons over it step aside till it lands.
    @State private var heroLifted = false
    /// A tap on the picture opens it whole on black (`CoverPhotoViewer`, BP app card-opens-luma 04), as Luma's; on the
    /// picture the hero rests on, and the hero stays where it was on close, as a business page's.
    @State private var showingPhotos = false
    @State private var viewerPage: Int? = 0
    @Namespace private var photoZoom
    /// The page's width, for the picture's sizes, which scale with it. Width, never height: nothing the
    /// scroll reads back may set its own content size (swift-traps).
    @State private var width: CGFloat = EventLook.mockWidth
    /// The page's safe area at the top, where the photo card counts its top from (`lookHero`).
    @State private var safeTop: CGFloat = 62
    /// Apple's add-to-Calendar sheet, from a game's day row, with the entry as it was at the tap: one
    /// called off or ending while the sheet is up keeps its sheet, and Cancel.
    @State private var calendarShown = false
    @State private var adding: CalendarEntry?
    /// A game's page scrolled off its top: its score slides under the clock and the round buttons, so a
    /// fade of its dark comes in behind them (game-card 08). A box only the fades read, so leaving the top doesn't
    /// run the whole page's body again (card-opens-luma 02).
    @State private var scrolled = Scrolled()
    /// How far down the page is, for coming back to it after a restart (`LeftOff`): its link row
    /// sits low, and that's the tap that leaves the app.
    @State private var position = ScrollPosition()
    /// Where it lands after a restart, while its height is still growing to let it.
    @State private var landAt: CGFloat?
    @Environment(\.openURL) private var openURL
    /// The small map is open under Map.
    @State private var smallMap = false
    /// The page's reads and what they brought: its Schedule's parts, a neighbour's Event's other places, a game's player
    /// lines, the weather and the small map's still (codebase-health-5 14).
    @State private var model = EventPageModel()
    /// The small map's top, and the foot of what shows above the bar (the home bar with none), both in the page's
    /// own coordinates: whether opening it scrolls it clear of the bar.
    @State private var smallMapTop: CGFloat = 0
    @State private var visibleBottom: CGFloat = 0
    /// A game's scoring plays' top in the page's own coordinates, where "Show less" lands the page (game-card 34).
    @State private var playsTop: CGFloat = 0
    /// How far the page can scroll now, as its scroll offset counts it: "Show less" lands no lower than the shorter
    /// page can go, or the page went past its end and dropped back (game-card 34, review).
    @State private var room: CGFloat = 0
    /// The no-photo page's Going chat button is up (`ChatRoomRow`'s pill): Website gives it half the row.
    @State private var chatShown = false
    /// The last time the circle opened its host, so a quick second tap doesn't push the page twice.
    @State private var hostOpenedAt = Date.distantPast
    @Environment(\.hostOpener) private var opener
    @Environment(\.displayScale) private var displayScale
    /// What raises Block Party's map on this Event: the shell's, or the map's own when the page is on it.
    @Environment(\.viewOnMap) private var viewOnMap
    /// Its taps go up with the Town feed's views (feed-learns 02).
    @Environment(\.feedViews) private var taps

    /// The Going chat's row: not on the map's own stack, which has no chat to push to.
    private let goingChat: Bool
    /// Opened from the Review queue (BP app launch-ready 07): an Event that may not be live yet, so
    /// nothing on it acts. No Attend bar, no share or save, no Going chat, and no coming back to it
    /// after a restart.
    private let reviewing: Bool

    init(item: FeedCardItem, goingChat: Bool = true, reviewing: Bool = false) {
        self.item = item
        self.goingChat = goingChat && !reviewing
        self.reviewing = reviewing
        _landAt = State(initialValue: LeftOff.reopening(item.id) ? LeftOff.current?.eventY : nil)
    }

    /// Sizes off the Reference, in points. Measured 2026-09-26 on the original PNG. A business's
    /// page in Search takes the same (`BusinessPage`, Jesse 2026-10-17: like the Event page).
    enum Metric {
        /// Screen top to the sheet's edge: 303 of 393 pt. Other widths keep the
        /// ratio, so 324 pt on a 420 pt phone (guessed).
        static let heroAspect: CGFloat = 393.0 / 303.0
        /// The sheet's top corners: a circle fitted to the Reference's corner
        /// measures 72 px, 24 pt. No token is 24 (`card` 20, `bento` 22).
        static let sheetCorner: CGFloat = 24
        /// How far the photo runs on under the sheet: the corner, so no paper
        /// shows through the curve (guessed).
        static let heroUnderlap: CGFloat = sheetCorner
        /// Content, buttons, counter, pill and the RSVP bar all sit 20 pt in from the edge.
        static let inset: CGFloat = 20
        /// The round buttons: 36 pt circles in 44 pt tap boxes, their tops 13.5 pt
        /// under the safe area. Share and save sit 44 pt apart, centre to centre.
        static let button: CGFloat = 36
        static let tapBox: CGFloat = 44
        /// The heart in its circle: half the circle, the map card's 18 pt (inside-cards 16).
        static let heart: CGFloat = 18
        static let buttonTop: CGFloat = 13.5
        /// With no photo, the sheet starts this far under the buttons (guessed).
        static let noPhotoGap: CGFloat = 16
        /// The photo counter: 43 x 27 pt, its bottom 20.5 pt above the sheet edge.
        static let counterSize = CGSize(width: 43, height: 27)
        static let counterBottom: CGFloat = 20.5
        /// The location pill: 44 pt tall; its pin a 10.7 pt box 15 pt in, the
        /// place name 35 pt in.
        static let pillHeight: CGFloat = 44
        static let pillInset: CGFloat = 15
        static let pinBox: CGFloat = 10.7
        /// The RSVP bar, Meetup's floating capsule measured off its iOS screen at 3x: 57 pt
        /// tall, 20 pt from the sides (`inset`), the words 24 pt in, the pill 5.5 pt from the end.
        /// Its bottom is 35 pt above the screen's: 1 pt above the 34 pt home-bar inset (Jesse,
        /// 2026-10-18; the Figma page's 74 pt counted Mobbin's 40 pt caption strip).
        static let barHeight: CGFloat = 57
        static let barWordsInset: CGFloat = 24
        static let barPillInset: CGFloat = 5.5
        static let barBottom: CGFloat = 1
        /// The white layer under the bar's glass (picked on the eyes sim against Meetup's
        /// frosting: the words behind show at about 5%).
        static let barWhite: Double = 0.6
        /// Meetup's fade to the page under the bar starts 115 pt above the screen's bottom,
        /// 23 pt above the capsule's top (Jesse, 2026-10-18).
        static let fadeAboveBar: CGFloat = 23

        // Vertical rhythm, tuned so the rendered baselines land on the
        // Reference's: title cap-top 28 pt under the sheet edge, 36 pt title
        // lines, title → category 30, category → when 34, when → pill top 21.6,
        // pill → About 37.3, About → body 34, body lines 22.
        static let titleTop: CGFloat = 26
        /// A page name (group, business) in Font Dubai 28 on the 36 pt lines above: its own line is 33.3.
        static let nameLineSpacing: CGFloat = 2.5
        static let categoryTop: CGFloat = 8
        static let pillTop: CGFloat = 17.3
        static let aboutTop: CGFloat = 33
        static let pinGap: CGFloat = 8
        /// The facts under the title (event-page-formats 06), off the approved mock's CSS (Meetup's
        /// rows): 16 pt under the title, each row a 22 pt glyph 14 pt from its words, 13 pt above and
        /// below them, the second line 3 pt under the first, a 20 pt glyph at its end; a 1 pt
        /// hairline between rows, under the words only. The host card 20 pt under the rows, About
        /// (and a game's score) 30 pt under the card, the Interest 12 pt under About.
        static let rowsTop: CGFloat = 16
        static let rowGlyph: CGFloat = 22
        /// The Going chat's two bubbles, to fit that box.
        static let chatGlyph: CGFloat = 15
        static let rowGap: CGFloat = 14
        static let rowPad: CGFloat = 13
        static let rowLineGap: CGFloat = 3
        static let rowEnd: CGFloat = 20
        static let hairline: CGFloat = 1
        static let hostTop: CGFloat = 20
        static let sectionTop: CGFloat = 30
        static let interestTop: CGFloat = 12
        /// A game's page counts as scrolled this far down, and its top fade runs this far under the
        /// buttons (picked).
        static let scrolledAfter: CGFloat = 8
        static let fadeBelowButtons: CGFloat = 28
        /// Paper under the last row, above the RSVP bar (guessed): with the bar's 57 + 1 pt
        /// inset, the last line rests just above the fade.
        static let contentBottom: CGFloat = 24
        /// A game's top once its score is under it (inside-cards 47, frame A at 402 pt): each team's mark 34 pt, 9 pt
        /// from the score in Inter Tight SemiBold 21; the three centred between 76 pt from the left, 16 past Back, and
        /// 140 from the right, 8 before Attend. With no Attend, 76 a side.
        static let topMark: CGFloat = 34
        static let topMarkGap: CGFloat = 9
        static let topScore: CGFloat = 21
        static let topScoreSide: CGFloat = 76
        static let topScoreAttendSide: CGFloat = 140
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            // Its parts are each a `PagePart`: built in one go with the page, they ran past the iPhone's stack (BP app
            // backlog 136).
            VStack(alignment: .leading, spacing: 0) {
                if let game {
                    if let url = gamePhoto {
                        gamePhotoTop(game, url: url)
                    } else {
                        GameMatchup(game: game, when: current.whenLine?.text, cancelled: item.cancelled)
                            .onGeometryChange(for: CGFloat.self) { $0.frame(in: .named(Self.page)).maxY } action: { scrolled.titleFoot = $0 }
                            .padding(.horizontal, Metric.inset)
                            .padding(.top, Metric.buttonTop + Metric.tapBox)
                    }
                    PagePart { sheet }
                } else if sun {
                    PagePart { musicWords }
                } else {
                    PagePart { lookHero }
                    PagePart { lookWords }
                }
            }
            // The page's own coordinates, which don't move as it scrolls: where the small map sits.
            .coordinateSpace(.named(Self.page))
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .onScrollGeometryChange(for: Bool.self) { $0.contentOffset.y + $0.contentInsets.top > Metric.scrolledAfter } action: { _, now in
            scrolled.on = now
        }
        .onScrollGeometryChange(for: CGFloat.self) { $0.contentOffset.y + $0.contentInsets.top } action: { _, y in
            LeftOff.pageY[item.id] = y
        }
        // The Attend bar's place (inside-cards 46), a switch and never a size: the inset under it stays as tall.
        .onScrollGeometryChange(for: BarPlace.self) { [scrolled] in
            // Back's middle is 0 until it's laid out: no line to count from before.
            scrolled.backMiddle == 0 ? .foot : Self.barPlace(offset: $0.contentOffset.y,
                          // The furthest it rests: the container is already inside the insets (measured: an
                          // Event page under the bar stops at its content less its container, 233 of 1053 - 820).
                          end: $0.contentSize.height - $0.containerSize.height - $0.contentInsets.top,
                          titleFoot: scrolled.titleFoot, barFoot: scrolled.backMiddle + EventLook.barTopHalf)
        } action: { _, place in
            if place != .between { scrolled.barUp = place == .top }
        }
        .onScrollGeometryChange(for: CGFloat.self) { $0.visibleRect.maxY - $0.contentInsets.bottom } action: { _, foot in
            visibleBottom = foot
        }
        // The page's height comes in over a few layouts, and a jump past it stops at the top. As far
        // as it can each time, so a page that's shorter now ("Read more" closed) still lands low.
        .onScrollGeometryChange(for: CGFloat.self) {
            $0.contentSize.height + $0.contentInsets.top + $0.contentInsets.bottom - $0.containerSize.height
        } action: { _, room in
            self.room = room
            guard let y = landAt, room > 0 else { return }
            position.scrollTo(y: min(y, room))
            if room >= y { landAt = nil }
        }
        // A finger on the page ends the landing, and so does a second: "Read more" mustn't jump it later.
        .onScrollPhaseChange { _, phase in
            if phase == .tracking { landAt = nil }
            model.scroll(moving: phase != .idle)
        }
        .task {
            guard landAt != nil else { return }
            try? await Task.sleep(for: .seconds(1))
            landAt = nil
        }
        .scrollPosition($position)
        // The small map's still, the first time it opens (until then its ground and the photo show), and again once
        // the page's width is known or a try failed.
        .task(id: item.id) { await model.open(item, game: game, animation: reduceMotion ? nil : Motion.smooth) }
        // The weather: Location's on the no-photo page (inside-cards 38), the row under the date and place on the
        // photo page (inside-cards 42); again when its hour turns.
        .task(id: weatherAsk) { await model.readWeather(weatherAsk, animation: reduceMotion ? nil : Motion.smooth) }
        .task(id: smallMap || sun ? width : nil) {
            guard smallMap || sun, case .ourMap(let at)? = EventMapRoute.route(item) else { return }
            let size = sun ? CGSize(width: width - 2 * EventLook.musicSide, height: EventLook.lumaMap)
                           : CGSize(width: width - 2 * EventLook.side, height: EventLook.smallMap)
            await model.map(at: at, size: size, scale: displayScale)
        }
        // The picture runs up under the status bar, and the white page lays out from the screen's top too; a
        // game's page starts below it.
        .ignoresSafeArea(edges: game == nil || gamePhoto != nil ? .top : [])
        // The page's own safe area at the top, which the back button keeps to: the clock's band on a pushed page, about
        // nothing in a sheet (Start a group's). Never the scroll's offset or content size (swift-traps).
        .onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.top } action: { safeTop = $0 }
        // A game's page is its teams' colors from edge to edge, fixed while the page scrolls over them
        // (game-card 08); an Event's is its picture's colour, near-black at the foot, fixed the same way. With no
        // photo, Apple Music's ground in the host's colour, the same down the page from 600 pt.
        .background {
            if let game, gamePhoto == nil {
                GameMatchup.backdrop(game).ignoresSafeArea()
            } else if sun {
                let ground = musicGround
                ZStack(alignment: .top) {
                    Color(hex: ground.low)
                    LinearGradient(colors: [Color(hex: ground.top), Color(hex: ground.low)], startPoint: .top, endPoint: .bottom)
                        .frame(height: EventLook.musicGroundDepth)
                }
                .animation(reduceMotion ? nil : Motion.smooth, value: ground)
                .ignoresSafeArea()
            } else {
                ZStack {
                    Hue.gameNight
                    if let wash {
                        LinearGradient(stops: wash.stops, startPoint: .top, endPoint: .bottom)
                            .transition(.opacity)
                    }
                }
                .animation(reduceMotion ? nil : Motion.smooth, value: wash)
                .ignoresSafeArea()
            }
        }
        // Outside the scroll, so the buttons stay put while the page moves under them.
        // The sort priority asks VoiceOver to read them first, as they sit, not after the
        // About. AXe's element tree does not show sort priority, so the sim can't prove it.
        // An Event's page's top colour fading in under the clock once the page scrolls, 118 pt from the
        // screen's very top (the mock's), over the picture and under the buttons. A flexible clear view
        // ignores the safe area; a fixed frame can't (swift-traps).
        .overlay(alignment: .top) {
            if game == nil || gamePhoto != nil {
                // Near-black until the picture's colour is here, never a grey band (review).
                let top = sun ? Color(hex: musicGround.top) : wash.map { Color(hex: $0.top) } ?? Hue.gameNight
                ScrolledFade(scrolled: scrolled) {
                    Color.clear
                        .overlay(alignment: .top) {
                            LinearGradient(stops: [.init(color: top, location: 0), .init(color: top, location: EventLook.topFadeSolid),
                                                   .init(color: top.opacity(0), location: 1)], startPoint: .top, endPoint: .bottom)
                                .frame(height: EventLook.topFade)
                        }
                        .ignoresSafeArea(edges: .top)
                }
                .allowsHitTesting(false)
                    .accessibilityHidden(true)
                // Deeper once the Attend bar is up there, so the Event's name reads over what scrolls under it; a
                // game's teams and score too (inside-cards 47).
                EventBarUpFade(scrolled: scrolled) { top }
            } else if let game {
                EventBarUpFade(scrolled: scrolled) { GameMatchup.backdrop(game) }
            }
        }
        .overlay(alignment: .top) {
            Group {
                // Removed, not hidden, while the picture is lifted: they're glass (swift-traps). They go at once,
                // before the picture's snapshot, and fade back in once it has landed.
                if game != nil { topButtons } else if !heroLifted {
                    lookButtons.transition(.asymmetric(insertion: .opacity, removal: .identity))
                }
            }
            .animation(reduceMotion ? nil : Motion.smooth, value: heroLifted)
            .accessibilityElement(children: .contain)
            .accessibilitySortPriority(1)
            // A game's dark fading in under the clock and the buttons once the page scrolls, the
            // bottom bar's fade turned over.
            .background(alignment: .top) {
                if game != nil {
                    ScrolledFade(scrolled: scrolled) {
                        LinearGradient(colors: [Hue.gameNight, Hue.gameNight.opacity(0)], startPoint: .top, endPoint: .bottom)
                            .padding(.bottom, -Metric.fadeBelowButtons)
                            .ignoresSafeArea(edges: .top)
                    }
                    .allowsHitTesting(false)
                }
            }
        }
        .accessibilityElement(children: .contain)
        // Whether the person may act is the module's, not the card's the page was opened
        // with: on first launch the quiet account can arrive while the page is open, and
        // the bar comes up then. An inset, so the page scrolls under the capsule and its last
        // line stops clear of it. Not `.safeAreaBar`: it let iOS recolour the Town bar
        // (2026-09-24); the bar brings its own fade.
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if !reviewing, let words = actions.rsvp(current, bar: true, look: game == nil) {
                rsvpBar(words)
                    .transition(reduceMotion ? .opacity : .move(edge: .bottom))
            }
        }
        .animation(Motion.smooth, value: actions.canAct)
        // Light words on a game's dark and an Event's, its rows, buttons and bar with them, as a school's
        // page (TeamPage).
        .environment(\.colorScheme, .dark)
        // Hidden, never `navigationBarBackButtonHidden`. Hidden here, UIKit also turns
        // the swipe back off; `SwipeBack` (RootView) turns it back on.
        .toolbar(.hidden, for: .navigationBar)
        .animation(Motion.smooth, value: photos.count)
        // A goal's scorer under the score and its play in the list move the rest of the page down together
        // (game-card 09), rather than the page jumping.
        .animation(reduceMotion ? nil : Motion.smooth, value: game?.plays.count)
        .fullScreenCover(isPresented: $showingPhotos) {
            CoverPhotoViewer(photos: viewerPhotos, page: $viewerPage,
                             fallbackAspect: width / photoHeight)
                .navigationTransition(.zoom(sourceID: "hero", in: photoZoom))
        }
        .sheet(isPresented: $calendarShown) {
            // Apple's sheet in the phone's own appearance, not the page's dark.
            if let adding { AddToCalendar(entry: adding).environment(\.colorScheme, colorScheme) }
        }
        // A failed Join or Heart shakes and buzzes only while its page is open: the buzz
        // used to land on Town after a pop. Leaving never cancels the write itself.
        .onAppear {
            actions.pageOpened(item.id)
            live?.hold(liveHolder, [item])
            if !reviewing { LeftOff.page = item.id }
        }
        .onDisappear {
            if LeftOff.page == item.id { LeftOff.page = nil }
            actions.pageClosed(item.id)
            live?.hold(liveHolder, [])
        }
    }

    /// Our team's action photo on a game's page (game-card 41), until it fails: the page opens with it and takes its
    /// colour, as an Event's does, in place of the teams' colours.
    private var gamePhoto: URL? {
        game?.photo.map(\.url).flatMap { failedPhotos.contains($0) ? nil : $0 }
    }

    /// A game's page with our team's photo (game-card 41, Jesse's A: `references/game-action-photo/mock.html`): the photo
    /// from the screen's top melting into its own colour, the matchup low on it, the credit at its foot as a place
    /// photo's.
    private func gamePhotoTop(_ game: Game, url: URL) -> some View {
        EventMeltHero(url: url, width: width, height: photoHeight, pale: pale, cancelled: item.cancelled,
                      ready: PhotoPager.isShown(url, in: shownPhotos), onReady: { shown(url) }, onFailure: { drop(url) })
            .accessibilityElement(children: .ignore)
            // The credit says itself (PhotoCredit), so the photo is just a photo.
            .accessibilityLabel("Photo")
            // The mock's shade at the top, so the clock, the buttons and the title read over any photo (review).
            .overlay(alignment: .top) {
                LinearGradient(colors: [.black.opacity(0.5), .clear], startPoint: .top, endPoint: .bottom)
                    .frame(height: photoHeight * 0.24)
                    .allowsHitTesting(false)
            }
            .overlay(alignment: .top) {
                if !PhotoPager.isShown(url, in: shownPhotos) {
                    SkeletonBlock(cornerRadius: 0).frame(height: photoHeight).shimmering().transition(.opacity)
                }
            }
            .animation(Motion.smooth, value: shownPhotos)
            .pullStretch()
            .overlay(alignment: .bottom) {
                GameMatchup(game: game, when: current.whenLine?.text, cancelled: item.cancelled)
                    .onGeometryChange(for: CGFloat.self) { $0.frame(in: .named(Self.page)).maxY } action: { scrolled.titleFoot = $0 }
                    .padding(.horizontal, Metric.inset)
                    .padding(.bottom, EventLook.creditLine + EventLook.creditAboveFoot)
            }
            .overlay(alignment: .bottomLeading) {
                if let credit = game.photo?.creditLine, PhotoPager.isShown(url, in: shownPhotos) {
                    PhotoCredit(names: [credit])
                        .padding(.leading, EventLook.heartInset - PhotoCredit.edgeInset)
                        .padding(.bottom, EventLook.creditAboveFoot - PhotoCredit.edgeInset)
                }
            }
    }


    /// No photo: Apple Music's page (Jesse, 2026-12-10 and 11, BP app inside-cards 39), a logo too.
    private var sun: Bool { game == nil && Self.noPicture(item, failed: failedPhotos) }

    /// No photo to show and nothing to swipe through: what `sun` reads. A logo goes on the page's
    /// circle (Jesse, 2026-12-02: yes to "move those Events to this page, with the logo in the circle").
    static func noPicture(_ item: FeedCardItem, failed: Set<URL> = []) -> Bool {
        item.pagePhotos(failed: failed).isEmpty && heroPages(item, failed: failed).isEmpty
    }

    /// The no-photo page's picture of its host, as Apple Music's artist: the host the card's mark shows and a tap opens
    /// (`FeedCardItem.hostMark`, codebase-health-3 25), its logo or photo, else the logo on its card or its place's. None,
    /// no circle (Jesse, 2026-12-02: "if there is a host but it doesn't have a photo, just don't put the circle up
    /// there. Just leave the calendar there").
    static func face(_ item: FeedCardItem) -> EventFace.Picture? {
        if let picture = item.hostMark.picture {
            return FeedCardImageSource(picture).logo.map { .logo($0) } ?? .photo(picture.url)
        }
        return (item.image.logo ?? item.place?.logo).map { .logo($0) }
    }

    /// The host's picture on the no-photo page, until it fails to load: then no circle, and the host's own colour.
    private var face: EventFace.Picture? { faceFailed ? nil : Self.face(item) }

    /// The no-photo page's ground: its host's picture's colour at Apple Music's darkness once it's read, Apple's own
    /// grey before; with no picture, the host's own of two colours (Jesse, 2026-12-02: "if they don't have a logo, then
    /// we do one of these custom ones"). Grey once called off.
    private var musicGround: EventLook.MusicGround {
        if item.cancelled { return EventLook.musicGround(EventLook.grey) }
        if let pageColor { return EventLook.musicGround(pageColor) }
        guard face == nil else { return EventLook.musicGround(EventLook.grey) }
        return EventLook.musicGround(EventLook.fade(for: item.hostName.isEmpty ? item.title : item.hostName))
    }

    /// The no-photo page's date tile, Apple Music's "Dec" over "16"; nil with no day.
    static func dateTile(_ item: FeedCardItem) -> (month: String, day: String)? {
        item.when.map { (Town.format($0.start, "MMM"), Town.format($0.start, "d")) }
    }

    /// The page's colours from its picture's colour; none until the picture is here.
    private var wash: EventLook.Wash? {
        pageColor.map { photo in
            EventLook.wash(heroColor(photo))
        }
    }

    /// The colour under the finger as the hero swipes: between the two pictures it sits between, each its own once it
    /// has landed and the first picture's until then.
    private func heroColor(_ photo: UInt32) -> UInt32 {
        let pages = heroPages
        guard pages.count > 1 else { return photo }
        let at = Self.between(heroSwipe, count: pages.count)
        let color = { (index: Int) in index == 0 ? photo : pageColors[pages[index].url] ?? photo }
        return EventLook.blend(color(at.page), color(at.page + 1), at.toward)
    }

    /// Reads the page's colour off a picture that's just landed: the most common colourful hue, or grey
    /// once it's called off, since its photo is black and white (`EventLook`, tested).
    private func takeColor(from image: CGImage) {
        let pixels = EventLook.pixels(of: image)
        pale = EventLook.brightness(pixels: pixels) > EventLook.pale
        pageColor = item.cancelled ? EventLook.grey : EventLook.dominant(pixels: pixels)
    }

    /// Where it was found: every read sends it with the Event card (BP app codebase-health-2).
    private var link: BusinessPage.LinkRow? { Self.sourceLink(item.sourceURL) }

    // MARK: A game (game-card 05)

    /// The game as it is now, its score and plays coming in; else as the page was opened.
    private var game: Game? {
        live?.game(item) ?? item.game
    }

    /// The opened Event with that game, so a final reaching the open page turns its bar to "went"
    /// and its day line to the day, as the card does.
    private var current: FeedCardItem {
        var card = item
        card.game = game
        return card
    }

    // MARK: The picture (inside-cards 15 and 17)

    /// The card's picture (`FeedCardItem.pagePhotos`): the Event's own, else its place's, saved by Block Party,
    /// so nothing is looked up; never its place's cover alone (BP app town-feed 72). One picture, so the page
    /// doesn't swipe (Jesse, 2026-11-06).
    private var photos: [FeedCardImageSource] {
        item.pagePhotos(failed: failedPhotos)
    }

    /// The picture, when it shows as a flyer: a flyer (BP app event-photos 16), or a photo too small to fill
    /// the top without a blur, whole as a flyer is (Jesse, 2026-11-17, BP app event-photo-sharp), unless the
    /// page swipes from it to the Event's flyer or through an exhibit's pieces, whose pictures all fill the top
    /// alike (event-photos 25). One that failed to load has left the list.
    private var flyer: URL? {
        guard let first = photos.first, let url = first.url else { return nil }
        if item.whole, item.image.url == url { return url }
        guard item.flyer == nil, item.pieces.isEmpty, case .placePhoto(_, _, let aspect?, let height?) = first,
              Self.tooSmall(aspect: aspect, height: height, frame: EventLook.card(aspect: aspect, flyer: false, width: width),
                            scale: displayScale) else { return nil }
        return url
    }

    /// A photo stretched more than this to fill the top shows whole instead (Jesse, 2026-11-17: 1.10).
    static let mostStretch: CGFloat = 1.10

    /// A photo `height` pixels tall at `aspect` (width over height) would be stretched past `mostStretch` to
    /// fill `frame` points at `scale`: the Grey Face Rescue photo, 1600 x 1067, fills 402 x 410 at 3x 1.15 times.
    static func tooSmall(aspect: Double, height: Int, frame: CGSize, scale: CGFloat) -> Bool {
        guard aspect > 0, height > 0 else { return false }
        let pixels = CGSize(width: CGFloat(aspect) * CGFloat(height), height: CGFloat(height))
        return max(frame.width * scale / pixels.width, frame.height * scale / pixels.height) > mostStretch
    }

    /// A picture's shape, width over height: as it decoded, so a flyer never crops; before that as the database sent
    /// it, else square.
    private func aspect(of url: URL, _ picture: FeedCardImageSource) -> CGFloat {
        if let image = FeedCardImageLoader.shared.largest(for: url), image.height > 0 {
            return CGFloat(image.width) / CGFloat(image.height)
        }
        if case .placePhoto(_, _, let aspect?, _) = picture { return aspect }
        return 1
    }

    /// A photo's height at this width: edge to edge, 410 pt on the mock's phone.
    private var photoHeight: CGFloat { EventLook.photoHeight * width / EventLook.mockWidth }

    /// The picture at the top, a rounded card under the back button, as Luma's (BP app card-opens-luma 01): a photo in its
    /// own shape or a flyer whole. Town's heart sits on it, and a photo's credit beside the heart; a flyer's credit goes
    /// under it, so it never covers the flyer's words. An Event with its own photo swipes through an exhibit's other
    /// pieces and its flyer (`heroPager`, event-photos 25, town-feed 59).
    @ViewBuilder private var lookHero: some View {
        let pages = heroPages
        Group {
            if !pages.isEmpty {
                heroPager(pages)
            } else if let picture = photos.first, let url = picture.url {
                heroPicture(url: url, picture: picture, isFlyer: flyer == url, aspect: aspect(of: url, picture))
            }
        }
        // Under the back button, which keeps to the page's safe area while the page runs under the clock (`safeTop`).
        .padding(.top, safeTop + EventLook.cardTop)
        // A photo with no stored shape takes its own as it decodes: the words under it hold still (card-opens-luma 02). Not
        // the pager, whose height follows a sideways swipe.
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(Self.page)) } action: { old, new in
            if heroPages.isEmpty { holdStill(old: old, new: new) }
        }
    }

    /// The card's size for a picture in the hero.
    private func card(_ isFlyer: Bool, aspect: CGFloat) -> CGSize {
        EventLook.card(aspect: aspect, flyer: isFlyer, width: width)
    }

    /// One picture as the hero shows it, the rounded card centred with its gap to the title under it, its heart and credit
    /// on it. In the pager (`chrome` false) the heart and credit sit over the set instead, still as the finger drags.
    private func heroPicture(url: URL, picture: FeedCardImageSource, isFlyer: Bool, aspect: CGFloat,
                             chrome: Bool = true, source: Bool = true) -> some View {
        let size = card(isFlyer, aspect: aspect)
        let shape = RoundedRectangle(cornerRadius: EventLook.cardCorner, style: .continuous)
        // A button, so a finger down gives the Picture press (taste.md 2026-12-02); under the heart and credit, which keep
        // their own taps, and beside the pinch, the pager's swipe and the page's scroll (swift-traps: press by ButtonStyle).
        return Button(action: openPhotos) {
            EventCardPhoto(url: url, size: size, cancelled: item.cancelled, onReady: { shown(url) }, onFailure: { drop(url) })
                // A shimmer until the bitmap lands, as the carousel had.
                .overlay {
                    if !PhotoPager.isShown(url, in: shownPhotos) {
                        SkeletonBlock(cornerRadius: EventLook.cardCorner).shimmering().transition(.opacity)
                    }
                }
                .animation(Motion.smooth, value: shownPhotos)
                .contentShape(shape)
        }
        .buttonStyle(HeroPress(lifted: heroLifted))
        // A card still loading can't open yet, so it doesn't press either.
        .disabled(!PhotoPager.isShown(url, in: shownPhotos))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(picture.attribution.map { "Photo, by \($0)" } ?? "Photo")
        .accessibilityIdentifier(isFlyer && swipeFlyer == url ? "event-page-flyer" : "event-page-picture")
        .accessibilityAction(named: "Open photo") { openPhotos() }
        // Two fingers lift the card alone where it sits (BP app photo-zoom): its heart and credit step aside till it
        // lands (Jesse, 2026-11-20: "i only want photo to be zoomed on"). The slot is clear: the page's colour is
        // under it.
        .pinchToZoom(corner: EventLook.cardCorner, slot: .clear, lifted: $heroLifted)
        // The viewer zooms from the card on show alone: a pager keeps its neighbours alive, so they take their own ids.
        .matchedTransitionSource(id: source ? "hero" : url.absoluteString, in: photoZoom) { $0.clipShape(shape) }
        .overlay(alignment: .bottomTrailing) {
            if chrome, !reviewing, !heroLifted {
                TownCardHeart(item: item)
                    .padding(.trailing, isFlyer ? EventLook.heartFlyerInset : EventLook.heartInset)
                    .padding(.bottom, isFlyer ? EventLook.heartFlyerInset : EventLook.heartAboveFoot - TownCardHeart.side)
            }
        }
        .overlay(alignment: .bottomLeading) {
            if chrome, !heroLifted, !isFlyer, let credit = picture.attribution, PhotoPager.isShown(url, in: shownPhotos) {
                PhotoCredit(names: [credit], report: picture.report(place: item.whereLine), spoken: false)
                    .padding(.leading, EventLook.heartInset - PhotoCredit.edgeInset)
                    .padding(.bottom, EventLook.creditAboveFoot - PhotoCredit.edgeInset)
            }
        }
        .frame(width: width)
        .padding(.bottom, EventLook.cardBottom)
        .transition(.opacity)
    }

    // MARK: Its own photo, an exhibit's other pieces, then its flyer (event-photos 25, town-feed 59)

    /// The pictures the hero swipes through: the Event's own photo while it is on show, an exhibit's other pieces, then
    /// its flyer, skipping any that failed. None when there is only one, so the page shows it alone.
    private var heroPages: [HeroPage] {
        Self.heroPages(item, failed: failedPhotos)
    }

    static func heroPages(_ item: FeedCardItem, failed: Set<URL>) -> [HeroPage] {
        guard !item.whole, item.image.url != nil,
              item.pagePhotos(failed: failed).first?.url == item.image.url || !item.pieces.isEmpty else { return [] }
        return heroPages(own: item.image, pieces: item.pieces, flyer: item.flyer, failed: failed)
    }

    /// The flyer the hero ends on, when it has one.
    private var swipeFlyer: URL? {
        heroPages.last.flatMap { $0.flyer ? $0.url : nil }
    }

    /// How far the flyer has come in: 0 until the picture before it, 1 on it.
    private var flyerIn: CGFloat {
        guard swipeFlyer != nil else { return 0 }
        return min(max(heroSwipe - CGFloat(heroPages.count - 2), 0), 1)
    }

    /// The flyer's shape: as it decoded, else as the database sent it, else square.
    private var swipeAspect: CGFloat {
        if let url = item.flyer, let image = FeedCardImageLoader.shared.largest(for: url), image.height > 0 {
            return CGFloat(image.width) / CGFloat(image.height)
        }
        return item.flyerAspect.map { CGFloat($0) } ?? 1
    }

    /// The pictures side by side, a page at a time, as Instagram's photo set (Jesse, 2026-11-10: "you could swipe and
    /// then see the full list of things"; 2026-11-17: "like an Instagram carousel"). The frame grows from a photo's
    /// height to the flyer's as the finger drags, so the flyer stays its full size, and the page's colour goes from one
    /// picture's to the next with it; both turn back if the finger does. Dots level with the heart say which is on show.
    private func heroPager(_ pages: [HeroPage]) -> some View {
        let cards = pages.map { card($0.flyer, aspect: $0.flyer ? swipeAspect : aspect(of: $0.url, $0.picture)) }
        let heights = cards.map { $0.height + EventLook.cardBottom }
        // Each heart's middle, down from the frame's top.
        let dots = zip(pages, cards).map { page, card in
            page.flyer ? card.height - EventLook.heartFlyerInset - TownCardHeart.side / 2
                       : card.height - EventLook.heartAboveFoot + TownCardHeart.side / 2
        }
        let at = Self.between(heroSwipe, count: pages.count)
        let height = heights[at.page] + (heights[at.page + 1] - heights[at.page]) * at.toward
        let dot = dots[at.page] + (dots[at.page + 1] - dots[at.page]) * at.toward
        let swipe = min(max(heroSwipe, 0), CGFloat(pages.count - 1))
        let shown = Int(swipe.rounded())
        // One heart and one credit over the set, as Instagram's post keeps its buttons still (the approved mock): the
        // heart moves only toward a flyer's corner, and the credit fades to the name of the picture nearest the finger.
        let hearts = zip(pages, cards).map { page, card in
            page.flyer ? ((width - card.width) / 2 + EventLook.heartFlyerInset, EventLook.cardBottom + EventLook.heartFlyerInset)
                       : ((width - card.width) / 2 + EventLook.heartInset,
                          EventLook.cardBottom + EventLook.heartAboveFoot - TownCardHeart.side)
        }
        let heart = (hearts[at.page].0 + (hearts[at.page + 1].0 - hearts[at.page].0) * at.toward,
                     hearts[at.page].1 + (hearts[at.page + 1].1 - hearts[at.page].1) * at.toward)
        let near = pages[shown]
        let credit = near.flyer || !PhotoPager.isShown(near.url, in: shownPhotos) ? nil : near.picture.attribution
        return ScrollView(.horizontal) {
            LazyHStack(spacing: 0) {
                ForEach(Array(pages.enumerated()), id: \.element.url) { index, page in
                    heroPicture(url: page.url, picture: page.picture, isFlyer: page.flyer,
                                aspect: page.flyer ? swipeAspect : aspect(of: page.url, page.picture), chrome: false,
                                source: index == (heroPage ?? 0))
                        .frame(width: width, height: height, alignment: .top)
                        .accessibilityHidden(index != shown)
                        .id(index)
                }
            }
            .scrollTargetLayout()
        }
        .scrollIndicators(.hidden)
        // The card's shadow runs past the frame's top; only the cards' sides meet the screen's.
        .scrollClipDisabled()
        .scrollTargetBehavior(.paging)
        .scrollPosition(id: $heroPage)
        // A piece or the flyer swiped to (feed-learns 02); VoiceOver's pages too. The first is where it starts.
        .onChange(of: heroPage) { _, page in if (page ?? 0) > 0 { tapped(.photo) } }
        .onScrollGeometryChange(for: CGFloat.self) { $0.contentOffset.x / max($0.containerSize.width, 1) } action: { _, x in
            heroSwipe = x
        }
        .frame(height: height)
        .overlay(alignment: .top) {
            if !reviewing, !heroLifted {
                EventPageDots(count: pages.count, page: swipe)
                    .offset(y: dot - EventPageDots.side / 2)
            }
        }
        .overlay(alignment: .bottomTrailing) {
            if !reviewing, !heroLifted {
                TownCardHeart(item: item)
                    .padding(.trailing, heart.0)
                    .padding(.bottom, heart.1)
            }
        }
        .overlay(alignment: .bottomLeading) {
            if !heroLifted, let credit {
                PhotoCredit(names: [credit], report: near.picture.report(place: item.whereLine), spoken: false)
                    .padding(.leading, EventLook.cardSide + EventLook.heartInset - PhotoCredit.edgeInset)
                    .padding(.bottom, EventLook.cardBottom + EventLook.creditAboveFoot - PhotoCredit.edgeInset)
                    .opacity(Double(max(0, 1 - abs(swipe - CGFloat(shown)) * 2)))
                    .id(near.url)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(pages[shown].flyer ? "Flyer, \(shown + 1) of \(pages.count)" : "Photo \(shown + 1) of \(pages.count)")
        .accessibilityAdjustableAction { direction in
            let next = (heroPage ?? 0) + (direction == .increment ? 1 : -1)
            withAnimation(reduceMotion ? nil : Motion.smooth) { heroPage = min(max(next, 0), pages.count - 1) }
        }
    }

    /// What the viewer swipes through: the hero's set, else its one picture, each in the shape the card shows it, so a
    /// flyer not yet decoded still opens in its own shape. A logo never reaches the hero (`sun`).
    private var viewerPhotos: [PlacePicture] {
        let pages = heroPages
        let shown: [(URL, CGFloat)] = pages.isEmpty
            ? photos.first.flatMap { picture in picture.url.map { [($0, aspect(of: $0, picture))] } } ?? []
            : pages.map { ($0.url, $0.flyer ? swipeAspect : aspect(of: $0.url, $0.picture)) }
        return shown.map { url, aspect in
            PlacePicture(url: url, kind: .photo, width: 1000, height: max(1, Int((1000 / max(aspect, 0.01)).rounded())))
        }
    }

    /// The picture opens whole once it has landed (before, the viewer would open on black): never at the end of a pinch,
    /// whose fingers can lift as a tap.
    private func openPhotos() {
        let page = heroPages.isEmpty ? 0 : (heroPage ?? 0)
        let photos = viewerPhotos
        guard !heroLifted, photos.indices.contains(page), PhotoPager.isShown(photos[page].url, in: shownPhotos) else { return }
        Haptics.light()
        viewerPage = page
        showingPhotos = true
    }

    /// The picture's bitmap is on screen: its credit can show, and the page takes its colour.
    private func shown(_ url: URL) {
        // On a spring, so a card that takes its own shape as it lands moves the words under it smoothly; at once on a page
        // read further down, which `holdStill` keeps where it is (an Event's own photo has no stored shape, card-opens-luma 02).
        if !model.moving, (LeftOff.pageY[item.id] ?? 0) > Metric.scrolledAfter {
            var still = Transaction()
            still.disablesAnimations = true
            withTransaction(still) { _ = shownPhotos.insert(url) }
        } else {
            withAnimation(reduceMotion ? nil : Motion.smooth) { _ = shownPhotos.insert(url) }
        }
        guard let image = FeedCardImageLoader.shared.largest(for: url) else { return }
        // Each picture to swipe to keeps its own colour, which the page goes to as it comes in (town-feed 59).
        if heroPages.dropFirst().contains(where: { $0.url == url }) {
            let pixels = EventLook.pixels(of: image)
            let color = item.cancelled ? EventLook.grey : EventLook.dominant(pixels: pixels)
            withAnimation(reduceMotion ? nil : Motion.smooth) {
                pageColors[url] = color
            }
        } else {
            takeColor(from: image)
        }
    }

    /// Whose photo is on screen, once it is: nil before, and for a photo with no credit.
    private var creditName: String? {
        guard let picture = photos.first, let url = picture.url, PhotoPager.isShown(url, in: shownPhotos) else { return nil }
        return picture.attribution
    }

    // MARK: The words (inside-cards 17)

    /// The lines' colour: a light tint of the page's colour; white until the colour is here.
    private var tint: Color {
        wash.map { Color(hex: $0.tint) } ?? .white
    }

    /// Under the picture: a flyer's credit, the big centred title, the date and place in the tint, the two
    /// big buttons, the host's row, the Going chat and About. With no picture, `musicWords`.
    private var lookWords: some View {
        let ink: Color = .white
        let link = self.link
        let place = Self.placeText(item)
        // Map opens the small map below with a spot, else Apple Maps at the place (inside-cards 19); the page
        // it was found on by its app's name, else Website. With no one place, Website takes the whole row.
        let map = EventMapRoute.route(item)
        return VStack(spacing: 0) {
            PagePart { pictureTop(map: map, link: link, place: place, ink: ink) }

            // The small map, right below the buttons, opening and closing in place.
            if case .ourMap(let at)? = map {
                EventSmallMap(item: item, shot: model.mapShot, tried: model.mapTried) { openFullMap(at) }
                    .padding(.top, EventLook.smallMapTop)
                    .frame(height: smallMap ? EventLook.smallMapTop + EventLook.smallMap : 0, alignment: .top)
                    .clipped()
                    .allowsHitTesting(smallMap)
                    .accessibilityHidden(!smallMap)
                    .onGeometryChange(for: CGFloat.self) { $0.frame(in: .named(Self.page)).minY } action: { smallMapTop = $0 }
            }

            // A long Event's parts (happening-now 06): none, no section. Held still as the read lands (`partsLanding`), never as a
            // day is picked: that row is under the finger.
            EventScheduleSection(parts: model.parts, ink: ink, tint: tint, picked: Hue.onBrandDisc)
                .animation(reduceMotion ? nil : Motion.smooth, value: model.parts)
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(Self.page)) } action: { old, new in
                    guard model.partsLanding else { return }
                    model.partsLanding = false
                    holdStill(old: old, new: new)
                }

            // The rows a network read brings, held together so the page can keep what's read still as they land.
            VStack(spacing: 0) {
                // Who hosts it, with Instagram's Follow, in a plain row (follows 02; inside-cards 09).
                EventHostRow(item: item, top: EventLook.hostTop, plain: true)

                // Who's going, where Luma's is (inside-cards 36).
                if !reviewing { EventGoingSection(item: current) }

                if goingChat {
                    ChatRoomRow(title: "Going chat", isIn: actions.going(current).isGoing,
                                listed: { [id = current.id] in $0.chat(forEvent: id) },
                                access: { [id = current.id] in try await $0.goingAccess(id) },
                                route: { [current] in .going(current, isHost: $0) })
                }
            }
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(Self.page)) } action: { old, new in
                holdStill(old: old, new: new)
            }

            if let about = Self.aboutText(item.description, lineup: item.lineup ? item.hostName : nil) {
                EventAbout(text: about)
                    .padding(.top, EventLook.aboutTop)
            }

            // Somewhere to go next, never a dead end (first-look 08). None: no section.
            // Not in the Review queue: its sheet's stack opens no Event from a row.
            let more = reviewing ? [] : Self.moreThisWeek(item, cards: townFeed?.cards ?? [], now: .now)
            if !more.isEmpty {
                EventMoreThisWeek(events: more)
                    .padding(.top, EventLook.aboutTop)
            }
        }
        .padding(.horizontal, EventLook.side)
        .padding(.bottom, Metric.contentBottom)
        .frame(maxWidth: .infinity)
    }

    /// The late rows (or the photo card, taking its shape) changed height on a page scrolled down far enough that what's
    /// under them shows: the page moves by the same amount at once, so About and what's under it don't jump
    /// (card-opens-luma 02). At the page's top, or with them still below the screen, they land as before. Not while the page
    /// moves: a recording showed the page jump, then slide back over 1.5 s (the Schedule waits for rest instead, `EventPageModel.scroll`).
    private func holdStill(old: CGRect, new: CGRect) {
        let grew = new.height - old.height
        guard abs(grew) > 0.5, abs(new.minY - old.minY) < 0.5, !model.moving, landAt == nil,
              let y = LeftOff.pageY[item.id], y > Metric.scrolledAfter, old.maxY < visibleBottom else { return }
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) { position.scrollTo(y: max(0, y + grew)) }
    }

    /// A picture's words (inside-cards 17): a flyer's credit, the big centred title, the date and place in the tint, and
    /// the two big buttons.
    @ViewBuilder private func pictureTop(map: EventMapRoute?, link: BusinessPage.LinkRow?, place: String?, ink: Color) -> some View {
        // The flyer it swipes to has its credit there too, coming in with it (town-feed 59).
        if let second = swipeFlyer, let credit = item.flyerCredit {
            HStack {
                Spacer(minLength: 0)
                PhotoCredit(names: [credit], report: FeedCardImageSource.placePhoto(second, credit: credit)
                                .report(place: item.whereLine))
                    // Its right edge on the card's, 20 pt in where the words are 16.
                    .padding(.trailing, EventLook.cardSide - EventLook.side - PhotoCredit.edgeInset)
            }
            .frame(height: EventLook.creditLine * flyerIn)
            .opacity(Double(flyerIn))
            .clipped()
        }
        if flyer != nil, let credit = creditName, let picture = photos.first {
            HStack {
                Spacer(minLength: 0)
                // The picture's label already says it ("Photo, by givemn").
                PhotoCredit(names: [credit], report: picture.report(place: item.whereLine), spoken: false)
                    // Its right edge on the card's, 20 pt in where the words are 16.
                    .padding(.trailing, EventLook.cardSide - EventLook.side - PhotoCredit.edgeInset)
            }
            .frame(height: EventLook.creditLine)
        }
        Text(item.title)
            .font(.display(EventLook.title))
            .lineHeight(Font.titleLine(EventLook.titleLine / EventLook.title))
            .multilineTextAlignment(.center)
            .foregroundStyle(ink)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity)
            .accessibilityAddTraits(.isHeader)
            // Called off, VoiceOver says so with the title: the bar's red pill comes last.
            .accessibilityValue(item.cancelled ? "Canceled" : "")
            .padding(.top, EventLook.titleTop)
            // Without the flyer's credit, the title still sits where it does under a flyer alone (town-feed 59).
            .padding(.top, swipeFlyer == nil || item.flyerCredit != nil ? 0 : EventLook.creditLine * flyerIn)
            .onGeometryChange(for: CGFloat.self) { $0.frame(in: .named(Self.page)).maxY } action: { scrolled.titleFoot = $0 }

        let date = Self.dateLine(current)
        let price = Self.priceLine(ages: item.ages, price: item.price)
        let signup = Self.signupLine(item.signupBy)
        if date != nil || place != nil || !price.isEmpty || signup != nil {
            VStack(spacing: EventLook.lineHeight - EventLook.lineNatural) {
                if let date {
                    // A Friends Event says so at the line's end, as its Town card does (BP app backlog 113).
                    WhenWords.words(date.oneLine, friends: item.friendsOnly)
                        .accessibilityLabel(WhenWords.spoken(date.spoken, friends: item.friendsOnly))
                }
                // Each place on its own line, in the order its host picked them (town-feed 54, Uber's Route order).
                if let place {
                    ForEach(Array(([place] + model.morePlaces).enumerated()), id: \.offset) { _, name in
                        Text(name)
                    }
                }
                // The price when a source said it (inside-cards 14), led by who it's for by age like a LEGO
                // box's "18+ | 10273 | 3231 pcs" (inside-cards 30); nothing when unknown, never a placeholder.
                if !price.isEmpty {
                    Self.priceText(price).accessibilityLabel(price.joined(separator: ", "))
                }
                // The last day to sign up on its own line, "Sign-up closed" once it's gone (watch-every-place 51).
                if let signup {
                    Text(signup)
                }
            }
            .font(.apple(EventLook.line))
            .multilineTextAlignment(.center)
            .foregroundStyle(tint)
            .animation(reduceMotion ? nil : Motion.smooth, value: pageColor)
            .animation(reduceMotion ? nil : Motion.smooth, value: model.morePlaces)
            .frame(maxWidth: .infinity)
            .padding(.top, EventLook.linesTop)
            // More places come with a read: on a page read further down, what's under them holds still (card-opens-luma 02).
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(Self.page)) } action: { old, new in
                holdStill(old: old, new: new)
            }
        }

        // The weather on its own row (inside-cards 42): Search's map card pill and Apple's mark in the credit's chip.
        // Its height is kept from the first frame while a read may come; a failed read closes it.
        if weatherAsk != nil && !model.weatherFailed {
            HStack(spacing: EventLook.weatherRowGap) {
                if let weather = model.weather {
                    Button {} label: { WeatherPillWords(weather: weather) }
                        .buttonStyle(MeetupPillStyle(height: NowMapFrame.pill, minWidth: 0, sidePadding: NowMapFrame.pillPad))
                        .allowsHitTesting(false)
                        .accessibilityElement(children: .ignore)
                        .accessibilityRemoveTraits(.isButton)
                        .accessibilityLabel(weather.spoken)
                    WeatherChip(weather: weather)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: NowMapFrame.pill)
            .padding(.top, EventLook.weatherRowTop)
        }

        if map != nil || link != nil {
            HStack(spacing: EventLook.buttonGap) {
                if let map {
                    EventBigButton(glyph: "map", word: "Map", lit: smallMap) { tapMap(map) }
                        .accessibilityHint(mapHint(map))
                }
                if let link {
                    EventBigButton(glyph: link.glyph, word: Self.linkWord(link)) {
                        tapped(.link)
                        openURL(link.url)
                    }
                }
            }
            .padding(.top, EventLook.buttonsTop)
        }

    }

    // MARK: No photo: Apple Music's top, Luma's sections (inside-cards 39)

    /// The no-photo page (Jesse, 2026-12-10 and 11, four rounds of the mock, BP app `references/event-page-apple-music`):
    /// Apple Music's concert page at the top, About right under its buttons and over the date card (Jesse, 2026-12-14:
    /// "move the about right below instagram and above the date", BP app inside-cards 43), then Luma's Location with our
    /// map always open (no Map button), the host right under it, Schedule, who's going and More this week, each under
    /// Luma's head.
    private var musicWords: some View {
        let place = Self.placeText(item)
        let map = EventMapRoute.route(item)
        let hosts = EventHostRow.carried(item)
        return VStack(alignment: .leading, spacing: 0) {
            PagePart { musicTop }
            if let about = Self.aboutText(item.description, lineup: item.lineup ? item.hostName : nil) {
                EventAbout(text: about, sun: true)
            }
            musicCard
            if place != nil || map != nil {
                EventSectionHead(word: "Location")
                location(place: place, map: map)
            }
            if !hosts.isEmpty {
                EventSectionHead(word: hosts.count > 1 ? "Hosts" : "Host")
                EventHostRow(item: item, top: EventLook.lumaHostTop, plain: true, sun: true)
            }
            // A long Event's parts (happening-now 06): none, no section.
            EventScheduleSection(parts: model.parts, ink: .white, tint: .white.opacity(EventLook.lumaGrey), picked: Hue.onBrandDisc,
                                 sun: true)
                .animation(reduceMotion ? nil : Motion.smooth, value: model.parts)
            // Who's going, as Luma's (inside-cards 36).
            if !reviewing { EventGoingSection(item: current, sun: true) }
            // Somewhere to go next, never a dead end (first-look 08). None: no section.
            let more = reviewing ? [] : Self.moreThisWeek(item, cards: townFeed?.cards ?? [], now: .now)
            if !more.isEmpty { EventMoreThisWeek(events: more, sun: true) }
        }
        .padding(.horizontal, EventLook.musicSide)
        .padding(.bottom, Metric.contentBottom)
        .frame(maxWidth: .infinity)
    }

    /// Apple Music's top (Jesse, 2026-12-10: "the Bruno Mars in the circle, that could be any logo, that could be any
    /// person", "I love the shadows around that, and then I love the calendar right next on the bottom right of it"):
    /// the host's picture in the big circle with the date tile on its corner, else the tile alone; the title in Apple's
    /// font (round 3); Website and the Going chat. The date card follows About in `musicWords`.
    private var musicTop: some View {
        let tile = Self.dateTile(current).map { EventDateTile(month: $0.month, day: $0.day) }
        return VStack(spacing: 0) {
            Group {
                if let face {
                    let circle = EventFace(picture: face, onImage: { takeColor(from: $0) },
                                           onFailure: { withAnimation(reduceMotion ? nil : Motion.smooth) { faceFailed = true } })
                        .overlay(alignment: .bottomTrailing) {
                            if let tile { tile.offset(x: EventLook.musicTileOver, y: EventLook.musicTileBelow) }
                        }
                    // A tap opens the host, as Apple Music's circle opens the artist (Jesse, 2026-12-11: yes). VoiceOver
                    // has the Host row below for it.
                    if let host = EventHostRow.carried(item).first, opener?.opens(host) == true {
                        Button { openHost(host) } label: { circle }
                            .buttonStyle(.press(.squish))
                    } else {
                        circle
                    }
                } else if let tile {
                    tile
                }
            }
            .accessibilityHidden(true)
            .padding(.top, EventLook.musicTop)
            Text(item.title)
                .appleFont(EventLook.musicTitle, weight: .bold)
                .multilineTextAlignment(.center)
                .foregroundStyle(.white)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)
                .accessibilityAddTraits(.isHeader)
                // Called off, VoiceOver says so with the title: the bar's red pill comes last.
                .accessibilityValue(item.cancelled ? "Canceled" : "")
                .padding(.top, EventLook.musicTitleTop)
                .onGeometryChange(for: CGFloat.self) { $0.frame(in: .named(Self.page)).maxY } action: { scrolled.titleFoot = $0 }
            musicButtons
        }
    }

    private func openHost(_ host: FollowRow) {
        guard Date().timeIntervalSince(hostOpenedAt) > HostOpener.again else { return }
        hostOpenedAt = Date()
        tapped(.place)
        opener?.open(host)
    }

    /// Apple Music's pills (round 3: "if there are tickets, keep the get tickets exactly where it is", "Event group
    /// chat"): the page it was found on at the left, the Going chat at its right for the host and the people Going, sharing
    /// the row; then the heart in its own short pill at the end (Jesse, 2026-12-11). Get Tickets takes the left once
    /// ticket links exist (watch-every-place 66).
    private var musicButtons: some View {
        let link = self.link
        let both = link != nil && chatShown
        let wide = link != nil || chatShown
        let heart = !reviewing
        return HStack(spacing: 0) {
            HStack(spacing: both ? EventLook.musicButtonGap : 0) {
            if let link {
                Button {
                    tapped(.link)
                    openURL(link.url)
                } label: {
                    EventMusicPill(glyph: link.glyph, word: Self.linkWord(link))
                }
                .buttonStyle(.press(.squish))
            }
            if goingChat {
                ChatRoomRow(title: "Going chat", isIn: actions.going(current).isGoing,
                            listed: { [id = current.id] in $0.chat(forEvent: id) },
                            access: { [id = current.id] in try await $0.goingAccess(id) },
                            route: { [current] in .going(current, isHost: $0) },
                            pill: true, shown: $chatShown)
            }
            }
            if heart {
                // Alone, it sits in the middle, under the title.
                if !wide { Spacer(minLength: 0) }
                TownCardHeart(item: item, pill: true)
                    .padding(.leading, wide ? EventLook.musicButtonGap : 0)
                if !wide { Spacer(minLength: 0) }
            }
        }
        // Each pill as tall as the tallest, once a large text size grows one.
        .fixedSize(horizontal: false, vertical: true)
        .padding(.top, wide || heart ? EventLook.musicActsTop : 0)
        .animation(reduceMotion ? nil : Motion.smooth, value: chatShown)
    }

    /// Apple Music's date card: the day over its hours with the round calendar button, which adds it to the phone's
    /// calendar; under a hairline, who it's for by age and its price, then the last day to sign up, when a source said
    /// them (picked: Apple's card holds a row per fact).
    @ViewBuilder private var musicCard: some View {
        let day = Self.dayLines(current)
        let price = Self.priceLine(ages: item.ages, price: item.price)
        let signup = Self.signupLine(item.signupBy)
        let more = !price.isEmpty || signup != nil
        if day != nil || more {
            let shape = RoundedRectangle(cornerRadius: EventLook.musicCardCorner, style: .continuous)
            VStack(spacing: 0) {
                if let day {
                    let entry = Self.calendarEntry(current)
                    // A Friends Event says so at the end of its day and hours, as its Town card does (BP app backlog 113).
                    let friends = item.friendsOnly
                    musicRow(WhenWords.words(day.first, friends: friends && day.second == nil),
                             day.second.map { WhenWords.words($0, friends: friends) })
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(WhenWords.spoken(day.spoken, friends: friends))
                        .overlay(alignment: .trailing) {
                            if let entry {
                                Button {
                                    adding = entry
                                    calendarShown = true
                                } label: {
                                    Image(systemName: "calendar.badge.plus")
                                        .font(.glyph(EventLook.musicRoundGlyph, weight: .medium))
                                        .foregroundStyle(.white)
                                        .frame(width: EventLook.musicRound, height: EventLook.musicRound)
                                        .background(.white.opacity(EventLook.musicRoundFill), in: Circle())
                                        .frame(width: MeetupPillStyle.minTarget, height: MeetupPillStyle.minTarget)
                                        .contentShape(Circle())
                                }
                                .buttonStyle(.press(.squish))
                                .accessibilityLabel("Add to calendar")
                                .padding(.trailing, EventLook.musicRowInset - (MeetupPillStyle.minTarget - EventLook.musicRound) / 2)
                            }
                        }
                }
                if day != nil, more {
                    Color.white.opacity(EventLook.musicCardRim)
                        .frame(height: 0.5)
                        .padding(.horizontal, EventLook.musicRowInset)
                }
                if more {
                    // The price line's facts, LEGO's way (inside-cards 30), over the sign-up day; either alone.
                    musicRow(price.isEmpty ? Text(signup ?? "") : Self.priceText(price), price.isEmpty ? nil : signup.map { Text($0) })
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel((price + [signup].compactMap { $0 }).joined(separator: ", "))
                }
            }
            .background(.black.opacity(EventLook.musicCardFill), in: shape)
            .overlay { shape.strokeBorder(.white.opacity(EventLook.musicCardRim), lineWidth: 0.5) }
            .padding(.top, EventLook.musicCardTop)
        }
    }

    /// One row of the date card: Semibold 16 over Regular 15 in white at 72%, or one line in the middle of the row.
    private func musicRow(_ first: Text, _ second: Text?) -> some View {
        VStack(alignment: .leading, spacing: EventLook.musicRowLineGap) {
            first
                .appleFont(EventLook.musicRowLine, weight: .semibold)
                .foregroundStyle(.white)
            if let second {
                second
                    .appleFont(EventLook.musicRowSecond)
                    .foregroundStyle(.white.opacity(EventLook.musicRowGrey))
            }
        }
        // A repeat on the hours, or a long price, takes a second line rather than an ellipsis.
        .lineLimit(2)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.leading, EventLook.musicRowInset)
        .padding(.trailing, EventLook.musicRowInset + EventLook.musicRound + EventLook.musicRowInset / 2)
        .padding(.vertical, second == nil ? 0 : EventLook.musicRowTop)
        .frame(maxWidth: .infinity, minHeight: EventLook.musicRow, alignment: second == nil ? .leading : .topLeading)
    }

    /// Luma's Location (round 3: "copy the where it says location", "then our block party map"): the place in bold over the
    /// rest of its line, each place a neighbour's Event names, then our map over its spot, always open; a tap raises the
    /// full map. The place and its map are one card, as Apple Invites' Directions (Jesse, 2026-12-14, inside-cards 38),
    /// with the weather for the Event's hour at the first place's right and Apple's Weather mark on the map. With no
    /// spot, the place alone, which opens Apple Maps.
    @ViewBuilder private func location(place: String?, map: EventMapRoute?) -> some View {
        if case .ourMap(let at)? = map {
            let shape = RoundedRectangle(cornerRadius: EventLook.musicCardCorner, style: .continuous)
            VStack(spacing: 0) {
                if let place {
                    placeRows(place, weather: weatherAsk != nil && !model.weatherFailed)
                        .padding(.horizontal, EventLook.musicRowInset)
                        .padding(.top, EventLook.lumaCardTop)
                        .padding(.bottom, EventLook.lumaCardMap)
                        .accessibilityElement(children: .combine)
                }
                EventSmallMap(item: item, shot: model.mapShot, tried: model.mapTried, corner: 0, height: EventLook.lumaMap, rim: false) {
                    openFullMap(at)
                }
                .overlay(alignment: .bottomLeading) {
                    if let weather = model.weather { WeatherCredit(weather: weather) }
                }
            }
            .background(.black.opacity(EventLook.musicCardFill), in: shape)
            .clipShape(shape)
            .overlay { shape.strokeBorder(.white.opacity(EventLook.musicCardRim), lineWidth: 0.5).allowsHitTesting(false) }
            .padding(.top, EventLook.lumaPlaceTop)
            .padding(.bottom, EventLook.lumaMapFoot - EventLook.lumaHeadTop)
        } else if let place {
            let rows = placeRows(place, weather: false).padding(.top, EventLook.lumaPlaceTop)
            if case .appleMaps(let url)? = map {
                Button {
                    tapped(.map)
                    openURL(url)
                } label: { rows.contentShape(Rectangle()) }
                .buttonStyle(.press(.row))
                .accessibilityHint("Opens in Maps")
            } else {
                rows.accessibilityElement(children: .combine)
            }
        }
    }

    /// The place in bold over the rest of its line, each place a neighbour's Event names. With `weather` (an hour to
    /// show), the first place keeps a column at its right from the first frame, the hour's icon over its temperature,
    /// as Luma's, which fade in when they come, so nothing wraps or moves (inside-cards 38).
    private func placeRows(_ place: String, weather shows: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(([place] + model.morePlaces).enumerated()), id: \.offset) { index, line in
                let lines = Self.placeLines(line)
                let column = shows && index == 0
                HStack(spacing: EventLook.lumaWeatherGap) {
                    Text(lines.first)
                        .appleFont(EventLook.lumaPlace, weight: .bold)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    if column { weatherIcon }
                }
                .padding(.top, index == 0 ? 0 : EventLook.lumaPlaceTop)
                if let rest = lines.second {
                    HStack(alignment: .firstTextBaseline, spacing: EventLook.lumaWeatherGap) {
                        Text(rest)
                            .appleFont(EventLook.lumaAddress, weight: .semibold)
                            .foregroundStyle(.white.opacity(EventLook.lumaGrey))
                            .frame(maxWidth: .infinity, alignment: .leading)
                        if column { temperature }
                    }
                    .padding(.top, EventLook.lumaAddressGap)
                } else if column {
                    temperature
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        .padding(.top, EventLook.lumaAddressGap)
                }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .animation(reduceMotion ? nil : Motion.smooth, value: model.morePlaces)
    }

    /// The hour's icon, WeatherKit's own SF Symbol, held at the place line's height so a tall one moves nothing.
    private var weatherIcon: some View {
        Image(systemName: model.weather?.symbol ?? "cloud")
            .font(.glyph(EventLook.lumaWeather))
            .foregroundStyle(.white)
            .opacity(model.weather == nil ? 0 : 1)
            .frame(width: EventLook.lumaWeatherColumn, height: EventLook.lumaPlace, alignment: .trailing)
            .accessibilityHidden(true)
    }

    /// "22°" in the address's look; VoiceOver says the hour whole, "Snow, 22 degrees Fahrenheit".
    private var temperature: some View {
        Text(model.weather?.temperature ?? "00°")
            .appleFont(EventLook.lumaAddress, weight: .semibold)
            .foregroundStyle(.white.opacity(EventLook.lumaGrey))
            .lineLimit(1)
            .opacity(model.weather == nil ? 0 : 1)
            .frame(width: EventLook.lumaWeatherColumn, alignment: .trailing)
            .accessibilityLabel(model.weather?.spoken ?? "")
            .accessibilityHidden(model.weather == nil)
    }


    private var weatherAsk: WeatherAsk? { Self.weatherAsk(current, game: game != nil, photo: !sun) }

    /// What the page's weather reads (inside-cards 38 and 42), photo page or not: `EventWhen.weatherHour` at the
    /// Event's spot on our map, with a place line; never a game or an Event called off. An all-day Event on the photo
    /// page reads its day's high.
    struct WeatherAsk: Equatable {
        /// The hour, or the day's start when `day`: an all-day Event on now asks once for its day, not each hour.
        let hour: Date
        let day: Bool
        /// The photo page: Apple's mark for a dark ground.
        let photo: Bool
        let latitude: Double
        let longitude: Double
    }

    static func weatherAsk(_ item: FeedCardItem, game: Bool, photo: Bool, now: Date = .now) -> WeatherAsk? {
        guard !game, !item.cancelled, let hour = item.when?.weatherHour(now, allDay: item.allDay),
              placeText(item) != nil, case .ourMap(let at)? = EventMapRoute.route(item) else { return nil }
        let day = photo && item.allDay
        return WeatherAsk(hour: day ? Town.gregorian.startOfDay(for: hour) : hour, day: day, photo: photo,
                          latitude: at.latitude, longitude: at.longitude)
    }


    // MARK: The map (inside-cards 19)

    /// The page's own coordinate space.
    private static let page = "eventPage"

    private func mapHint(_ map: EventMapRoute) -> String {
        switch map {
        case .appleMaps: "Opens in Maps"
        case .ourMap: smallMap ? "Hides the map" : "Shows the map below"
        }
    }

    /// A tap on this page, for the Feed to learn from (feed-learns 02).
    private func tapped(_ kind: FeedAction.Kind) {
        taps?.tapped(item.id, kind)
    }

    /// Opens or closes the small map in place; opening below the bar, the page scrolls on the same spring so it ends
    /// 12 pt above it, as the mock does. A short page drops a scroll asked while it grows, so once it has grown the
    /// page finishes the way.
    private func tapMap(_ map: EventMapRoute) {
        guard case .ourMap = map else {
            if case .appleMaps(let url) = map {
                tapped(.map)
                openURL(url)
            }
            return
        }
        let opening = !smallMap
        if opening { tapped(.map) }
        let spring = reduceMotion ? nil : EventLook.smallMapSpring
        withAnimation(spring, completionCriteria: .logicallyComplete) {
            smallMap = opening
            if opening { clearTheBar() }
        } completion: {
            if opening, smallMap { withAnimation(spring) { clearTheBar() } }
        }
    }

    /// Scrolls the page so the open small map ends 12 pt above the bar, when it would end lower: in the page's own
    /// coordinates, where the map's top and the bar's (`visibleBottom`) both are.
    private func clearTheBar() {
        let short = smallMapTop + EventLook.smallMapTop + EventLook.smallMap + EventLook.smallMapClear - visibleBottom
        if short > 0.5 { position.scrollTo(y: (LeftOff.pageY[item.id] ?? 0) + short) }
    }

    /// The full map over the page, flying in to this Event's bubble and card; without a map to raise (the Review
    /// queue), Apple Maps' directions to the spot.
    private func openFullMap(_ at: CLLocationCoordinate2D) {
        Haptics.light()
        tapped(.map)
        if let viewOnMap {
            viewOnMap.show(.init(event: current, spot: at))
        } else if let url = Directions.url(to: at) {
            openURL(url)
        }
    }

    /// Back, in Apple Invites' round glass over the picture. No calendar button (Jesse, 2026-11-15: "remove calender
    /// in top right corner").
    private var lookButtons: some View {
        TopBack(.dim) { dismiss() }
            .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).midY } action: { scrolled.backMiddle = $0 }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.leading, PageMetric.backLead)
    }

    // MARK: Buttons

    /// A game's top: Back, the sport, share and the heart. Once its score is under the top (`barPlace`, inside-cards
    /// 47; Jesse's "Yes to all" to frame A, 2026-12-27), share, the heart and the sport go, the teams and the score
    /// take the middle and Attend comes up at the right (`rsvpBar`); scrolled back, all return.
    private var topButtons: some View {
        HStack(spacing: ProfileMetric.glassBoxGap) {
            TopBack(.team) { dismiss() }
                .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).midY } action: { scrolled.backMiddle = $0 }

            Spacer(minLength: 0)

            if !reviewing {
                // The heart where the bookmark was: a heart is a save now (BP app inside-cards 16), and lands
                // the Event in You's Liked. The Town card's heart, red and filled once yours, pumping on a like.
                // A game's page keeps it here for good (inside-cards 21), red too.
                let heart = actions.heart(item)
                let failures = actions.heartFailureCount(item.id)
                GameTopPart(scrolled: scrolled) {
                    HStack(spacing: ProfileMetric.glassBoxGap) {
                        // The card's share reveal. 15, not the row's 17: the Reference's share
                        // mark is 14 x 17 pt.
                        TopButton(glyph: Image(systemName: "square.and.arrow.up").font(.sansSemibold(15)), label: "Share",
                                  ground: .team) {
                            ShareCenter.shared.present(.event(item))
                        }

                        TopButton(glyph: HeartPumpGlyph(hearted: heart.isHearted, size: Metric.heart, tint: .white),
                                  label: "Like", ground: .team, action: toggleHeart)
                            .turnBackShake(failures: failures, shakes: !reduceMotion && heartTappedAt != failures)
                            .accessibilityValue(heart.isHearted ? "Liked" : "Not liked")
                            .accessibilityAddTraits(heart.isHearted ? .isSelected : [])
                    }
                }
            }
        }
        // A game's sport between the buttons, as Apple Sports names its league (the Football draft); the
        // score below says it to VoiceOver.
        // Over its action photo (game-card 41, mock A), a Big game's name leads, the sport under it, both shaded.
        .overlay {
            if let game {
                let onPhoto = gamePhoto != nil
                GameTopPart(scrolled: scrolled) {
                    VStack(spacing: 0) {
                        if onPhoto, let occasion = game.occasion {
                            Text(occasion)
                                .font(.sansSemibold(15))
                                .foregroundStyle(.white)
                        }
                        Text(game.sport)
                            .font(onPhoto && game.occasion != nil ? .sans(13) : .sansMedium(15))
                            .foregroundStyle(.white.opacity(onPhoto ? 0.85 : 0.72))
                    }
                    .lineLimit(1)
                    // "Boys Basketball · 7th Grade" still fits between the buttons, as on the white card.
                    .minimumScaleFactor(0.8)
                    .shadow(color: .black.opacity(onPhoto ? 0.45 : 0), radius: 3, y: 1)
                    .padding(.horizontal, 2 * PageMetric.circle + ProfileMetric.glassBoxGap + Metric.inset)
                    .accessibilityHidden(true)
                }
                // Attend takes the right once it's up; with none (a final, the Review queue) the three sit mid-screen.
                let attend = !reviewing && actions.rsvp(current, bar: true)?.pill != nil
                GameTopPart(scrolled: scrolled, whileUp: true) {
                    GameTopScore(game: game, score: Self.topScore(current))
                        .padding(.leading, Metric.topScoreSide - PageMetric.backLead)
                        .padding(.trailing, (attend ? Metric.topScoreAttendSide : Metric.topScoreSide) - PageMetric.backLead)
                        // The final lands while it's up: Attend goes, and the three glide to mid-screen.
                        .animation(reduceMotion ? nil : Motion.smooth, value: attend)
                }
            }
        }
        .padding(.horizontal, PageMetric.backLead)
    }

    /// Between the teams at a game's top once its score is under it (inside-cards 47): the score, final or live, as
    /// frame A's "24 – 21"; before it starts, its start time ("1 PM"); with no time known, "VS", as the page's own
    /// score's place says.
    static func topScore(_ item: FeedCardItem) -> String {
        if let score = item.game?.final ?? item.game?.live?.score, score.count == 2 { return "\(score[0]) – \(score[1])" }
        return item.when.flatMap { $0.timed ? Town.clock($0.start) : nil } ?? "VS"
    }

    /// A heart gets the light tap (taste.md, from `RealLifeActions`) and pumps, as on the Town card.
    private func toggleHeart() {
        heartTappedAt = actions.heartFailureCount(item.id)
        withAnimation(reduceMotion ? .easeInOut(duration: 0.15) : .spring(response: 0.3, dampingFraction: 0.5)) {
            actions.toggleHeart(item)
        }
    }

    // MARK: A game's sheet

    /// A game's page under its score: its plays, then the facts as Meetup's rows, the host in a grey card,
    /// About, the Interest and where it was found. As it was before inside-cards 17 (Jesse, 2026-11-06:
    /// "game pages stay the same").
    @ViewBuilder private var sheet: some View {
        if let game {
            VStack(alignment: .leading, spacing: 0) {
                // A game's score says its title (game-card 08): its plays lead, the facts follow.
                GameScoring(game: game, top: Metric.sectionTop) { shorter in
                    // "Show less" takes the page back up to the list's top, just under the round buttons, or to
                    // the shorter page's end when that comes first (game-card 34).
                    position.scrollTo(y: max(0, min(playsTop - Metric.buttonTop - Metric.tapBox, room - shorter)))
                }
                .onGeometryChange(for: CGFloat.self) { $0.frame(in: .named(Self.page)).minY } action: { playsTop = $0 }

                // Each player's line under the plays (game-card 35): fading in when the read lands after the page opened.
                if let boxes = game.players ?? model.players {
                    GamePlayers(game: game, boxes: boxes, top: Metric.sectionTop)
                        .transition(.opacity)
                }

                PagePart { facts }
                    .padding(.top, Metric.sectionTop - Metric.rowsTop)

                // Who hosts it, with Follow (follows 02), in Meetup's grey card.
                EventHostRow(item: item, top: Metric.hostTop)

                if !reviewing { EventGoingSection(item: current) }

                if let about = Self.aboutText(item.description) {
                    AboutSection(text: about)
                        .padding(.top, Metric.sectionTop)
                }

                // Its Interest, in grey words that open nothing (event-page-formats 05).
                if let interest = Self.categoryText(item.category) {
                    Text(interest)
                        .font(.sans(15))
                        .foregroundStyle(Hue.inkSecondary)
                        .padding(.top, Self.aboutText(item.description) != nil ? Metric.interestTop : Metric.hostTop)
                }

                // Where it was found, for the rest: the Business page's link row (Jesse, 2026-10-27). Not when
                // the Tickets row above opens that page already (watch-every-place 51 review).
                if let link, Self.ticketLine(item.price) == nil {
                    InfoPill(glyph: link.glyph, text: link.text, url: link.url, hint: "Opens the link",
                             glyphBox: SearchMetric.bizGlyphBox, leaves: true) { tapped(.link) }
                        .padding(.top, SearchMetric.bizLinksTop)
                }
            }
            .padding(.horizontal, Metric.inset)
            .padding(.bottom, Metric.contentBottom)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: The facts (event-page-formats 06)

    /// A game's day and place under its score, each its own row with Apple's glyph, as Meetup's Event page
    /// lays them out: the day adds it to the phone's calendar, the place opens Maps.
    @ViewBuilder private var facts: some View {
        let day = Self.dayLines(current)
        let place = Self.placeText(item)
        if day != nil || place != nil {
            VStack(alignment: .leading, spacing: 0) {
                if let day {
                    let entry = Self.calendarEntry(current)
                    FactRow(glyph: "calendar", lines: day, end: entry == nil ? nil : .add,
                            hint: "Adds it to your phone's calendar") {
                        adding = entry
                        calendarShown = true
                    }
                }
                if day != nil, place != nil {
                    Hue.hairline
                        .frame(height: Metric.hairline)
                        .padding(.leading, Metric.rowGlyph + Metric.rowGap)
                }
                if let place {
                    // The same search Your Day's "Directions" opens; at no one place ("Northfield", a town alone)
                    // the row opens nothing, as the page has no Map button (`EventMapRoute`, no-one-place 01).
                    FactRow(glyph: "mappin.and.ellipse", lines: Self.placeLines(place),
                            end: EventMapRoute.route(item) == nil ? nil : .opens, hint: "Opens in Maps") {
                        tapped(.map)
                        Directions.url(forPlace: place).map { openURL($0) }
                    }
                }
                // What a ticket costs, as the team's ticket site says it, and that site's page for the game
                // (watch-every-place 51; Eventbrite's "from" line).
                if let tickets = Self.ticketLine(item.price) {
                    if day != nil || place != nil {
                        Hue.hairline
                            .frame(height: Metric.hairline)
                            .padding(.leading, Metric.rowGlyph + Metric.rowGap)
                    }
                    let page = item.sourceURL
                    FactRow(glyph: "ticket", lines: FactLines(first: tickets), end: page == nil ? nil : .opens,
                            hint: "Opens the ticket page") {
                        tapped(.link)
                        page.map { openURL($0) }
                    }
                }
                if goingChat {
                    ChatRoomRow(title: "Going chat", isIn: actions.going(current).isGoing,
                                listed: { [id = current.id] in $0.chat(forEvent: id) },
                                access: { [id = current.id] in try await $0.goingAccess(id) },
                                route: { [current] in .going(current, isHost: $0) })
                }
            }
            .padding(.top, Metric.rowsTop)
        }
    }

    // MARK: The bar

    /// Where the Attend bar goes (inside-cards 46): `between` keeps it where it is, so it never flickers at the line.
    nonisolated enum BarPlace { case foot, between, top }

    /// Beside Back once the Event's name has gone under it, as the App Store's Get; back at the foot 24 pt before that.
    /// A page that ends too soon keeps it at the foot, a bounce past its end not counting. Every value in the
    /// page's own points.
    nonisolated static func barPlace(offset: CGFloat, end: CGFloat, titleFoot: CGFloat, barFoot: CGFloat) -> BarPlace {
        guard titleFoot > 0 else { return .foot }
        let past = min(offset, end) - (titleFoot - barFoot)
        return past > 0 ? .top : past > -EventLook.barTopSlack ? .between : .foot
    }

    /// Meetup's capsule floating over the page: an Event's faces, send and white Attend (`EventBar`), a game's
    /// RSVP words and its team's Attend as before (`RSVPArea`, inside-cards 21). The send and Invite open what
    /// the top share did. Under it the page fades to its foot, so words never run hard into its edge or the
    /// home bar.
    @ViewBuilder private func rsvpBar(_ words: RSVPWords) -> some View {
        // A game's page and an Event's fade to their near-black foot (game-card 08); a no-photo Event's to its
        // ground's foot.
        let foot = sun ? Color(hex: musicGround.low) : Hue.gameNight
        if let game {
            // Up beside Back with an Event's own glide once the score is under the top (inside-cards 47): the pill
            // alone, the Town card's size, in its team's color. "212 went" has no pill and stays at the foot.
            EventBarMover(scrolled: scrolled, foot: foot, moves: words.pill != nil) { up in
                RSVPArea(item: current, words: words, size: .page, yellow: true, tint: GameMatchup.attend(game), up: up) {
                    ShareCenter.shared.present(.event(item))
                }
                .padding(.leading, up ? 0 : Metric.barWordsInset)
            }
        } else {
            EventBarMover(scrolled: scrolled, foot: foot) { up in
                EventBar(item: current, words: words, up: up) { ShareCenter.shared.present(.event(item)) }
            }
        }
    }

    /// Takes a picture that failed out, so the next takes its place.
    private func drop(_ url: URL) {
        failedPhotos.insert(url)
    }

    // MARK: Pure rules (EventPageTests)

    /// The hero's picture: the event's own, else the venue's first photo, alone, so the page doesn't
    /// swipe (Jesse, 2026-11-06, BP app inside-cards 15). Anything that is not a photo yet, or that
    /// `failed` to load, is skipped, so the next one takes its place.
    static func photoList(
        event: FeedCardImageSource,
        venue: [FeedCardImageSource],
        failed: Set<URL> = []
    ) -> [FeedCardImageSource] {
        ([event] + venue).first { $0.url.map { !failed.contains($0) } ?? false }.map { [$0] } ?? []
    }

    /// One picture of the hero's set: a photo, or the flyer it ends on.
    struct HeroPage {
        let url: URL
        let picture: FeedCardImageSource
        let flyer: Bool
    }

    /// The hero's set (BP app event-photos 25, town-feed 59): the Event's own photo, an exhibit's other pieces in
    /// order, then its flyer, each picture once, each that `failed` left out, so the next piece leads when the first
    /// fails. None without an own photo, or with one picture left.
    static func heroPages(own: FeedCardImageSource?, pieces: [FeedCardImageSource], flyer: URL?,
                          failed: Set<URL>) -> [HeroPage] {
        guard let own, own.url != nil else { return [] }
        var seen = failed
        let photos = ([own] + pieces).compactMap { picture in
            picture.url.flatMap { seen.insert($0).inserted ? HeroPage(url: $0, picture: picture, flyer: false) : nil }
        }
        guard !photos.isEmpty else { return [] }
        let last = flyer.flatMap { seen.insert($0).inserted ? HeroPage(url: $0, picture: .placePhoto($0, credit: nil), flyer: true) : nil }
        let pages = photos + (last.map { [$0] } ?? [])
        return pages.count > 1 ? pages : []
    }

    /// Where a swipe `x` pages across rests in a set of `count`: the picture on its left and how far toward the next,
    /// held to the set's ends, so a rubber band past either stays on it.
    static func between(_ x: CGFloat, count: Int) -> (page: Int, toward: CGFloat) {
        guard count > 1 else { return (0, 0) }
        let x = min(max(x, 0), CGFloat(count - 1))
        let page = min(Int(x), count - 2)
        return (page, x - CGFloat(page))
    }

    /// "2/3" on the second of three; nil when there is only one photo to show.
    static func counterText(page: Int, count: Int) -> String? {
        count >= 2 ? "\(page + 1)/\(count)" : nil
    }

    /// About's words: its description, led by what it is part of when its flyer lists other things too ("Part of Sal's
    /// Bar & Grill's lineup"; Jesse, 2026-11-10, BP app town-feed 59), the line alone without a description.
    /// More this week (first-look 08): up to 3 other Events of today and the next six days, not over or called off,
    /// from the same host, then the same place, then the same kind, each step's picked in the Town feed's order and
    /// shown by day (Jesse at first-look 11). Another date
    /// of this same Event isn't "more".
    static func moreThisWeek(_ item: FeedCardItem, cards: [FeedCardItem], now: Date) -> [DailyEvent] {
        let end = Town.gregorian.date(byAdding: .day, value: DailyWeek.length, to: Town.gregorian.startOfDay(for: now)) ?? now
        let title = item.title.lowercased()
        let events = cards.lazy.filter { $0.title.lowercased() != title && !$0.cancelled }
            .compactMap { YouCalendar.event(from: $0) }
            .filter { !$0.isOver(now) && $0.starts < end }
        let steps: [(FeedCardItem) -> Bool] = [
            { !item.hostName.isEmpty && $0.hostName == item.hostName },
            // The same map spot, not the same words: "Online" or a bare town is no place (first-look 13).
            { item.spot?.coordinate != nil && $0.spot == item.spot },
            { item.category != nil && $0.category == item.category }]
        var more: [DailyEvent] = []
        for step in steps {
            var picked: [DailyEvent] = []
            for event in events where more.count + picked.count < moreShown && step(event.item)
                && !more.contains(where: { $0.id == event.id }) {
                picked.append(event)
            }
            more += picked.sorted { $0.starts < $1.starts }
        }
        return more
    }

    static let moreShown = 3

    static func aboutText(_ description: String?, lineup host: String? = nil) -> String? {
        let part = nonempty(host).map { "Part of \($0)\(($0.hasSuffix("s") ? "'" : "'s")) lineup" }
        let words = [part, nonempty(description)].compactMap { $0 }
        return words.isEmpty ? nil : words.joined(separator: "\n\n")
    }

    /// The price line's facts (inside-cards 30): who it's for by age first, as a LEGO box leads with "18+", then the
    /// price; each only when a source said it.
    static func priceLine(ages: String?, price: String?) -> [String] {
        [nonempty(ages), nonempty(price)].compactMap { $0 }
    }

    /// The last day to sign up, under the price (watch-every-place 51): "Sign up by Thu, Dec 3" through that day, then
    /// "Sign-up closed", in the same grey (no countdown, no red). The year past six months off, as the date line's.
    static func signupLine(_ signupBy: String?, now: Date = .now) -> String? {
        guard let by = DateHelpers.townDay(signupBy) else { return nil }
        if Town.days(from: now, to: by) < 0 { return "Sign-up closed" }
        return "Sign up by " + EventWhen.date(by, now: now)
    }

    /// A game's Tickets row (watch-every-place 51): "Tickets from $7" from the ticket site's "From $7", "Tickets free to $10"
    /// when the lowest seat is free, "Free" alone; nil when no source gives a price.
    static func ticketLine(_ price: String?) -> String? {
        guard let p = nonempty(price) else { return nil }
        if p.lowercased() == "free" { return "Free" }
        return "Tickets " + (p.hasPrefix("$") ? p : p.prefix(1).lowercased() + p.dropFirst())
    }

    /// The facts with LEGO's thin rule between them, the rule a step lighter than the words.
    static func priceText(_ facts: [String]) -> Text {
        facts.dropFirst().reduce(Text(verbatim: facts.first ?? "")) { line, fact in
            Text("\(line)\(Text(verbatim: "  |  ").foregroundStyle(.secondary))\(Text(verbatim: fact))")
        }
    }

    /// The found page as the Business page draws a link: "Facebook", "Instagram", else the site's name.
    static func sourceLink(_ url: URL?) -> BusinessPage.LinkRow? {
        guard let url, let site = LinkSite(url) else { return nil }
        return BusinessPage.rows([PlaceLink(kind: site.app?.rawValue ?? "website", url: url.absoluteString)]).first
    }

    /// The big button's word for the page it was found on: Facebook and Instagram by name, else Website.
    static func linkWord(_ link: BusinessPage.LinkRow) -> String {
        link.kind == .website ? "Website" : link.text
    }

    /// A fact's two lines, as its row prints them and as VoiceOver reads them.
    struct FactLines: Equatable {
        let first: String
        var second: String? = nil

        var spoken: String {
            [first, second?.replacingOccurrences(of: " – ", with: " to ")].compactMap { $0 }.joined(separator: ", ")
        }

        /// Both on one line, as the Event page's centred date line prints them, a dot between the day and its hours
        /// (Jesse's pick A on BP app break-it 43), a comma before "until".
        var oneLine: String {
            guard let second else { return first }
            return first + (second.hasPrefix("until ") ? ", " : " · ") + second
        }
    }

    /// The Event page's one date line (inside-cards 17), Apple Invites' "Sat, 8 Feb, 6:00–8:00 PM" in the
    /// app's words: the short day, its hours, then how it repeats: "Thu, Nov 19 · 6 – 8 PM", "Sun, Nov 8 ·
    /// 9 AM · Every Sunday", "Mon, Nov 16, until Wednesday, November 25". The year past six months off.
    static func dateLine(_ item: FeedCardItem, now: Date = .now) -> FactLines? {
        guard let lines = dayAndHours(item, now: now) else { return nil }
        let day = item.when.map { EventWhen.date($0.start, now: now) } ?? lines.first
        var rest = lines.second
        if rest?.hasPrefix("Until ") == true { rest = "until " + rest!.dropFirst(6) }
        guard let repeats = nonempty(item.recurrence) else { return FactLines(first: day, second: rest) }
        return FactLines(first: day, second: [rest, repeats].compactMap { $0 }.joined(separator: " · "))
    }

    /// The day row (event-page-formats 06): the day in full over its hours, "Monday, November 30" over
    /// "4:30 – 6 PM", the start alone when the Event gives no end, "7 PM until Wednesday, December 2"
    /// when it runs over days. Untimed: "Until" its last day when it runs over days, else the time as
    /// written ("after dark"), else the day alone. The year past six months off, as the card's. A repeat
    /// follows its hours, "9 AM · Every Sunday" (BP app inside-cards 11).
    static func dayLines(_ item: FeedCardItem, now: Date = .now) -> FactLines? {
        dayAndHours(item, now: now).map { lines in
            guard let repeats = nonempty(item.recurrence) else { return lines }
            return FactLines(first: lines.first, second: [lines.second, repeats].compactMap { $0 }.joined(separator: " · "))
        }
    }

    /// The Attend bar's day over its time while nobody's going (inside-cards 18): the date line's words without its
    /// repeat, every day short so they fit beside Attend: "Thu, Nov 19" over "6 – 8 PM", "Mon, Nov 16" over
    /// "until Wed, Nov 25".
    static func barDay(_ item: FeedCardItem, now: Date = .now) -> FactLines? {
        guard var lines = dayAndHours(item, now: now, short: true) else { return nil }
        if let rest = lines.second, rest.hasPrefix("Until ") { lines.second = "until " + rest.dropFirst(6) }
        return lines
    }

    /// `short`: "Thu, Nov 19" for "Thursday, November 19".
    private static func dayAndHours(_ item: FeedCardItem, now: Date, short: Bool = false) -> FactLines? {
        guard let when = item.when else { return item.whenLine.map { FactLines(first: $0.text) } }
        let day = { (date: Date) in EventWhen.date(date, now: now, long: !short) }
        // A game whose final is in shows its day alone, as its card (game-card 02).
        if item.game?.final != nil { return FactLines(first: day(when.start)) }
        guard when.timed else {
            if Town.days(from: when.start, to: when.lastDay) > 0 {
                return FactLines(first: day(when.start), second: "Until \(day(when.lastDay))")
            }
            let written = item.allDay ? nil : nonempty(item.startTime)
            return FactLines(first: day(when.start), second: written)
        }
        guard item.endAt != nil else { return FactLines(first: day(when.start), second: Town.clock(when.start)) }
        let start = Town.gregorian.component(.hour, from: when.start) * 60 + Town.gregorian.component(.minute, from: when.start)
        let length = Int(when.end.timeIntervalSince(when.start) / 60)
        // A day or more that still ends on its first day (a midnight-to-midnight lock-in) reads as its hours.
        guard length < PlaceHours.day || Town.days(from: when.start, to: when.lastDay) == 0 else {
            return FactLines(first: day(when.start), second: "\(Town.clock(when.start)) until \(day(when.lastDay))")
        }
        return FactLines(first: day(when.start),
                         second: length > 0 ? PlaceHours.line([start..<start + length]) : Town.clock(when.start))
    }

    /// What the day row adds to the phone's calendar: the hours the app keeps (`EventWhen`, two
    /// hours when it gives no end). nil once it's called off or over, when the row adds nothing.
    static func calendarEntry(_ item: FeedCardItem, now: Date = .now) -> CalendarEntry? {
        guard !item.isOver(at: now), let when = item.when else { return nil }
        return CalendarEntry(title: item.title, starts: when.start, ends: when.end, allDay: !when.timed,
                             place: placeText(item))
    }

    /// The place row: the name over the rest after its first comma ("Saint John's Abbey Arboretum"
    /// over "Collegeville"); one line without one.
    static func placeLines(_ place: String) -> FactLines {
        guard let comma = place.firstIndex(of: ",") else { return FactLines(first: place) }
        let name = place[..<comma].trimmingCharacters(in: .whitespaces)
        let rest = place[place.index(after: comma)...].trimmingCharacters(in: .whitespaces)
        return name.isEmpty || rest.isEmpty ? FactLines(first: place) : FactLines(first: name, second: rest)
    }

    /// `.other` is the fallback for a missing category, not a category.
    static func categoryText(_ category: EventCategory?) -> String? {
        guard let category, category != .other else { return nil }
        return category.label
    }

    static func placeText(_ item: FeedCardItem) -> String? {
        nonempty(item.whereLine)
    }

    private static func nonempty(_ value: String?) -> String? {
        guard let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines),
              !trimmed.isEmpty
        else { return nil }
        return trimmed
    }
}

/// One fact under an Event's title (event-page-formats 06): Apple's glyph, a line over a grey line,
/// and at its end what a tap does, pressed as the link row is. A row that opens nothing has no end
/// and doesn't press (05).
struct FactRow: View {
    enum End { case add, opens }

    let glyph: String
    /// Two bubbles run wider than the page's other glyphs, and it's made to fit their box.
    var glyphSize: CGFloat = 19
    let lines: EventPage.FactLines
    let end: End?
    let hint: String
    /// A chat it pushes, instead of its action.
    var link: ChatRoute? = nil
    let action: () -> Void

    var body: some View {
        if let link {
            NavigationLink(value: link) { row }
                .buttonStyle(.press(.squish))
                .accessibilityLabel(lines.spoken)
                .accessibilityHint(hint)
        } else if end != nil {
            Button(action: action) { row }
                .buttonStyle(.press(.squish))
                .accessibilityLabel(lines.spoken)
                .accessibilityHint(hint)
        } else {
            row
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(lines.spoken)
        }
    }

    private var row: some View {
        let m = EventPage.Metric.self
        return HStack(spacing: m.rowGap) {
            Image(systemName: glyph)
                .font(.sans(glyphSize))
                .frame(width: m.rowGlyph, height: m.rowGlyph)
            VStack(alignment: .leading, spacing: m.rowLineGap) {
                Text(lines.first)
                    .font(.sansMedium(17))
                if let second = lines.second {
                    Text(second)
                        .font(.sans(15))
                        .foregroundStyle(Hue.inkSecondary)
                        .lineLimit(link == nil ? nil : 1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let end {
                // The add glyph in ink, the chevron grey, as the mock.
                Image(systemName: end == .add ? "calendar.badge.plus" : "chevron.right")
                    .font(end == .add ? .sans(17) : .sansSemibold(15))
                    .foregroundStyle(end == .add ? Hue.ink : Hue.inkSecondary)
                    .frame(width: m.rowEnd, height: m.rowEnd)
            }
        }
        .foregroundStyle(Hue.ink)
        .padding(.vertical, m.rowPad)
        .contentShape(Rectangle())
    }
}

/// The hero's Picture press: the card keeps its size, its picture grows and the rest of the screen dims; never while two
/// fingers lift it, as a pinch moves the photo alone.
private struct HeroPress: ButtonStyle {
    let lifted: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label.press(.picture(corner: EventLook.cardCorner), down: configuration.isPressed && !lifted)
    }
}

/// Apple's own add-to-Calendar sheet, filled in (event-page-formats 05). From iOS 17 it runs outside
/// the app with the calendars' own access, so it asks no permission (Apple, "Accessing the event
/// store"); Add or Cancel comes back to the page.
private struct AddToCalendar: UIViewControllerRepresentable {
    let entry: CalendarEntry
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> EKEventEditViewController {
        let event = EKEvent(eventStore: EventKitCalendar.store)
        EventKitCalendar.write(entry, into: event)
        let controller = EKEventEditViewController()
        controller.eventStore = EventKitCalendar.store
        controller.event = event
        controller.editViewDelegate = context.coordinator
        return controller
    }

    func updateUIViewController(_ controller: EKEventEditViewController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(dismiss: dismiss) }

    final class Coordinator: NSObject, EKEventEditViewDelegate {
        let dismiss: DismissAction
        init(dismiss: DismissAction) {
            self.dismiss = dismiss
        }

        func eventEditViewController(_ controller: EKEventEditViewController,
                                     didCompleteWith action: EKEventEditViewAction) {
            dismiss()
        }
    }
}

extension EventPage {
    /// Whether the page has left its top (`Metric.scrolledAfter`), and whether its Attend bar is up beside Back
    /// (`barPlace`).
    @Observable final class Scrolled {
        var on = false
        var barUp = false
        /// The foot of the Event's name (a game's score, with all under it that is the score's) in the page's own
        /// coordinates, and Back's middle on the screen: what the bar's place is counted from.
        @ObservationIgnored var titleFoot: CGFloat = 0
        var backMiddle: CGFloat = 0
    }
}

/// A top fade that comes in once the page leaves its top. Its own view, so only it runs again at the switch.
private struct ScrolledFade<Content: View>: View {
    let scrolled: EventPage.Scrolled
    @ViewBuilder let content: Content
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        content
            .opacity(scrolled.on ? 1 : 0)
            .animation(reduceMotion ? nil : Motion.smooth, value: scrolled.on)
    }
}


/// A part of a game's top that swaps once its Attend bar is up beside Back (inside-cards 47): share, the heart and the
/// sport go as an Event's faces and count do; the teams and the score (`whileUp`) come in as its name does, after a
/// moment, rising. Removed, so they take no tap and VoiceOver reads them as gone. Its own view, so only it runs again
/// at the switch.
private struct GameTopPart<Content: View>: View {
    let scrolled: EventPage.Scrolled
    var whileUp = false
    @ViewBuilder let content: Content
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            if scrolled.barUp == whileUp {
                content.transition(whileUp ? EventLook.barTopIn(reduceMotion: reduceMotion) : EventLook.barTopOut)
            }
        }
        .animation(reduceMotion ? .easeInOut(duration: 0.15) : EventLook.barGlide, value: scrolled.barUp)
    }
}

/// The two teams' marks with the score between, at a game's top once its score is under it (inside-cards 47, frame A):
/// each logo as on the page, bare in its white edge, or its letter; once it's final the loser's mark and number fade,
/// as the page's own. One line to VoiceOver, the page's heading's words.
private struct GameTopScore: View {
    let game: Game
    let score: String
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private typealias Metric = EventPage.Metric

    var body: some View {
        HStack(spacing: Metric.topMarkGap) {
            mark(0)
            Text(line)
                .font(.displaySemi(Metric.topScore))
                .foregroundStyle(.white)
                .lineLimit(1)
                // "102 – 98" still fits beside Attend on a 375 pt phone.
                .minimumScaleFactor(0.7)
                // A live score rolls, as the page's own does.
                .contentTransition(.numericText(countsDown: false))
                .animation(reduceMotion ? nil : Motion.smooth, value: score)
            mark(1)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel((game.final == nil && game.live?.isLive(at: .now) == true ? "Live, " : "") + game.spoken)
    }

    /// The score, the loser's number faded once it's final.
    private var line: AttributedString {
        var line = AttributedString(score)
        if let winner = game.winner, let dash = line.range(of: " – ") {
            line[winner == 0 ? dash.upperBound..<line.endIndex : line.startIndex..<dash.lowerBound].swiftUI.foregroundColor =
                Color.white.opacity(GameMatchup.Metric.faded)
        }
        return line
    }

    @ViewBuilder private func mark(_ side: Int) -> some View {
        if game.teams.indices.contains(side) {
            let team = game.teams[side]
            LogoDisc(logo: team.logo, initial: team.initial, logoSide: Metric.topMark, letter: .display(19), disc: false,
                     lift: .page)
                .frame(width: Metric.topMark, height: Metric.topMark)
                .opacity(game.winner == 1 - side ? GameMatchup.Metric.faded : 1)
        }
    }
}
