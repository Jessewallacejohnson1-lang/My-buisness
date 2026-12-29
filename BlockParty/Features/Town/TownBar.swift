//
//  TownBar.swift
//  Block Party — the Town tab's fixed top bar, Luma's Home top (BP app you-tab 18): your Profile's round glass
//  button leading with the wordmark beside it, the Event calendar's mark and the bell in one glass pill trailing.
//
//  Replaces `Masthead`, the 34pt wordmark + date line that used to scroll away with
//  the content. This bar is chrome: it is present immediately (no spring entrance),
//  it does not scroll with the content, it LEAVES on a downward scroll and returns
//  on an upward one (Jesse, 2026-09-21, naming Instagram), and it carries no rule of
//  its own — over the feed it sits on a frosted band (`TopBand`, since 2026-12-22).
//
//  The Joetown lockup was retired on 2026-09-17; the profile avatar — the ⋮-lineage
//  button that opened the town menu — was retired on 2026-09-18 (Jesse's call). For
//  two days the bar carried exactly one control, the yellow map disc, sitting where
//  the avatar used to.
//
//  On 2026-09-20 it gained two more, traced off an Alta reference (Jesse): a search
//  mark on the leading edge, and a notifications bell on the trailing edge — which
//  is the slot the map disc used to hold, so the disc slid left to make room. The
//  bar reports every tap; the shell owns every presentation.
//
//  On 2026-09-29 search moved down to the tab bar, into Business's slot, and a
//  friends mark (Apple's `person.2.fill`) took the leading edge (Jesse). On 2026-11-01
//  it went down too, as the Friends tab in the bar's middle, its dot with it (BP app
//  docs/plans/five-tabs, ticket 02); the leading edge was empty until Instagram's + took it
//  the same day, opening New post (BP app references/post-screen; New event before it, town-plus). The wordmark stays centred.
//
//  On 2026-12-17 the yellow map disc left and your Profile's round button took the trailing edge, the bell 4pt
//  beside it (BP app you-tab 17, references/profile-top-right). The full map opens from Search's map and an Event
//  page's.
//
//  The bell is BARE INK at home, not a disc. That is what the reference does, and
//  it is also the only thing the width budget allows — see `controls`.
//
//  On 2026-12-20 the empty leading edge took the Event calendar's round glass button, the Profile
//  button's mirror (BP app town-feed 97, references/calendar-button).
//
//  On 2026-12-22 the bar became Luma's (BP app you-tab 18, references/profile-top-left): the Profile button
//  moved to the leading edge in Apple's glass, the wordmark left the centre to sit beside it, the calendar and
//  the bell share one glass pill, and over the feed a frosted band with a straight edge sits behind the bar
//  (`TopBand`), shrinking to the clock's strip when the bar leaves.
//

import SwiftUI

