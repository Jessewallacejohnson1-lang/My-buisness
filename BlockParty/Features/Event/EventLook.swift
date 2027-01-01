//
//  EventLook.swift
//  Block Party — the Event page's look, Apple Invites' top (BP app docs/plans/inside-cards, ticket 17; Jesse,
//  2026-11-06: "copy apples invites top", "copy all of it", "copy there discription font and color"): the
//  picture melts into its own colour, near-black at the foot, under a big centred title, with the facts in
//  a light tint of that colour and two big round-ended buttons. Measured off Apple Invites' birthday screen
//  (`references/inside-cards/mobbin/page-apple-invites-birthday.jpg`, 393 pt) and the mock Jesse approved
//  (`references/inside-cards/pieces/`, 402 pt); SPEC.md has every number.
//
//  A game's page keeps its own look (ticket 21) and a business page stays white: nothing here draws on them.
//

import SwiftUI
import MapboxMaps
import CoreImage

/// The page's sizes, on a 402 pt phone; the picture's scale with the width.
enum EventLook {
    /// The mock's phone, which the picture's sizes scale from.
    static let mockWidth: CGFloat = 402
    /// A photo: edge to edge from the screen's top, this tall.
    static let photoHeight: CGFloat = 410
    /// The sharp photo is whole to 96 pt above its foot and gone 6 pt above it.
    nonisolated static let sharpFrom: CGFloat = 96
    nonisolated static let sharpTo: CGFloat = 6
    /// The blurred copy, mirrored past the foot, carries the photo into the page's colour: whole to 50 pt
    /// above the foot, gone 112 pt below it (46 for a pale picture, so the white buttons stay readable).
    nonisolated static let meltFrom: CGFloat = 50
    static let meltTo: CGFloat = 112
    static let meltToPale: CGFloat = 46
    nonisolated static let blur: CGFloat = 26
    nonisolated static let saturation: Double = 1.25
    /// A picture whose mean brightness is over this is pale.
    static let pale: Double = 0.6
    /// An Event's picture is a rounded card on the page's colour, as Luma's (BP app card-opens-luma 01): 20 pt in from
    /// each side, 14 pt corners, its top 58 pt under the safe area (24 under the back button's foot, 120 on a 62 pt
    /// safe area), the title's caps 28.5 pt under it as the mock's (a 20 pt gap to a 32 on 39 title), and a soft
    /// shadow (the mock's black 35%, 30 pt blur, 8 down).
    static let cardSide: CGFloat = 20
    static let cardCorner: CGFloat = 14
    static let cardTop: CGFloat = 58
    static let cardBottom: CGFloat = 21.5
    static let cardShadow: CGFloat = 15
    static let cardShadowY: CGFloat = 8
    static let cardShadowOpacity = 0.35
    /// No picture is cut (Jesse, 2027-01-01, BP app event-photos 43): full width up to this tall (width over height),
    /// narrower and centred past it.
    static let cardTallest: CGFloat = 0.8

