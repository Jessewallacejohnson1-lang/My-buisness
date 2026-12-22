//
//  YouButton.swift
//  Block Party — your Profile's round button at the top left of Town and Search (BP app you-tab 18,
//  references/profile-top-left; the top right from you-tab 17): Luma's, a ring of Apple's glass round your picture.
//  Your photo; else your initials in Apple's rounded font on the App Store's blue; no name yet, the blank person.
//  Switched to your Place, its picture, as the You tab's was. A tap pushes your Profile on the shell's stack.
//

import SwiftUI

/// The button's sizes, measured on the App Store's Apps screen at 402 pt (BP app references/profile-top-right).
nonisolated enum YouButtonMetric {
    /// The white ring.
    static let ring: CGFloat = 45
    /// Your picture inside it.
    static let face: CGFloat = 38
    /// Its left edge from the screen's.
    static let side: CGFloat = 16
    /// Between it and the wordmark after it, on Town and Search: the approved mock's 12 pt, Luma's 13 (you-tab 18).
    static let wordmarkGap: CGFloat = 12
    /// The initials: about 17 pt, a 12 pt cap height.
    static let initials: CGFloat = 17
    /// The ring's hairline edge, the Town bar's glass's (`TownGlass.rimInk`).
    static let rim: CGFloat = 0.5
}

struct YouButton: View {
    /// Optional, so the Town bar renders alone in a test.
    @Environment(ProfileModel.self) private var profile: ProfileModel?
    @Environment(OwnerModel.self) private var owner: OwnerModel?
    @Environment(SearchModel.self) private var search: SearchModel?
    @Environment(Opener.self) private var opener: Opener?

    var body: some View {
        Button {
            Haptics.selection()
            opener?.open(.profile)
        } label: {
            face
                .frame(width: YouButtonMetric.face, height: YouButtonMetric.face)
                .clipShape(Circle())
                .frame(width: YouButtonMetric.ring, height: YouButtonMetric.ring)
                // Apple's glass through UIKit, the pill's beside it (Jesse, you-tab 18): SwiftUI's glass ignored the
                // Town bar's fade and went dark over a dark photo (eyes pass 2026-12-17); this one fades with the bar
                // and stays light, in dark mode too.
                .background { TownGlass() }
                .overlay { Circle().strokeBorder(Hue.ink.onLightCanvas.opacity(TownGlass.rimInk), lineWidth: YouButtonMetric.rim) }
                .contentShape(Circle())
        }
        .buttonStyle(.press(.squish))
        .accessibilityLabel(place.map { "\($0.name), your page" } ?? "Your profile")
        .accessibilityShowsLargeContentViewer { Text("Your profile") }
    }

    /// Switched to your Place: its picture (business-accounts 14).
    private var place: PostingAs? {
        guard let owner, let search,
              owner.youShows(places: search.items, placesLoaded: search.placesLoaded) != .profile else { return nil }
        return owner.postingAs(places: search.items)
    }

    @ViewBuilder private var face: some View {
        if let place {
            HostMarkDisc(picture: place.mark, name: place.name, size: YouButtonMetric.face, ringColor: .clear)
        } else if let url = profile?.avatarUrl {
            Avatar(avatarUrl: url, size: YouButtonMetric.face)
        } else if let letters = Self.initials(profile?.displayName ?? "") {
            Text(letters)
                .font(.glyph(YouButtonMetric.initials, weight: .semibold, design: .rounded))
                .foregroundStyle(Hue.initialsInk)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(LinearGradient(colors: [Hue.initialsTop, Hue.initialsBottom], startPoint: .top, endPoint: .bottom))
                .accessibilityHidden(true)
        } else {
            Avatar(avatarUrl: nil, size: YouButtonMetric.face)
        }
    }

    /// Your first and last name's first letters ("Jesse Johnson" is "JJ"); one name, its letter; none, nil.
    nonisolated static func initials(_ name: String) -> String? {
        let words = name.split(whereSeparator: \.isWhitespace).map { String($0).initial }.filter { !$0.isEmpty }
        guard let first = words.first else { return nil }
        return words.count > 1 ? first + words[words.count - 1] : first
    }
}