/// The Town bar's pure, testable pieces: its geometry and the uppercase date
/// eyebrow.
///
/// `nonisolated` because the constants are read from `nonisolated` contexts (and from
/// the test target) — the module defaults to MainActor isolation, so an isolated enum
/// here would trip the zero-warning bar. See the CLAUDE.md MainActor-default-argument
/// gotcha.
nonisolated enum TownBarRules {
    /// The bar's height, below the safe-area top inset. **Constant, and it must
    /// stay constant.**
    ///
    /// **Nothing that changes the bar's HEIGHT may be derived from the scroll.** The
    /// bar is a `safeAreaInset` on the feed's own scroll, so its height IS that
    /// scroll's top content inset, and any offset read back off that scroll is
    /// measured against the same inset. Height-from-scroll therefore closes a loop:
    /// height → inset → offset → height. It does not degrade gracefully; it rings.
    ///
    /// It shipped that way for one commit (d1fcf40) and the feed would not scroll at
    /// all — measured with `-feed-scroll-sweep -scroll-log`, the offset ping-ponged
    /// between -0.1 and 1.0 with 1420 direction reversals in 1422 samples. Pinning
    /// the height took the same trace to 241 samples, 0 reversals, a clean 0 → 200.
    /// Dim, blur, tint off the scroll freely. Height, insets and content size never.
    static let contentHeight: CGFloat = 58

    /// How far down the feed must be before the direction rule may take the chrome
    /// away: the bar's own height. Up to there the feed carries the bar out 1:1
    /// (`barTravel`), as Instagram's header rides the scroll out of the top of its
    /// feed (Jesse, 2026-09-27); was 24 while the bar left on a spring instead.
    static let hideAfter: CGFloat = contentHeight

    /// How far the feed has carried the bar off the top: the scroll offset, 0 at
    /// home and the bar's full height once it has gone. The bar moves up by this
    /// and fades with it, so it follows the finger and stops where the finger stops
    /// (`references/soft-top-edge/instagram-top.mov`, the first 0.7 s). An offset,
    /// never a height — see `contentHeight`.
    static func barTravel(offset: CGFloat) -> CGFloat {
        min(max(offset, 0), contentHeight)
    }

    /// How far the scroll must travel in ONE direction, accumulated since that
    /// direction started, before the bar flips. Under this, a finger resting on
    /// the glass and the last millimetres of inertia would flip the bar back and
    /// forth — the jitter every direction-driven header has to answer.
    ///
    /// Accumulated, not per frame: this was a 4pt per-frame threshold until
    /// 2026-09-24, and a slow drag (1–3pt a frame, deceleration tails included)
    /// never passed it, so the bar ignored slow drags entirely (taste.md: chrome
    /// follows the finger at any speed). 12pt is suggested by a peer session's
    /// measurement; tune on device.
    static let flipDistance: CGFloat = 12

    /// Where the current scroll direction started. Moves to the previous offset
    /// only when the direction REVERSES, so a slow drag keeps one anchor and its
    /// travel adds up. At or above home it follows the offset, so the first run
    /// down from the top is measured from where it actually starts.
    static func directionAnchor(anchor: CGFloat, previousOffset: CGFloat, offset: CGFloat) -> CGFloat {
        guard offset > hideAfter else { return offset }
        let step = offset - previousOffset
        let run = previousOffset - anchor
        if step != 0, run != 0, (step > 0) != (run > 0) { return previousOffset }
        return anchor
    }

    /// Instagram's rule, and NOT the fade band this bar carried until 2026-09-21:
    /// the chrome leaves when you scroll DOWN and comes back the moment you scroll
    /// UP, wherever you happen to be in the feed. A band keyed to absolute offset
    /// can only return the bar by scrolling all the way home, which is the part
    /// Jesse did not want.
    ///
    /// Pure and total, so the whole behaviour is testable without a scroll view:
    /// the only inputs are where the current direction started (`anchor`, from
    /// `directionAnchor`), where the scroll is, and what the bar was doing.
    static func chromeHidden(wasHidden: Bool, floating: Bool, anchor: CGFloat, offset: CGFloat) -> Bool {
        // The top of the feed, and anywhere a rubber-band pull takes you above it, always shows
        // the bar — there is nothing below to read yet. Inside its own height the
        // feed carries it (`barTravel`).
        guard offset > hideAfter else { return false }
        // Carried its full height out of home, the bar has already gone: it counts
        // as away at once, however the finger wobbled on the way down, so the next
        // upward scroll floats it back. Waiting for the direction rule here left it
        // faded out and still "showing" — nothing brought it back mid-feed.
        guard floating else { return true }
        let travelled = offset - anchor
        if travelled >= flipDistance { return true }
        if travelled <= -flipDistance { return false }
        return wasHidden
    }

    /// Is the bar floating over the feed, rather than sitting at home on the paper?
    /// Floating, it comes and goes on the direction rule; out of home the feed carries it
    /// (`TownBar.carried`).
    ///
    /// Floating starts the moment the bar leaves mid-feed, so it comes BACK floating;
    /// the first scroll down from home, before the bar leaves, is still home. Only home ends it.
    static func chromeFloating(wasFloating: Bool, hidden: Bool, offset: CGFloat) -> Bool {
        guard offset > 0 else { return false }
        return wasFloating || hidden
    }

    /// How far the feed scrolls from home before the frosted band is at full strength: the approved mock's 24 pt
    /// (BP app you-tab 18). At home it shows nothing.
    static let bandFadeIn: CGFloat = 24

    /// The frosted band's strength: none at home, full once the feed is `bandFadeIn` down, wherever it is after.
    static func bandShown(travel: CGFloat) -> Double {
        Double(min(max(travel / bandFadeIn, 0), 1))
    }

    /// How far the band reaches below the status bar while the bar is there: to 9 pt under the buttons, the
    /// approved mock's straight edge (BP app you-tab 18).
    static let bandBelow: CGFloat = (contentHeight + YouButtonMetric.ring) / 2 + 9

    /// How far up the band has gone as the feed carries the bar out of home: all of `bandBelow` once the bar's
    /// whole height has gone, so its edge lands on the status bar's as the bar leaves.
    static func bandLift(carried: CGFloat) -> CGFloat {
        min(max(carried, 0), contentHeight) / contentHeight * bandBelow
    }

    /// The day the calendar button opens the Event calendar on: today, in the Town's own time zone (town-feed 97).
    static func calendarDay(now: Date) -> Date {
        Town.gregorian.startOfDay(for: now)
    }
}