    /// The card's size on a page `width` wide, for a picture `aspect` (width over height).
    static func card(aspect: CGFloat, width: CGFloat) -> CGSize {
        let full = max(width - 2 * cardSide, 0)
        guard aspect > 0 else { return CGSize(width: full, height: full) }
        let height = min(full / aspect, full / cardTallest)
        return CGSize(width: height * aspect, height: height)
    }
    /// The heart: 16 in, its top 50 above a photo's foot so its bottom sits 12 above it, the 12 it keeps from a
    /// flyer's corner (Jesse, 2026-11-15: "move the heart more down").
    static let heartInset: CGFloat = 16
    static let heartAboveFoot: CGFloat = 50
    static let heartFlyerInset: CGFloat = 12
    /// The words: 16 pt from the sides, the title 34 on 41, the lines 17 on 24.5 starting 10 under it.
    static let side: CGFloat = 16
    static let title: CGFloat = 34
    static let titleLine: CGFloat = 41
    static let linesTop: CGFloat = 10
    static let line: CGFloat = 17
    static let lineHeight: CGFloat = 24.5
    /// A one-line SF Pro 17 `Text`'s frame (20.33 pt on the simulator, measured: tighter than the body style's
    /// 22 pt line), which the 24.5 pt lines space from.
    static let lineNatural: CGFloat = 20.33
    /// The title's line starts this far under the picture's foot, so its caps sit where BP Event Heading's did
    /// (measured on the simulator, 2026-12-02: Font Dubai at 34 on a 41 pt line).
    static let titleTop: CGFloat = -4.5
    /// A photo's credit chip, level with the heart: its bottom 22 pt above the foot, so its top sits about 40 up.
    static let creditAboveFoot: CGFloat = 22
    /// A flyer's credit sits under it at the right, 12 pt, in a 29 pt line.
    static let creditLine: CGFloat = 29
    static let credit: CGFloat = 12
    /// The two big buttons: 73 pt with full round ends, 14 apart, 20 under the lines, a 22 pt glyph over the word.
    static let button: CGFloat = 73
    static let buttonGap: CGFloat = 14
    static let buttonsTop: CGFloat = 20
    static let buttonGlyph: CGFloat = 22
    static let buttonWord: CGFloat = 16
    static let buttonGlyphGap: CGFloat = 4
    /// The small map under Map (inside-cards 19), off the mock's CSS: 150 pt tall, 14 under the buttons, 20 pt corners,
    /// a white hairline at 14% inside; the Event's map card (`MapPhotoCard`) at its middle; a 30 pt white
    /// expand button 10 pt in from the top right with a 15 pt glyph. Opening, the page scrolls so it ends 12 pt
    /// above the bar. It grows and shrinks on a spring with no bounce, the mock's 0.36 s.
    static let smallMap: CGFloat = 150
    static let smallMapTop: CGFloat = 14
    static let smallMapCorner: CGFloat = 20
    /// With no picture, Apple Maps' balloon pin (inside-cards 41, the mock's pin A): 32 by 42 pt, its point 1 pt above
    /// its foot on the Event's spot, a 1.5 pt white edge and a 9 pt white dot. It drops 14 pt from 90% as the still
    /// shows, over 0.4 s with a small bounce (the mock's `cubic-bezier(.3,1.35,.5,1)`).
    static let mapPinWidth: CGFloat = 32
    static let mapPinHeight: CGFloat = 42
    static let mapPinEdge: CGFloat = 1.5
    static let mapPinDot: CGFloat = 9
    static let mapPinDrop: CGFloat = 14
    static let mapPinDropSeconds: Double = 0.4
    static let smallMapGrow: CGFloat = 30
    static let smallMapGrowInset: CGFloat = 10
    static let smallMapGrowGlyph: CGFloat = 15
    static let smallMapClear: CGFloat = 12
    /// Mapbox's ⓘ credit on the still (their terms ask for one on every map; Jesse 2026-11-08): an 11 pt glyph in a
    /// 28 pt tap square at the bottom right corner.
    static let smallMapCreditGlyph: CGFloat = 11
    static let smallMapCredit: CGFloat = 28
    static let smallMapSpring: Animation = .spring(duration: 0.36, bounce: 0)
    /// Follow: a row 18 under the buttons, 12 pt tall at each end, the host's logo in a 40 pt white circle,
    /// Instagram's 70 x 32 Follow with 8 pt corners.
    static let hostTop: CGFloat = 18
    static let hostPad: CGFloat = 12
    static let hostGap: CGFloat = 12
    static let hostLogo: CGFloat = 40
    static let hostName: CGFloat = 16
    static let hostKind: CGFloat = 15
    static let followWidth: CGFloat = 70
    static let followCorner: CGFloat = 8
    /// The Schedule (happening-now 06), off mock A's CSS: 26 under the buttons, its heading as About's, 6 to the rows;
    /// rows 48 tall, the time in a 96 pt column (the mock's 78 wrapped "Tue 3:50 PM"), 12 to the name; a part ended today
    /// at 40%. Its words' sizes are at the call (SF Pro, `Font.sans`): 15, 16, "See all" 15.
    static let scheduleTop: CGFloat = 26
    static let scheduleHeadingGap: CGFloat = 6
    static let scheduleRow: CGFloat = 48
    static let scheduleTime: CGFloat = 96
    static let scheduleGap: CGFloat = 12
    static let schedulePast: Double = 0.4
    /// The day row (BP app event-schedule 02): seven columns to the screen's width whatever the days, as Apple
    /// Store's Upcoming lays its week; more than seven scroll sideways.
    static let scheduleWeek = 7
    /// The day's number disc, the gap between its three lines, today's dot and the weekday letter's dim.
    static let scheduleDisc: CGFloat = 38
    static let scheduleDayGap: CGFloat = 4
    static let scheduleDot: CGFloat = 4
    static let scheduleDim: Double = 0.55
    /// Under the day row, and above and below each of the day's parts.
    static let scheduleDaysGap: CGFloat = 6
    static let scheduleDayRowPad: CGFloat = 10
    /// The day's list never shorter than this, so tapping a lighter day doesn't pull the page up (mock B).
    static let scheduleDayFloor: CGFloat = 128
    /// About: 18 under the row, Font Dubai 20, 8 to its words at 17 on 22.
    static let aboutTop: CGFloat = 18
    static let aboutHeading: CGFloat = 20
    static let aboutGap: CGFloat = 8
    static let aboutWords: CGFloat = 17
    /// The Attend bar (inside-cards 18), off the approved mock's CSS: faces 14 pt in (words alone 24, today's), 8 pt
    /// from the words; the words Inter Tight SemiBold 15 over SF Pro 13; a 46 pt see-through send with a 20 pt glyph,
    /// 6 pt from Attend, folding 60 pt right into Invite as it shrinks to 40% and fades.
    static let barFacesInset: CGFloat = 14
    static let barFacesGap: CGFloat = 8
    static let barWords: CGFloat = 15
    static let barTime: CGFloat = 13
    static let send: CGFloat = 46
    static let sendGlyph: CGFloat = 20
    static let sendGap: CGFloat = 6
    static let sendFold: CGFloat = 60
    /// The bar beside Back once the page is scrolled past the Event's name (inside-cards 46, mock B): the name 10 pt
    /// from Back (the mock's 63 pt was beside the old 34 pt Back), 16 pt over the day and time at 13, Attend the Town
    /// card's 38 pt pill 20 from the side.
    static let barTopLeading: CGFloat = PageMetric.backLead + PageMetric.tapMin + 10
    static let barTopTrailing: CGFloat = 20
    static let barTopName: CGFloat = 16
    static let barTopRise: CGFloat = 8
    static let barTopSwap = 0.2
    static let barTopWait = 0.18
    /// What goes at the switch: a quick fade, each way.
    static var barTopOut: AnyTransition { .opacity.animation(.easeOut(duration: barTopSwap)) }
    /// What comes in beside Back once the bar is up: after a moment, rising; with Reduce Motion a fade alone.
    static func barTopIn(reduceMotion: Bool) -> AnyTransition {
        .asymmetric(insertion: .opacity.combined(with: .offset(y: reduceMotion ? 0 : barTopRise))
                        .animation(barGlide.delay(reduceMotion ? 0 : barTopWait)),
                    removal: barTopOut)
    }
    /// The foot of that bar below Back's middle, half the mock's 46 pt bar; how far back up the page the bar turns
    /// round; its own deeper fade.
    nonisolated static let barTopHalf: CGFloat = 23
    nonisolated static let barTopSlack: CGFloat = 24
    static let barTopFade: CGFloat = 140
    static let barTopFadeSolid: CGFloat = 0.78
    /// The glide between the two (the mock's curve: 92% there at a third of a second).
    static let barGlide: Animation = .smooth(duration: 0.5)
    /// Once the page scrolls, the top colour fades in under the clock: whole to 45% of 118 pt, gone at its end.
    static let topFade: CGFloat = 118
    static let topFadeSolid: CGFloat = 0.45
    /// No photo (inside-cards 39; Jesse, 2026-12-10 and 11, four rounds of the mock, `references/event-page-apple-music`):
    /// Apple Music's concert page at the top, measured at 393 pt, then Luma's Location and Host. Positions are the mock's
    /// and Apple's, turned from their line boxes into SwiftUI's frames (an SF Pro `Text` frame is 1.196 times its size,
    /// 20.33 at 17, `lineNatural`). 20 pt from the sides. The host's picture in a 192 pt white circle 113 pt from the
    /// screen's top, with a soft shadow; a logo in it at the Place page's size, in the middle (Jesse, 2026-12-26: too small and too
    /// high at 92 pt lifted 12), and one that isn't round rises up to 12, then shrinks, to clear the date tile (`LogoFit.seat`).
    static let musicSide: CGFloat = 20
    static let musicTop: CGFloat = 113
    static let musicFace: CGFloat = 192
    static let musicLogoRise: CGFloat = 12
    /// Apple's date tile, measured: 63 pt with 10 pt continuous corners, its corner 3.6 and 3.7 past the circle's box;
    /// "Dec" SF Pro Semibold 13 in Apple's red, its frame 4.4 from the top (cap top 7.6), over the day Medium 40, its
    /// frame 14.9 from the top (digits 24.6 down).
    /// Glossy (round 4, "make the calender card glossy and detailed like apples"): a sheen over its top half, a hairline of
    /// light round it and a deeper shadow.
    static let musicTile: CGFloat = 63
    static let musicTileCorner: CGFloat = 10
    static let musicTileOver: CGFloat = 3.6
    static let musicTileBelow: CGFloat = 3.7
    /// The tile's top left corner from the circle's middle, each way.
    static let musicTileCornerIn: CGFloat = musicFace / 2 + musicTileOver - musicTile
    static let musicMonth: CGFloat = 13
    static let musicMonthTop: CGFloat = 4.4
    static let musicDay: CGFloat = 40
    static let musicDayTop: CGFloat = 14.9
    /// "Bruno Mars": SF Pro Bold 34, centred, its frame 23.9 under the circle (cap top 337.3).
    static let musicTitle: CGFloat = 34
    static let musicTitleTop: CGFloat = 23.9
    /// Get Tickets and Set List: 47.3 pt pills 20.4 under the title, 16 apart, black at 21% with a white edge at 14%; the
    /// word SF Pro Semibold 17, its glyph 8 before it, about 15 pt tall.
    static let musicActsTop: CGFloat = 20.4
    static let musicButton: CGFloat = 47.33
    static let musicButtonGap: CGFloat = 16
    static let musicButtonFill: Double = 0.21
    static let musicButtonEdge: Double = 0.14
    static let musicButtonWord: CGFloat = 17
    static let musicButtonGlyph: CGFloat = 15
    static let musicButtonGlyphGap: CGFloat = 8
    /// The heart's own pill at the row's end (Jesse, 2026-12-11), short as Instagram's icon button beside Follow and
    /// Message (picked: 64 wide, its heart 20 as on Town's glass).
    static let musicHeart: CGFloat = 64
    static let musicHeartGlyph: CGFloat = 20
    /// The card 20.7 under the buttons: 23.5 pt continuous corners, black at 19% with a white rim at 16%, 80.85 pt rows
    /// split by a hairline 20 in; Semibold 16 over Regular 15 in white at 72%, 20.7 and 40.6 down a row, 20 in; the
    /// round button 32 pt, white at 14%, 20 from the right.
    static let musicCardTop: CGFloat = 20.7
    static let musicCardCorner: CGFloat = 23.5
    static let musicCardFill: Double = 0.19
    static let musicCardRim: Double = 0.16
    static let musicRow: CGFloat = 80.85
    static let musicRowInset: CGFloat = 20
    static let musicRowTop: CGFloat = 20.7
    static let musicRowLine: CGFloat = 16
    static let musicRowSecond: CGFloat = 15
    static let musicRowLineGap: CGFloat = 0.7
    static let musicRowGrey: Double = 0.72
    static let musicRound: CGFloat = 32
    static let musicRoundFill: Double = 0.14
    /// The calendar glyph 16 wide and 14 tall, the mock's.
    static let musicRoundGlyph: CGFloat = 14
    /// The ground: the host's colour at Apple Music's darkness, its #484848 at the screen's top (28.2% light) lightening
    /// to #616161 600 pt down (38%) and the same under that, the hue kept and its saturation held to the mock's 33% and
    /// 28%. Fixed while the page scrolls over it.
    static let musicGroundDepth: CGFloat = 600
    /// With no picture to read, the host's own of two colours (Spotify's tops, measured on the page before), the same
    /// one each time.
    static let fades: [UInt32] = [0x618DBE, 0xAD776D]
    /// Luma's sections (`luma-event-location.jpg`, measured): the head Semibold 17 in white at 60%, 29.2 under what's
    /// above it and a hairline (white at 16%) 8.8 under its frame; the place Bold 20 11.5 under the line over the address
    /// Semibold 16 in the head's grey; the map 160 pt (in Location's card since inside-cards 38); the next head 23.9 under
    /// the map. The host: a 36 pt picture 17.8 under the line, the name Bold 19 starting 4 above it, 12.7 to its right,
    /// over the kind Semibold 16; Follow 70 x 32, 2 under the picture's top. About's words 14.9 under its line.
    static let lumaHead: CGFloat = 17
    static let lumaGrey: Double = 0.6
    static let lumaHeadTop: CGFloat = 29.2
    static let lumaHeadLine: CGFloat = 8.8
    static let lumaLine: Double = 0.16
    static let lumaPlace: CGFloat = 20
    static let lumaPlaceTop: CGFloat = 11.5
    static let lumaAddress: CGFloat = 16
    static let lumaAddressGap: CGFloat = 1
    static let lumaMap: CGFloat = 160
    static let lumaMapFoot: CGFloat = 23.9
    /// The place and its map are one card (Jesse, 2026-12-14: "make the top of it connect like this photo", Apple
    /// Invites' Directions, `references/event-weather/`): the date card's fill, rim and corners, the place's letters 31
    /// under the card's top and the map 20.7 under the address's baseline, as Apple Invites measures, 20 in from the
    /// sides as the date card's rows; the map flush to the card's sides and foot.
    static let lumaCardTop: CGFloat = 27.5
    static let lumaCardMap: CGFloat = 16.7
    /// Apple's Weather mark on the map's bottom left, where Luma's map has Apple's "Maps Legal": 47 wide as Apple
    /// Invites' mark (Apple's image is 5.45 to 1 with no margin, so 8.6 tall), 10.5 in and 9 up, "Legal" 10 pt 9 to
    /// its right, in one 44 pt tall button.
    static let weatherMark: CGFloat = 8.6
    static let weatherMarkInset: CGFloat = 10.5
    static let weatherMarkFoot: CGFloat = 9
    static let weatherLegal: CGFloat = 10
    static let weatherLegalGap: CGFloat = 9
    static let lumaHostTop: CGFloat = 17.8
    static let lumaHostFace: CGFloat = 36
    static let lumaHostGap: CGFloat = 12.7
    static let lumaHostName: CGFloat = 19
    static let lumaHostNameAbove: CGFloat = 4
    static let lumaHostKind: CGFloat = 16
    static let lumaHostKindGap: CGFloat = 1.4
    static let lumaFollowTop: CGFloat = 2
    /// Luma's hosts sit 56.7 apart, top to top.
    static let lumaHostRowGap: CGFloat = 17.4
    static let lumaFollowCorner: CGFloat = 16
    static let lumaWordsTop: CGFloat = 14.9
    /// The mock's Schedule: each part's name (17 pt semibold) over its day and time (16 pt semibold, grey), the first
    /// 16.9 under the head's line, the rest 15.3 under the row above.
    static let lumaPartName: CGFloat = 17
    static let lumaPartTime: CGFloat = 16
    static let lumaPartGap: CGFloat = 1.3
    static let lumaPartTop: CGFloat = 15.3
    static let lumaPartFirst: CGFloat = 1.6
    /// White on the page: a button's fill at 10% with a 16% line, dimmed words at 66%, a hairline at 14%.
    static let fill: Double = 0.10
    static let fillLine: Double = 0.16
    /// Map while its small map is open: white at 20% (the mock's).
    static let fillLit: Double = 0.20
    static let dim: Double = 0.66
    static let hairline: Double = 0.14
    static let glassFill: Double = 0.22
    static let glassLine: Double = 0.18

