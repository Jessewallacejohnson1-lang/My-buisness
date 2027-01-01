//
//  BlockPartyMetrics.swift
//  Block Party — design tokens (radii, elevation, card style)
//

import SwiftUI

/// Canonical corner radius scale.
enum Radius {
    nonisolated static let button: CGFloat = 12
    static let tile: CGFloat = 16
    static let card: CGFloat = 20

    /// Search, measured from its References (mockup v7, 2026-10-02): iOS's search field
    /// and the round result avatars' squares (10), Photoroom's logo squares (11), and
    /// Airbnb's photo cards (13).
    static let searchField: CGFloat = 10
    static let logoTile: CGFloat = 11
    static let photoCard: CGFloat = 13
    /// Adjust's strip of a post's photos: Instagram's small rounded squares (BP app backlog 32, the mock's 8).
    static let adjustThumb: CGFloat = 8
    /// A place's Event row's price tag ("Free", "$5 cover"): the profile-left mock's `.t1 em` (BP app profile-left 05).
    static let priceTag: CGFloat = 6
    /// A business page's kind chip, Nextdoor's 8, and its About pill's 22 (BP app backlog 67).
    static let kindChip: CGFloat = 8
    static let aboutPill: CGFloat = 22
    /// A business's News as a post, its photo and Strip one card (BP app post-card 02, the approved mock's 22).
    static let postCard: CGFloat = 22

    /// The Town's Event of the day poster: DICE's card corner (the approved Round 3 page, BP app
    /// event-card 03), tighter than a Town card's 20, as a printed poster's is.
    static let poster: CGFloat = 10

    /// The hello pill open into a count's Events, and each row's photo: the approved Figma L2 (BP app hello-drop 10).
    static let helloList: CGFloat = 28
    static let helloRowPhoto: CGFloat = 10

    /// Settings' white cards and their rows' icon squares, Luma's (BP app backlog 92, `references/settings-luma/SPEC.md`).
    static let settingsCard: CGFloat = 26
    static let settingsIcon: CGFloat = 7
    /// Appearance's small pages and the block in each, the mock's (BP app settings-appearance 02).
    static let modePicture: CGFloat = 16
    static let modeBlock: CGFloat = 9

    /// A school page's cards, Apple Sports' league page as the picked mock draws them (BP app
    /// school-search 05, version 2; measured off Apple's own frame they come out nearer 26).
    static let schoolCard: CGFloat = 30
    /// Search's Event calendar, the picked day's card: the Sports mock's card, as the approved mock draws it
    /// (BP app five-tabs 10).
    static let dayCard: CGFloat = 30
    /// The share card and the picture in it, measured off Luma's (BP app framed-card 09,
    /// `references/share-card-simpler/SPEC.md`).
    static let shareCard: CGFloat = 20.5
    static let shareFace: CGFloat = 10.5
    /// A Town feed News card, Nextdoor's local news card's corners (BP app news 02, `references/news-small-big/`).
    static let newsCard: CGFloat = 12
    /// A small card's host face, Luma's rounded square (BP app town-feed 87, measured off `references/small-cards/luma-upcoming.jpg`).
    static let hostSquare: CGFloat = 3.5
    /// The Phone and Code steps' boxes, measured off Hinge's (BP app onboarding 44 and 45,
    /// `references/phone-hinge/SPEC.md`, `references/code-hinge/SPEC.md`).
    static let hingeBox: CGFloat = 20.3
    static let hingeDigit: CGFloat = 18.3
    static let faceShare: CGFloat = 0.5
}

/// The single elevation in the system — one soft, neutral lift. Everything else
/// stays flat, leaning on fill + the hairline border instead.
struct CardShadow: ViewModifier {
    func body(content: Content) -> some View {
        content.shadow(color: .black.opacity(0.06), radius: 10, x: 0, y: 4)
    }
}

extension View {
    // MARK: The Meetup pill (`MeetupPillStyle`)

    /// The pill's two shadows (Figma "Meetup depth"): black 30%, 1.5 pt down, 3 pt blur where
    /// it touches the page, and black 22%, 8 pt down, 24 pt blur that lifts it. Pressed they
    /// pull in, to 1 pt / 2 pt and 3 pt / 10 pt at 16%. Each falls from its own copy of the
    /// capsule, so the wide one doesn't blur the tight one too. Figma's blur is twice
    /// SwiftUI's radius.
    /// `strength`: the light buttons (Town's grey X, the yellow share) cast a lighter shadow (event-card 06).
    func meetupPillDepth(pressed: Bool, strength: Double = 1) -> some View {
        background {
            ZStack {
                Capsule().shadow(color: .black.opacity(0.30 * strength), radius: pressed ? 1 : 1.5, x: 0, y: pressed ? 1 : 1.5)
                Capsule().shadow(color: .black.opacity((pressed ? 0.16 : 0.22) * strength), radius: pressed ? 5 : 12,
                                 x: 0, y: pressed ? 3 : 8)
            }
        }
    }

    // MARK: Map shadows (soft, diffuse — no hard dark edges)

    /// Floating chrome button: y=2, blur=8, 10% opacity (spec §8 — one clean elevation).
    func mapFloatShadow(pressed: Bool = false) -> some View {
        self.shadow(
            color: .black.opacity(pressed ? 0.14 : 0.10),
            radius: pressed ? 10 : 8,
            x: 0, y: 2
        )
    }
}