/// The bar's fixed geometry, in one place. `nonisolated` for the same reason as
/// `TownBarRules`: these are constants, not state.
private nonisolated enum TownBarMetric {
    /// The bell, at its measured reference size (20.69pt tall — see
    /// `refs/chrome/REFERENCE-SPEC.md`).
    static let bellGlyphSize: CGFloat = 21
    /// How far the bell's 21pt frame runs past its ink on the right and top, for its dot (ink 373 to
    /// 391 by 86.7 to 107.3pt on BP Build; the dot's centre landed at 388.9, 88.6, measured 2026-10-26).
    static let bellInkRight: CGFloat = 1.5
    static let bellInkTop: CGFloat = 0
    /// The row's padding: the Profile button 16pt from the left and the pill 16pt from the right, as Luma's
    /// (MEASURED on Jesse's recording, BP app you-tab 18).
    static let rowInset: CGFloat = YouButtonMetric.side
    /// One button's touch box in the pill, and the pill's ends past them: 4 + 46 + 46 + 4 = the mock's 100pt pill,
    /// the ring's 45pt tall (BP app you-tab 18).
    static let pillTap: CGFloat = 46
    static let pillEnd: CGFloat = 4
    /// The frosted band: white over Apple's thinnest material, its straight edge a 0.5pt hairline of ink at 10%
    /// (the approved mock's, 78% white over a 20pt blur; the white here is tuned on the simulator so the two read
    /// the same over a photo).
    static let bandWhite: Double = 0.67
    static let bandRim: CGFloat = 0.5
    static let bandRimInk: Double = 0.1
    /// How white the frosted circle is over the blurred feed. Instagram's reads
    /// 68–83% of the way from what is behind it to white (MEASURED over wood, a
    /// keyboard, a grey room, a black video). At 0.6 ours read 68–74%; 0.68 lands
    /// on Instagram's middle. Tuned on the simulator.
    static let discWhite: Double = 0.68
    /// The offline pill: 38pt tall, MEASURED from the Particle News Reference
    /// (38.7pt); 8pt under the bar's row and its shadow are PICKED.
    static let offlinePillHeight: CGFloat = 38
    static let offlinePillGap: CGFloat = 8
    static let offlinePillShadow: Double = 0.12
    /// The wordmark's height. 31 runs the word 154pt wide — 18 → 24 → 31
    /// over three passes on 2026-09-19, Jesse each time; kept at Luma's spot (you-tab 18).
    /// Beside the 45pt button and the 100pt pill it leaves 30pt to spare on a 375pt phone.
    static let wordmarkHeight: CGFloat = 31
    /// A picture in Apple's menu (a Town card's collab menu), 30pt as the menu draws an icon.
    static let menuIcon: CGFloat = 30
    /// Instagram's top edge, MEASURED (2026-09-29, `references/soft-top-edge/SPEC.md`,
    /// from `instagram-top.mov`): the feed under it is blurred and mixed toward the
    /// page, both thinning in a straight line from the top of the screen to nothing
    /// at the bar's lower edge — about 7.5pt of blur (Gaussian sigma) and 45% haze at
    /// the top. The Town bar wore it until 2026-12-22 (Luma's `TopBand` took its
    /// place, BP app you-tab 18); the status edge stays for the Friends tab's page.
    ///
    /// How far below the status bar the status edge runs (Instagram's: ~5pt).
    static let statusEdgeTail: CGFloat = 4
    /// The status edge's blur at the very top of the screen: the whole edge's, slid
    /// up by the bar's height.
    static let statusBlurTop: CGFloat = 5
    /// The page colour laid over it at the top. Less than the measured 24%: the blur
    /// itself pales the photo, and the two together read 24% (tuned on the simulator).
    static let statusHaze: Double = 0.19
    /// The blur UIKit's `systemUltraThinMaterial` effect reaches at full strength, as
    /// a Gaussian sigma in points — what turns a wanted blur into how far in to stop
    /// the effect (`PartialBlurView`). MEASURED on the simulator: at 20 the edges
    /// blur within ±0.5pt of what they ask for.
    static let blurAtFull: CGFloat = 20
}

/// How far the feed has carried the Town bar off the top of the screen, in points.
/// A box of its own so the scroll can write it every frame and only the bar reads it.
@Observable
final class BarTravel {
    var points: CGFloat = 0
}

struct TownBar: View {
    /// The bell's dot; absent in previews and demo screens.
    @Environment(Notices.self) private var notices: Notices?
    /// The bell → notifications.
    var onOpenNotifications: () -> Void = {}
    /// The wordmark → the Town's own page (BP app backlog 102; its City's is in that page's •••).
    var onOpenPage: (TownPageKind) -> Void = { _ in }
    /// The calendar button → the Event calendar on today (town-feed 97).
    var onOpenCalendar: () -> Void = {}
    /// True once a downward scroll has sent the chrome off the top of the screen;
    /// false the moment the feed is scrolled back up. `TownView` owns the state,
    /// `TownBarRules.chromeHidden` owns the rule.
    var chromeHidden: Bool = false
    /// True while the bar floats over the feed rather than sitting at home on the
    /// paper: it moves on the direction rule, not with the feed.
    /// `TownBarRules.chromeFloating` owns the rule.
    var chromeFloating: Bool = false
    /// How far the feed has carried the bar off the top (`TownBarRules.barTravel`).
    /// Written every frame of the first 58pt of scroll, so it arrives in its own
    /// observable box: this bar reads it and nothing above it re-runs.
    var travel = BarTravel()
    /// A read failed while the Town feed shows its kept list: a pill under the bar
    /// says why, and leaves and comes back with the bar (ticket 11, town-feed 68).
    var fault: FeedFault? = nil

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// The bar rides the scroll only out of HOME. Once it has come back over the
    /// feed it floats where it is, and the direction rule moves it.
    private var carried: CGFloat { chromeFloating ? 0 : travel.points }

