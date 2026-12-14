//
//  HappeningNow.swift
//  Block Party — "HAPPENING NOW" wherever an Event that isn't a game is on right now (BP app happening-now 08):
//  Apple's green dot, then semibold capitals with a little letter spacing, no box. Over a picture the words are
//  milk white, the picture showing through them, under a soft shadow so a pale sky can't swallow them; on a white
//  card, the small line's grey. Jesse at Check-in 2: "no pill just make the letters milk white transparent to
//  background and make sure they wont get lost if background is white". A game keeps its own "Live" chip.
//

import SwiftUI

struct HappeningNow: View {
    /// A game says plain "Now" until its score is live, then its "Live" chip (Jesse: "unless it's a sports game"):
    /// read from the Event, never passed by hand (BP app codebase-health-4 08). nil in a preview.
    var item: FeedCardItem?
    /// Over a photo, a flyer's blur or the poster's ink: milk white. false on a white card: grey.
    var onPicture = true

    private var game: Bool { item?.game != nil }

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        HStack(spacing: PhotoChip.dotGap) {
            Circle().fill(Hue.now).frame(width: 7, height: 7)
            Text(game ? "Now" : "Happening now")
                .font(.sansSemibold(12))
                .tracking(0.4)
                .textCase(game ? nil : .uppercase)
                .foregroundStyle(onPicture ? Color.white.opacity(0.85) : Hue.inkSecondary.onLightCanvas)
                // At accessibility sizes it may take a second line, never spilling past its card.
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? 2 : 1)
                .fixedSize(horizontal: !dynamicTypeSize.isAccessibilitySize, vertical: true)
        }
        .shadow(color: .black.opacity(onPicture ? 0.45 : 0), radius: 4, y: 1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(game ? "Now" : FeedWhenLine.now.spoken)
    }
}

#Preview {
    VStack(spacing: 16) {
        HappeningNow(item: nil)
        HappeningNow(item: nil, onPicture: false)
    }
    .padding()
    .background(Color.gray)
}
