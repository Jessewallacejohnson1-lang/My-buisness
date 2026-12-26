//
//  PageGlass.swift
//  Block Party — a page on glass, Luma's (BP app backlog 92, `references/profile-glass/`, Jesse 2026-12-20: "when you
//  click on someone's profile no more white background it has a glass background like lumas", "same with when you
//  press notifications"). A picture blown up, blurred and darkened fills the page, and what sits on it turns white
//  and frosted. A neighbour's Profile takes their photo; Notifications the newest row's picture.
//
//  The glass in your color (BP app backlog 133, Jesse 2026-12-24: "it has like that glass frost list of that color when
//  you press like notifications or you go into your profile or other people's profile"): a color picked in onboarding
//  or Edit profile takes the picture's place, as a dark fall of it. Notifications and your own Profile wear yours, a
//  neighbour's Profile theirs. No color: the picture, as before, and your own Profile stays white.
//
//  A page puts `.environment(\.pageGlass, …)` on itself and draws `GlassGround` under everything; the shared parts
//  it holds (`RelationButtons`' row buttons, `BackButton`, `FriendsTitleBar`, `Avatar`'s ring, the top circles) read
//  it and change their look. Nil, the default, is the app's white page.
//

import SwiftUI

/// How a page on glass draws its words and rings: the mock's values, which differ a little by page.
struct PageGlass: Equatable {
    /// The grey words (counts' words, time lines, "2h"): white at this much.
    let sub: Double
    /// A picture's 1 pt white ring.
    let ring: Double

    /// The color the ground falls from (backlog 133); nil on a picture or Block Party's fixed colour.
    var color: OnboardingColor? = nil

    static let profile = PageGlass(sub: 0.72, ring: 0.18)
    static let notifications = PageGlass(sub: 0.66, ring: 0.16)

    /// This glass on `color`'s fall.
    func wearing(_ color: OnboardingColor?) -> PageGlass {
        var glass = self
        glass.color = color
        return glass
    }

    /// What a part cut out of the ground shows (the gap inside the picked day's ring, a number on a white disc): the
    /// ground's colour about where the Calendar sits, the fall's middle stop.
    var gap: Color { color.map { GlassMetric.fallStops($0.hue)[1] } ?? Hue.glassGroundMid }

    var ink: Color { Hue.glassInk }
    var subInk: Color { Hue.glassInk.opacity(sub) }
    var ringColor: Color { Hue.glassInk.opacity(ring) }
}

/// The mock's glass values (BP app references/profile-glass/mock, `Profile.dc.html` and `Notifications.dc.html`).
enum GlassMetric {
    /// The picture fills the screen at 1.4 times its fill size, blurred 60 pt, its colour 1.8 times as strong, then
    /// black at 38% over it.
    static let pictureScale: CGFloat = 1.4
    static let blur: CGFloat = 60
    static let saturation: Double = 1.8
    static let scrim: Double = 0.38
    /// The bio: white at 90%.
    static let bio: Double = 0.9
    /// The top circles: white at 16% over the thin material, a 1 pt white rim at 26%.
    static let circle: Double = 0.16
    static let circleRim: Double = 0.26
    /// Friends and Message: white at 16%, a 1 pt white rim at 14%.
    static let button: Double = 0.16
    static let buttonRim: Double = 0.14
    static let rim: CGFloat = 1
    /// Going and Groups cards: white at 10%, a 0.5 pt white rim at 18%; the bar's line once the title goes under it too.
    static let card: Double = 0.10
    static let cardRim: Double = 0.18
    /// A date tile, a Group's square, a round icon disc and a loading block: white at 14%.
    static let tile: Double = 0.14

    /// A picked color's fall (backlog 133), the mock's CSS: the color mixed in OKLab 46% into near-black at the top,
    /// 30% at 45% of the way and 15% at the foot, on the same 165° line as Block Party's fixed colour.
    static func fall(_ color: Color) -> LinearGradient {
        let stops = fallStops(color)
        return LinearGradient(stops: [.init(color: stops[0], location: 0), .init(color: stops[1], location: 0.45),
                                      .init(color: stops[2], location: 1)],
                              startPoint: UnitPoint(x: 0.19, y: -0.02), endPoint: UnitPoint(x: 0.81, y: 1.02))
    }

