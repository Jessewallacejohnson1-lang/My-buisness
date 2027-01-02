//
//  YouButton.swift
//  Block Party — your Profile's round button, alone at the top right of Town, Friends and Search (`TopRow`, BP app
//  you-tab 20; the top left from you-tab 18): Luma's, a ring of Apple's glass round your picture.
//  Your photo; else your initials in Apple's rounded font on the App Store's blue; no name yet, the blank person.
//  Switched to your Place, its picture, as the You tab's was. A tap pushes your Profile on the shell's stack. The
//  bell on that page has something new: its quiet dot shows here too.
//

import SwiftUI

/// The button's sizes, measured on the App Store's Apps screen at 402 pt (BP app references/profile-top-right).
nonisolated enum YouButtonMetric {
    /// The white ring.
    static let ring: CGFloat = 45
    /// Your picture inside it.
    static let face: CGFloat = 38
    /// Its right edge from the screen's.
    static let side: CGFloat = 16
    /// How far in from the picture's square its circle's top right edge is, past the dot's own 2 pt: the dot sits on
    /// that edge.
    static let dotIn: CGFloat = face / 2 * (1 - 0.7071) - UnreadDot.inset
    /// The ring's hairline edge, the Town bar's glass's (`TownGlass.rimInk`).
    static let rim: CGFloat = 0.5
}

struct YouButton: View {
    /// Optional, so the Town bar renders alone in a test.
    @Environment(ProfileModel.self) private var profile: ProfileModel?
    @Environment(OwnerModel.self) private var owner: OwnerModel?
    @Environment(Opener.self) private var opener: Opener?
    @Environment(Notices.self) private var notices: Notices?

    var body: some View {
        Button {
            Haptics.selection()
            opener?.open(.profile)
        } label: {
            face
                .frame(width: YouButtonMetric.face, height: YouButtonMetric.face)
                .clipShape(Circle())
                .overlay(alignment: .topTrailing) {
                    if somethingNew {
                        UnreadDot(ring: Hue.surface.onLightCanvas, inkRight: YouButtonMetric.dotIn, inkTop: YouButtonMetric.dotIn)
                    }
                }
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
        .accessibilityValue(somethingNew ? "New notifications" : "")
        .accessibilityShowsLargeContentViewer { Text("Your profile") }
    }

    private var somethingNew: Bool { notices?.somethingNew == true }

    /// Switched to your Place: its picture (business-accounts 14).
    private var place: PostingAs? { owner?.pageAs }

    @ViewBuilder private var face: some View {
        if let place {
            HostMarkDisc(picture: place.mark, name: place.name, size: YouButtonMetric.face, ringColor: .clear)
        } else if let url = profile?.avatarUrl {
            Avatar(avatarUrl: url, size: YouButtonMetric.face)
        } else if let letters = Self.initials(profile?.displayName ?? "") {
            InitialsCircle(letters: letters, size: YouButtonMetric.face, top: Hue.initialsTop, foot: Hue.initialsBottom)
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
