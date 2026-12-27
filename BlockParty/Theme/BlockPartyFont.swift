//
//  BlockPartyFont.swift
//  Block Party — design tokens (typography)
//
//  Two bundled faces and Apple's. Font Dubai, the app's own, sets every title and heading
//  (`display`: Event, News and game card titles, the Event page's, page names, section titles;
//  Jesse, 2026-12-01: "switch over and retire the current font", BP app font-dubai 01). Inter
//  Tight SemiBold sets button words and the smaller headers (`displaySemi`; Jesse, 2026-11-02).
//  Everything else is SF Pro, Apple's face, through the sans, mono and apple helpers and `glyph`
//  for symbols. BP Event Heading and Inter Tight Bold left the app on 2026-12-01. BP Body,
//  Fraunces and Jost left the app on 2026-11-18 (Jesse: "cut bp body frauces and jost", BP app
//  backlog 35). Numbers keep tabular figures by pairing the mono helpers with
//  `.monospacedDigit()` at the call site.
//
//  EVERY helper here scales with Dynamic Type except `glyph`, which says, in its
//  own doc comment, why it must not. That is the whole point of this file, and
//  `TypographyScalingGuardTests` is what keeps it true: no other file in the app
//  may name a raw point size, because the two ways of naming one behave oppositely
//  and mixing them is what broke text scaling app-wide.
//
//      Font.system(size:)   FROZEN. Never grows, whatever the user has set.
//      Font.custom(_:size:) Scales, with NO ceiling and no relationship to the
//                           system face beside it.
//
//  Measured before this file was fixed: at AX5 a 22pt Jost title reached ~55pt
//  inside a 208pt column and truncated mid-word, while the 13pt SF body beside it
//  did not move at all. Both faces now scale against a shared text style, so they
//  move together.
//

import SwiftUI
import CoreText

/// Verified PostScript names of the bundled faces.
enum Face {
    /// Inter Tight SemiBold (OFL, `InterTight-OFL.txt`), cut from the Google Fonts variable font
    /// with fontTools' instancer: button words and the smaller headers.
    static let displaySemi    = "InterTight-SemiBold"

    /// Font Dubai Black, the app's own (`scripts/font-dubai/`): every title and heading.
    static let title          = "FontDubai-Black"

    /// Rethink Sans SemiBold (OFL, `RethinkSans-OFL.txt`), the free face nearest Nextdoor's: the five words on
    /// Search's photo tiles and nothing else (Jesse, 2026-12-20, BP app backlog 89).
    static let tileWord       = "RethinkSans-SemiBold"

    /// Figtree (OFL, `Figtree-OFL.txt`), the free lookalike of Nextdoor's Saans: New post's name and town line,
    /// and New event's title and name (Jesse, 2026-12-20, BP app backlog 93).
    static let composer       = "Figtree-SemiBold"
    static let composerLine   = "Figtree-Regular"

    /// Google Sans (OFL, `GoogleSans-OFL.txt`), the free face Luma's share card matches: the share card's words and
    /// nothing else (Jesse, 2026-12-26: "copy lumas and their font", BP app framed-card 09). Cut from the Google Fonts
    /// variable font with fontTools' instancer, Latin letters only.
    static let shareTitle     = "GoogleSans-SemiBold"
    static let shareLine      = "GoogleSans-Medium"
}

/// Register every bundled .ttf so its PostScript name resolves. Idempotent.
func registerBlockPartyFonts() {
    guard let urls = Bundle.main.urls(forResourcesWithExtension: "ttf", subdirectory: nil) else { return }
    for url in urls {
        CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
    }
}

extension Font {

    // MARK: - The ladder

    /// The system text style nearest a given point size — the scaling reference
    /// every helper below is measured against.
    ///
    /// The steps are Apple's own at the default content size (caption2 11, caption
    /// 12, footnote 13, subheadline 15, callout 16, body 17, title3 20, title2 22,
    /// title 28, largeTitle 34). Ties round UP, because this file exists to serve
    /// the user who asked for larger text and the cost of a point too big is lower
    /// than the cost of a point too small.
    ///
    /// Display faces keep their exact size and use this only as the rate at which
    /// they grow. The body helpers land on the step instead — `sans(14)` renders
    /// at 15 — because SF Pro can only name a style.
    ///
    /// ponytail: the app currently spends 22 distinct sizes across these 10 steps,
    /// so the argument is closer to a hint than a measurement. Collapsing the call
    /// sites onto five named roles is the real cleanup and it
    /// needs a design eye on screenshots, not a rule in a token file.
    static func nearestTextStyle(to size: CGFloat) -> TextStyle {
        switch size {
        case ..<11.5:   .caption2     // 11
        case ..<12.5:   .caption      // 12
        case ..<13.5:   .footnote     // 13
        case ..<15.5:   .subheadline  // 15
        case ..<16.5:   .callout      // 16
        case ..<18.5:   .body         // 17
        case ..<21.0:   .title3       // 20
        case ..<24.0:   .title2       // 22
        case ..<31.0:   .title        // 28
        default:        .largeTitle   // 34
        }
    }

    // MARK: - Titles and headings — Font Dubai; button words — Inter Tight

    /// Font Dubai at an exact size, scaling against the nearest text style: every title and
    /// heading, Event, News and game card titles included. One weight, Black. Its line is
    /// 1.19 em (ascent 0.95, descent 0.24), so a call site that sets `lineSpacing` from a target
    /// line height takes that as the font's own.
    ///
    /// The size survives verbatim here — a custom face can do what the system face
    /// cannot — so pass `relativeTo:` only when a heading should grow at a rate its
    /// own size does not imply.
    static func display(_ size: CGFloat, relativeTo style: TextStyle? = nil) -> Font {
        .custom(Face.title, size: size, relativeTo: style ?? nearestTextStyle(to: size))
    }