    // MARK: The page's colour (EventPageTests)

    /// Grey: a picture with no colourful hue, and a called-off one, whose photo is black and white.
    static let grey: UInt32 = 0x808080
    /// The picture is read at this many pixels a side.
    static let sample = 72

    /// The page's colours, from the picture's own: the top at 30% lightness, darkened until white reads on
    /// it at 5 to 1 or better (Apple's own measures 2.7; Jesse agreed to darker); 21% at 62% of the way down,
    /// 11% at 82%, `Hue.gameNight` at the foot. `tint` is the lines' colour, the hue at 92% lightness (Apple's
    /// #D6FDFF on #63818B). A grey stays grey throughout.
    struct Wash: Equatable {
        let top: UInt32
        let mid: UInt32
        let low: UInt32
        let tint: UInt32

        /// Where each colour sits down the screen.
        static let topEnds = 0.45
        static let midAt = 0.62
        static let lowAt = 0.82

        var stops: [Gradient.Stop] {
            [.init(color: Color(hex: top), location: 0), .init(color: Color(hex: top), location: Self.topEnds),
             .init(color: Color(hex: mid), location: Self.midAt), .init(color: Color(hex: low), location: Self.lowAt),
             .init(color: Hue.gameNight, location: 1)]
        }
    }

    /// Two colours mixed, `t` of the way from `a` to `b`: the page's colour while the hero swipes from the
    /// Event's own photo to its flyer (town-feed 59).
    static func blend(_ a: UInt32, _ b: UInt32, _ t: CGFloat) -> UInt32 {
        let t = min(max(t, 0), 1)
        return [16, 8, 0].reduce(UInt32(0)) { mixed, shift in
            let x = CGFloat((a >> shift) & 0xFF), y = CGFloat((b >> shift) & 0xFF)
            return mixed | (UInt32((x + (y - x) * t).rounded()) << shift)
        }
    }

    /// The no-photo page's ground (`musicGroundDepth`): its top and the colour 600 pt down.
    struct MusicGround: Equatable {
        let top: UInt32
        let low: UInt32
    }

    /// A picture's colour at Apple Music's darkness: a grey gives Apple's own #484848 over #616161.
    static func musicGround(_ rgb: UInt32) -> MusicGround {
        MusicGround(top: GameMatchup.tone(rgb, lightness: 0.282, saturationFloor: 0, saturationCap: 0.33),
                    low: GameMatchup.tone(rgb, lightness: 0.38, saturationFloor: 0, saturationCap: 0.28))
    }

    /// The host's own of the two colours, by its name, so all its Events have the same one.
    static func fade(for host: String) -> UInt32 {
        fades[host.unicodeScalars.reduce(0) { $0 &+ Int($1.value) } % fades.count]
    }

    static func wash(_ rgb: UInt32) -> Wash {
        var lightness = 0.30
        while lightness > 0.12, contrastWithWhite(tone(rgb, lightness)) < 5 { lightness -= 0.01 }
        return Wash(top: tone(rgb, lightness), mid: tone(rgb, min(lightness, 0.21)), low: tone(rgb, 0.11),
                    tint: GameMatchup.tone(rgb, lightness: 0.92, saturationFloor: 1))
    }

    /// The colour at that lightness, its hue kept and its saturation held between 60% and 82%, as a game's
    /// page deepens its teams' colours.
    private static func tone(_ rgb: UInt32, _ lightness: Double) -> UInt32 {
        GameMatchup.tone(rgb, lightness: lightness, saturationCap: 0.82)
    }

    /// WCAG's contrast of white on the colour.
    static func contrastWithWhite(_ rgb: UInt32) -> Double {
        1.05 / (luminance(rgb) + 0.05)
    }

    nonisolated static func luminance(_ rgb: UInt32) -> Double {
        func channel(_ c: UInt32) -> Double {
            let v = Double(c & 0xFF) / 255
            return v <= 0.03928 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * channel(rgb >> 16) + 0.7152 * channel(rgb >> 8) + 0.0722 * channel(rgb)
    }

    /// The picture's own colour: the most common colourful hue, by count times saturation squared, ignoring
    /// saturation under 25% and lightness outside 12% to 85%, and see-through pixels (a logo's edge). Grey
    /// for none. `pixels` are RGBA bytes, as `pixels(of:)` reads them.
    static func dominant(pixels: [UInt8]) -> UInt32 {
        var bins: [Int: (weight: Double, r: Double, g: Double, b: Double)] = [:]
        var i = 0
        while i + 3 < pixels.count {
            defer { i += 4 }
            guard pixels[i + 3] >= 128 else { continue }
            let r = Double(pixels[i]), g = Double(pixels[i + 1]), b = Double(pixels[i + 2])
            let (hue, lightness, saturation) = hls(r / 255, g / 255, b / 255)
            guard saturation >= 0.25, (0.12...0.85).contains(lightness) else { continue }
            let k = saturation * saturation
            let key = min(Int(hue * 24), 23)
            let bin = bins[key, default: (0, 0, 0, 0)]
            bins[key] = (bin.weight + k, bin.r + r * k, bin.g + g * k, bin.b + b * k)
        }
        guard let best = bins.values.max(by: { $0.weight < $1.weight }) else { return grey }
        func channel(_ v: Double) -> UInt32 { UInt32(max(0, min(255, (v / best.weight).rounded()))) }
        return channel(best.r) << 16 | channel(best.g) << 8 | channel(best.b)
    }

    /// Mean brightness, 0 to 1, of the pixels that show: over `pale` the picture is pale.
    static func brightness(pixels: [UInt8]) -> Double {
        var sum = 0.0, count = 0.0
        var i = 0
        while i + 3 < pixels.count {
            defer { i += 4 }
            guard pixels[i + 3] >= 128 else { continue }
            sum += 0.299 * Double(pixels[i]) + 0.587 * Double(pixels[i + 1]) + 0.114 * Double(pixels[i + 2])
            count += 1
        }
        return count > 0 ? sum / count / 255 : 0
    }

    /// The picture at `sample` pixels a side, as RGBA bytes.
    static func pixels(of image: CGImage) -> [UInt8] {
        let n = sample
        var data = [UInt8](repeating: 0, count: n * n * 4)
        data.withUnsafeMutableBytes { buffer in
            guard let context = CGContext(data: buffer.baseAddress, width: n, height: n, bitsPerComponent: 8,
                                          bytesPerRow: n * 4, space: CGColorSpaceCreateDeviceRGB(),
                                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return }
            context.interpolationQuality = .low
            context.draw(image, in: CGRect(x: 0, y: 0, width: n, height: n))
        }
        return data
    }

    /// Hue (0 to 1), lightness and saturation, as Python's colorsys gives them (the mock's rule).
    nonisolated static func hls(_ r: Double, _ g: Double, _ b: Double) -> (Double, Double, Double) {
        let high = max(r, g, b), low = min(r, g, b), l = (high + low) / 2, d = high - low
        guard d > 0 else { return (0, l, 0) }
        let s = l > 0.5 ? d / (2 - high - low) : d / (high + low)
        let h = high == r ? (g - b) / d + (g < b ? 6 : 0) : high == g ? (b - r) / d + 2 : (r - g) / d + 4
        return (h / 6, l, s)
    }
}

// MARK: - Pictures

/// A photo melting into the page: sharp from the screen's top, gone just above its foot, while a blurred
/// copy of it, mirrored past the foot, carries it down into the page's colour. The one bitmap is drawn
/// three times, so it costs one download and one decode (`FeedCardImageLoader`).
struct EventMeltHero: View {
    let url: URL
    let width: CGFloat
    let height: CGFloat
    /// A pale picture's melt ends sooner, so the white buttons under it stay readable.
    let pale: Bool
    /// Called off: black and white, as on its card (Jesse, 2026-10-17).
    let cancelled: Bool
    /// The bitmap is on screen: the melt draws it too. Before, it waits, so the one decode isn't three.
    let ready: Bool
    let onReady: () -> Void
    let onFailure: () -> Void
    @Environment(\.displayScale) private var displayScale
    /// The photo and its melt drawn once into one picture (`EventMeltBitmap`), for what they were drawn at. Live,
    /// the blur and the fade left a line across the photo's foot that jumped on a 16 px grid as the page moved
    /// (Jesse, 2026-11-15: "the line between card and discription spasses out when page is move"); one plain
    /// picture has no such line.
    @State private var baked: (key: BakeKey, image: CGImage)?