    var body: some View {
        // The chrome LEAVES THE SCREEN on a downward scroll and comes straight back
        // on an upward one (Jesse, 2026-09-21, naming Instagram).
        //
        // It is REMOVED from the hierarchy rather than faded in place. That began as
        // a workaround: until 2026-09-24 the map disc was Liquid Glass, which
        // composites outside the view's own layer, so an ancestor `.opacity(0)` and
        // `.clipped()` both left it drawn over the status bar. The disc is a plain
        // solid view now, so every control fades, slides and clips together; removal
        // stays because gone chrome should not be in the hierarchy at all.
        //
        // The transition is what animates: a slide up combined with a fade, on a
        // spring (a short ease under Reduce Motion). Out of home it does not animate
        // at all: the feed carries the bar, 1:1 with the finger.
        //
        // The bar's HEIGHT never moves — the frame below holds 58 whether or not
        // anything is inside it. See `TownBarRules.contentHeight` for why a height
        // derived from this scroll rings instead of settling.
        ZStack {
            if !chromeHidden {
                controls
                    .frame(height: TownBarRules.contentHeight)
                    // Under the bar, outside its fixed height, so the cards never move
                    // for it.
                    .overlay(alignment: .bottom) {
                        if let fault {
                            FaultPill(fault: fault)
                                .offset(y: TownBarMetric.offlinePillHeight + TownBarMetric.offlinePillGap)
                                .transition(.opacity)
                        }
                    }
                    .animation(motion, value: fault)
                    .offset(y: -carried)
                    .opacity(1 - carried / TownBarRules.contentHeight)
                    .transition(.offset(y: -TownBarRules.contentHeight).combined(with: .opacity))
            }
        }
        .frame(height: TownBarRules.contentHeight)
        // Carried out of home, the bar goes UNDER the status bar's edge, cut off there, so nothing of it drifts
        // behind the clock (review 2026-12-22: the faded wordmark sat behind it). Floating, it leaves and comes
        // back whole, on its spring.
        .clipShape(FromTopDown(open: chromeFloating))
        .frame(maxWidth: .infinity)
        // Luma's frosted band behind the bar, one piece from the top of the screen down to its straight edge 9pt
        // under the buttons (BP app you-tab 18): two pieces meeting at the status bar drew a seam there (eyes pass
        // 2026-12-22). It goes up with the bar as the feed carries it out, and when the bar leaves only the clock's
        // strip is left, its edge on the status bar's. The bar slides up over it, as the mock's does. Nothing at
        // home; full once the feed is 24pt down.
        .background(alignment: .top) {
            Color.clear
                .frame(height: TownBarRules.bandBelow)
                .background { TopBand().ignoresSafeArea(edges: .top) }
                .offset(y: -(chromeHidden ? TownBarRules.bandBelow : TownBarRules.bandLift(carried: carried)))
                .opacity(TownBarRules.bandShown(travel: travel.points))
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
        // NOT clipped at the bar's edge: Instagram's header slides up under the clock
        // and comes back down from behind it whole (recorded 2026-09-27). A clip
        // sliced the circles flat on top for a frame on the way in.
        .animation(motion, value: chromeHidden)
        .animation(motion, value: chromeFloating)
    }

    /// The bar's one motion: a spring, or under Reduce Motion a short ease.
    private var motion: Animation {
        reduceMotion ? .easeOut(duration: 0.18) : .spring(response: 0.34, dampingFraction: 0.9)
    }

    // MARK: - Layers

    /// Luma's row (BP app you-tab 18): your Profile's round button, the wordmark 12pt after it, and at the right
    /// one glass pill with the Event calendar's mark and the bell. The real artwork (`BlockPartyWordmark`), never
    /// text. All of it belongs to the top of the feed and all of it leaves together.
    private var controls: some View {
        HStack(spacing: 0) {
            YouButton()
            wordmarkButton
                .padding(.leading, YouButtonMetric.wordmarkGap)
            Spacer(minLength: 0)
            sidePill
        }
        .padding(.horizontal, TownBarMetric.rowInset)
        // Chrome that has left the screen must stop TAKING TAPS. The first version
        // of the fade did not, and an invisible map disc (here until 2026-12-17)
        // swallowed touches at the top of a scrolled feed. VoiceOver gets the same treatment: gone is gone.
        .allowsHitTesting(!chromeHidden)
        .accessibilityHidden(chromeHidden)
    }

    /// The Event calendar's mark and the bell in one glass pill, Luma's + and bell (BP app you-tab 18): Apple's Liquid
    /// Glass, always drawn, the ink marks at the bell's size inside it, each its own button.
    private var sidePill: some View {
        HStack(spacing: 0) {
            pillButton(label: "Event calendar", action: onOpenCalendar) {
                Image(systemName: "calendar")
                    .font(.glyph(TownBarMetric.bellGlyphSize))
            }
            bellButton
        }
        .padding(.horizontal, TownBarMetric.pillEnd)
        .frame(height: YouButtonMetric.ring)
        .background { TownGlass() }
        // The approved mock's hairline edge, so the pill shows on the white page at rest.
        .overlay { Capsule().strokeBorder(Hue.ink.onLightCanvas.opacity(TownGlass.rimInk), lineWidth: YouButtonMetric.rim) }
    }

    /// One mark in the pill, in its 46pt touch box.
    private func pillButton<Glyph: View>(
        label: String,
        hint: String = "",
        action: @escaping () -> Void,
        @ViewBuilder glyph: () -> Glyph
    ) -> some View {
        Button(action: action) {
            glyph()
                .foregroundStyle(Hue.ink.onLightCanvas)
                .frame(width: TownBarMetric.pillTap, height: YouButtonMetric.ring)
                .contentShape(Rectangle())
        }
        .buttonStyle(.press(.squish, haptic: true))
        .accessibilityLabel(label)
        .accessibilityHint(hint)
        // Frozen chrome owes the reader another way in — the mark never grows with
        // Dynamic Type, so a long press has to enlarge it.
        .accessibilityShowsLargeContentViewer { Text(label) }
    }

    /// A canceled or moved Event you follow or are Going to puts the quiet dot (`UnreadDot`) on the
    /// bell (BP app docs/plans/school-activities, ticket 04), and so does something new the hello
    /// pill hasn't said yet (hello-drop 05): no number, gone once its page opens.
    private var bellButton: some View {
        let dot = notices?.dot == true || HelloInbox.shared.next != nil
        return pillButton(label: dot ? "Notifications, new" : "Notifications", hint: "What you have missed",
                          action: onOpenNotifications) {
            BellGlyph(size: TownBarMetric.bellGlyphSize)
                .overlay(alignment: .topTrailing) {
                    if dot {
                        UnreadDot(ring: Hue.surface.onLightCanvas, inkRight: TownBarMetric.bellInkRight, inkTop: TownBarMetric.bellInkTop)
                    }
                }
        }
    }

    /// The wordmark opens the Town's own page, What's happening (BP app backlog 102; Jesse, 2026-12-21: "you can access
    /// it by pressing the block party up top").
    private var wordmarkButton: some View {
        Button { onOpenPage(.town) } label: {
            brandMark
                .frame(height: TownBarRules.contentHeight)
                .contentShape(Rectangle())
        }
        .buttonStyle(.press(.squish))
        .accessibilityLabel("Block Party")
        .accessibilityHint("Opens what's happening in \(TownPageKind.town.name)")
        .accessibilityAddTraits(.isHeader)
    }

    /// A picture for Apple's menu, which takes an image, not a view: drawn once, round, at the menu's size (a Town
    /// card's collab menu draws its businesses' logos with it, town-feed 58).
    @MainActor static func menuIcon<Content: View>(@ViewBuilder _ content: () -> Content) -> Image {
        let side = TownBarMetric.menuIcon
        let renderer = ImageRenderer(content: content().frame(width: side, height: side).clipShape(Circle()))
        renderer.scale = 3
        guard let image = renderer.uiImage else { return Image(systemName: "circle") }
        return Image(uiImage: image.withRenderingMode(.alwaysOriginal))
    }

    /// The logo's letterforms on the page, in ink, with no tile behind them.
    ///
    /// The square tile that used to sit here was a workaround: the painted icon had
    /// no alpha, so an unclipped mark drew its own warmer paper as a visible square.
    /// The logo is flat two-colour art, so its yellow field resolves into alpha and
    /// the lockup sits directly on the bar.
    private var brandMark: some View {
        BlockPartyWordmark(height: TownBarMetric.wordmarkHeight)
            .foregroundStyle(Hue.ink)
    }
}

/// The Town bar's glass, behind the Profile button and the pill (BP app you-tab 18; the calendar button's first,
/// town-feed 97): Apple's Liquid Glass through UIKit (`UIGlassEffect`), not SwiftUI's `glassEffect`.
/// SwiftUI's glass ignores the bar's fade as the feed carries it out of home and goes dark over a dark photo, even
/// with the scheme pinned (eyes pass 2026-12-20); UIKit's fades 1:1 with the bar's opacity and stays light with
/// its own style pinned, so the ink mark reads over any photo. A capsule: round on the button, a pill on the pill.
struct TownGlass: UIViewRepresentable {
    /// The approved mock's glass, 62% white over the blur: without it the glass darkens over a dark photo and the
    /// ink mark is lost (eyes pass 2026-12-20; BP app references/calendar-button).
    static let white: CGFloat = 0.62
    /// Its hairline edge: the mock's 0.5 pt of ink at 10%.
    static let rimInk: Double = 0.1

