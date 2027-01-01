//
//  CardZoom.swift
//  Block Party — a Town card's Event page grows out of the card (a small one's picture) and shrinks back into it,
//  with a light tick, as Luma's do (BP app card-opens-luma 03; Jesse, 2026-12-14: "the animation that clicks when you open up a
//  card, I want that exact one"). Apple's zoom: each Town card is a source under its own key (the same
//  Event can show twice: the feed's repeats, Going under the Going page), the tap marks that key on the opener, and
//  the shell's Event page reads the mark once. Every other way in keeps the slide. A Newsroom's News card opens its
//  page the same way (BP app news 07; Jesse, 2026-12-31: "i want them to grow into the news card").
//

import SwiftUI

extension EnvironmentValues {
    /// The shell's zoom space: set over the shell's stack only, so the Town cards zoom and the gallery doesn't.
    @Entry var eventZoom: Namespace.ID? = nil
}

extension Opener {
    /// The Town card just tapped, for its page's zoom: its key, its Event, and when. A newer tap overwrites it; a
    /// second makes it stale. A double-tap like leaves one with no page, which goes stale unread.
    static let zoomFresh: TimeInterval = 1

    func markZoom(_ key: UUID, for id: String, at now: Date = .now) {
        zoomFrom = (key, id, now)
    }

    /// The tapped card's key when the mark is this Event's and fresh. A read only, so a page built twice zooms twice.
    func zoom(for id: String, at now: Date = .now) -> UUID? {
        guard let mark = zoomFrom, mark.id == id, now.timeIntervalSince(mark.at) < Self.zoomFresh else { return nil }
        return mark.key
    }
}

extension View {
    /// A Town card, or a small one's picture, as its page's zoom source, cut to its corner even at rest; nothing
    /// outside the shell.
    func cardZoomSource(_ key: UUID, corner: CGFloat) -> some View {
        modifier(CardZoomSource(key: key, corner: corner))
    }
}

private struct CardZoomSource: ViewModifier {
    let key: UUID
    let corner: CGFloat
    @Environment(\.eventZoom) private var space

    func body(content: Content) -> some View {
        // The space never changes under a card, so the branch never flips.
        if let space {
            content.matchedTransitionSource(id: key, in: space) {
                $0.clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
            }
        } else {
            content
        }
    }
}

/// The shell's Event page or News page: zoomed out of the card tapped, with one light tick as it opens; else the slide.
struct ZoomedPage<Page: View>: View {
    let page: Page
    @Environment(\.eventZoom) private var space
    /// Read once: a page back from one on top, or put back after a restart, never zooms or ticks again.
    @State private var key: UUID?
    @State private var ticked = false

    var body: some View {
        Group {
            if let key, let space {
                page.navigationTransition(.zoom(sourceID: key, in: space))
            } else {
                page
            }
        }
        .onAppear {
            guard !ticked, key != nil else { return }
            ticked = true
            Haptics.light()
        }
    }

    init(id: String, opener: Opener, @ViewBuilder page: () -> Page) {
        self.page = page()
        _key = State(initialValue: opener.zoom(for: id))
    }
}
