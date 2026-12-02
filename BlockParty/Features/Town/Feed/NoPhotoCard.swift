//
//  NoPhotoCard.swift
//  Block Party — the short white card: Places to try after "all caught up" (`AfterTheBest`). Town cards with no photo
//  were this card until the Framed card took their place (BP app framed-card 01, `FramedCard.swift`).
//
//  History, from when it was the Town card with no photo (BP app references/no-photo-cards, Jesse 2026-10-30):
//  A card with no photo of the Event used to spend a whole photo-sized frame on the place's logo
//  over its backdrop, on ink, or on the place's cover (town-feed 40). It is a short white card now, Meetup's and Luma's
//  event rows in the white game card's edge and shadow: the place's logo on the left, the title,
//  when (or "News · 2d" for News) and its facts beside it. Jesse picked it over a post card, a logo
//  tile, a logo watermark and a yellow pill ("that looks harsh"). When was in a light grey pill over
//  the title until it moved under it in plain words, as on every Town card (Jesse, 2026-11-07, BP app
//  inside-cards 26). The heart and the row under the card stay the Event card's own.
//

import SwiftUI

struct NoPhotoCard: View {
    /// The place's logo; without one, the first letter of `name`.
    let logo: URL?
    let name: String
    let title: String
    var facts: String? = nil
    /// Off when the card lays the mark over itself as its own button (the place's page), leaving its room here.
    var drawsMark = true

    /// The round 7 mock's measures.
    enum Metric {
        static let mark: CGFloat = 56
        static let gap: CGFloat = 14
        static let vertical: CGFloat = 14
        static let horizontal: CGFloat = 16
        /// Between the title and the small line (the inside-cards 25 page's 3 pt).
        static let lineGap: CGFloat = 3
    }

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        HStack(spacing: Metric.gap) {
            if drawsMark {
                NoPhotoCardMark(logo: logo, name: name)
            } else {
                Color.clear.frame(width: Metric.mark, height: Metric.mark)
            }
            VStack(alignment: .leading, spacing: 0) {
                Text(title)
                    .font(.eventDisplay(19))
                    .lineSpacing(-1)
                    .foregroundStyle(Hue.ink.onLightCanvas)
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 2)
                    .fixedSize(horizontal: false, vertical: true)
                if let facts, !facts.isEmpty {
                    Text(facts)
                        .font(.sans(13))
                        .foregroundStyle(Hue.inkSecondary.onLightCanvas)
                        .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, Metric.lineGap)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, Metric.vertical)
        .padding(.horizontal, Metric.horizontal)
        .background(RoundedRectangle(cornerRadius: Radius.card, style: .continuous).fill(Hue.surface.onLightCanvas))
        // The white game card's hairline and soft shadow, so it stands off the paper.
        .overlay {
            RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
                .strokeBorder(.black.opacity(0.08), lineWidth: 0.5)
        }
        .shadow(color: .black.opacity(0.07), radius: 10, y: 6)
    }
}

/// The white card's mark: the place's logo, clear, with no disc or tile of its own (Jesse: "dont put
/// logo in its own card"), else the first letter on the light fill. Read as
/// whose it is.
struct NoPhotoCardMark: View {
    let logo: URL?
    let name: String

    var body: some View {
        Group {
            if let logo {
                LogoDisc(logo: logo, initial: initial, logoSide: NoPhotoCard.Metric.mark, letter: .sansSemibold(22),
                         fits: true, disc: false, blank: Hue.fill)
            } else {
                Avatar(nil, size: NoPhotoCard.Metric.mark, blank: .initial(name, font: 22))
            }
        }
        .frame(width: NoPhotoCard.Metric.mark, height: NoPhotoCard.Metric.mark)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(name)
    }

    private var initial: String {
        name.first(where: \.isLetter).map { String($0).uppercased() } ?? ""
    }
}

extension FeedCardItem {
    /// No photo of the Event, and not a game: the Framed card (framed-card 01). Its place's cover doesn't count
    /// (Jesse, 2026-11-04: "only photos of the event", BP app town-feed 40). A photo that fails to load
    /// keeps its photo card, as ink, so the feed never jumps (Jesse at Check-in 1).
    var isPhotoless: Bool { game == nil && (!image.isPhoto || coverOnly) }
}
