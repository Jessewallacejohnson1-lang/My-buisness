//
//  PostFall.swift
//  Block Party — after Post, the post falls into the Post button (BP app backlog 64; Jesse, 2026-12-17: "your post
//  shrinks falls into the + and it makes a check mark animation then top pill falls and says you posted", then "make
//  the fall smoother and more of a flow compress it making it smaller too"). Every number is the approved mock's top
//  phone (references/say-it-posted/SPEC.md), at 1 pt = 1 CSS px.
//

import SwiftUI

/// The post as New post drew it when Post was tapped: its words and the photo on show, each where it sat on screen.
nonisolated struct PostFall: Equatable {
    let words: String
    /// New post's words size: 17, or 24 while short.
    let wordsSize: CGFloat
    /// In the screen's points; nil without words.
    let wordsFrame: CGRect?
    let photo: UIImage?
    let photoFrame: CGRect?
    /// When it began to fall (`PostReveal.drop`).
    var start = Date.distantPast
    /// The button rests small with a scrolled feed: it falls onto that one.
    var compact = false

    /// From Post: the post meets the button's top at `hit` (after its 0.66 s flow), is gone into it at `gone`, and the
    /// check's answer shows no sooner than `answer`, the knock still settling.
    static let hit = 0.662
    static let gone = 0.72
    static let answer = 1.0
    /// It ends as a round photo the pill's picture's size, 32 pt.
    static let round: CGFloat = 32
    /// The flow: a smooth start, still gathering speed at the hit; the squeeze, mostly done early.
    static let travel = UnitCurve.bezier(startControlPoint: UnitPoint(x: 0.42, y: 0), endControlPoint: UnitPoint(x: 0.78, y: 0.55))
    static let squeeze = UnitCurve.bezier(startControlPoint: UnitPoint(x: 0.3, y: 0), endControlPoint: UnitPoint(x: 0.35, y: 1))

    /// Its words and photo together, as one card; nil with neither.
    var card: CGRect? {
        switch (wordsFrame, photoFrame) {
        case let (words?, photo?): words.union(photo)
        case let (words?, nil): words
        case let (nil, photo?): photo
        case (nil, nil): nil
        }
    }

    /// Where it is, `t` seconds after Post.
    struct Pose: Equatable {
        var centre: CGPoint
        var scale: CGSize
        /// 0 the card as New post drew it, 1 its middle square cut round.
        var squeeze: CGFloat
        /// Its shadow, from none to 10 pt down, 7 pt soft, 28% (the mock's 14 px blur).
        var shadow: CGFloat
        var opacity: Double
    }

    /// One curve from its own centre out right, then down onto the button (the mock's Bézier through (330, 340) and
    /// (384, 600) on its 420 x 912 phone, kept as offsets from the ends), compressing as it goes; at the hit it
    /// flattens into the + (1.35 x 0.3 of its size) and goes. nil before Post, once gone, and with nothing to draw.
    func pose(at t: Double, in screen: CGSize) -> Pose? {
        guard t >= 0, t < Self.gone, let card else { return nil }
        let end = Self.round / min(card.width, card.height)
        let button = PostButtonMetric.centre(in: screen)
        let top = button.y - PostButtonMetric.size * (compact ? TabBarMetric.compactScale : 1) / 2
        let from = CGPoint(x: card.midX, y: card.midY)
        let to = CGPoint(x: button.x, y: top - Self.round / 2)
        guard t > Self.hit else {
            let u = t / Self.hit
            let s = CGFloat(Self.travel.value(at: u)), k = CGFloat(Self.squeeze.value(at: u))
            let c1 = CGPoint(x: from.x + 120, y: from.y - 35), c2 = CGPoint(x: to.x + 15, y: to.y - 215)
            let r = 1 - s
            let x = r * r * r * from.x + 3 * r * r * s * c1.x + 3 * r * s * s * c2.x + s * s * s * to.x
            let y = r * r * r * from.y + 3 * r * r * s * c1.y + 3 * r * s * s * c2.y + s * s * s * to.y
            let scale = 1 + (end - 1) * k
            return Pose(centre: CGPoint(x: x, y: y), scale: CGSize(width: scale, height: scale), squeeze: k, shadow: k, opacity: 1)
        }
        let h = CGFloat((t - Self.hit) / (Self.gone - Self.hit))
        return Pose(centre: CGPoint(x: to.x, y: to.y + 14 * h), scale: CGSize(width: end * (1 + 0.35 * h), height: end * (1 - 0.7 * h)),
                    squeeze: 1, shadow: 1 - h, opacity: Double(1 - h))
    }
}

/// The falling post, drawn off the fall's own clock: in the shell over the button's circle, and over New post while it
/// fades, so the hand-over between the two doesn't show. Touches pass through.
struct PostFallLayer: View {
    let reveal: PostReveal

    var body: some View {
        GeometryReader { screen in
            let origin = screen.frame(in: .global).origin
            // Kept in the tree, and paused only after its last frame drew nothing (swift-traps.md, TimelineView).
            TimelineView(.animation(paused: reveal.fall == nil)) { context in
                if let fall = reveal.fall, let card = fall.card,
                   let pose = fall.pose(at: context.date.timeIntervalSince(fall.start), in: screen.size) {
                    PostFallCard(fall: fall, card: card, pose: pose)
                        .position(x: pose.centre.x - origin.x, y: pose.centre.y - origin.y)
                }
            }
        }
        .ignoresSafeArea()
        .opacity(reveal.fall == nil ? 0 : 1)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// The post's words and photo on New post's paper, cut to a circle and shrunk as `pose` says.
private struct PostFallCard: View {
    let fall: PostFall
    let card: CGRect
    let pose: PostFall.Pose

    var body: some View {
        let side = min(card.width, card.height)
        ZStack(alignment: .topLeading) {
            Hue.paper
            if let frame = fall.wordsFrame {
                Text(fall.words)
                    .font(.sans(fall.wordsSize))
                    .foregroundStyle(Hue.ink)
                    .frame(width: frame.width, alignment: .leading)
                    .offset(x: frame.minX - card.minX, y: frame.minY - card.minY)
            }
            if let photo = fall.photo, let frame = fall.photoFrame {
                Image(uiImage: photo)
                    .resizable()
                    .scaledToFill()
                    .frame(width: frame.width, height: frame.height)
                    .clipped()
                    .offset(x: frame.minX - card.minX, y: frame.minY - card.minY)
            }
        }
        .frame(width: card.width, height: card.height, alignment: .topLeading)
        .mask {
            RoundedRectangle(cornerRadius: side / 2 * pose.squeeze)
                .frame(width: card.width - (card.width - side) * pose.squeeze,
                       height: card.height - (card.height - side) * pose.squeeze)
        }
        .shadow(color: .black.opacity(0.28 * pose.shadow), radius: 7 * pose.shadow, y: 10 * pose.shadow)
        .scaleEffect(x: pose.scale.width, y: pose.scale.height)
        .opacity(pose.opacity)
    }
}
