//
//  SearchAtRest.swift
//  Block Party — Search with nothing typed under All (BP app five-tabs 04): a row named for the part
//  of the day ("This morning", "Tonight") of today's Events and the places open now, the Schools'
//  crests (school-search 01), New in St. Joseph (the week's new Events, each with a New tag), then
//  Around town, Instagram's Explore grid of what's around town, dealt again each visit. Everything
//  comes from real things: the Town feed's Events, and the places and schools Search already reads.
//
//  Reference: the five-tabs mock's round 2, "Search, 9 AM" and "Search, 6 PM" (Jesse: "okay",
//  2026-11-01, https://claude.ai/artifact/29BVrCrrQ3WeWhS3egMozR), and Instagram's Explore
//  (BP app `references/five-tabs/refs/r2/Instagram-explore-search-grid-*`).
//

import SwiftUI

nonisolated extension SearchMetric {
    /// Between Around town's tiles, edge to edge as Instagram's Explore (the mock's 2).
    static let exploreGap: CGFloat = 2
    /// The New tag: the mock's 8 in from the photo's corner, 20 tall, 7 either side of the word.
    static let newTagInset: CGFloat = 8
    static let newTagHeight: CGFloat = 20
    static let newTagPad: CGFloat = 7
}

struct SearchAtRest: View {
    /// Around town's shuffle, kept by the page for the visit.
    let seed: UInt64
    @Environment(SearchModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.displayScale) private var displayScale
    /// Around town's width, for the photos it reads ahead.
    @State private var width: CGFloat = 0

    var body: some View {
        // Each minute, so "This morning" turns into "This afternoon" and an Event that started says Now.
        TimelineView(.everyMinute) { context in
            let now = context.date
            let loading = !(model.eventsLoaded && model.placesLoaded)
            VStack(alignment: .leading, spacing: 0) {
                let happening = model.happening(at: now)
                row(SearchModel.dayPart(now).title, happening, loading: loading)
                schools
                let fresh = model.fresh(at: now, without: happening)
                let allFresh = model.fresh(at: now, without: happening, all: true)
                // The › only when its page holds more than the row.
                row("New in \(Town.everyday)", fresh, loading: loading, new: true,
                    more: allFresh.count > fresh.count ? allFresh : nil)
                around(loading: loading)
            }
            // The page's width, which Around town's blocks fill edge to edge, for the photos it reads ahead. Never
            // past the screen's: the page first measures 1094 pt, and photos read that big came on late.
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { new in
                let screen = (UIApplication.shared.connectedScenes.first { $0 is UIWindowScene } as? UIWindowScene)?
                    .screen.bounds.width ?? new
                width = min(new, screen)
            }
        }
    }

    /// A sideways row of photo cards; shimmering while it's read, gone when it has nothing.
    @ViewBuilder
    private func row(_ title: String, _ items: [SearchItem], loading: Bool, new: Bool = false,
                     more: [SearchItem]? = nil) -> some View {
        if loading {
            ShelfTitle(title: title, shelf: nil, chevron: false)
            ShelfSkeleton(kind: .event)
        } else if !items.isEmpty {
            ShelfTitle(title: title, shelf: more.map { SearchShelf(kind: .event, title: title, items: $0) },
                       chevron: more != nil)
            Shelf(kind: .event, items: items, new: new)
        }
    }

    /// The Schools row: each school's crest bare as a business logo, Kennedy first, on the first screen
    /// (the mock Jesse picked, look A). "Schools ›" opens the Schools chip, the one page of every school
    /// (Jesse, 2026-11-16, school-search 10: "schools will have thier own tab in search").
    @ViewBuilder
    private var schools: some View {
        let crests = model.row(.school)
        if model.isLoading(.school) || !crests.isEmpty {
            ShelfTitle(title: SearchPage.sectionTitle(.school), shelf: nil) {
                SearchPage.pick(.schools, in: model, reduceMotion: reduceMotion)
            }
            Group {
                if model.isLoading(.school) {
                    ShelfSkeleton(kind: .school)
                        .transition(.opacity)
                } else {
                    Shelf(kind: .school, items: crests)
                        .transition(.opacity)
                }
            }
            // The shimmering crests cross-fade into the schools (design.md, Loading).
            .animation(Motion.smooth, value: model.isLoading(.school))
        }
    }

