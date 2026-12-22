//
//  PageChrome.swift
//  Block Party — what pushed pages share (BP app codebase-health 19): the top bar with its back
//  chevron and centred title, a list row with a button at its right and that grey button and their
//  sizes. Drawn, not Apple's bar, which dropped a
//  page pushed inside the old Profile sheet 20pt at the end of the push (Saved, 2026-10-13).
//

import SwiftUI

nonisolated enum PageMetric {
    /// The top bar's height, and the back chevron's square.
    static let bar: CGFloat = 44
    /// The back chevron's square in from the page's left edge.
    static let backLead: CGFloat = 6
    /// The smallest tap area, Apple's 44: smaller marks get theirs grown to it.
    static let tapMin: CGFloat = 44

}

/// A tap area at least `side` each way, centred on what's drawn, for a mark whose size isn't fixed
/// (words that follow the text size): `.contentShape(TapArea())`. Nothing drawn or laid out moves.
nonisolated struct TapArea: Shape {
    var side: CGFloat = PageMetric.tapMin

    func path(in rect: CGRect) -> Path {
        Path(rect.insetBy(dx: min(0, (rect.width - side) / 2), dy: min(0, (rect.height - side) / 2)))
    }
}

/// What it holds, made a moment after it comes on: a push or a cover starts moving on the page's bar and ground
/// alone, and the rest arrives a frame into the slide, while Core Animation carries the slide on its own. Making
/// it all first held the tap for 60 to 90 ms on the iPhone (BP app tab-lag 02).
struct MadeAfterOpen<Content: View>: View {
    var ground: Color = .clear
    @ViewBuilder let content: () -> Content
    @State private var made = false

    var body: some View {
        if made {
            content()
        } else {
            // A timer's moment, so the first frame has gone without it.
            ground.ignoresSafeArea().task {
                try? await Task.sleep(for: .milliseconds(1))
                made = true
            }
        }
    }
}

/// A pushed page's top: the back chevron at the left, the title in the middle, on paper the list
/// passes under.
struct PageBar: View {
    let title: String
    /// The page's own ground, so the bar is one piece with it (Settings' grey, BP app backlog 92).
    var ground: Color = Hue.paper
    let onBack: () -> Void

    var body: some View {
        ZStack {
            Text(title)
                .font(.displaySemi(17))
                .foregroundStyle(Hue.ink)
                .accessibilityAddTraits(.isHeader)
            HStack {
                BackButton(action: onBack)
                Spacer()
            }
            .padding(.leading, PageMetric.backLead)
        }
        .frame(height: PageMetric.bar)
        .frame(maxWidth: .infinity)
        .background(ground.ignoresSafeArea(edges: .top))
    }
}

/// The back chevron: 44pt, fades while pressed.
struct BackButton: View {
    let action: () -> Void
    /// White on a page on glass (BP app backlog 92).
    @Environment(\.pageGlass) private var glass

    var body: some View {
        Button(action: action) {
            Image(systemName: "chevron.left")
                .font(.glyph(20, weight: .semibold))
                .foregroundStyle(glass?.ink ?? Hue.ink)
                .frame(width: PageMetric.bar, height: PageMetric.bar)
                .contentShape(Rectangle())
        }
        .buttonStyle(.press(.dim))
        .accessibilityLabel("Back")
    }
}

/// Instagram's list row: a face, a name, and what sits at the right (Blocked's Unblock, Muted's
/// Unmute), at the Friends page's row height.
struct ListRow<Leading: View, Trailing: View>: View {
    @ViewBuilder var leading: Leading
    let title: String
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(spacing: FriendsMetric.avatarGap) {
            leading
            Text(title)
                .font(.sansSemibold(17))
                .foregroundStyle(Hue.ink)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
            trailing
        }
        .padding(.horizontal, FriendsMetric.side)
        .frame(height: FriendsMetric.row)
    }
}

/// A row's grey button: 36pt drawn, 44pt to the finger, pops when pressed.
struct RowButton: View {
    let title: String
    let action: () -> Void

    init(_ title: String, action: @escaping () -> Void) {
        self.title = title
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.displaySemi(15))
                .foregroundStyle(Hue.ink)
                .padding(.horizontal, FriendsMetric.buttonPad)
                .frame(minHeight: FriendsMetric.button)
                .background(Hue.fill, in: RoundedRectangle(cornerRadius: Radius.button, style: .continuous))
                .contentShape(Rectangle().inset(by: (FriendsMetric.button - PageMetric.tapMin) / 2))
        }
        .buttonStyle(.press(.squish))
    }
}