    func makeUIView(context: Context) -> UIVisualEffectView {
        let glass = UIGlassEffect(style: .regular)
        glass.tintColor = UIColor(Hue.surface.onLightCanvas).withAlphaComponent(Self.white)
        let view = UIVisualEffectView(effect: glass)
        view.cornerConfiguration = .capsule()
        view.overrideUserInterfaceStyle = .light
        view.isUserInteractionEnabled = false
        return view
    }

    func updateUIView(_ view: UIVisualEffectView, context: Context) {}
}

/// Instagram's status-bar edge: the feed under the clock blurred and mixed toward
/// the page, both thinning to nothing just below the status bar. Always there, and
/// over the bar (`TownBar.body`). Mixed toward the page's own colour, so over the
/// page at home it is invisible, in either appearance.
///
/// Not a material: every material blurs ~19pt and fogs the photo grey (the edge
/// shipped that way 2026-09-27), where Instagram's blurs 5–9pt and keeps the colour.
/// Not the system soft scroll edge either: it needs `.safeAreaBar`, which flipped the
/// bar dark over photos (2026-09-24), and it cannot shrink when the bar leaves, since
/// the bar's height is the scroll's inset (`TownBarRules.contentHeight`).
private struct StatusEdge: View {
    var body: some View {
        ProgressiveBlur(top: TownBarMetric.statusBlurTop)
            .overlay(LinearGradient(colors: [Hue.paper.opacity(TownBarMetric.statusHaze),
                                             Hue.paper.opacity(0)],
                                    startPoint: .top, endPoint: .bottom))
    }
}

extension View {
    /// The status edge laid over the top of a screen: the Friends tab's page (the Town bar's until 2026-12-22).
    /// Daily fades it out at rest, over its yellow: the haze would make a near-yellow,
    /// and so does the blur, which pulls in a lighter band at the screen's top
    /// (measured 2026-10-01: #F7E61F over #FAE703). Faded, not masked: a SwiftUI mask
    /// over this UIKit blur kept the app from ever going idle, and the UI tests waited
    /// minutes at every step (2026-10-01).
    func statusEdge(opacity: Double = 1) -> some View {
        overlay(alignment: .top) {
            Color.clear
                .frame(height: TownBarMetric.statusEdgeTail)
                .background(StatusEdge().dimsOverPicture(fadingFrom: opacity, to: 0, when: opacity > 0)
                    .ignoresSafeArea(edges: .top))
                .opacity(opacity)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }
}

/// Luma's frosted top (BP app you-tab 18): the page's white over Apple's thinnest material, ending in a straight
/// line with a hairline. The page's own colours, so the wordmark's ink reads on it in either appearance.
private struct TopBand: View {
    var body: some View {
        Rectangle()
            .fill(.ultraThinMaterial)
            .overlay(Hue.paper.opacity(TownBarMetric.bandWhite))
            .overlay(alignment: .bottom) {
                Hue.ink.opacity(TownBarMetric.bandRimInk)
                    .frame(height: TownBarMetric.bandRim)
            }
    }
}

/// The bar's clip: everything from its top down, far past its foot (the offline pill hangs under it), and to the
/// sides. `open` lets it out above too.
private struct FromTopDown: Shape {
    var open: Bool

