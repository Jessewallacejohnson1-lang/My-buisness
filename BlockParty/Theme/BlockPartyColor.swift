//
//  BlockPartyColor.swift
//  Block Party — design tokens (colors)
//
//  Monochrome ink-on-paper system (July 2026): one warm page ground, white cards,
//  charcoal ink, and a compact neutral ramp with no accent colour.
//
//  DARK MODE (Aug 2026). Every token below is DYNAMIC: one light value, one dark
//  value, resolved by the system through a `UIColor` trait provider. Nothing in the
//  app asks which appearance it is in — a view that used `Hue.paper` before still
//  uses `Hue.paper`, and the whole app follows.
//
//  The dark ramp is the light one inverted around the same warmth, not a generic
//  grey scale: the cream page becomes #141412 and cards #1D1D1A, so a card still
//  reads as a lighter object sitting on the page rather than as a hairline box.
//
//  THE EXCEPTIONS ARE FIXED-LIGHT GROUNDS: Mapbox's LIGHT cartography in both
//  appearances (`BasemapPalette`), the tab bar's glass on its white underlay, a
//  card's white face. Ink drawn on them must stay ink or it turns white-on-white, so
//  those call sites resolve their tokens through `onLightCanvas` below rather than
//  following the system. That is scoping, not an opt-out: the ground never changes.
//

import SwiftUI
import UIKit

extension Color {
    /// Build a Color from a 0xRRGGBB hex literal.
    ///
    /// `nonisolated` because the module defaults to MainActor isolation and a
    /// palette is not main-actor state: the pure
    /// `nonisolated` token tables build their colours here, and an isolated
    /// initializer would trip the 0-warning bar at every one of those call sites.
    /// See the MainActor-default gotcha in CLAUDE.md.
    nonisolated init(hex: UInt32, alpha: Double = 1) {
        let r = Double((hex >> 16) & 0xFF) / 255
        let g = Double((hex >> 8) & 0xFF) / 255
        let b = Double(hex & 0xFF) / 255
        self.init(.sRGB, red: r, green: g, blue: b, opacity: alpha)
    }

    /// A token with two values: what it is on paper, and what it is in the dark.
    ///
    /// Built through `UIColor`'s trait provider rather than through SwiftUI's
    /// `@Environment(\.colorScheme)` because a token has to resolve where there is
    /// no view — `Color.hexString` hands values to Mapbox's runtime style setters,
    /// and a `ShapeStyle` is read far from any environment.
    nonisolated init(light: UInt32, dark: UInt32) {
        self.init(UIColor { traits in
            UIColor(bp: traits.userInterfaceStyle == .dark ? dark : light)
        })
    }

    /// This token as it renders in LIGHT appearance, whatever the device is set to.
    ///
    /// For anything drawn over a ground that does NOT follow the system appearance,
    /// such as the Mapbox basemap (light cartography in both modes). Ink there keeps
    /// its light-mode value or it disappears (a dark-mode near-white `ink` measured
    /// ~1.1:1 on a pale wash).
    var onLightCanvas: Color {
        Color(UIColor(self).resolvedColor(with: UITraitCollection(userInterfaceStyle: .light)))
    }

    /// This token as it renders in DARK appearance, whatever the trait under it says: for
    /// ink on the tab bar's glass in dark mode, which hands its items its own trait.
    var onDarkCanvas: Color {
        Color(UIColor(self).resolvedColor(with: UITraitCollection(userInterfaceStyle: .dark)))
    }

    /// The reverse of `init(hex:)` — a `"#RRGGBB"` string, for APIs (like Mapbox's
    /// runtime style setters) that want a hex string rather than a `Color`. Lets a
    /// call site reuse a `Hue` token instead of duplicating its hex as a literal.
    var hexString: String {
        let c = UIColor(self).cgColor.converted(to: CGColorSpace(name: CGColorSpace.sRGB)!,
                                                  intent: .defaultIntent, options: nil) ?? UIColor(self).cgColor
        let comps = c.components ?? [0, 0, 0, 1]
        let r = Int((comps[0] * 255).rounded()), g = Int((comps[1] * 255).rounded()), b = Int((comps[2] * 255).rounded())
        return String(format: "#%02X%02X%02X", r, g, b)
    }
}

extension UIColor {
    /// The `Color(hex:)` ramp, one level down, so the dynamic provider above can
    /// build its two ends without bouncing through SwiftUI.
    fileprivate nonisolated convenience init(bp hex: UInt32) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: 1
        )
    }
}

