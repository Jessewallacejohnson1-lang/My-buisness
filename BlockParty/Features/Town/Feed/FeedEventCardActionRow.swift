//
//  FeedEventCardActionRow.swift
//  Block Party — local-only social action controls and tap choreography.
//

import SwiftUI

/// Which controls a card's action row offers.
///
/// Both kinds take a heart: a heart is not agreement, it is "this is good, I want
/// more of it", which is as true of an event as of a neighbour's photo (Jesse,
/// 2026-09-19). What still separates them is the reply — a posting is somebody
/// talking, so it takes comments; an event is a fact about the town, so it does not.
/// News takes them as a posting does (Jesse, 2026-12-14, BP app news 03).
enum FeedActionKind {
    case posting
    case event
}

struct FeedEventCardActionRow: View {
    var kind: FeedActionKind = .posting
    /// Shown beside the comment icon. 0 hides it.
    var commentCount: Int = 0
    /// The heart and its count. Off while the person can't act yet (no account), as
    /// Join is (Jesse, 2026-10-11).
    var showsHeart = true
    /// Each failed heart turned back while the card was open (`RealLifeActions`) shakes
    /// the heart once.
    var heartFailures = 0
    @Binding var state: FeedCardActionState
    let reduceMotion: Bool
    let autoplayStep: Int
    let onLike: ((Bool) -> Void)?
    let onComment: () -> Void
    let onShare: (() -> Void)?

    /// `heartFailures` at the last tap: a tap mid-shake stills it and acts at once.
    @State private var heartTappedAt = 0
    /// White on a page on glass (a neighbour's Profile, BP app backlog 71).
    @Environment(\.pageGlass) private var glass
    private var ink: Color { glass?.ink ?? Hue.ink }

    /// Instagram's row, plain icons with no pill (BP app post-card 01, Jesse 2026-12-15: "remove the circles",
    /// "match the spacing … to Instagram's"; mock `references/post-opens-page/`). Chunkier since BP app post-card 07,
    /// the mock's set A since 09 (Jesse 2026-12-23: "actually i prefer A", "A's own arrow"; mock
    /// `references/chunky-icons/`): heart and comment are Tabler's on a 28 pt box at a 2.0 line on the 24 grid
    /// (2.3 pt drawn), share is Reddit's arrow 5% larger with a line 0.35 pt heavier (`Tabler/reddit-share-bold`),
    /// centred on the same box; gaps measured off Instagram.
    private enum Metric {
        static let box: CGFloat = 28
        static let share = CGSize(width: 21.7, height: 19.3)
        static let countGap: CGFloat = 2.4
        static let afterCount: CGFloat = 11.5
        static let rowHeight: CGFloat = 44
        /// Each icon answers a 44 pt touch: its 28 pt box and 8 pt around it.
        static let touchOutset: CGFloat = 8
        /// Where the first icon's ink starts inside its box: pulled back by this, its drawn edge lines up with the
        /// card's words above, as the pills' edge did (the agent's pick in the ticket).
        static let firstInk: CGFloat = 3.2
    }

    var body: some View {
        HStack(spacing: Metric.afterCount) {
            if showsHeart {
                heartButton
            }
            if kind == .posting {
                control(action: onComment) {
                    // Tail to the right, as Instagram's (Jesse: "invert the comment button").
                    icon("Tabler/message-circle").scaleEffect(x: -1)
                    if commentCount > 0 { countText(commentCount) }
                }
                .accessibilityLabel(commentCount > 0 ? "Comment, \(commentCount)" : "Comment")
            }

            Spacer(minLength: 12)

            control(alignment: .center, action: { onShare?() }) {
                Image("Tabler/reddit-share-bold")
                    .resizable()
                    .frame(width: Metric.share.width, height: Metric.share.height)
                    .foregroundStyle(ink)
            }
            .accessibilityLabel("Share")
        }
        .padding(.leading, -Metric.firstInk)
        .frame(height: Metric.rowHeight)
        .onChange(of: autoplayStep) { _, step in
            switch step {
            case 1, 4: performHeartTap()
            default: break
            }
        }
    }

    private var heartButton: some View {
        control(action: performHeartTap) {
            // Red only when it is yours; the outline stays ink. It pumps on a like, as every heart does.
            HeartPumpGlyph(hearted: state.isLiked, size: Metric.box, look: .tabler, tint: ink)
            if state.likeCount > 0 {
                heartCount
            }
        }
        .turnBackShake(failures: heartFailures, shakes: !reduceMotion && heartTappedAt != heartFailures)
        .accessibilityLabel("Like, \(state.likeCount) likes")
        .accessibilityValue(state.isLiked ? "Liked" : "Not liked")
        .accessibilityAddTraits(state.isLiked ? .isSelected : [])
    }

    @ViewBuilder
    private var heartCount: some View {
        if reduceMotion {
            countText(state.likeCount).contentTransition(.opacity)
        } else {
            countText(state.likeCount).contentTransition(.numericText())
        }
    }

    private func countText(_ value: Int) -> some View {
        Text(Self.shortCount(value))
            // 14 exactly, Instagram's count: `.sansSemibold(14)` snaps up to the 15 pt subheadline.
            .appleFont(14, weight: .semibold)
            .monospacedDigit()
            .foregroundStyle(ink)
            .animation(
                reduceMotion
                    ? .easeInOut(duration: 0.15)
                    : .spring(response: 0.3, dampingFraction: 0.5),
                value: state.likeCount
            )
            .accessibilityHidden(true)
    }

    /// A plain icon, and its count when it has one; it squishes on touch-down, and 8 pt around its box still take a tap.
    /// The heart and the comment sit at their box's leading edge, so neither moves when its first count arrives.
    private func control<Label: View>(
        alignment: Alignment = .leading, action: @escaping () -> Void, @ViewBuilder label: () -> Label
    ) -> some View {
        Button(action: action) {
            HStack(spacing: Metric.countGap) { label() }
                .frame(minWidth: Metric.box, minHeight: Metric.box, alignment: alignment)
                .padding(Metric.touchOutset)
                .contentShape(Rectangle())
                .padding(-Metric.touchOutset)
        }
        .buttonStyle(.press(.squish))
    }

    /// A Tabler mark from the asset catalog (template), in ink.
    private func icon(_ name: String) -> some View {
        Image(name)
            .resizable()
            .frame(width: Metric.box, height: Metric.box)
            .foregroundStyle(ink)
    }

    /// Instagram's counts: in full with a comma under 10,000 ("3,778"), then "12.4K",
    /// then "1.2M", with a trailing ".0" dropped ("220K"). VoiceOver gets the full
    /// number from the button's label, not this.
    static func shortCount(_ value: Int) -> String {
        func short(_ scaled: Double, _ suffix: String) -> String {
            let tenths = (scaled * 10).rounded(.down) / 10
            let text = tenths == tenths.rounded(.down)
                ? String(Int(tenths))
                : String(format: "%.1f", tenths)
            return text + suffix
        }
        switch value {
        case ..<10_000: return value.formatted(.number.locale(Locale(identifier: "en_US")))
        case ..<1_000_000: return short(Double(value) / 1_000, "K")
        default: return short(Double(value) / 1_000_000, "M")
        }
    }

    private func performHeartTap() {
        heartTappedAt = heartFailures
        // The spring moves the count; the heart keeps its own clock.
        withAnimation(reduceMotion ? .easeInOut(duration: 0.15) : .spring(response: 0.3, dampingFraction: 0.5)) {
            _ = state.toggleLike()
        }
        onLike?(state.isLiked)
    }
}