    func path(in rect: CGRect) -> Path {
        let room = rect.height * 10
        let top = open ? rect.minY - room : rect.minY
        return Path(CGRect(x: rect.minX - room, y: top, width: rect.width + room * 2, height: rect.maxY + room - top))
    }
}

/// The math of a blur that thins from top to bottom, built from stacked blurs.
nonisolated enum EdgeBlur {
    /// One blur in the stack: its sigma in points, and its mask — solid from the top
    /// down to `solidTo`, thinning to clear at `clearAt` (fractions of the height).
    struct Layer {
        var sigma: CGFloat
        var solidTo: CGFloat
        var clearAt: CGFloat
    }

    /// Stacked blurs compound — each blurs what the ones under it already blurred —
    /// so their sigmas add as squares. Cut the height into `steps` bands; each band
    /// gets a layer that thins across it and carries the variance that band adds, so
    /// at every band's edge the stack blurs exactly `top → 0` in a straight line.
    static func layers(top: CGFloat, steps: Int) -> [Layer] {
        func variance(_ t: CGFloat) -> CGFloat { (top * (1 - t)) * (top * (1 - t)) }
        return (1...steps).reversed().map { step in
            let upper = CGFloat(step - 1) / CGFloat(steps)
            let lower = CGFloat(step) / CGFloat(steps)
            return Layer(sigma: (variance(upper) - variance(lower)).squareRoot(),
                         solidTo: upper, clearAt: lower)
        }
    }
}

/// A blur that thins from `top` (a sigma in points) to nothing, as a stack of UIKit
/// blurs (`EdgeBlur.layers`).
private struct ProgressiveBlur: UIViewRepresentable {
    var top: CGFloat