    /// The fall's three colours, top to foot.
    static func fallStops(_ color: Color) -> [Color] {
        [Hue.glassFallTop.mix(with: color, by: 0.46, in: .perceptual),
         Hue.glassFallBase.mix(with: color, by: 0.30, in: .perceptual),
         Hue.glassFallBase.mix(with: color, by: 0.15, in: .perceptual)]
    }

    /// Block Party's fixed colour, where there's no picture: the mock's 165° fall (CSS's angle, its line reaching the
    /// corners on a 402 × 874 pt screen), violet through blue at 45% to night blue.
    static var ground: LinearGradient {
        LinearGradient(stops: [.init(color: Hue.glassGroundTop, location: 0),
                               .init(color: Hue.glassGroundMid, location: 0.45),
                               .init(color: Hue.glassGroundFoot, location: 1)],
                       startPoint: UnitPoint(x: 0.19, y: -0.02), endPoint: UnitPoint(x: 0.81, y: 1.02))
    }
}

extension EnvironmentValues {
    /// The page's glass, or nil on the app's white.
    @Entry var pageGlass: PageGlass? = nil
}

/// The ground of a page on glass, to the screen's edges, still while the page scrolls: a picked `color`'s fall, else
/// `picture` blown up, blurred, stronger in colour and darkened; Block Party's fixed colour until either lands, or with
/// neither. A picture that lands later fades in over the colour, or over the picture before it, which stays until
/// then; a color fades in over all of them.
struct GlassGround: View {
    let picture: URL?
    var color: OnboardingColor? = nil
    /// The picture that has landed: a new one fades in over it.
    @State private var landed: URL?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                GlassMetric.ground
                if let landed, landed != picture { photo(landed, in: proxy.size) }
                if let picture {
                    photo(picture, in: proxy.size)
                        .opacity(landed == picture ? 1 : 0)
                        .animation(reduceMotion ? .easeInOut(duration: 0.15) : Motion.smooth, value: landed)
                }
                if let color { GlassMetric.fall(color.hue).transition(.opacity) }
            }
            .animation(reduceMotion ? .easeInOut(duration: 0.15) : Motion.smooth, value: color)
            .frame(width: proxy.size.width, height: proxy.size.height)
            .clipped()
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func photo(_ url: URL, in size: CGSize) -> some View {
        FeedCardURLPhoto(url: url, onReady: { if url == picture { landed = url } }, loadingFill: .clear, centered: true)
            .frame(width: size.width * GlassMetric.pictureScale, height: size.height * GlassMetric.pictureScale)
            .saturation(GlassMetric.saturation)
            .blur(radius: GlassMetric.blur, opaque: true)
            .overlay { Hue.glassScrim.opacity(GlassMetric.scrim) }
            .frame(width: size.width, height: size.height)
    }
}

extension View {
    /// The ground again over the page, under the clock alone: iOS inks the clock by what lies over a page, not by its
    /// background (onboarding's sky drawn behind went black, onboarding 67), so the band turns it white. The page's
    /// own rows pass under it, as Notifications' rows pass under its bar.
    func glassClockBand(_ picture: URL?, color: OnboardingColor? = nil) -> some View {
        overlay {
            // Read over the whole screen, so the proxy holds the clock's band as its top inset.
            GeometryReader { proxy in
                GlassGround(picture: picture, color: color)
                    .mask(alignment: .top) { Rectangle().frame(height: proxy.safeAreaInsets.top) }
            }
            .ignoresSafeArea()
        }
    }
}

/// The colours a part drawn on both white and glass takes (backlog 133: your own Profile's Calendar, Agenda and rows,
/// which had only white): ink and grey words, a grey fill, a hairline.
extension Optional where Wrapped == PageGlass {
    var words: Color { self?.ink ?? Hue.ink }
    var greyWords: Color { self?.subInk ?? Hue.inkSecondary }
    /// `Hue.fill` on white; a date tile's frost on glass.
    var tile: Color { self == nil ? Hue.fill : Hue.glassInk.opacity(GlassMetric.tile) }
    /// `Hue.hairline` on white; a card's rim on glass.
    var rule: Color { self == nil ? Hue.hairline : Hue.glassInk.opacity(GlassMetric.cardRim) }
}
