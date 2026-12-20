//
//  ProfileComponents.swift
//  Block Party — the warm-frosted-glass building blocks for the profile screen:
//  a translucent glass panel, the avatar (with a clean blank slot — no gradient
//  placeholder), interest chips in a flow layout, and list rows. Ink on paper per
//  the house system; readable ink text keeps contrast on the frost.
//

import SwiftUI

// MARK: - Glass panel

/// A white card with a hairline on the paper sheet, as in the You tab mock.
private struct GlassPanel: ViewModifier {
    var radius: CGFloat = Radius.card
    func body(content: Content) -> some View {
        content
            .background(Hue.surface, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .stroke(Hue.hairline, lineWidth: 1)
            )
    }
}

extension View {
    /// The profile's card/group background.
    func glassPanel(_ radius: CGFloat = Radius.card) -> some View { modifier(GlassPanel(radius: radius)) }
}

// MARK: - Interest chips

/// A soft grey interest pill.
func interestChip(_ label: String) -> some View {
    Text(label)
        .font(.sansMedium(13))
        .foregroundStyle(Hue.ink)
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(Hue.fill.opacity(0.92), in: Capsule())
        .overlay(Capsule().stroke(Hue.ink.opacity(0.16), lineWidth: 1))
}

/// A minimal flow layout — chips wrap onto new lines within the available width.
struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) -> CGSize {
        let maxW = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, rowH: CGFloat = 0
        for s in subviews {
            let sz = s.sizeThatFits(.unspecified)
            if x + sz.width > maxW, x > 0 { x = 0; y += rowH + spacing; rowH = 0 }
            x += sz.width + spacing
            rowH = max(rowH, sz.height)
        }
        return CGSize(width: maxW.isFinite ? maxW : x, height: y + rowH)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) {
        var x = bounds.minX, y = bounds.minY, rowH: CGFloat = 0
        for s in subviews {
            let sz = s.sizeThatFits(.unspecified)
            if x + sz.width > bounds.maxX, x > bounds.minX { x = bounds.minX; y += rowH + spacing; rowH = 0 }
            s.place(at: CGPoint(x: x, y: y), anchor: .topLeading, proposal: ProposedViewSize(sz))
            x += sz.width + spacing
            rowH = max(rowH, sz.height)
        }
    }
}

// MARK: - Groups

/// A frosted group card wrapping a stack of rows.
struct GlassGroup<Content: View>: View {
    @ViewBuilder var content: () -> Content
    var body: some View {
        VStack(spacing: 0) { content() }
            .padding(.horizontal, 16)
            .glassPanel()
    }
}