    private struct BakeKey: Equatable {
        let url: URL, width: CGFloat, height: CGFloat, reach: CGFloat, scale: CGFloat
    }

    private var reach: CGFloat { pale ? EventLook.meltToPale : EventLook.meltTo }
    private var key: BakeKey { BakeKey(url: url, width: width, height: height, reach: reach, scale: displayScale) }

    var body: some View {
        let image = baked.flatMap { $0.key == key ? $0.image : nil }
        Color.clear
            .frame(height: height)
            .overlay(alignment: .top) {
                // Live until the picture is baked, then kept unseen: its photo still says when it's on screen or failed.
                live.opacity(image == nil ? 1 : 0)
            }
            .overlay(alignment: .top) {
                if let image {
                    Image(decorative: image, scale: displayScale)
                        .resizable()
                        .frame(width: width, height: height + reach)
                        .allowsHitTesting(false)
                }
            }
            .grayscale(cancelled ? 1 : 0)
            .task(id: ready ? key : nil) {
                guard ready, baked?.key != key, let bitmap = FeedCardImageLoader.shared.largest(for: url) else { return }
                let key = key
                let look = EventMeltBitmap.Look(width: key.width, height: key.height, reach: key.reach, scale: key.scale,
                                                focus: FeedCardImageLoader.shared.focus(for: url))
                let made = await Task.detached(priority: .userInitiated) { EventMeltBitmap.make(bitmap, look) }.value
                if let made { baked = (key, made) }
            }
            // Its few MB go with the page; coming back bakes it again in a few milliseconds.
            .onDisappear { baked = nil }
    }

    /// The same look drawn live, while the photo loads: sharp from the top, gone just above its foot, over its melt.
    private var live: some View {
        Color.clear
            .frame(height: height)
            .background(alignment: .top) { EventMelt(url: url, height: height, pale: pale, ready: ready, width: width) }
            .overlay(alignment: .top) {
                // Near-black while it loads, never the dark ramp's near-white ink (the page is dark).
                FeedCardURLPhoto(url: url, onReady: onReady, onFailure: onFailure, loadingFill: Hue.gameNight)
                    .frame(height: height)
                    .clipped()
                    .mask(alignment: .top) {
                        LinearGradient(stops: [.init(color: .black, location: 0),
                                               .init(color: .black, location: (height - EventLook.sharpFrom) / height),
                                               .init(color: .clear, location: (height - EventLook.sharpTo) / height)],
                                       startPoint: .top, endPoint: .bottom)
                    }
            }
    }
}

/// `EventMeltHero`'s look as one bitmap, `width` x (`height` + `reach`) points at `scale`: the photo filling the
/// top `height` as `FeedCardURLPhoto` fills it, sharp to `sharpFrom` above its foot and gone `sharpTo` above it, over
/// a blurred, saturated copy of it and its mirror, whole to `meltFrom` above the foot and gone at the bottom.
/// Blended in sRGB, as the screen blends the live layers.
nonisolated enum EventMeltBitmap {
    /// The sizes, from `EventLook`, in points.
    struct Look: Sendable {
        let width: CGFloat, height: CGFloat, reach: CGFloat, scale: CGFloat, focus: UnitPoint
        var sharpFrom = EventLook.sharpFrom, sharpTo = EventLook.sharpTo, meltFrom = EventLook.meltFrom
        var blur = EventLook.blur, saturation = EventLook.saturation
    }

    private static let context = CIContext(options: [.workingColorSpace: CGColorSpace(name: CGColorSpace.sRGB)!,
                                                     .cacheIntermediates: false])

    static func make(_ bitmap: CGImage, _ look: Look) -> CGImage? {
        let scale = look.scale
        let w = (look.width * scale).rounded(), h = (look.height * scale).rounded()
        let total = ((look.height + look.reach) * scale).rounded()
        guard w > 0, h > 0, bitmap.width > 0, bitmap.height > 0 else { return nil }
        // Core Image's y runs up: the photo's box is the top `h` of the picture, from `total - h` to `total`.
        let source = CIImage(cgImage: bitmap)
        let size = source.extent.size
        let fill = max(w / size.width, h / size.height)
        let shift = FeedCardURLPhoto.offset(image: size, box: CGSize(width: w, height: h), focus: look.focus)
        let box = CGRect(x: 0, y: total - h, width: w, height: h)
        let photo = source
            .transformed(by: CGAffineTransform(scaleX: fill, y: fill))
            .transformed(by: CGAffineTransform(translationX: w / 2 + shift.width - size.width * fill / 2,
                                               y: total - h / 2 - shift.height - size.height * fill / 2))
            .cropped(to: box)
        // Its mirror under its foot, as the melt draws it.
        let mirror = photo
            .transformed(by: CGAffineTransform(scaleX: 1, y: -1).translatedBy(x: 0, y: -2 * (total - h)))
            .cropped(to: box.offsetBy(dx: 0, dy: -h))
        let both = photo.composited(over: mirror)
        let blurred = both
            .applyingFilter("CIColorControls", parameters: [kCIInputSaturationKey: look.saturation])
            .clampedToExtent()
            .applyingGaussianBlur(sigma: look.blur * scale)
            .cropped(to: CGRect(x: 0, y: 0, width: w, height: total))
        let melt = fade(blurred, whole: total - (h - look.meltFrom * scale), gone: 0)
        let sharp = fade(photo, whole: total - (h - look.sharpFrom * scale),
                         gone: total - (h - look.sharpTo * scale))
        let out = sharp.composited(over: melt)
        return context.createCGImage(out, from: CGRect(x: 0, y: 0, width: w, height: total))
    }

    /// `image` whole down to y `whole` and gone by y `gone` (Core Image's y, so `gone` is the lower).
    private static func fade(_ image: CIImage, whole: CGFloat, gone: CGFloat) -> CIImage {
        let mask = CIFilter(name: "CILinearGradient", parameters: [
            "inputPoint0": CIVector(x: 0, y: whole), "inputColor0": CIColor.white,
            "inputPoint1": CIVector(x: 0, y: gone), "inputColor1": CIColor.clear,
        ])?.outputImage ?? CIImage.empty()
        return image.applyingFilter("CIBlendWithAlphaMask", parameters: [
            kCIInputBackgroundImageKey: CIImage.empty(), kCIInputMaskImageKey: mask,
        ])
    }
}

/// The blurred copy under a picture and, mirrored, past its foot: whole to `meltFrom` above the foot and
/// gone `meltTo` below it. Drawn as a background, so it takes no room and the words sit over its tail.
private struct EventMelt: View {
    let url: URL
    let height: CGFloat
    let pale: Bool
    let ready: Bool
    let width: CGFloat