    func makeUIView(context: Context) -> UIView {
        let stack = UIView()
        stack.isUserInteractionEnabled = false
        for layer in EdgeBlur.layers(top: top, steps: 2) {
            let blur = PartialBlurView(fraction: layer.sigma / TownBarMetric.blurAtFull,
                                       solidTo: layer.solidTo, clearAt: layer.clearAt)
            blur.frame = stack.bounds
            blur.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            stack.addSubview(blur)
        }
        return stack
    }

    func updateUIView(_ view: UIView, context: Context) {}
}

/// UIKit's blur effect stopped part of the way in: the one public route to a blur
/// lighter than a material's. A paused animator holds it there — finished at its
/// current point instead, the blur went to nothing. It is set again each time the
/// view lands in a window, the app comes back, or the appearance changes, since
/// each of those rebuilds the effect.
private final class PartialBlurView: UIVisualEffectView {
    private let fraction: CGFloat
    private var animator: UIViewPropertyAnimator?

    init(fraction: CGFloat, solidTo: CGFloat, clearAt: CGFloat) {
        self.fraction = min(fraction, 1)
        super.init(effect: nil)
        let ramp = GradientMaskView()
        ramp.gradient.colors = [UIColor.black.cgColor, UIColor.black.cgColor, UIColor.clear.cgColor]
        ramp.gradient.locations = [0, NSNumber(value: Double(solidTo)), NSNumber(value: Double(clearAt))]
        mask = ramp
        NotificationCenter.default.addObserver(self, selector: #selector(arm),
                                               name: UIApplication.willEnterForegroundNotification,
                                               object: nil)
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (view: PartialBlurView, _) in
            view.arm()
        }
    }

    required init?(coder: NSCoder) { nil }

    override func layoutSubviews() {
        super.layoutSubviews()
        mask?.frame = bounds
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        // Next turn of the run loop: SwiftUI inserts views with UIKit animations
        // switched off, and an animator started then lands on the full effect.
        if window != nil { DispatchQueue.main.async { [weak self] in self?.arm() } }
    }

    @objc private func arm() {
        animator?.stopAnimation(true)
        effect = nil
        // A paused animation never finishes, so XCUITest would wait out its 60 s
        // idle timeout before every step; the UI tests run without the blur.
        #if DEBUG
        if LaunchFlags.has(.uiTests) { return }
        #endif
        let animator = UIViewPropertyAnimator(duration: 1, curve: .linear) { [unowned self] in
            effect = UIBlurEffect(style: .systemUltraThinMaterial)
        }
        animator.fractionComplete = fraction
        self.animator = animator
    }

    // A paused animator must be stopped before it is released, or UIKit traps.
    isolated deinit {
        animator?.stopAnimation(true)
    }
}

private final class GradientMaskView: UIView {
    override class var layerClass: AnyClass { CAGradientLayer.self }
    var gradient: CAGradientLayer { layer as! CAGradientLayer }
}

/// The frosted circle behind the bell while the bar floats over the
/// feed — Instagram's button circle, which reads mostly white with a tint of the
/// photo behind it (MEASURED 2026-09-27). A material, not Liquid Glass: glass
/// composites outside its view's layer, so in this bar it arrives and leaves out
/// of step with the slide (the map disc, until 2026-09-24), and it flips dark over
/// a dark photo (the tab bar). A material fades, slides and clips with its mark.
private struct Frosted<S: InsettableShape>: View {
    let shape: S

    var body: some View {
        shape
            .fill(.ultraThinMaterial)
            .overlay(shape.fill(Hue.surface.onLightCanvas.opacity(TownBarMetric.discWhite)))
            // Instagram's brighter rim, as the tab bar draws it.
            .overlay(shape.strokeBorder(Hue.surface.onLightCanvas.opacity(0.75), lineWidth: 1))
            .environment(\.colorScheme, .light)
            .allowsHitTesting(false)
    }
}

/// The Town feed's pill: offline, the map sheet's crossed-out wifi and words; a server fault,
/// Apple's refresh-with-alert and "Couldn't refresh feed." (town-feed 68). Ink on the bar's
/// frosted white. Particle News's "No Internet Connection" pill is the Reference
/// (BP app `references/town-fresh-order/`, `references/feed-fault-pill/`).
private struct FaultPill: View {
    let fault: FeedFault

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: fault.symbol).font(.sansMedium(11))
            Text(fault.words)
        }
        .font(.sans(13))
        .foregroundStyle(Hue.ink.onLightCanvas)
        .padding(.horizontal, 14)
        .frame(height: TownBarMetric.offlinePillHeight)
        .background(Frosted(shape: Capsule()))
        // The frosted white alone barely shows on the paper at the top of the feed.
        .shadow(color: .black.opacity(TownBarMetric.offlinePillShadow), radius: 8, y: 2)
        // A label, not a control: taps go through to the card under it.
        .allowsHitTesting(false)
        // VoiceOver hears it once as an announcement when it appears (TownView).
        .accessibilityElement(children: .combine)
    }
}

