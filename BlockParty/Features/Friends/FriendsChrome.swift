//
//  FriendsChrome.swift
//  Block Party — what the Friends pages share: their sizes, their top bar, Search's field
//  without Cancel, and the routes the shell's stack pushes for them.
//

import SwiftUI

/// Sizes in points shared by the Friends pages; each page adds its own in an extension.
nonisolated enum FriendsMetric {
    /// A Suggested for you row's face, and how many rows the tab shows (friends 21's mock: 52 pt, five).
    static let suggestionFace: CGFloat = 52
    /// The blue dot before a new suggestion's name, and its gap to the name (mock look B, BP app friends 26).
    static let newDot: CGFloat = 8
    static let newDotGap: CGFloat = 6
    static let suggestionsShown = 5
    /// A suggestion's X: a 12 pt glyph in a 44 pt target.
    static let x: CGFloat = 12
    static let xTarget: CGFloat = 44
    /// The ways-in card's top under the faces row: the mock's 6 pt, less the card's own `waysTop`.
    static let waysUnderFaces: CGFloat = -8
    static let side: CGFloat = 16
    /// The large title's line: 34pt bold with 24pt caps.
    static let titleLine: CGFloat = 41
    /// The clock's frosted edge on the tab comes in over this much scroll, as the Block Party tab's did. Picked there.
    static let edgeFade: CGFloat = 20
    /// Facebook's friends-list row, 76pt apart.
    static let row: CGFloat = 76
    static let avatarGap: CGFloat = 12
    static let lineGap: CGFloat = 2
    static let ring: CGFloat = 0.5
    static let hairline: CGFloat = 0.5
}

/// What the shell's stack pushes for friends.
enum FriendsRoute: Hashable {
    /// Your phone's contacts on Block Party, and the rest to invite (friends 06).
    case contacts
    /// See all on the Friends tab (five-tabs 02): every friend, or every Group with its Join.
    case allFriends, groups
    /// The friend requests line on the Friends page: everyone asking you, with Confirm and Delete (friends 11).
    case requests
    /// Your Profile's followers count: the people who follow you (BP app backlog 34).
    case followers
    /// Your Facebook friends already here, from the ways-in card's Facebook row (friends 14).
    case facebook
}

/// A pushed Friends page's own top: Search's back chevron, and the small title once the large
/// one has gone under it, and whatever the page puts at the top right (a person's •••).
/// Drawn, not Apple's bar, which drops a page pushed from a stack that hides it (Saved,
/// 2026-10-13). The Friends tab is a tab's root, so it has no chevron (`back: false`).
struct FriendsTitleBar<Trailing: View>: View {
    let title: String
    let titleUnder: Bool
    var back = true
    /// The small title even with nothing under the bar (an empty page, as Notifications').
    var alwaysTitle = false
    @ViewBuilder var trailing: Trailing
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// On a page on glass (Notifications, BP app backlog 92) the bar is the glass itself: no white, white words, and a
    /// white line once the title goes under it. The page hides what scrolls under it.
    @Environment(\.pageGlass) private var glass

    var body: some View {
        ZStack {
            Text(title)
                .font(.displaySemi(17))
                .foregroundStyle(glass?.ink ?? Hue.ink)
                .opacity(titleUnder || alwaysTitle ? 1 : 0)
                .accessibilityHidden(!alwaysTitle)
                .accessibilityAddTraits(.isHeader)
            HStack {
                if back { BackButton { dismiss() } }
                Spacer()
                trailing
            }
            .padding(.horizontal, PageMetric.backLead)
        }
        .frame(height: PageMetric.bar)
        .frame(maxWidth: .infinity)
        .background(glass == nil ? Hue.paper.ignoresSafeArea(edges: .top) : nil)
        .overlay(alignment: .bottom) {
            Rectangle().fill(glass == nil ? Hue.hairline : Hue.glassInk.opacity(GlassMetric.cardRim))
                .frame(height: FriendsMetric.hairline).opacity(titleUnder ? 1 : 0)
        }
        .animation(reduceMotion ? nil : .smooth(duration: 0.2), value: titleUnder)
        .animation(reduceMotion ? nil : .smooth(duration: 0.2), value: alwaysTitle)
    }
}

extension FriendsTitleBar where Trailing == EmptyView {
    init(title: String, titleUnder: Bool, back: Bool = true, alwaysTitle: Bool = false) {
        self.init(title: title, titleUnder: titleUnder, back: back, alwaysTitle: alwaysTitle) { EmptyView() }
    }
}

/// Search's field, without Cancel.
struct FriendsSearchField: View {
    @Binding var words: String
    /// The grey words before anything is typed (the Groups tab's "Find Groups!", friends 18).
    var prompt = "Search"
    /// iOS 26's 40 pt capsule, on the pages inside Start a group (BP app start-a-group 12, mock 2 and 4).
    var capsule = false
    @FocusState private var focused: Bool

    /// The capsule's height.
    static let capsuleHeight: CGFloat = 40

    var body: some View {
        HStack(spacing: 0) {
            Image(systemName: "magnifyingglass")
                .font(.glyph(15, weight: .medium))
                .foregroundStyle(Hue.searchFaint)
                .frame(width: SearchMetric.fieldIcon, height: SearchMetric.fieldIcon)
                .padding(.leading, SearchMetric.fieldIconLead)
                .padding(.trailing, SearchMetric.fieldIconGap)
                .accessibilityHidden(true)
            TextField(prompt, text: $words, prompt: Text(prompt).foregroundStyle(Hue.searchFaint))
                .font(.sans(16))
                .foregroundStyle(Hue.ink)
                .focused($focused)
                .submitLabel(.search)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
            if !words.isEmpty {
                Button {
                    words = ""
                    focused = true
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .symbolRenderingMode(.palette)
                        .foregroundStyle(Hue.surface, Hue.searchClear)
                        .font(.glyph(17))
                        .frame(width: SearchMetric.clearSide, height: SearchMetric.clearSide)
                        .contentShape(Rectangle().inset(by: (SearchMetric.clearSide - PageMetric.tapMin) / 2))
                }
                .buttonStyle(.press(.dim))
                .accessibilityLabel("Clear")
            }
        }
        .frame(height: capsule ? Self.capsuleHeight : SearchMetric.fieldHeight)
        .background(Hue.searchField, in: RoundedRectangle(cornerRadius: corner, style: .continuous))
        // The whole grey field takes the tap, not only the text line (Clear keeps its own).
        .contentShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
        .onTapGesture { focused = true }
    }

    private var corner: CGFloat { capsule ? Self.capsuleHeight / 2 : Radius.searchField }
}