    var body: some View {
        let reach = pale ? EventLook.meltToPale : EventLook.meltTo
        VStack(spacing: 0) {
            if ready {
                copy
                copy.scaleEffect(x: 1, y: -1)
            } else {
                Hue.gameNight.frame(height: 2 * height)
            }
        }
        .animation(Motion.smooth, value: ready)
        .saturation(EventLook.saturation)
        // Opaque, so the blur's edges stay solid; the mask alone fades it.
        .blur(radius: EventLook.blur, opaque: true)
        .frame(height: height + reach, alignment: .top)
        .clipped()
        .mask(alignment: .top) {
            LinearGradient(stops: [.init(color: .black, location: 0),
                                   .init(color: .black, location: (height - EventLook.meltFrom) / (height + reach)),
                                   .init(color: .clear, location: 1)],
                           startPoint: .top, endPoint: .bottom)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var copy: some View {
        FeedCardURLPhoto(url: url, loadingFill: Hue.gameNight)
            .frame(height: height)
            .clipped()
    }
}

/// An Event's picture as a rounded card (BP app card-opens-luma 01): a photo filling it around its focus, or a flyer
/// whole in a card of its own shape. No melt and no blur: the page's colour is behind it.
struct EventCardPhoto: View {
    let url: URL
    let size: CGSize
    /// Called off: black and white, as on its card (Jesse, 2026-10-17).
    let cancelled: Bool
    let onReady: () -> Void
    let onFailure: () -> Void

    var body: some View {
        FeedCardURLPhoto(url: url, onReady: onReady, onFailure: onFailure, loadingFill: Hue.gameNight)
            .frame(width: size.width, height: size.height)
            // The Event page's tap opens it whole: the picture grows in its card under a finger.
            .pictureGrows()
            .clipShape(RoundedRectangle(cornerRadius: EventLook.cardCorner, style: .continuous))
            .grayscale(cancelled ? 1 : 0)
            .shadow(color: .black.opacity(EventLook.cardShadowOpacity), radius: EventLook.cardShadow, x: 0, y: EventLook.cardShadowY)
    }
}

/// The host's picture at the top of the no-photo page, as Apple Music's artist (inside-cards 39): a logo trimmed on the
/// white circle, else their photo filling it, with Apple's soft shadow under it. The page takes its colour.
struct EventFace: View {
    enum Picture {
        case logo(SearchLogo)
        case photo(URL)
    }

    let picture: Picture
    /// The picture's bitmap, once it's here, for the page's colour.
    let onImage: (CGImage) -> Void
    /// It couldn't be loaded.
    let onFailure: () -> Void

    @ObservedObject private var cache = POILogoCache.shared

    var body: some View {
        ZStack {
            Circle().fill(.white)
            switch picture {
            case .logo(let logo):
                let image = cache.image(for: logo.url)
                SeatedLogo(logo: logo, disc: EventLook.musicFace, corner: EventLook.musicTileCornerIn, rise: EventLook.musicLogoRise)
                    .onChange(of: image != nil, initial: true) { _, _ in
                        if let cgImage = image?.cgImage { onImage(cgImage) }
                    }
                    .onChange(of: cache.failed.contains(logo.url), initial: true) { _, failed in
                        if failed { onFailure() }
                    }
            case .photo(let url):
                FeedCardURLPhoto(url: url, onReady: {
                    if let image = FeedCardImageLoader.shared.largest(for: url) { onImage(image) }
                }, onFailure: onFailure, loadingFill: Hue.fill)
            }
        }
        .frame(width: EventLook.musicFace, height: EventLook.musicFace)
        .clipShape(Circle())
        // Apple's: a wide soft shadow 16 pt down and a tight one under it (the mock's 44 and 10 pt blurs).
        .shadow(color: .black.opacity(0.40), radius: 22, x: 0, y: 16)
        .shadow(color: .black.opacity(0.20), radius: 5, x: 0, y: 3)
        .accessibilityHidden(true)
    }
}

// MARK: - Buttons

/// One of the two big buttons under the lines, Apple Invites' measured: 73 pt with full round ends, white
/// at 10% with a hairline, a 22 pt glyph over Inter Tight SemiBold 16. Each takes half the row; alone, all of it.
struct EventBigButton: View {
    let glyph: String
    let word: String
    /// Map while its small map is open: a brighter fill.
    var lit = false
    let action: () -> Void

    var body: some View {
        let ink: Color = .white
        Button(action: action) {
            VStack(spacing: EventLook.buttonGlyphGap) {
                Image(systemName: glyph)
                    .font(.sans(EventLook.buttonGlyph))
                    .frame(height: EventLook.buttonGlyph)
                Text(word)
                    .font(.displaySemi(EventLook.buttonWord))
                    .lineLimit(1)
            }
            .foregroundStyle(ink)
            .frame(maxWidth: .infinity)
            .frame(height: EventLook.button)
            .background(ink.opacity(lit ? EventLook.fillLit : EventLook.fill), in: Capsule())
            .animation(Motion.smooth, value: lit)
            .overlay { Capsule().strokeBorder(ink.opacity(EventLook.fillLine), lineWidth: 0.5) }
            .contentShape(Capsule())
        }
        .buttonStyle(.press(.squish))
        .accessibilityLabel(word)
    }
}

/// Apple Music's Get Tickets and Set List on the no-photo page (inside-cards 39): a 47.3 pt pill, black at 21% with a
/// white edge, its glyph 8 before a white SF Pro Semibold 17 word. Each takes half the row; alone, all of it. The label
/// only: a `Button` or a `NavigationLink` around it presses it.
struct EventMusicPill: View {
    let glyph: String
    let word: String

    var body: some View {
        HStack(spacing: EventLook.musicButtonGlyphGap) {
            Image(systemName: glyph)
                .font(.glyph(EventLook.musicButtonGlyph, weight: .semibold))
            Text(word)
                .appleFont(EventLook.musicButtonWord, weight: .semibold)
                .lineLimit(1)
        }
        .foregroundStyle(.white)
        // Taller only once a large text size needs it.
        .padding(.vertical, EventLook.musicButtonWord / 2)
        .frame(maxWidth: .infinity, minHeight: EventLook.musicButton, maxHeight: .infinity)
        .eventPill()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(word)
    }
}

extension View {
    /// Apple Music's pill: black at 21% with a faint light edge.
    func eventPill() -> some View {
        background(.black.opacity(EventLook.musicButtonFill), in: Capsule())
            .overlay { Capsule().strokeBorder(.white.opacity(EventLook.musicButtonEdge), lineWidth: 0.5) }
            .contentShape(Capsule())
    }
}

/// Apple Music's date tile on the host's circle (inside-cards 39), glossy as Jesse asked in round 4: Apple's near-black
/// lit from above, a sheen over its top half, a hairline of light round it, a light line inside its top and a dark one
/// inside its foot, and two shadows; the month in Apple's red over the day in white. A mark, not text, so it does not
/// scale (as `HostMarkDisc`).
struct EventDateTile: View {
    let month: String
    let day: String

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: EventLook.musicTileCorner, style: .continuous)
        ZStack(alignment: .top) {
            LinearGradient(colors: [Hue.dateTileTop, Hue.dateTileMid, Hue.dateTileFoot], startPoint: .top, endPoint: .bottom)
            // The sheen: white at 13% fading to 4% halfway, gone just past it.
            LinearGradient(stops: [.init(color: .white.opacity(0.13), location: 0), .init(color: .white.opacity(0.04), location: 0.45),
                                   .init(color: .white.opacity(0), location: 0.52)], startPoint: .top, endPoint: .bottom)
            Text(month)
                .font(.glyph(EventLook.musicMonth, weight: .semibold))
                .foregroundStyle(Hue.dateTileMonth)
                .shadow(color: .black.opacity(0.4), radius: 0.5, x: 0, y: 0.5)
                .padding(.top, EventLook.musicMonthTop)
            Text(day)
                .font(.glyph(EventLook.musicDay, weight: .medium))
                .tracking(-0.6)
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.5), radius: 0.75, x: 0, y: 1)
                .padding(.top, EventLook.musicDayTop)
        }
        .frame(width: EventLook.musicTile, height: EventLook.musicTile)
        .clipShape(shape)
        .overlay {
            shape.strokeBorder(.white.opacity(0.16), lineWidth: 0.5)
            // A line of light inside the top and a dark one inside the foot.
            shape.strokeBorder(LinearGradient(stops: [.init(color: .white.opacity(0.22), location: 0), .init(color: .clear, location: 0.06),
                                                      .init(color: .clear, location: 0.94), .init(color: .black.opacity(0.45), location: 1)],
                                              startPoint: .top, endPoint: .bottom), lineWidth: 1)
        }
        .shadow(color: .black.opacity(0.38), radius: 10, x: 0, y: 8)
        .shadow(color: .black.opacity(0.30), radius: 2, x: 0, y: 1.5)
    }
}

