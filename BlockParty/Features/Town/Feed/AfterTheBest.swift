//
//  AfterTheBest.swift
//  Block Party — what the Town feed shows once its ranked list runs out (BP app docs/plans/town-feed,
//  ticket 23; Jesse, 2026-10-08 in ticket 10, and at Check-in 1 on 2026-11-01): Instagram's "You're
//  all caught up" with no checkmark, then later Events, then places to try, then rounds of places
//  again with recent Events and News mixed back in. What comes and in what order is the database's
//  (`get_town_more`); this draws the line and a place's card, and remembers which places were opened.
//

import SwiftUI

/// Where the ranked list ends: the words between two hairlines, quiet, and nothing stops the scroll.
struct CaughtUpLine: View {
    var body: some View {
        HStack(spacing: 12) {
            hairline
            Text("You're all caught up")
                .font(.sansSemibold(15))
                .foregroundStyle(Hue.inkSecondary.onLightCanvas)
                .fixedSize()
            hairline
        }
        .padding(.horizontal, TownFeedMetric.cardInset)
        .padding(.vertical, 8)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    private var hairline: some View {
        Rectangle().fill(Hue.hairline.onLightCanvas).frame(height: 1).frame(maxWidth: .infinity)
    }
}

/// A place to try, in the small card's look (Jesse, 2026-12-09, BP app town-feed 87): its photo in the 80 pt square,
/// else its logo, else its first letter, and its name and kind beside it. A tap opens its Place page as Search does.
struct PlaceCard: View {
    let place: SearchItem

    @Environment(\.hostOpener) private var opener

    var body: some View {
        SmallCardLayout {
            SmallCardPicture(photo: place.photos.first { $0.kind == .photo }?.url, logo: place.logo?.url,
                             name: place.name)
        } words: {
            Text(place.name)
                .font(.sansSemibold(17))
                .foregroundStyle(Hue.ink)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
                .padding(.vertical, SmallCardMetric.titleGap)
            if let kind = place.sub {
                Text(kind)
                    .font(.sans(15))
                    .foregroundStyle(Hue.inkSecondary)
                    .lineLimit(1)
            }
        }
        // A tap, not a button, as the small Event card: a sideways drag across it opens nothing.
        .onTapGesture(perform: open)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([place.name, place.sub].compactMap { $0 }.joined(separator: ", "))
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("Opens its page")
        .accessibilityAction { open() }
    }

    /// Its Place page, through the shell's opener, as a host's logo opens it.
    private func open() {
        guard let opener, let id = place.placeID else { return }
        let row = FollowRow(targetType: .place, targetId: id, name: place.name, kind: nil, picture: nil, pictureKind: nil)
        if opener.opens(row) { opener.open(row) }
    }
}

/// The places whose page this phone opened, newest last: a round of places to try puts them after the
/// rest (town-feed 23). Kept on the phone only.
/// ponytail: per phone; a table of opens when a second phone or Android needs the same order.
enum OpenedPlaces {
    private static let key = "openedPlaces"
    private static let keep = 200

    static var ids: [String] { UserDefaults.standard.stringArray(forKey: key) ?? [] }

    static func add(_ id: String?) {
        guard let id else { return }
        let ids = (ids.filter { $0 != id } + [id]).suffix(keep)
        UserDefaults.standard.set(Array(ids), forKey: key)
    }
}