    @ViewBuilder
    private func around(loading: Bool) -> some View {
        let tiles = loading ? [] : model.aroundTown(seed: seed)
        if loading || !tiles.isEmpty {
            ShelfTitle(title: "Around town", shelf: nil, chevron: false)
            LazyVStack(spacing: SearchMetric.exploreGap) {
                if loading {
                    ExploreBlock(tallLeading: false) {
                        ForEach(0..<ExploreBlock.tiles, id: \.self) { _ in SkeletonBlock(cornerRadius: 0) }
                    }
                    .shimmering()
                    .accessibilityLabel("Loading")
                } else {
                    let blocks = Self.blocks(tiles)
                    ForEach(Array(blocks.enumerated()), id: \.offset) { i, block in
                        // The tall tile on the right first, then the left, as Instagram's.
                        ExploreBlock(tallLeading: i % 2 == 1) {
                            ForEach(block) { ExploreTile(item: $0) }
                        }
                        // The photos of the blocks below come in before they scroll on (BP app tab-lag 03).
                        .onAppear { read(blocks, after: i) }
                    }
                }
            }
            // The first blocks' photos as soon as the tiles are dealt, while the shelves above are on screen: no
            // block lays out until Around town scrolls near, and on the iPhone a fast flick down then met 20 blank.
            .onChange(of: [width, CGFloat(tiles.count)], initial: true) { read(Self.blocks(tiles), after: -1) }
        }
    }

    /// Around town's tiles in blocks of five.
    private static func blocks(_ tiles: [SearchItem]) -> [[SearchItem]] {
        stride(from: 0, to: tiles.count, by: ExploreBlock.tiles).map { Array(tiles[$0 ..< $0 + ExploreBlock.tiles]) }
    }

    private func read(_ blocks: [[SearchItem]], after index: Int) {
        FeedReadAhead.read(count: blocks.count, after: index, width: width, scale: displayScale) {
            ExploreBlock.pictures(blocks[$0], width: width)
        }
    }
}

/// Instagram's Explore block: three columns of square tiles, one of them two squares tall beside
/// four squares, all `SearchMetric.exploreGap` apart. Its first subview is the tall one.
struct ExploreBlock: Layout {
    nonisolated static let tiles = 5
    let tallLeading: Bool

    private nonisolated static func side(_ width: CGFloat) -> CGFloat { max(0, (width - 2 * SearchMetric.exploreGap) / 3) }

    /// The photos a block `width` points wide draws: its first tile two squares tall, the rest square, a flyer
    /// whole (BP app tab-lag 03). A tile with no photo shows its logo, which Search reads up front.
    static func pictures(_ block: [SearchItem], width: CGFloat) -> FeedPictures {
        let side = Self.side(width)
        var pictures = FeedPictures(height: 2 * side + 2 * SearchMetric.exploreGap)
        for (index, item) in block.enumerated() {
            let box = CGSize(width: side, height: index == 0 ? 2 * side + SearchMetric.exploreGap : side)
            switch item.photo {
            case .saved(let picture): pictures.photos.append(.init(url: picture.url, box: box))
            case .card(let source):
                if let url = source.url { pictures.photos.append(.init(url: url, box: box, fit: item.card?.whole == true)) }
            case .bundled, nil: break
            }
        }
        return pictures
    }

    nonisolated func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 0
        return CGSize(width: width, height: 2 * Self.side(width) + SearchMetric.exploreGap)
    }

    nonisolated func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let side = Self.side(bounds.width), step = side + SearchMetric.exploreGap
        let tallX: CGFloat = tallLeading ? 0 : 2 * step
        let squares: [CGFloat] = tallLeading ? [step, 2 * step] : [0, step]
        var frames = [CGRect(x: tallX, y: 0, width: side, height: side + step)]
        for y in [0, step] { for x in squares { frames.append(CGRect(x: x, y: y, width: side, height: side)) } }
        for (view, frame) in zip(subviews, frames) {
            view.place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
                       proposal: ProposedViewSize(frame.size))
        }
    }
}

/// One of Around town's photos: it opens what it shows, an Event's page or a business's, the photo
/// growing into the page's top photo as from a food card.
private struct ExploreTile: View {
    let item: SearchItem
    @Environment(SearchModel.self) private var model
    @Environment(BusinessOpener.self) private var opener
    @State private var frame = FrameBox()

    var body: some View {
        // A logo in place of a photo keeps its squish (framed-card 04).
        OpenButton(item: item, press: item.photo != nil ? .picture(corner: 0) : .squish, tap: tap) {
            SearchPhoto(item: item)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .opacity(opener.isAway(item, from: frame.rect) ? 0 : 1)
                .animation(nil, value: opener.isAway(item))
                .contentShape(Rectangle())
                .trackFrame(frame)
        }
        .accessibilityLabel([item.name, item.line(.now)].compactMap { $0 }.joined(separator: ", "))
    }

    private func tap() {
        model.remember(item.id)
        guard item.opens else { return }
        opener.open(item, from: .tile(item, box: frame.rect, radius: 0))
    }
}

/// New in St. Joseph's tag: "New" in ink on the exact BP yellow, as the mock drew it.
struct NewTag: View {
    var body: some View {
        Text("New")
            .font(.sansBold(11))
            .foregroundStyle(Hue.ink)
            .padding(.horizontal, SearchMetric.newTagPad)
            .frame(height: SearchMetric.newTagHeight)
            .background(Hue.brandDisc, in: RoundedRectangle(cornerRadius: Radius.newTag, style: .continuous))
            .padding(SearchMetric.newTagInset)
            .accessibilityHidden(true)
    }
}