/// A Luma section's head on the no-photo page (inside-cards 39): Semibold 17 in white at 60%, a hairline under it.
struct EventSectionHead: View {
    let word: String

    var body: some View {
        VStack(alignment: .leading, spacing: EventLook.lumaHeadLine) {
            Text(word)
                .appleFont(EventLook.lumaHead, weight: .semibold)
                .foregroundStyle(.white.opacity(EventLook.lumaGrey))
                .accessibilityAddTraits(.isHeader)
            Color.white.opacity(EventLook.lumaLine).frame(height: 0.5)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, EventLook.lumaHeadTop)
    }
}

/// The small map under Map (inside-cards 19; Jesse, 2026-11-06: "when you click the map it opens up right below and if
/// you click you can see it on the map"): a still of Block Party's map over the Event's spot, the Event's card at
/// its middle as every map draws it (`MapPhotoCard`), the weather for its hour in Search's glass chip at the top left
/// with Apple's mark at the foot (Jesse, 2026-12-27, inside-cards 48: the page's one spot for weather), and a white
/// expand button in its corner. A tap opens the full map.
struct EventSmallMap: View {
    let item: FeedCardItem
    /// The still, once made (`SmallMapShot`); the map's ground until then.
    let shot: UIImage?
    /// The still came back, made or not, so the no-picture pin lands even with none.
    var tried = false
    /// The hour's weather; nil until it reads, or when WeatherKit or Apple's mark fails: no chip and no mark. The photo
    /// page hands none until its map is open: glass draws past a closed map's clip (swift-traps), and goes dark over one
    /// still opening.
    var weather: EventWeather?
    /// Luma's map on the no-photo page: 160 pt, its corners Location's card's.
    var corner: CGFloat = EventLook.smallMapCorner
    /// Its corners where a card round it cuts them: the Picture press leaves the map lit in that shape.
    var cut: RectangleCornerRadii?
    var height: CGFloat = EventLook.smallMap
    /// Its own hairline edge; off inside Location's card, whose rim goes round the map too.
    var rim = true
    let action: () -> Void

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: corner, style: .continuous)
        Button(action: action) {
            ZStack {
                Hue.mapLand
                if let shot {
                    Image(uiImage: shot)
                        .resizable()
                        .scaledToFill()
                        .transition(.opacity)
                }
                pin
            }
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .pictureGrows()
            .overlay(alignment: .topLeading) {
                if let weather { MapGlassChip(weather: weather).transition(.opacity) }
            }
            .clipShape(shape)
            .overlay { if rim { shape.strokeBorder(.white.opacity(EventLook.hairline), lineWidth: 0.5) } }
            .overlay(alignment: .topTrailing) {
                Image(systemName: "arrow.up.left.and.arrow.down.right")
                    .font(.glyph(EventLook.smallMapGrowGlyph, weight: .semibold))
                    .foregroundStyle(Hue.ink.onLightCanvas)
                    .frame(width: EventLook.smallMapGrow, height: EventLook.smallMapGrow)
                    .background(.white, in: Circle())
                    .shadow(color: .black.opacity(0.18), radius: 3, x: 0, y: 2)
                    .padding(EventLook.smallMapGrowInset)
            }
            .contentShape(shape)
            .pictureSpot(corners: cut ?? .all(corner))
        }
        .buttonStyle(.press(.pictureInside))
        .animation(Motion.smooth, value: shot != nil)
        .accessibilityLabel("See it on the map\(weather.map { ", \($0.spoken)" } ?? "")")
        .overlay(alignment: .bottomTrailing) { MapCredit() }
        .overlay(alignment: .bottomLeading) {
            if let weather { WeatherCredit(weather: weather) }
        }
        .task(id: picture?.url) {
            if let logo = picture, logo.isLogo { POILogoCache.shared.prefetch([logo.url]) }
        }
    }

    private var picture: (url: URL, isLogo: Bool)? { TodayBubble.picture(of: item, cover: false) }

    /// The Event's map card, its photo, else a logo, never its place's cover; with none, the red map pin.
    @ViewBuilder private var pin: some View {
        if picture == nil {
            MapPinDrop(shown: shot != nil || tried)
        } else {
            MapPhotoCard(event: item, shrunk: true, cover: false).accessibilityHidden(true)
        }
    }
}

/// The small map's pin for an Event with no picture (inside-cards 41; Jesse: "can we just do like a pin instead? No
/// circle", then "I like the red"): Apple Maps' balloon in the date tile's month red, lit from the top, its point on the
/// spot at the map's middle. It drops in once the still is there to land on (or failed); with Reduce Motion it fades in
/// with the still, as the mock's pin just shows with its map.
struct MapPinDrop: View {
    let shown: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var landed = false

    var body: some View {
        // The point sits 1 pt above the frame's foot.
        let point = UnitPoint(x: 0.5, y: (EventLook.mapPinHeight - 1) / EventLook.mapPinHeight)
        let shape = BalloonPinShape()
        ZStack {
            shape.fill(LinearGradient(colors: [Hue.mapPinTop, Hue.dateTileMonth, Hue.mapPinFoot], startPoint: .top, endPoint: .bottom))
            shape.stroke(.white, lineWidth: EventLook.mapPinEdge)
            Circle().fill(.white)
                .frame(width: EventLook.mapPinDot, height: EventLook.mapPinDot)
                .position(x: EventLook.mapPinWidth / 2, y: EventLook.mapPinWidth / 2)
        }
        .frame(width: EventLook.mapPinWidth, height: EventLook.mapPinHeight)
        // One shadow for the whole pin: without the group, the edge's and the dot's shadows fall on the red.
        .compositingGroup()
        .shadow(color: .black.opacity(0.32), radius: 2.6, x: 0, y: 3)
        // With Reduce Motion it only fades.
        .scaleEffect(landed || reduceMotion ? 1 : 0.9, anchor: point)
        .offset(y: landed || reduceMotion ? 0 : -EventLook.mapPinDrop)
        .opacity(landed ? 1 : 0)
        // Lift it so its point, not its middle, is on the spot.
        .offset(y: -(EventLook.mapPinHeight / 2 - 1))
        .onChange(of: shown, initial: true) { _, now in
            let drop = Animation.timingCurve(0.3, 1.35, 0.5, 1, duration: EventLook.mapPinDropSeconds)
            withAnimation(now ? (reduceMotion ? Motion.smooth : drop) : nil) {
                landed = now
            }
        }
        .accessibilityHidden(true)
    }
}

/// Apple Maps' balloon marker (not the Town bar's outlined `MapPinShape`), drawn on the mock's 32 by 42 grid: a 15 pt
/// round head over a point at the foot.
struct BalloonPinShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: 16, y: 41))
        path.addCurve(to: CGPoint(x: 1, y: 16), control1: CGPoint(x: 11, y: 34), control2: CGPoint(x: 1, y: 26))
        path.addArc(center: CGPoint(x: 16, y: 16), radius: 15, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
        path.addCurve(to: CGPoint(x: 16, y: 41), control1: CGPoint(x: 31, y: 26), control2: CGPoint(x: 21, y: 34))
        path.closeSubpath()
        return path.applying(CGAffineTransform(translationX: rect.minX, y: rect.minY).scaledBy(x: rect.width / 32, y: rect.height / 42))
    }
}

/// A small map's credits, as the full map's ⓘ lists them (the Event page's, Search's).
struct MapCredit: View {
    var body: some View {
        Menu {
            Link("© Mapbox", destination: Self.mapbox)
            Link("© OpenStreetMap", destination: Self.openStreetMap)
            Link("Improve this map", destination: Self.improve)
        } label: {
            Image(systemName: "info.circle")
                .font(.glyph(EventLook.smallMapCreditGlyph))
                .foregroundStyle(Hue.ink.onLightCanvas.opacity(0.55))
                .frame(width: EventLook.smallMapCredit, height: EventLook.smallMapCredit)
                .contentShape(Rectangle())
        }
        .accessibilityLabel("Map credits")
    }

    private static let mapbox = URL(string: "https://www.mapbox.com/about/maps/")!
    private static let openStreetMap = URL(string: "https://www.openstreetmap.org/copyright")!
    private static let improve = URL(string: "https://apps.mapbox.com/feedback/")!
}

/// One still of Block Party's map for the small map (inside-cards 19): Mapbox's snapshotter on the map's own style and
/// palette, at the map's opening zoom, so it reads as the map it opens. No wordmark (Jesse's 2026-08-14 call) and no
/// attribution line on a 150 pt still: the full map it opens keeps its ⓘ.
@MainActor
final class SmallMapShot {
    private let snapshotter: Snapshotter
    private var waits: [AnyCancelable] = []
    private var done: CheckedContinuation<UIImage?, Never>?

    private init(size: CGSize, scale: CGFloat) {
        snapshotter = Snapshotter(options: MapSnapshotOptions(size: size, pixelRatio: scale,
                                                              showsLogo: false, showsAttribution: false))
    }