    /// Font Dubai's own line, in em (ascent 950, descent 240: scripts/font-dubai/draw.py).
    static let titleNaturalLine: CGFloat = 1.19

    /// A Font Dubai title's lines `em` of its size apart, scaling with Dynamic Type (`.multiple` is of
    /// the point size, as measured by TypographyScalingGuardTests). `lineSpacing` can't close them up:
    /// SwiftUI drops a negative one.
    static func titleLine(_ em: CGFloat) -> AttributedString.LineHeight {
        .multiple(factor: em)
    }

    /// Card titles: 1.08 em (Jesse, 2026-12-01, BP app font-dubai 01).
    static var cardTitleLine: AttributedString.LineHeight { titleLine(1.08) }

    /// Inter Tight SemiBold at an exact size, scaling against the nearest text style: button
    /// words and the smaller headers.
    static func displaySemi(_ size: CGFloat, relativeTo style: TextStyle? = nil) -> Font {
        .custom(Face.displaySemi, size: size, relativeTo: style ?? nearestTextStyle(to: size))
    }

    /// Rethink Sans SemiBold at an exact size, scaling against the nearest text style: a Search tile's word.
    static func tileWord(_ size: CGFloat) -> Font {
        .custom(Face.tileWord, size: size, relativeTo: nearestTextStyle(to: size))
    }

    /// Figtree at an exact size, scaling against the nearest text style: New post's and New event's Nextdoor words,
    /// SemiBold, or Regular for the town under your name.
    static func composer(_ size: CGFloat, regular: Bool = false) -> Font {
        .custom(regular ? Face.composerLine : Face.composer, size: size, relativeTo: nearestTextStyle(to: size))
    }

    /// Google Sans at an exact size, scaling against the nearest text style: the share card's title and day, SemiBold,
    /// and its line, Medium.
    static func shareTitle(_ size: CGFloat) -> Font {
        .custom(Face.shareTitle, size: size, relativeTo: nearestTextStyle(to: size))
    }
    static func shareLine(_ size: CGFloat) -> Font {
        .custom(Face.shareLine, size: size, relativeTo: nearestTextStyle(to: size))
    }

    // MARK: - UI / body — SF Pro

    /// SF Pro at the nearest text style, scaling with it: body, labels and data (BP Body until
    /// 2026-11-18, at the same sizes and weights). `sansLight` stays Regular, as it always drew.
    static func sansLight(_ size: CGFloat) -> Font { apple(size) }
    static func sans(_ size: CGFloat) -> Font { apple(size) }
    static func sansMedium(_ size: CGFloat) -> Font { apple(size, weight: .medium) }
    static func sansSemibold(_ size: CGFloat) -> Font { apple(size, weight: .semibold) }
    static func sansBold(_ size: CGFloat) -> Font { apple(size, weight: .bold) }

    /// SF Pro at the nearest text style, scaling with it: Profile's text under the name (Jesse,
    /// 2026-10-25: "use same font as group page", the Group page's SF Pro before BP Body; BP app
    /// taste/you.md). The pills' words moved to Inter Tight (2026-11-02).
    /// Onboarding uses it for every word on a step of Apple's ladder (Luma's look, BP app onboarding 34);
    /// a size between steps takes `appleFont` below.
    static func apple(_ size: CGFloat, weight: Weight = .regular) -> Font {
        .system(nearestTextStyle(to: size), weight: weight)
    }

    // Data — paired with `.monospacedDigit()` at the call site for tabular figures
    // (was Geist Mono). Same metrics as the sans helpers by design; the separate
    // name records the intent at the call site.
    static func mono(_ size: CGFloat) -> Font { sans(size) }
    static func monoMedium(_ size: CGFloat) -> Font { sansMedium(size) }

    // MARK: - The one that must not scale

    /// A glyph drawn at a fixed size because it is ARTWORK, not text.
    ///
    /// Reach for this only when growing the thing would break what it is drawn
    /// inside — a symbol centred in a fixed-diameter map marker, a decorative burst
    /// over a photo, a placeholder inside a circular avatar. It is deliberately the
    /// ugly-sounding name in this file: text that reaches for it is a bug.
    ///
    /// Anything using this owes the reader an alternative — `accessibilityHidden`
    /// if it is decorative, a label if it carries meaning, and on map chrome an
    /// `.accessibilityShowsLargeContentViewer()` so a long press still enlarges it.
    /// `design`: Apple's rounded, for the initials in your Profile's round button (BP app you-tab 17).
    static func glyph(_ size: CGFloat, weight: Weight = .regular, design: Design = .default) -> Font {
        .system(size: size, weight: weight, design: design)
    }
}

extension View {
    /// Apple's font at an exact size between the ladder's steps (onboarding's 24 pt question),
    /// growing with Dynamic Type at its nearest text style's rate, as the
    /// display faces do. A modifier, not a `Font`: SwiftUI has no scaling system font at a set size,
    /// so the size is a `@ScaledMetric` that follows the text size live.
    func appleFont(_ size: CGFloat, weight: Font.Weight = .regular) -> some View {
        modifier(AppleExactFont(size: size, weight: weight))
    }
}

private struct AppleExactFont: ViewModifier {
    @ScaledMetric private var size: CGFloat
    let weight: Font.Weight

    init(size: CGFloat, weight: Font.Weight) {
        _size = ScaledMetric(wrappedValue: size, relativeTo: Font.nearestTextStyle(to: size))
        self.weight = weight
    }

    func body(content: Content) -> some View {
        content.font(.system(size: size, weight: weight))
    }
}