/// The map mark: a place pin, drawn as an OUTLINE with a ring at its centre.
///
/// Not the SF Symbol `map` — that glyph is a hard-cornered folded sheet, and a
/// rectangle inside a circle inside a rounded bar was three silhouettes fighting.
/// Not the solid teardrop either (Jesse, 2026-09-18): filled, the mark sat as a heavy
/// black blot on a pale disc. Outlined, it is lighter on the yellow and still the
/// shape people already know as "a place".
///
/// Proportions live in `MapPinShape`, in head radii, so the mark keeps its shape and
/// its stroke ratio at any size.
struct MapPinGlyph: View {
    var size: CGFloat = 24

    var body: some View {
        MapPinShape()
            .stroke(style: StrokeStyle(
                lineWidth: size * MapPinShape.strokeFraction,
                lineCap: .round,
                lineJoin: .round
            ))
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

/// The location pin, traced 1:1 off the reference Jesse supplied (2026-09-19): a
/// nearly round head that tapers to a soft point, with a concentric ring inside.
///
/// Every proportion here was MEASURED off that reference rather than eyeballed —
/// its glyph is 32 × 35 px with a 3 px stroke, which gives a centreline head radius
/// of 14.5, a tip 17 px below the head's centre (1.172 r), and an inner ring at 5.5
/// (0.379 r).
///
/// The flanks are CURVES, not tangent lines. The first attempt ran straight lines
/// from the tip to where they touch the head, which is the geometrically obvious
/// pin — and it came out visibly pointier than the reference, because the reference
/// (like Lucide's `map-pin`, the same family of drawing) carries the head's fullness
/// most of the way down before turning in. Measured against the reference's own
/// silhouette, the straight version was ~2 px narrow at 90% of the way down.
///
/// Both the outline and the ring are subpaths of ONE shape, so a single stroke
/// renders them at identical weight — which is what the reference does.
struct MapPinShape: Shape {
    /// Tip depth below the head's centre, in head radii.
    private static let tipDistance: CGFloat = 1.172
    /// Stroke weight, in head radii.
    private static let stroke: CGFloat = 0.207
    /// The inner ring's radius, in head radii.
    private static let ring: CGFloat = 0.379

    /// The flank's control points, in head radii from the head's centre, taken from
    /// the reference's curvature and scaled to `tipDistance`. The first holds the
    /// head's width as the curve leaves the equator; the second is where it turns in.
    private static let flankHold: CGFloat = 0.496
    private static let flankTurnX: CGFloat = 0.308
    private static let flankTurnY: CGFloat = 1.012

    /// Total extent in head radii, stroke included.
    private static let width = 2 + stroke
    private static let height = 1 + tipDistance + stroke

    /// Stroke weight as a fraction of the glyph's SQUARE box, for the caller — the
    /// glyph is taller than it is wide, so height is what binds.
    static let strokeFraction: CGFloat = stroke / height

    func path(in rect: CGRect) -> Path {
        let r = min(rect.width / Self.width, rect.height / Self.height)
        let centre = CGPoint(
            x: rect.midX,
            y: rect.midY - Self.height * r / 2 + (1 + Self.stroke / 2) * r
        )
        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: centre.x + x * r, y: centre.y + y * r)
        }

        var path = Path()
        // The head: the top half of the circle, left equator over the crown to right.
        path.move(to: point(-1, 0))
        path.addArc(
            center: centre,
            radius: r,
            startAngle: .degrees(180),
            endAngle: .degrees(360),
            clockwise: false
        )
        // Down the right flank and back up the left, meeting at the tip. The join
        // there is rounded by the stroke, which is how the reference ends too.
        path.addCurve(
            to: point(0, Self.tipDistance),
            control1: point(1, Self.flankHold),
            control2: point(Self.flankTurnX, Self.flankTurnY)
        )
        path.addCurve(
            to: point(-1, 0),
            control1: point(-Self.flankTurnX, Self.flankTurnY),
            control2: point(-1, Self.flankHold)
        )
        path.closeSubpath()

        path.addEllipse(in: CGRect(
            x: centre.x - Self.ring * r,
            y: centre.y - Self.ring * r,
            width: Self.ring * 2 * r,
            height: Self.ring * 2 * r
        ))
        return path
    }
}