    /// The still, or nil when the style or the tiles couldn't load.
    static func make(at spot: CLLocationCoordinate2D, size: CGSize, scale: CGFloat,
                     zoom: Double = SJMapView.openZoom) async -> UIImage? {
        guard size.width > 0 else { return nil }
        let shot = SmallMapShot(size: size, scale: scale)
        return await withCheckedContinuation { shot.start(at: spot, zoom: zoom, then: $0) }
    }

    /// Recoloured once its style is in, then drawn. Each wait holds this object until it's done.
    private func start(at spot: CLLocationCoordinate2D, zoom: Double, then done: CheckedContinuation<UIImage?, Never>) {
        self.done = done
        waits.append(snapshotter.onStyleLoaded.observeNext { [self] _ in
            BasemapPalette.recolor(snapshotter)
            snapshotter.start(overlayHandler: nil) { [self] in finish(try? $0.get()) }
        })
        // A style that never loads would leave the still waiting for good; a tile or a sprite missing still draws.
        waits.append(snapshotter.onMapLoadingError.observe { [self] in if $0.type == .style { finish(nil) } })
        snapshotter.setCamera(to: CameraOptions(center: spot, zoom: zoom))
        snapshotter.styleURI = BasemapPalette.style
    }

    private func finish(_ image: UIImage?) {
        done?.resume(returning: image)
        done = nil
        waits.removeAll()
    }
}

/// Instagram's dots under a photo set (town-feed 59), white on the hero: the one on show full, the rest at 40%,
/// following the finger's `page` (0 the first, 1 the second). `onPaper`, under a post's photos (town-feed 46): ink for
/// the one on show and the edge grey for the rest, with no pill. Past 5, Instagram's window: three full around the one
/// on show, the next out smaller, the one after smaller still, the rest hidden.
struct EventPageDots: View {
    let count: Int
    let page: CGFloat
    var onPaper = false
    /// Instagram's 6 pt dots, 4 pt apart (measured, BP app `references/several-photos/SPEC.md`).
    nonisolated static let side: CGFloat = 6
    nonisolated static let gap: CGFloat = 4
    /// The window's next dot out and the one after (measured there too).
    nonisolated static let near: CGFloat = 4.3
    nonisolated static let far: CGFloat = 2
    /// The dark pill's room each side of them.
    nonisolated static let inset: CGFloat = 6

    /// The pill's width, for what sits beside it.
    nonisolated static func width(count: Int) -> CGFloat {
        let dots = CGFloat(slots(count: count, page: 0).count)
        return dots * side + max(dots - 1, 0) * gap + inset * 2
    }

    var body: some View {
        HStack(spacing: Self.gap) {
            ForEach(Self.slots(count: count, page: page), id: \.self) { index in
                dot(index)
                    .frame(width: Self.side, height: Self.side)
            }
        }
        // A dark pill behind them, as Instagram's counter has, so they read on a white flyer too.
        .padding(.horizontal, onPaper ? 0 : Self.inset)
        .padding(.vertical, onPaper ? 0 : 5)
        .background { if !onPaper { Capsule().fill(.black.opacity(0.3)) } }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    @ViewBuilder private func dot(_ index: Int) -> some View {
        let shown = max(0, 1 - abs(page - CGFloat(index)))
        if let size = Self.size(index, count: count, page: page) {
            if onPaper {
                Circle().fill(Hue.edge)
                    .overlay(Circle().fill(Hue.ink).opacity(shown))
                    .frame(width: size, height: size)
            } else {
                Circle()
                    .fill(.white)
                    .frame(width: size, height: size)
                    .opacity(0.4 + 0.6 * shown)
            }
        } else {
            Color.clear
        }
    }

    /// The slots drawn, left to right. Up to 5, one per photo; past 5, seven slots with the window's middle one
    /// centred, so the full three stay put while the ends shrink and come and go (an empty slot past either end).
    nonisolated static func slots(count: Int, page: CGFloat) -> [Int] {
        guard count > 5 else { return Array(0..<max(count, 0)) }
        let start = windowStart(count: count, page: page)
        return Array(start - 2 ... start + 4)
    }

    /// A slot's dot size, or nil for none: past either end, or past the window's smaller two.
    nonisolated static func size(_ index: Int, count: Int, page: CGFloat) -> CGFloat? {
        guard (0..<count).contains(index) else { return nil }
        guard count > 5 else { return side }
        let start = windowStart(count: count, page: page)
        let away = index < start ? start - index : max(0, index - start - 2)
        switch away {
        case 0: return side
        case 1: return near
        case 2: return far
        default: return nil
        }
    }

    /// The first of the three full dots: the one on show in the middle, held at either end.
    private nonisolated static func windowStart(count: Int, page: CGFloat) -> Int {
        min(max(Int(page.rounded()) - 1, 0), count - 3)
    }
}

/// "About" over all of its words, Apple's font in white (Jesse: "copy there discription font and color"). `sun`, the
/// no-photo page's: under Luma's head (inside-cards 39).
struct EventAbout: View {
    let text: String
    var sun = false