/// Block Party palette. One namespace so call sites read `Hue.paper`, `Hue.ink`, etc.
///
/// Every token carries both appearances. The dark column is measured, not guessed:
/// `ink` on `paper` is 16.3:1 and `inkSecondary` on `surface` 6.0:1.
///
/// `nonisolated` (the module defaults to MainActor): a palette is not main-actor
/// state, and pure token tables that build on it must be `nonisolated` too. See the MainActor-default
/// gotcha in CLAUDE.md.
nonisolated enum Hue {
    // primary text, buttons, FABs, active states, pins
    static let ink           = Color(light: 0x111111, dark: 0xF2F1EC)
    // app background: Instagram's white (BP app backlog 44, Jesse 2026-12-10: "the same shade meta uses"), warm
    // near-black in the dark
    static let paper         = Color(light: 0xFFFFFF, dark: 0x141412)
    // cards — the page's white in light mode (Instagram's look, backlog 44), a step above it in the dark
    static let surface       = Color(light: 0xFFFFFF, dark: 0x1D1D1A)
    // secondary text, captions, inactive
    static let inkSecondary  = Color(light: 0x6E6E6E, dark: 0x9C9A93)
    // borders, dividers
    static let hairline      = Color(light: 0xE7E7E4, dark: 0x33332E)
    // a business page's kind chip and About pill: Nextdoor's outline, a touch warmer than its #D0D5DD; hairline is
    // too faint on white (BP app backlog 67)
    static let chipEdge      = Color(light: 0xD9D9DE, dark: 0x33332E)
    // inert fills, placeholders, skeletons
    static let fill          = Color(light: 0xF1F1EF, dark: 0x23231F)
    // a post's heart, comment and share pills: Nextdoor's cool grey (BP app like-comment-share)
    static let actionPill    = Color(light: 0xEEF0F3, dark: 0x23231F)
    // New post's and New event's boxes (round buttons, the Event tile, chips, fields, the grey Post and Share):
    // Nextdoor's grey, measured off its composer (Jesse, 2026-12-20, BP app backlog 93)
    static let composerBox   = Color(light: 0xF0F2F5, dark: 0x23231F)
    // A poll's bars under the other choices, in the Town feed (BP app backlog 95, 07-feed-poll.html), and the light
    // blue one under yours (Jesse, 2026-12-25, BP app references/poll-blue: "yes B"; yellow until then)
    static let pollBar       = Color(light: 0xDDE1E7, dark: 0x33332E)
    static let pollMine      = Color(light: 0xBBDCFF, dark: 0x1F4468)
    // New event's grey Share words and its Place chevron (#B9B9BD), and Add photo's dashed edge (#D1D1D6, Apple's gray 4),
    // as the mock draws them (BP app backlog 93)
    static let composerHint  = Color(light: 0xB9B9BD, dark: 0x6E6E73)
    static let composerDash  = Color(light: 0xD1D1D6, dark: 0x45443D)
    // New event's Repeat choice and its up-down arrows (#8A8A8E), as the mock draws them (BP app backlog 100)
    static let composerValue = Color(light: 0x8A8A8E, dark: 0x98989D)

    /// A border that has to be SEEN rather than merely felt — a dashed edge, a
    /// stronger rule. One step darker than `hairline`.
    static let edge          = Color(light: 0xD8D6CE, dark: 0x45443D)

    /// The outline of an interactive control that is currently EMPTY — an unchecked
    /// box. WCAG 1.4.11 asks 3:1 of any non-text control boundary, and the old
    /// #D8D6CE measured 1.46:1 on a white card, so an unchecked box read as an
    /// absence rather than as something to press. This warm grey measures 3.46:1 on
    /// white and 4.89:1 on the dark card, so one value serves both appearances.
    static let control       = Color(hex: 0x8C8A82)

    /// The like state, and nothing else. A heart that stays ink reads as a shape;
    /// a heart that turns red reads as something you did — which is the whole job of
    /// this control (Jesse, 2026-09-19). Same value in both appearances: it is a
    /// small filled glyph, not text, so it does not need the dark ramp's lift.
    ///
    /// This is the one red in the app, the small hearts a like sends up included (`HeartFloat`). It is
    /// state, not chrome: never a border, never a background, never an error colour.
    static let heart         = Color(hex: 0xFF3040)
    /// The pink of onboarding's colour pick (`OnboardingColor.pink`), measured from the short lines a
    /// liked heart once sent out (BP app references/heart-pump).
    static let heartBurstPink = Color(hex: 0xF62482)
    /// The dot on the Friends tab's paper plane for an unread message, the mock's red (BP app five-tabs 05).
    static let unread        = heart

    /// An `@` name or `#` tag in a post's words: Instagram's link blue, the darkest of its caption's
    /// #tag and @names (BP app references/at-names-and-hashtags/SPEC.md; Jesse at town-feed 60's
    /// Check-in 1, 2026-11-11, picked it over ink in bold). Words only, never a fill. Dark GUESSED, a light
    /// blue that reads on dark paper, till the dark-mode pass measures Instagram's (docs/SHIP-CHECKLIST.md).
    static let link          = Color(light: 0x1B5775, dark: 0x8FB8DE)

    /// **The brand yellow.** The logo's field colour, sampled from the master
    /// (`docs/brand/source-logo-1254.png`): the modal pixel across the field, not an
    /// eyeballed approximation. This is the app's ONE accent (Jesse, 2026-09-18) and
    /// every yellow in the UI derives from it — never a second yellow, never a
    /// call-site hex.
    ///
    /// Re-sampled 2026-09-19 for the wordmark logo: 0xF2B800 (the retired
    /// wave-figure icon's arcs) → 0xFCE804. The rule did not change, the artwork did.
    ///
    /// Accents are small by rule: the Town bar's map disc today, and whatever else Jesse
    /// scopes in later. The app's ground stays
    /// white/paper, except the top of the Daily page (Jesse, 2026-10-01).
    nonisolated static let brandYellowHex: UInt32 = 0xFCE804

    /// The brand yellow at FULL strength, solid. Three uses: the Town bar's map disc
    /// (2026-09-24), the yellow ground at the top of the Daily page (Jesse,
    /// 2026-10-01), and the date on the Town's Event of the day poster, as DICE prints
    /// its own (Jesse, 2026-10-19, BP app event-card 03). It filled every saved bookmark
    /// from 2026-09-26 until the heart replaced Save (BP app inside-cards 16). The selected tab-bar icon was
    /// yellow from 2026-09-25 until the Instagram bar made it ink (Jesse, 2026-09-27). It
    /// was the tab bar's Create disc until Create was removed on 2026-09-24, which is why
    /// it is a disc token rather than a map one. The map disc used to be glass tinted with the yellow at 68%
    /// (`mapWash`, deleted 2026-09-24): a tint is not the brand yellow, and it went
    /// mustard over photos.
    ///
    /// DESIGN.md's "accents are small by rule" still holds: the map disc, Daily's top and
    /// the poster's date are the three, each scoped in by Jesse. Another is his call, not an
    /// agent's. Onboarding was the fourth (Jesse, 2026-10-24): its progress bar filled with it,
    /// and its screens sat on a faint wash of it until 2026-11-02. Onboarding had none of it
    /// from 2026-11-08 (BP app onboarding 32) until its Next became yellow glass (Jesse, 2026-12-09, launch-ready 30).
    static let brandDisc     = Color(hex: brandYellowHex)
    /// The launch's ground: the app icon's Robinhood black (#1B190C, the house on the icon) under the yellow house,
    /// in both appearances, as the iPhone's launch screen draws it (Jesse, 2026-12-24: the icon's new black on the
    /// Splash screen, BP app backlog 131). Pure black from 2026-12-19 to then (BP app robinhood-opening 02).
    static let launchGround  = Color(hex: 0x1B190C)

    /// Ink drawn ON `brandDisc`, pinned to the LIGHT ramp.
    ///
    /// The disc is the same yellow in both appearances, so it is a fixed canvas in
    /// exactly the sense `Color.onLightCanvas` exists for. Following the system here
    /// would put the dark ramp's near-white `ink` (#F2F1EC) on #FCE804 at **1.11:1**
    /// — the glyph would vanish in Dark Mode. The light ink measures **15.0:1** on it.
    ///
    /// White on this yellow is 1.26:1, so a white glyph is never an option here.
    ///
    /// Written as the hex rather than `ink.onLightCanvas`, which is what the map's
    /// fixed-canvas tokens use: `Hue` is `nonisolated` and `onLightCanvas` is a
    /// MainActor-isolated property, so routing through it here is a warning, and
    /// this file holds the zero-warning bar. `BrandDiscContrastTests` pins the two
    /// together so the restated value cannot drift from `ink`'s light column.
    nonisolated static let onBrandDiscHex: UInt32 = 0x111111
    static let onBrandDisc   = Color(hex: onBrandDiscHex)
    /// Onboarding's glass Next while it can't go on yet: butter, turning `brandDisc` once it can (Jesse, BP app
    /// launch-ready 30: "make it butter color before you can click next then lemon"). Its only use.
    static let nextButter    = Color(hex: 0xFFE680)

    // MARK: The Meetup pill (RSVP and Invite; Jesse picked Meetup's black, 2026-10-17)

    /// The pill's fill, lit from above, measured off Meetup's iOS pills at 3x down a column
    /// clear of the word (Figma "Meetup depth"): lighter at the top edge, darkest a quarter
    /// of the way down, a little lighter at the bottom. Charcoal, not `ink`: pure ink hides
    /// both the light and the shadow. The same in both appearances while dark mode waits
    /// (iOS MEMORY.md, 2026-09-24); they get dark values when it returns.
    static let pillTop       = Color(hex: 0x3A3A3C)
    static let pillDeep      = Color(hex: 0x29292B)
    static let pillBottom    = Color(hex: 0x353439)
    /// The 1 pt line of light along the pill's inside top: white at 8%.
    static let pillRim       = Color(hex: 0xFFFFFF, alpha: 0.08)
    /// Attend on the Event of the day poster, in the poster's own dark (`poster`), lit from above as the
    /// charcoal is (Jesse, 2026-12-20, BP app backlog 90: "make it match the color of the card").
    static let posterPillTop    = Color(hex: 0x2A2A2A)
    static let posterPillDeep   = Color(hex: 0x1F1F1F)
    static let posterPillBottom = Color(hex: 0x1B1B1B)

    // MARK: The no-photo Event page's date tile (BP app inside-cards 39, Apple Music's, made glossy)

    /// Apple Music's near-black tile (#1C1C1C, measured) lit from above: lighter at its top, darker at its foot.
    static let dateTileTop   = Color(hex: 0x2C2C2F)
    static let dateTileMid   = Color(hex: 0x1C1C1E)
    static let dateTileFoot  = Color(hex: 0x141416)
    /// The month on it, Apple Music's red (measured).
    static let dateTileMonth = Color(hex: 0xE85E53)
    /// The small map's pin with no picture (BP app inside-cards 41), `dateTileMonth` lit from the top: lighter at its
    /// head, darker at its point (the mock's pin A in red).
    static let mapPinTop     = Color(hex: 0xF2786E)
    static let mapPinFoot    = Color(hex: 0xC9443A)

    // MARK: Onboarding in the Big art look (BP app onboarding 43, mock v2 `--canvas`, `ART`)

    /// The white a Big art step's colour fades into: the app's own (BP app backlog 46; #FBFAFD before). In the
    /// dark it and the steps' colours are `onboardingCanvas`'s dark, so the ink on them reads; they get colours of
    /// their own at dark mode's pass (iOS MEMORY.md, 2026-09-24).
    static let bigArtCanvas   = paper
    /// White: Find your friends' (Jesse's market drawing is on white paper, onboarding 51), the Name and
    /// Photo steps', as Clubhouse's (onboarding 55), and the account screens' and the business page's (BP app
    /// launch-ready 30: "yes keep white").
    static let bigArtFriends  = Color(light: 0xFFFFFF, dark: 0x141412)
    /// Under 13's quiet grey (onboarding 47, mock v2 `young`).
    static let bigArtTooYoung = Color(light: 0xE8E8ED, dark: 0x141412)
    /// Clubhouse's cream on the Name and Photo steps (onboarding 55, `references/profile-clubhouse/SPEC.md`):
    /// the name box and the photo's circle, and the circle's 1 pt ring.
    static let onboardingCream     = Color(light: 0xF6F5EE, dark: 0x23231F)
    static let onboardingCreamRing = Color(light: 0xE7E6E1, dark: 0x2E2E2A)
    /// The grey words on a Big art step: its line under the question, the labels over its boxes (mock v2
    /// `--ink2`). A step darker than `inkSecondary`, which fell to 4.4:1 on Birthday's lilac.
    static let bigArtWords    = Color(light: 0x63636A, dark: 0x9C9A93)

    // MARK: Onboarding's Phone and Code steps, copies of Hinge's (BP app onboarding 44 and 45)

    /// Hinge's measured colours (`references/phone-hinge/SPEC.md`, `references/code-hinge/SPEC.md`). The same in the
    /// dark, as the fade stays: dark mode's pass is parked (iOS MEMORY.md, 2026-09-24).
    /// The fade's stops, by points down the mock's 874 pt screen.
    static let hingeFade: [(y: CGFloat, color: Color)] = [
        (2, Color(hex: 0xA1A9B0)), (60, Color(hex: 0xA6AEB4)), (120, Color(hex: 0xABB3B7)), (200, Color(hex: 0xB3B9BE)),
        (300, Color(hex: 0xBCC3C5)), (420, Color(hex: 0xC9CDCE)), (500, Color(hex: 0xD0D4D5)), (583, Color(hex: 0xD4D9D7)),
    ]
    static let hingeInk    = Color(hex: 0x171A1B)
    static let hingeSub    = Color(hex: 0x484D4E)
    static let hingeSmall  = Color(hex: 0x737574)
    static let hingeBox    = Color(hex: 0xEAECED)
    static let hingeDigit  = Color(hex: 0xE8EAEC)
    static let hingeRing   = Color(hex: 0xDCDED8)
    static let hingeChevron = Color(hex: 0x6E7174)
    static let hingePill   = Color(hex: 0x1A1A1A)
    static let hingePillDown = Color(hex: 0x2B2B2E)
    static let hingeCaret  = Color(hex: 0x2B7FFF)
    /// The red line where the server said no.
    static let hingeError  = Color(hex: 0xC4001A)
    /// The pill's words, and the two sheets' white.
    static let hingeWhite  = Color(hex: 0xFFFFFF)
    /// The sheets' grey words: the country's code, and the link sheet's line.
    static let hingeGrey   = Color(hex: 0x8A8A8E)
    static let hingeSheetWords = Color(hex: 0x3C3C43)

    // MARK: Onboarding's deep step (BP app onboarding 48, mock v5)

    /// Interests' blue day sky (Jesse's pick A, 2026-12-14, BP app onboarding 67; a third darker on his pick B,
    /// 2026-12-17, onboarding 70, so the circles stand out): top, middle and bottom of a full-screen gradient, real
    /// clouds banked low over it. White words and chrome on it; in the dark it stays.
    static let daySkyTop    = Color(hex: 0x1B4A86)
    static let daySkyMiddle = Color(hex: 0x2B62A6)
    static let daySkyBottom = Color(hex: 0x5B93C9)
    /// The soft blue shadow under the white words on the sky, so a cloud behind them can't swallow them.
    static let daySkyShadow = Color(hex: 0x143C6E, alpha: 0.45)
    /// The chrome on it: faint white words (white at 78%), and the dashes' track.
    static let deepOffWords = Color(hex: 0xFFFFFF, alpha: 0.78)
    static let deepTrack    = Color(hex: 0xFFFFFF, alpha: 0.28)
    /// Ink that stays ink in the dark, as the backdrop stays deep (mock v5 `.btn` #111): Follow 3's search words.
    static let deepPillWords = Color(hex: 0x111111)
    /// A picked circle's check (mock v5 `.bd`): Google's green, not Apple's `now`.
    static let pickCheck    = Color(hex: 0x34A853)
    /// Follow 3's night, later the same evening (Jesse's pick, 2026-11-23, BP app onboarding 50): held and faded as
    /// the day sky is. Its Next pill while not allowed is solid, white at 26% over the night there, as places scroll under it.
    static let nightTop     = Color(hex: 0x171B30)
    static let nightBottom  = Color(hex: 0x35263A)
    /// "See who's on BlockParty" on that night (BP app onboarding 52, `references/contact-bubbles/SPEC.md`): the
    /// coloured crescent under each contact bubble, Partiful's nine in its order of size, the ring that cuts a
    /// bubble's badge and tick out of the night, the soft light round a bubble, and the grey line over Next.
    static let contactRims  = ([0x7B6CF6, 0xFF5A4E, 0x4F7DF9, 0x4F9BFF, 0xFF9A3D, 0xE85BE0, 0x6E8BFF, 0xB6E34A, 0xF5C93B] as [UInt32])
        .map { Color(hex: $0) }
    static let contactRing  = Color(hex: 0x1B1D33)
    static let contactGlow  = Color(hex: 0xFFFFFF, alpha: 0.16)
    static let contactNote  = Color(hex: 0xA1A1A1)
    /// Follow 3's milky glass behind a logo (Jesse's pick B, 2026-12-04, BP app follow3-glass): Apple's glass tinted white.
    static let followGlass  = Color(hex: 0xFFFFFF, alpha: 0.45)
    /// That glass as it shows over the night, measured on BP Build (iOS 26.5): the ground `LogoInk` reads a logo's ink against.
    static let followGlassSeen = Color(hex: 0xD3D4E0)
    /// A post's ••• sheet (BP app backlog 80, mock `references/walk-small-fixes/` e "New"): Apple's sheet glass tinted
    /// warm white, the mock's own rgba(255, 252, 240, 0.72).
    static let menuGlass    = Color(hex: 0xFFFCF0, alpha: 0.72)
    /// The glass behind a pale logo that vanishes on the milky one: the night's own colour, so it shows dark.
    static let followGlassDark = Color(hex: 0x171B30, alpha: 0.8)

    // MARK: Connect LinkedIn (BP app friends 10, `references/linkedin-networking/`, mock v3)

    /// LinkedIn's own blue (brand.linkedin.com), on Open LinkedIn.
    static let linkedIn      = Color(hex: 0x0A66C2)
    /// The card's close: Apple's grey at 22% (mock v3 `.x`).
    static let linkedInClose = Color(hex: 0x78787F, alpha: 0.22)
    /// The paste box on the glass: white at 80% (mock v3 `.cbox`).
    static let linkedInBox   = Color(hex: 0xFFFFFF, alpha: 0.8)
    /// A Profile's link pill (mock v3 `.lpill`).
    static let linkPill      = Color(hex: 0xEFEFED)

    // MARK: Onboarding in Luma's look (BP app onboarding 34, mock v8 `--canvas` and friends)

    /// Behind every question step: the app's white, so Block Party never opens grey and then turns white (BP app
    /// backlog 46; Luma's #F5F5F7 before). A white card on it needs no edge (BP app taste.md, 2026-12-10).
    static let onboardingCanvas = paper
    /// A field box, and the circle behind each question's icon.
    static let onboardingField  = Color(light: 0xEAEAED, dark: 0x23231F)
    /// A white box's thin edge on the white account, Name and Photo screens, so it shows while not typed in
    /// (BP app launch-ready 30's mock).
    static let whiteBoxEdge     = Color(hex: 0xD9D9DE)
    /// The icon in that circle (mock `--ink2`). Words stay `inkSecondary`, which reads at 4.5:1 here.
    static let onboardingIcon   = Color(hex: 0x85858A)
    /// An interest row's empty check circle (mock v8 `.ring`, onboarding 36).
    static let onboardingRing = Color(hex: 0xC5C5CA)
    /// The chevron at the end of an interest row that opens (mock v8 `.chev`).
    static let onboardingChevron = Color(hex: 0xB0B0B6)
    /// The code box's dots where a digit is still to come (mock v8 `.codebox span`, onboarding 40).
    static let codeSlot = Color(hex: 0xB4B4BA)
    /// The Next pill under the finger: ink lifted a touch, its dark cream lowered as much (backlog 41).
    static let nextPressed   = Color(light: 0x2B2B2E, dark: 0xD8D7D2)
    /// The Next pill while not allowed, and its words. In the dark they are `hairline`'s and `inkSecondary`'s.
    static let nextOff       = Color(light: 0xC2C2C7, dark: 0x33332E)
    static let nextOffWords  = Color(light: 0xF4F4F6, dark: 0x9C9A93)
    /// Contacts' small grey Invite, iOS's GET button (mock v8 `.get`).
    static let inviteGet = Color(hex: 0xEDEDF0)
    /// The Welcome's white pills, and pressed (ticket 25 mock).
    static let welcomePill = Color(hex: 0xFFFFFF)
    static let welcomePillDown = Color(hex: 0xECECEA)
    /// The Welcome's glass pills: Apple's glass tinted dark grey, white words (Jesse, 2026-12-11, BP app onboarding 64;
    /// the shade and its 62% are the mock's, the agent's pick).
    static let welcomeGlass = Color(hex: 0x2C2C2E, alpha: 0.62)
    static let welcomeGlassInk = Color(hex: 0xFFFFFF)
    /// Continue with Facebook's glass: Meta's brand blue #0866FF at the mock's 80% (Jesse, 2026-12-13, BP app friends 13).
    static let facebookGlass = Color(hex: 0x0866FF, alpha: 0.8)
    /// The business question's Yes, and Business setup's buttons: light blue glass, white words (Jesse, 2026-12-22: "yes
    /// i agree with your pick", BP app business-accounts 29 and 30).
    static let businessBlue = Color(hex: 0x3D9BFF)
    static let businessBlueInk = Color(hex: 0xFFFFFF)
    /// Its two shadows, mock v4's `.yes`: a tight one where it touches and a wide soft one.
    static let businessBlueShadowNear = Color(hex: 0x002878, alpha: 0.18)
    static let businessBlueShadowFar = Color(hex: 0x005ADC, alpha: 0.18)
    /// The Welcome's scrims over its photo, black at the mock's strengths.
    static let welcomeScrim  = Color(hex: 0x000000)
    /// A person's empty photo, Instagram's blank profile picture measured from its sign-up
    /// (BP app references/onboarding-name-photo): a blue-grey circle and a near-white figure.
    /// Onboarding's Profile draws the circle alone, flat (onboarding 35).
    static let blankAvatar   = Color(hex: 0xCBD2DA)
    static let blankAvatarFigure = Color(hex: 0xF4F5F9)
    /// Your initials in your Profile's round button, when you have no photo: the App Store's Apps screen's lavender-blue,
    /// top to bottom, white letters (BP app you-tab 17, references/profile-top-right). For that button only.
    static let initialsTop    = Color(hex: 0xB1C3DF)
    static let initialsBottom = Color(hex: 0x7D87BA)
    static let initialsInk    = Color(hex: 0xFFFFFF)
    /// Onboarding's typed pages (BP app onboarding 73, `references/typed-welcome/mock.html`): black under the words,
    /// in both appearances, and the four of "pick a color"'s nine that no other token holds (violet, the map's
    /// water, teal, silver). For those pages, and the glass that wears the pick later (BP app backlog 133).
    static let typedGround  = Color(hex: 0x000000)
    static let pickViolet   = Color(hex: 0x8B6CF0)
    static let pickSky      = Color(hex: 0x7FBFE8)
    static let pickTeal     = Color(hex: 0x1FB8A6)
    static let pickSilver   = Color(hex: 0xD7D9DE)
    /// The circle behind Jesse's birthday cake on "When's your birthday?" (Jesse, 2026-11-08, BP app
    /// references/birthday-icon): a pale lilac, the frame he drew around it. For that cake only.
    static let birthdayDisc  = Color(hex: 0xF1EAFC)
    /// A called-off Event's pill, which says "Canceled" (Jesse, 2026-10-17): Apple's own red.
    /// The second red after `heart`, and for this one pill only.
    static let canceled      = Color(uiColor: .systemRed)
    /// "Report photo" in a Town card's ••• sheet (BP app place-photos 06): Apple's own red, as
    /// Instagram draws its Report and Apple's menu draws the same row on a page's photo.
    static let report        = Color(uiColor: .systemRed)
    /// The instant check's no under New event's Share (BP app references/town-plus): Apple's own
    /// red, as Instagram writes why a post didn't go.
    static let declined      = Color(uiColor: .systemRed)
    /// The dot before "Now" on a Town card whose event is on (Jesse, 2026-10-20: "use the word
    /// now with green dot"): Apple's own green. A game's "Live" keeps Apple's red.
    static let now           = Color(uiColor: .systemGreen)
    /// The dot before a new person's name in Suggested for you, as iOS marks a new app's name: Apple's own blue, its own
    /// shade in dark mode (Jesse picked look B, 2026-12-20, BP app friends 26).
    static let newDot        = Color(uiColor: .systemBlue)
    /// Settings laid out as Luma's (BP app backlog 92, `references/settings-luma/SPEC.md`), for Settings and its Privacy
    /// page only: Luma's light grey page under white cards, its grey group titles and chevrons, and each row's icon
    /// square in Apple's own colours with a white symbol (Jesse, 2026-12-20: "yes to all three picks").
    static let settingsGround  = Color(light: 0xF6F7F7, dark: 0x141412)
    static let settingsTitle   = Color(light: 0x9C9C9D, dark: 0x9C9A93)
    static let settingsChevron = Color(light: 0xC4C4C4, dark: 0x5A5953)
    static let settingsRed     = Color(uiColor: .systemRed)
    static let settingsOrange  = Color(uiColor: .systemOrange)
    static let settingsGreen   = Color(uiColor: .systemGreen)
    static let settingsBlue    = Color(uiColor: .systemBlue)
    static let settingsGrey    = Color(uiColor: .systemGray)
    static let settingsPurple  = Color(uiColor: .systemPurple)
    static let settingsIndigo  = Color(uiColor: .systemIndigo)
    static let settingsTeal    = Color(uiColor: .systemTeal)
    static let settingsPink    = Color(uiColor: .systemPink)
    /// About BlockParty.'s square: the logo's black in both appearances, so its white symbol always shows.
    static let settingsInk     = Color(hex: 0x111111)
    static let settingsGlyph   = Color(hex: 0xFFFFFF)
    /// A switch turned on where the page tints its controls ink: Apple's green in the dark, since Apple's white knob
    /// was lost on the dark ramp's cream (BP app settings-appearance 02).
    static let switchOn        = Color(light: 0x111111, dark: 0x30D158)
    /// A meet's 1st, 2nd or 3rd place in a team page's Schedule (BP app team-pages 11, the mock's gold,
    /// `references/sports-page/meets/`), on the team's dark colours and nothing else.
    static let podium        = Color(hex: 0xFFD34D)
    /// A page on glass (BP app backlog 92, Luma's, `references/profile-glass/`): a neighbour's Profile and Notifications.
    /// Its words are white (`PageGlass` sets how much); with no picture it lies on Block Party's fixed colour, a fall
    /// from violet to night blue; a date tile's month is a soft red. The same in both appearances.
    static let glassInk        = Color(hex: 0xFFFFFF)
    static let glassGroundTop  = Color(hex: 0x3B2A6E)
    static let glassGroundMid  = Color(hex: 0x2A2F66)
    static let glassGroundFoot = Color(hex: 0x1C2447)
    /// The near-blacks a picked color falls into on the glass in your color (BP app backlog 133, the mock's CSS,
    /// `references/typed-welcome/mock.html`, its third phone): at the top, and from the middle down.
    static let glassFallTop    = Color(hex: 0x05050A)
    static let glassFallBase   = Color(hex: 0x080812)
    static let glassMonth      = Color(hex: 0xFFA79C)
    /// An `@` name or `#` tag in a post on glass (backlog 71, the mock's pale blue): Instagram's blue goes dark there.
    static let glassLink       = Color(hex: 0x9FD3EC)
    /// The black over the blurred picture, so white words read on it (the mock's brightness 0.62).
    static let glassScrim      = Color(hex: 0x000000)
    /// The share sheet's Messages, WhatsApp and Messenger buttons (BP app share-sheet 01): each app's own colours,
    /// for its own mark and nothing else.
    static let messagesTop   = Color(hex: 0x5CF777)
    static let messagesFoot  = Color(hex: 0x0DBD2B)
    static let whatsApp      = Color(hex: 0x25D366)
    static let messengerBlue = Color(hex: 0x0099FF)
    static let messengerPurple = Color(hex: 0xA033FF)
    static let messengerPink = Color(hex: 0xFF5280)
    /// The Friends card's Snapchat and Instagram buttons (BP app friends 21): each app's own colours, for its own mark.
    static let snapchat      = Color(hex: 0xFFFC00)
    static let instagram     = RadialGradient(colors: [Color(hex: 0xFDF497), Color(hex: 0xFD5949), Color(hex: 0xD6249F),
                                                       Color(hex: 0x285AEB)],
                                              center: UnitPoint(x: 0.3, y: 1.07), startRadius: 0, endRadius: 64)
    /// The dot under today in an Event's day row (BP app event-schedule 02, mock B): Apple's own red, as Apple's
    /// Calendar marks today.
    static let today         = Color(uiColor: .systemRed)
    /// The green Add on a Group get-together you haven't put on your Agenda, where an Event's
    /// Attend sits (Jesse, 2026-11-13: "add option in green instead of the attend"; BP app
    /// rsvp-and-groups 09): Apple's deeper green, its Increase Contrast shade, so white "Add"
    /// reads at 4.6:1 (Apple's bright green gives 2.2:1).
    static let add           = Color(hex: 0x248A3D)
    /// Instagram's toast (BP app references/group-agenda, measured off its iOS screens): a dark
    /// see-through fill over a blur, #A2A3A7 over white, with white words.
    static let toast         = Color(hex: 0x26262A, alpha: 0.42)
    /// The toast under Increase Contrast: dark enough for its white words to read at 4.5:1.
    static let toastStrong   = Color(hex: 0x26262A, alpha: 0.86)
    /// The dot before "Live" on a game card while its score comes in (BP app game-card 03, the
    /// mock's Live phone): Apple's own red, as Apple Sports marks a game being played.
    static let live          = Color(uiColor: .systemRed)
    /// A business page's hours dot (Jesse, 2026-10-25: "a green dot that says open till"):
    /// Apple's green open, orange in its last half hour, red closed, as Google Maps colours them.
    static let open          = Color(uiColor: .systemGreen)
    static let closesSoon    = Color(uiColor: .systemOrange)
    static let closed        = Color(uiColor: .systemRed)
    /// A place's Events list (BP app profile-left 05, the approved mock): the price tag's green on its pale wash, and
    /// the grey of a day's weekday and a row's small glyphs. Dark values are the agent's pick, unchecked.
    static let priceTag      = Color(light: 0x2E9E4B, dark: 0x5CCB78)
    static let priceTagWash  = Color(light: 0xEAF6EC, dark: 0x1D3323)
    static let weekday       = Color(light: 0x9A9A96, dark: 0x77756F)
    /// The Events page's category bars (BP app backlog 76 and 168): Luma's seven icon colours, sampled from its Browse by
    /// Category (Jesse, 2026-12-21: "ink icons same colors as lumas"), shared by the twelve Interest circles. These bars
    /// only, an exception to yellow and black.
    static let categoryRed    = Color(hex: 0xB65447)
    static let categoryYellow = Color(hex: 0xDDAE44)
    static let categoryPink   = Color(hex: 0xCB7999)
    static let categoryTeal   = Color(hex: 0x83AEAE)
    static let categoryOlive  = Color(hex: 0x889257)
    static let categoryAmber  = Color(hex: 0xAD8246)
    static let categoryGreen  = Color(hex: 0x718E37)
    /// A small card's clock and pin, Luma's light grey (town-feed 87). Dark value is the agent's pick, unchecked.
    static let rowGlyph      = Color(light: 0xC2C2C2, dark: 0x5E5D58)
    /// A small card's green tags (Going, the price), Luma's measured green on its wash. Dark values are the agent's pick, unchecked.
    static let goingTag      = Color(light: 0x68B64A, dark: 0x7BCB5E)
    static let goingTagWash  = Color(light: 0xEAF7E6, dark: 0x1D3323)
    /// The Town's Event of the day poster, DICE's dark card (the approved Round 3 page, BP app
    /// event-card 03), which its photo fades into. The same in both appearances: a poster.
    static let poster        = Color(hex: 0x1A1A1A)
    /// A game's Event page, which its teams' colors fade into from halfway down, as Apple Sports' live
    /// game screen does (BP app game-card 08, measured off `references/game-page-blend/`). The same in
    /// both appearances: the page is always dark.
    static let gameNight     = Color(hex: 0x0B0A0D)
    /// The rink's lines behind a hockey game's page, the Figma draft's (BP app game-card 09).
    static let rinkRed       = Color(hex: 0xFF3B30)
    static let rinkBlue      = Color(hex: 0x4D8DFF)

    // MARK: Messages (Instagram's chat, measured: BP app references/messages-instagram/SPEC.md)
    // The mock is the light look only. The dark partners are the app's own dark greys, a step up from `surface`, guessed.

    /// Their bubble, the search fields, a row's tag and the host's card.
    static let chatFill      = Color(light: 0xF4F5F7, dark: 0x2A2A27)
    /// The grey words: a row's last words, "Requests", a bar's second line, the composer's prompt.
    static let chatGrey      = Color(light: 0x6A6F75, dark: 0x9C9A93)
    /// A time stamp, a time at the side and a name over a bubble.
    static let chatStamp     = Color(light: 0x74787C, dark: 0x9C9A93)
    static let chatComposer  = Color(light: 0xF6F6F6, dark: 0x2A2A27)
    /// Accept, New message's button and "1 request".
    static let chatBlue      = Color(hex: 0x4A5DF7)
    /// An unread chat's dot.
    static let chatDot       = Color(hex: 0x5364FC)
    static let chatClearAll  = Color(hex: 0x4E5EE5)
    /// Block, Delete and "View profile".
    static let chatButton    = Color(light: 0xF1F2F6, dark: 0x2A2A27)
    static let chatViewProfile = Color(light: 0xEEF2F5, dark: 0x2A2A27)

    // MARK: The Friends tab's cards, Clubhouse's (BP app friends 11, `references/group-inside/mock.css`). An unread
    // card is `onboardingCream`, a read one white with `onboardingCreamRing`. The dark partners are guessed.

    /// The line over a card's title: its name, or its day and place (`.lab`).
    static let cardLabel     = Color(light: 0x55544F, dark: 0x9C9A93)
    /// A card's time and day under its title (`.s`).
    static let cardWhen      = Color(light: 0x8A8984, dark: 0x77756F)
    /// The +14 at the end of a heap of faces, and its words (`.more`).
    static let crowdMore     = Color(light: 0xEDEBE3, dark: 0x2E2E2A)
    static let crowdMoreWords = Color(light: 0x6E6D68, dark: 0x9C9A93)
    /// An empty face slot on the Friends faces row.
    static let ghostFace     = Color(light: 0xE5E5E2, dark: 0x2E2E2A)
    static let chatBlock     = Color(hex: 0xED4956)
    /// The line under a chat's bar and over a request's buttons.
    static let chatLine      = Color(light: 0xEDEDED, dark: 0x33332E)
    /// An empty tick's ring and a chip's outline.
    static let chatRing      = Color(light: 0xDBDFE4, dark: 0x45443D)
    static let chatTypingDot = Color(hex: 0x9DA2A8)
    /// A held message (messages 03, mock 1): the page washed out behind it, the lines between its menu's rows, and the
    /// quote's bar beside a reply.
    static let chatHoldWash  = Color(light: 0xFFFFFF, dark: 0x1C1C1A).opacity(0.6)
    static let chatMenuLine  = Color(light: 0xE6E7E9, dark: 0x33332E)
    static let chatQuoteBar  = Color(light: 0xDBDDE0, dark: 0x45443D)
    /// The held row and menu's lift: 24 pt soft at 14%, and a half-point edge at 6%.
    static let chatHoldShadow = Color.black.opacity(0.14)
    static let chatHoldEdge   = Color.black.opacity(0.06)

    /// A Group's small grey line (Invite friends' kind and count).
    static let groupQuiet    = Color(light: 0x8A8984, dark: 0x9C9A93)

    /// Start a group's grey cards (About, Kind, Private, the friends): Apple's tertiary fill, measured #EEF0EF on
    /// white in Messages' group details (BP app start-a-group 12).
    static let groupedFill   = Color(uiColor: .tertiarySystemFill)
    /// The hairline under Start a group's name: Apple's opaque separator, #C6C6C8 on white (Music's New Playlist).
    static let fieldRule     = Color(uiColor: .opaqueSeparator)
    /// Start a group's empty photo circle: Music's empty artwork, measured #F5F5F5 (BP app start-a-group 12).
    static let photoWell     = Color(light: 0xF5F5F5, dark: 0x23231F)

    /// Your bubble's colour at a height on Instagram's 852 pt screen: violet at the top to blue at the bottom.
    /// Measured at 338, 586, 714 and 790; the two ends are guessed.
    static let chatMineScreen: CGFloat = 852
    static let chatMineStops: [(y: Double, hex: UInt32)] = [
        (125, 0x9935D4), (338, 0x843AE5), (586, 0x6C40F9), (714, 0x5D4CFA), (790, 0x5554FA), (852, 0x5057FA),
    ]

    static func chatMineHex(y: Double) -> UInt32 {
        let y = min(max(y, chatMineStops[0].y), Double(chatMineScreen))
        let next = chatMineStops.firstIndex { y <= $0.y } ?? chatMineStops.count - 1
        guard next > 0 else { return chatMineStops[0].hex }
        let a = chatMineStops[next - 1], b = chatMineStops[next], t = (y - a.y) / (b.y - a.y)
        return [16, 8, 0].reduce(UInt32(0)) { hex, shift in
            let from = Double((a.hex >> shift) & 0xFF), to = Double((b.hex >> shift) & 0xFF)
            return hex | UInt32((from + (to - from) * t).rounded()) << shift
        }
    }

    static func chatMine(y: Double) -> Color { Color(hex: chatMineHex(y: y)) }

    // MARK: Search (the tab's Reference: Jesse's mockup v7 and its Figma frames, 2026-10-02)

    /// The search field's grey: iOS's own search-field fill, #767680 at 12%.
    static let searchField   = Color(hex: 0x767680, alpha: 0.12)
    /// The field's magnifier and its "Search" prompt.
    static let searchFaint   = Color(hex: 0x8A8A8E)
    /// A day on the Event calendar that is past or has no Events of its own: the approved mock's grey (BP app backlog 91).
    static let calendarDayOff = Color(hex: 0xC7C7CC)
    /// The round clear button inside the field.
    static let searchClear   = Color(hex: 0xA3A3A8)
    /// An unselected filter pill's outline.
    static let searchChipEdge = Color(light: 0xDCDCD8, dark: 0x3A3A35)
    /// The Sports chip's warm-grey fade (school-search 04): this at the top of the screen, through the middle
    /// shade, to the dark ramp's `paper` (Jesse, 2026-11-11: "i prefer the darker fade", "use more of bps taste").
    static let sportsFadeTop = Color(hex: 0x292823)
    static let sportsFadeMid = Color(hex: 0x1A1A17)
    /// Search's photo tiles (BP app backlog 89): each photo fades from its foot into its own dark, read off the photo
    /// in the mock Jesse passed, by the photo's file name (`SearchTile`).
    static let searchTileFoot: [String: Color] = [
        "calendar-fair": Color(hex: 0x2E2415), "calendar-parade": Color(hex: 0x1F2A1C),
        "businesses-baskets": Color(hex: 0x1C2224), "businesses-middy": Color(hex: 0x3A0F1C),
        "businesses-badhabit": Color(hex: 0x33151A),
        "sports-goalie": Color(hex: 0x1C2440), "sports-dunk": Color(hex: 0x3A1A16), "sports-football": Color(hex: 0x171033),
        "schools-bus": Color(hex: 0x33280F), "schools-sju": Color(hex: 0x33180F), "schools-sjcs": Color(hex: 0x1C1C3A),
        "events-rocktoberfest": Color(hex: 0x241A4A), "events-stone": Color(hex: 0x33181C), "events-bingo": Color(hex: 0x2A1C2E),
    ]
    /// The warm brown of the floor under a logo: the backdrop darkens toward it at the
    /// bottom (5% to 10%), so the logo stands on something.
    static let searchFloor   = Color(hex: 0x46321E)
    /// The light a logo catches as the phone tilts (`LogoShine`): white, faded by the band.
    static let logoShine     = Color(hex: 0xFFFFFF)
    /// A place's name over its photo (`PlaceNameArt`): white on the dark fade, in either theme; and
    /// the fade and soft shadow under it.
    static let nameOnDark    = Color(hex: 0xFFFFFF)
    static let nameShadow    = Color(hex: 0x000000)
    /// Joetown's Town page (BP app backlog 102, `references/whats-happening/make_mock.py`): the photo's trees (the mean
    /// of its green pixels) darkened to 30% for the ground its photo fades into, lightened 55% for the words on it, and
    /// lifted 35% for Follow. One value each: the page is dark in both appearances. A new Town's photo takes its own.
    static let townPageTint   = Color(hex: 0x0F140C)
    static let townPageWords  = Color(hex: 0xA2AB9E)
    static let townPageFollow = Color(hex: 0x445E36)
    /// The map's ground, buildings and greens, Uber's (`BasemapPalette`; Jesse, 2026-10-23).
    /// One value each: the map is light cartography in both appearances.
    static let mapLand       = Color(hex: 0xECECF4)
    static let mapBuilding   = Color(hex: 0xE0E0E4)
    static let mapPark       = Color(hex: 0xACE0B8)
    /// The grab handle on Search's full map (BP app happening-now 10): Apple's sheet handle, 30% of its label grey.
    static let mapHandle     = Color(hex: 0x3C3C43, alpha: 0.3)
    /// The hue the logo wall's cast shadows take, and a grey logo's on a Town card.
    nonisolated static let searchStudioHue: Double = 34

    /// A colour from hue (degrees), saturation and lightness (0–100), as CSS writes it.
    /// Search's photo-shoot backdrops and cast shadows are computed from each logo's
    /// own hue, so they can't be listed here one by one; this is where they turn into
    /// colours.
    nonisolated static func hsl(_ h: Double, _ s: Double, _ l: Double) -> Color {
        let (r, g, b) = hslToRGB(h, s, l)
        return Color(.sRGB, red: r, green: g, blue: b, opacity: 1)
    }

    nonisolated static func hslToRGB(_ h: Double, _ s: Double, _ l: Double) -> (Double, Double, Double) {
        let s = s / 100, l = l / 100
        let a = s * min(l, 1 - l)
        func f(_ n: Double) -> Double {
            let k = (n + h / 30).truncatingRemainder(dividingBy: 12)
            return l - a * max(-1, min(k - 3, 9 - k, 1))
        }
        return (f(0), f(8), f(4))
    }
}
