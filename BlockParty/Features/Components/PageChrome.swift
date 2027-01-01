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
    /// Back's square in from the page's left edge, bare or round, and a round top button's from either edge: one spot on
    /// every page (BP app break-it 39, the Same feel page's A).
    static let backLead: CGFloat = 16
    /// The smallest tap area, Apple's 44: smaller marks get theirs grown to it.
    static let tapMin: CGFloat = 44
    /// A round top button: 44 pt drawn, its own tap box (the Same feel page's A).
    static let circle: CGFloat = 44
    /// Back's chevron, bare or in its circle, and a round top button's glyph (the Same feel page's A: 17 pt tall).
    static let glyph: CGFloat = 17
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
        .dimsOverPicture(in: TopBarShape())
    }
}

/// The back chevron, bare, on a page with a title: 44pt, fades while pressed. The one chevron of every Back (break-it 39);
/// a page with a photo or a face at the top has it in a circle (`TopBack`).
struct BackButton: View {
    /// Its colour where the page's isn't ink (white on Interests' deep backdrop).
    var ink: Color? = nil
    var label = "Back"
    let action: () -> Void
    /// White on a page on glass (BP app backlog 92).
    @Environment(\.pageGlass) private var glass

    var body: some View {
        Button(action: action) {
            Image(systemName: "chevron.left")
                .font(.glyph(PageMetric.glyph, weight: .semibold))
                .foregroundStyle(ink ?? glass?.ink ?? Hue.ink)
                .frame(width: PageMetric.bar, height: PageMetric.bar)
                .contentShape(Rectangle())
        }
        .buttonStyle(.press(.dim))
        .accessibilityLabel(label)
    }
}

/// What a round top button sits on: each page keeps the ground it had (break-it 39).
enum TopGround: Equatable {
    /// Apple's Liquid Glass, pinned light, an ink glyph (a Group); tinted on a school's colour, a light glyph.
    case glass(tint: Color? = nil)
    /// Town's grey glass over a photo, a white glyph (an Event, Joetown): the Town card heart's.
    case dim
    /// White frost over a Place's cover, an ink glyph.
    case frost
    /// Solid white with a hairline and a soft lift, an ink glyph (a Profile, a page with no photo); frosted on a page on glass.
    case white
    /// See-through white on a game's colours, a white glyph, as Apple Sports'.
    case team
}

/// The round top button's circle in its 44 pt, alone, so a menu's label draws it too. Not Liquid Glass but on
/// `.glass`: glass takes its colour from what's under it and went dark over a dark photo (taste.md, Chrome over content).
struct TopCircle<Glyph: View>: View {
    let glyph: Glyph
    var ground: TopGround = .white
    @Environment(\.pageGlass) private var pageGlass

    /// `.white` on a page on glass: white at 16% over the dark material, a white rim, a white glyph, no lift (backlog 92).
    private var frosted: Bool { ground == .white && pageGlass != nil }

    private var ink: Color {
        switch ground {
        case .glass(let tint): tint == nil ? Hue.ink : Hue.nameOnDark
        case .dim, .team: .white
        case .frost: Hue.ink
        case .white: frosted ? Hue.glassInk : Hue.ink
        }
    }

    var body: some View {
        let drawn = glyph
            .font(.glyph(PageMetric.glyph, weight: .semibold))
            .foregroundStyle(ink)
            .frame(width: PageMetric.circle, height: PageMetric.circle)
            // Over a pressed cover it dims with the page (the Picture press).
            .dimsOverPicture()
        Group {
            if case .glass(let tint?) = ground {
                // On a school's colour the page's own scheme, as the season page's glass had.
                drawn.glassEffect(.regular.tint(tint).interactive(), in: Circle())
            } else if case .glass = ground {
                drawn.glassEffect(.regular.interactive(), in: Circle()).environment(\.colorScheme, .light)
            } else if ground == .white {
                // The page's own scheme: a dark page's circle is dark (settings-appearance 02).
                drawn.background { circle }
            } else {
                drawn.background { circle }.environment(\.colorScheme, .light)
            }
        }
        .contentShape(Circle())
    }

    @ViewBuilder private var circle: some View {
        switch ground {
        case .glass: EmptyView()
        case .dim:
            Circle()
                .fill(.black.opacity(EventLook.glassFill))
                .background(.ultraThinMaterial, in: Circle())
                .overlay { Circle().strokeBorder(.white.opacity(EventLook.glassLine), lineWidth: 0.5) }
                .environment(\.colorScheme, .dark)
        case .frost:
            Circle()
                .fill(Color.white.opacity(ProfileMetric.whiteGlass))
                .background(.ultraThinMaterial, in: Circle())
                .overlay { Circle().strokeBorder(.white.opacity(ProfileMetric.whiteRim), lineWidth: ProfileMetric.glassRim) }
                .shadow(color: .black.opacity(ProfileMetric.glassShadow), radius: ProfileMetric.glassBlur, y: ProfileMetric.glassDrop)
        case .white where frosted:
            Circle()
                .fill(Hue.glassInk.opacity(GlassMetric.circle))
                .background(.ultraThinMaterial, in: Circle())
                .environment(\.colorScheme, .dark)
                .overlay { Circle().strokeBorder(Hue.glassInk.opacity(GlassMetric.circleRim), lineWidth: GlassMetric.rim) }
        case .white:
            Circle()
                .fill(Hue.surface)
                .overlay { Circle().strokeBorder(Hue.hairline, lineWidth: ProfileMetric.glassRim) }
                .shadow(color: .black.opacity(ProfileMetric.glassShadow), radius: ProfileMetric.glassBlur, y: ProfileMetric.glassDrop)
        case .team:
            Circle().fill(.white.opacity(0.14)).overlay(Circle().strokeBorder(.white.opacity(0.14)))
        }
    }
}

/// The one round button at a page's top (break-it 39): Back on a page with a photo or a face, and what sits beside it.
/// It squishes; on Apple's glass, Apple's own press.
struct TopButton<Glyph: View>: View {
    let glyph: Glyph
    let label: String
    var ground: TopGround = .white
    let action: () -> Void

    var body: some View {
        let button = Button(action: action) { TopCircle(glyph: glyph, ground: ground) }
        Group {
            if case .glass = ground { button.buttonStyle(.plain) } else { button.buttonStyle(.press(.squish)) }
        }
        .accessibilityLabel(label)
    }
}

/// Back in its circle: the bare `BackButton`'s chevron.
struct TopBack: View {
    let ground: TopGround
    let action: () -> Void

    init(_ ground: TopGround = .white, action: @escaping () -> Void) {
        self.ground = ground
        self.action = action
    }

    var body: some View {
        TopButton(glyph: Image(systemName: "chevron.left"), label: "Back", ground: ground, action: action)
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