    var body: some View {
        VStack(alignment: .leading, spacing: sun ? EventLook.lumaWordsTop : EventLook.aboutGap) {
            if sun {
                EventSectionHead(word: "About")
            } else {
                Text("About")
                    .font(.display(EventLook.aboutHeading))
                    .accessibilityAddTraits(.isHeader)
            }
            Text(text)
                .font(.apple(EventLook.aboutWords))
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// More this week, the page's last section (first-look 08, Eventbrite's Upcoming events): each a Place page's Event row, its
/// picture, title and "Thu, Dec 10 · 7:30 PM"; a tap opens its Event page.
struct EventMoreThisWeek: View {
    let events: [DailyEvent]
    /// The no-photo page's: under Luma's head (inside-cards 39).
    var sun = false
    private typealias Size = PlaceEventsMetric

    var body: some View {
        VStack(alignment: .leading, spacing: Size.listRowTop) {
            if sun {
                EventSectionHead(word: "More this week")
            } else {
                Text("More this week")
                    .font(.display(EventLook.aboutHeading))
                    .accessibilityAddTraits(.isHeader)
            }
            ForEach(events) { event in
                // A Place page row's time ("Still on", "All day", the host's words), the day before it.
                let now = Date()
                let time = PlaceEvents.time(event, now: now)
                let when = time.still ? time.text : "\(EventWhen.date(event.starts, now: now)) · \(time.text)"
                let spoken = time.still ? time.spoken : "\(EventWhen.date(event.starts, now: now, long: true)), \(time.spoken)"
                NavigationLink(value: event.item) {
                    HStack(alignment: .top, spacing: Size.listPhotoGap) {
                        EventSquare(event: event, size: Size.listPhoto, corner: Radius.button,
                                    ground: .white.opacity(0.12), loading: Hue.ink)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(event.item.title)
                                .font(.sansSemibold(17))
                                .lineLimit(2)
                                .multilineTextAlignment(.leading)
                            Text(when)
                                .font(.sans(15))
                                .foregroundStyle(.white.opacity(EventLook.dim))
                                .lineLimit(1)
                        }
                        .padding(.top, Size.listTextTop)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.press(.softRow(white: true)))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(event.item.title), \(spoken)")
                .accessibilityAddTraits(.isButton)
            }
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// An Event page's Attend bar (inside-cards 18; Jesse, 2026-11-06: "remove the share buttion but it on the bottem next
/// to attend", "change attends button to more neatrual color your pick", "show friends that are going on the left of
/// bottem pill and if you join it shows your profile too"). At the left the friends' faces and the count, the count
/// alone with no friend going, and with nobody going the day over its time (`RSVPWords`, `look`). Your own face joins
/// the row at the front on a spring the instant you Attend, and leaves the same way, a refused Attend's turn back too.
/// At the right the send, then Attend in white; the send folds into Invite as the pill turns. Inside today's capsule
/// (`EventPage.rsvpBar`); a game's page keeps `RSVPArea` (inside-cards 21).
struct EventBar: View {
    let item: FeedCardItem
    let words: RSVPWords
    /// Beside Back (inside-cards 46): the Event's name over its day and time in place of the faces, the count and the
    /// send, and the smaller Attend.
    var up = false
    /// The send's tap and Invite's: what the top share opened (`ShareCenter`).
    let onShare: () -> Void

    @Environment(RealLifeActions.self) private var actions
    /// Your photo for your face; nil (a preview) or none is Instagram's blank.
    @Environment(ProfileModel.self) private var profile: ProfileModel?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let ink: Color = .white
        let dim: Color = .white.opacity(EventLook.dim)
        // Faces only beside words: called off and not going, the red Canceled alone.
        let friends = words.top == nil ? [] : item.friendsGoing
        let you = words.top != nil && actions.going(item).isGoing
        let faces = you || !friends.isEmpty
        HStack(spacing: 0) {
            ZStack(alignment: .leading) {
                if up {
                    name.transition(EventLook.barTopIn(reduceMotion: reduceMotion))
                } else {
                    HStack(spacing: 0) {
                        HStack(spacing: -FriendFaces.overlap) {
                            if you {
                                Avatar(avatarUrl: profile?.avatarUrl, size: FriendFaces.side)
                                    .overlay(FaceShape().strokeBorder(Hue.paper, lineWidth: 1.5))
                                    .zIndex(1)
                                    .transition(reduceMotion ? .opacity : .scale(scale: 0.3).combined(with: .opacity))
                            }
                            if !friends.isEmpty { FriendFaces(friends: friends) }
                        }
                        .accessibilityHidden(true)
                        .padding(.trailing, faces ? EventLook.barFacesGap : 0)

                        // "You're going!" and the day cross-fade in over what was there; a count rolls.
                        ZStack(alignment: .leading) {
                            VStack(alignment: .leading, spacing: 0) {
                                if let top = words.top {
                                    Text(top)
                                        .font(.displaySemi(EventLook.barWords))
                                        .foregroundStyle(ink)
                                        .monospacedDigit()
                                        .contentTransition(.numericText())
                                }
                                if let second = words.second {
                                    if words.canLeave {
                                        RSVPArea.leave(second, size: .card, hint: "Takes you off the going list", tint: dim) {
                                            actions.toggleGoing(item)
                                        }
                                    } else {
                                        Text(second)
                                            .font(.sans(EventLook.barTime))
                                            .foregroundStyle(dim)
                                    }
                                }
                            }
                            .lineLimit(1)
                            .id(words.goingLine ? 0 : words.top?.hasSuffix(" going") == true ? 1 : 2)
                            .transition(.opacity.animation(.easeInOut(duration: reduceMotion ? 0.15 : RealLifeActions.flip)))
                        }
                        .layoutPriority(1)
                    }
                    .transition(EventLook.barTopOut)
                }
            }
            .layoutPriority(1)

            Spacer(minLength: EventLook.barFacesGap)

            AttendPill(item: item, words: words, size: up ? .card : .page, onInvite: onShare, white: true,
                       send: up ? nil : EventSendButton(action: onShare))
                // A long name gives way, never Attend's word.
                .fixedSize(horizontal: true, vertical: false)
        }
        .padding(.leading, up ? 0 : faces ? EventLook.barFacesInset : EventPage.Metric.barWordsInset)
        // Your face springs in and out, the friends and words making room with it (the mock's spring: a little past).
        .animation(reduceMotion ? .easeInOut(duration: 0.15) : .spring(response: 0.35, dampingFraction: 0.62),
                   value: you)
        .animation(reduceMotion ? .easeInOut(duration: 0.15) : Motion.smooth, value: actions.going(item).count)
    }

    /// Hidden from VoiceOver, which has the page's own title and date.
    private var name: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(item.title)
                .font(.displaySemi(EventLook.barTopName))
            if let when = EventPage.dateLine(item)?.oneLine {
                Text(when)
                    .font(.sans(EventLook.barTime))
                    .foregroundStyle(.white.opacity(EventLook.dim))
            }
        }
        .foregroundStyle(.white)
        .lineLimit(1)
        .accessibilityHidden(true)
    }
}

/// Where an Event page's Attend bar sits: today's capsule at the foot, or beside Back once the page is scrolled past the
/// Event's name, as the App Store's Get (inside-cards 46; Jesse, 2026-12-26: "goes to top when scrolled down", mock B).
/// One bar that glides between the two, so a scroll that turns round turns it round. It holds its place at the foot
/// while it's up: the page's inset is that place, and it must not change with the scroll (swift-traps). Its own view,
/// so only it runs again at the switch. A game's page moves its own bar the same way (inside-cards 47): `bar` draws
/// either, at the foot or up.
struct EventBarMover<Bar: View>: View {
    let scrolled: EventPage.Scrolled
    let foot: Color
    /// False keeps it at the foot: a game whose final is in has words and no Attend to take up.
    var moves = true
    @ViewBuilder let bar: (_ up: Bool) -> Bar

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The bar's place at the foot, on the screen: its middle and its height.
    @State private var middle: CGFloat = 0
    @State private var height: CGFloat?
    private typealias Metric = EventPage.Metric

    var body: some View {
        // Back's middle is 0 until it's laid out: no travel before.
        let up = moves && scrolled.barUp && scrolled.backMiddle > 0
        ZStack {
            bar(up)
                .padding(.trailing, up ? 0 : Metric.barPillInset)
                // 57 pt at the default text size; larger text grows it rather than spilling out.
                .padding(.vertical, up ? 0 : Metric.barPillInset)
                .frame(minHeight: Metric.barHeight)
                // The whole capsule takes a touch, so one between the words and the pill never reaches
                // the page under it (rsvp-and-groups 06 found a Group page's link opening that way).
                .contentShape(Capsule())
                // A little glass, as Meetup's (Jesse at Check-in 2): the words behind it show through blurred and
                // faint. Apple's Liquid Glass over a white layer that keeps it light, the tab bar's way (TabBar), since
                // the glass alone darkens over dark content. None beside Back: `.identity`, so the bar stays one view.
                .glassEffect(up ? .identity : .regular, in: Capsule())
                // Faded, not removed, so it rides up with the bar as it goes (the mock's glass): it isn't glass.
                .background {
                    Capsule()
                        .fill(Hue.surface.opacity(Metric.barWhite))
                        .opacity(up ? 0 : 1)
                        .allowsHitTesting(false)
                }
                .dimsOverPicture(in: Capsule(), when: !up)
                .padding(.leading, up ? EventLook.barTopLeading : Metric.inset)
                .padding(.trailing, up ? EventLook.barTopTrailing : Metric.inset)
                .offset(y: up ? scrolled.backMiddle - middle : 0)
                // Reduce Motion: a cross-fade between the two places, no travel.
                .id(reduceMotion && up)
                .transition(.opacity)
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { if !up { height = $0 } }
        .frame(height: up ? height : nil)
        .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).midY } action: { middle = $0 }
        .padding(.bottom, Metric.barBottom)
        .background { EventBarFade(foot: foot, shown: !up).opacity(up ? 0 : 1) }
        .animation(reduceMotion ? .easeInOut(duration: 0.15) : EventLook.barGlide, value: up)
    }
}

/// The deeper fade under the Event's name while the bar is up, in the page's own ground: an Event's color, or a
/// game's two (inside-cards 47), whole to 78% of its height from the screen's top, gone at its end. Its own view, so
/// only it runs again at the switch.
struct EventBarUpFade<Ground: View>: View {
    let scrolled: EventPage.Scrolled
    @ViewBuilder let ground: Ground
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ground
            .mask(alignment: .top) {
                LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: EventLook.barTopFadeSolid),
                                       .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom)
                    .frame(height: EventLook.barTopFade)
            }
            .overlay(alignment: .top) {
                VStack(spacing: 0) {
                    Color.clear.frame(height: EventLook.barTopFade * EventLook.barTopFadeSolid)
                        .dimsOverPicture(in: TopBarShape(), when: scrolled.barUp)
                    Color.clear.frame(height: EventLook.barTopFade * (1 - EventLook.barTopFadeSolid))
                        .dimsOverPicture(fadingFrom: 1, to: 0, when: scrolled.barUp)
                }
            }
            .ignoresSafeArea()
            .opacity(scrolled.barUp ? 1 : 0)
            .animation(reduceMotion ? nil : Motion.smooth, value: scrolled.barUp)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// Under the bar the page fades to its foot, so words never run hard into the bar's edge or the home bar.
struct EventBarFade: View {
    let foot: Color
    var shown = true

    var body: some View {
        LinearGradient(colors: [foot.opacity(0), foot], startPoint: .top, endPoint: .bottom)
            .dimsOverPicture(fadingFrom: 0, to: 1, when: shown)
            .padding(.top, -EventPage.Metric.fadeAboveBar)
            .ignoresSafeArea(edges: .bottom)
            .allowsHitTesting(false)
    }
}

/// The send beside Attend in an Event page's bar (inside-cards 18): a 46 pt see-through circle as the big buttons are,
/// white at 10% with a line of light inside its top, the card's send in white. It opens what Invite opens.
struct EventSendButton: View {
    let action: () -> Void

    var body: some View {
        let ink: Color = .white
        Button(action: action) {
            FeedActionGlyphView(glyph: .send, size: EventLook.sendGlyph)
                .foregroundStyle(ink)
                .frame(width: EventLook.send, height: EventLook.send)
                .background {
                    Circle().fill(ink.opacity(EventLook.fill)
                        .shadow(.inner(color: ink.opacity(EventLook.fillLine), radius: 0, x: 0, y: 0.5)))
                }
                .contentShape(Circle())
        }
        .buttonStyle(.press(.squish))
        .accessibilityLabel("Share")
    }
}
