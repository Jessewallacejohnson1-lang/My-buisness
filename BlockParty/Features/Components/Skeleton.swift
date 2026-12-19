//
//  Skeleton.swift
//  Block Party — the "rendering" placeholders shown while a tab loads, so content
//  resolves in place instead of popping in over a blank screen.
//
//  Craft bar (impeccable / DESIGN.md): calm and on-brand, not flashy. Paper-tone
//  blocks the exact shape of the content they stand in for (no layout shift when
//  real data lands), with ONE soft light sweep travelling across the whole group
//  (masked to the blocks, so gaps stay quiet) — cohesive, and a single
//  TimelineView rather than one per block. GPU-only (a masked gradient offset, no
//  layout properties animate). Reduce Motion drops the sweep for a gentle opacity
//  breath. Cross-fade the skeleton→content hand-off at the call site, keyed on the
//  load flag:
//
//      ZStack {
//          if model.loaded { RealContent() } else { TabSkeleton() }
//      }
//      .animation(Motion.smooth, value: model.loaded)
//
//  with `.transition(.opacity)` on each branch.
//

import SwiftUI

// MARK: - Building blocks (static paper-tone shapes; the sweep is applied once at
// the skeleton's root via `.shimmering()`).

/// A rounded paper-tone rect the size of the content it stands in for.
struct SkeletonBlock: View {
    var cornerRadius: CGFloat = 10
    /// `Hue.fill` on paper; a page may pass its own field grey (the Profile's counts).
    var color: Color = Hue.fill

    var body: some View {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            .fill(color)
    }
}

/// A placeholder text line. `widthFraction` of the available width keeps a
/// paragraph looking like ragged text, not identical bars.
struct SkeletonLine: View {
    var widthFraction: CGFloat = 1
    var height: CGFloat = 12

    var body: some View {
        SkeletonBlock(cornerRadius: height / 2)
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(height: height)
            .scaleEffect(x: widthFraction, anchor: .leading)
    }
}

/// A round placeholder — avatars, dots, small icons.
struct SkeletonCircle: View {
    var diameter: CGFloat = 40

    var body: some View {
        Circle()
            .fill(Hue.fill)
            .frame(width: diameter, height: diameter)
    }
}

// MARK: - Shimmer

extension View {
    /// Apply ONCE at a skeleton's root. A soft highlight sweeps left→right across
    /// the whole group, masked to its opaque blocks so gaps stay calm.
    func shimmering() -> some View { modifier(Shimmer()) }
}

struct Shimmer: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let period: Double = 1.4

    func body(content: Content) -> some View {
        // A UI test run holds still: a skeleton left sweeping off screen kept the app 25% busy at rest, and the
        // photo tests' looks at the screen timed out behind it (BP app town-feed 87, `LaunchFlags.uiTests`).
        if LaunchFlags.has(.uiTests) {
            content
        } else if reduceMotion {
            content.modifier(Breathe())
        } else {
            content.overlay { sweep(over: content) }
        }
    }

    private func sweep(over content: Content) -> some View {
        GeometryReader { geo in
            TimelineView(.animation) { timeline in
                let t = timeline.date.timeIntervalSinceReferenceDate
                let p = t.truncatingRemainder(dividingBy: Self.period) / Self.period
                let w = geo.size.width
                let band = max(120, w * 0.5)
                LinearGradient(
                    colors: [.clear, .white.opacity(0.6), .clear],
                    startPoint: .leading, endPoint: .trailing
                )
                .frame(width: band)
                .offset(x: -band + p * (w + band))
                .frame(width: w, height: geo.size.height, alignment: .leading)
            }
        }
        // Clip the highlight to the blocks themselves — the gaps don't shimmer.
        .mask(content)
        .allowsHitTesting(false)
    }
}

/// Reduce-Motion substitute: a slow opacity breath instead of a travelling sweep.
private struct Breathe: ViewModifier {
    func body(content: Content) -> some View {
        TimelineView(.animation) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            let s = 0.5 + 0.5 * cos(t.truncatingRemainder(dividingBy: 1.8) / 1.8 * 2 * .pi)
            content.opacity(0.72 + 0.28 * s)
        }
    }
}

#if DEBUG
/// Standalone gallery of the tab skeletons, shown via the `-show-skeletons` launch
/// flag (RootView gate) so the shimmer + layouts can be screenshotted without auth.
struct SkeletonGalleryPreview: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                // The three MOUNTED skeletons — these are what a user actually sees
                // while a screen fetches, and they are the reason `ProgressView` no
                // longer stands in for content anywhere.
                Text("Comments").font(.displaySemi(16)).foregroundStyle(Hue.inkSecondary)
                    .padding(.horizontal, 18)
                CommentListSkeleton().padding(.horizontal, 18)
                Text("Review queue").font(.displaySemi(16)).foregroundStyle(Hue.inkSecondary)
                    .padding(.horizontal, 18)
                ModerationQueueSkeleton().padding(.horizontal, 18)
                Text("Edit profile").font(.displaySemi(16)).foregroundStyle(Hue.inkSecondary)
                    .padding(.horizontal, 18)
                EditProfileSkeleton()
                    .frame(height: 620)
                    .clipShape(RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
                    .padding(.horizontal, 18)

            }
            .padding(.vertical, 24)
        }
        .background(Hue.paper.ignoresSafeArea())
    }
}

#Preview("Skeleton gallery") { SkeletonGalleryPreview() }
#endif

/// The editor's own layout in placeholder shapes — the 132pt avatar well, the name
/// field, the interest grid — so the real form resolves in place instead of
/// replacing a centred spinner. The screen title renders for REAL: it is known
/// before the profile fetch, so standing in for it would be a lie that also costs a
/// layout jump on swap-in.
struct EditProfileSkeleton: View {
    var body: some View {
        VStack(spacing: 0) {
            Text("Edit profile")
                .font(.displaySemi(17))
                .foregroundStyle(Hue.ink)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 20)
                .padding(.top, 18)
                .padding(.bottom, 10)

            VStack(spacing: 26) {
                SkeletonBlock(cornerRadius: 132 * Radius.faceShare)
                    .frame(width: 132, height: 132)
                    .padding(.top, 8)

                VStack(alignment: .leading, spacing: 8) {
                    SkeletonLine(widthFraction: 0.14, height: 10)
                    SkeletonBlock(cornerRadius: Radius.button).frame(height: 48)
                }

                VStack(alignment: .leading, spacing: 12) {
                    SkeletonLine(widthFraction: 0.26, height: 10)
                    ForEach(0..<3, id: \.self) { _ in
                        HStack(spacing: 10) {
                            SkeletonBlock(cornerRadius: Radius.button).frame(height: 38)
                            SkeletonBlock(cornerRadius: Radius.button).frame(height: 38)
                        }
                    }
                }
            }
            .padding(24)
            .shimmering()
            .accessibilityLabel("Loading your profile")

            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Hue.paper.ignoresSafeArea())
    }
}
