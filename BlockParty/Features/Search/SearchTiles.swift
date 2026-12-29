//
//  SearchTiles.swift
//  Block Party — Search's photo tiles (BP app backlog 89): with nothing typed, the pills' five pages as photo tiles
//  under the map (backlog 130), as Nextdoor's Search has them, the Event calendar standing two rows tall at the left.
//  A tile's photo fills it and fades from its foot into its own dark, its word at the foot's left; each tile wears one
//  of its photos a day, all five changing at the town's midnight. A tap pushes that pill's page (`SearchTilePage`): the
//  back arrow, that pill's own search field (backlog 137) and what it holds.
//
//  Reference: Nextdoor's Search (BP app `references/search-tiles/ref-nextdoor.jpg`); the mock Jesse passed,
//  `references/search-tiles/mock.html#e` (round 8, "yes to all add to build list", 2026-12-20); the pages' field from
//  `references/search-only-tiles/` ("yes to all", 2026-12-25); filling the page down to the tab bar from
//  `references/search-full-page/` (backlog 148, 2026-12-28).
//

import SwiftUI

nonisolated extension SearchMetric {
    /// Under the map (BP app backlog 130).
    static let tilesTop: CGFloat = 16
    /// Two across, 10 pt apart, three rows filling the page down to the tab bar (BP app backlog 148; Jesse, 2026-12-28:
    /// "the event calendar tiles just fill up all the way down to the tab bar"): 136 pt a row on a 402 x 874 pt phone.
    static let tileGap: CGFloat = 10
    /// Never shorter than backlog 89's tiles: a small phone, or large text over them, scrolls instead.
    static let tileLeast: CGFloat = 72
    static let tileRows: CGFloat = 3

    /// A short tile's height in a page with `room` for all three rows.
    static func tile(in room: CGFloat) -> CGFloat {
        max((room - (tileRows - 1) * tileGap) / tileRows, tileLeast)
    }

    /// The Event calendar's: two rows and the gap.
    static func tallTile(_ tile: CGFloat) -> CGFloat { tile * 2 + tileGap }
    /// The word: 14 pt in, 12 from the right, 12 pt off the foot (14 on the tall tile), 20 pt (22 on the tall tile).
    static let tileWordLead: CGFloat = 14
    static let tileWordTrail: CGFloat = 12
    static let tileWordFoot: CGFloat = 12
    static let tallTileWordFoot: CGFloat = 14
    static let tileWord: CGFloat = 20
    static let tallTileWord: CGFloat = 22
    /// From the header's foot to the content at rest: the field's foot, with no pills under it.
    static let fieldFoot: CGFloat = sportsTitle + sportsFieldTop + sportsFieldHeight
    /// A tile's page: its field under the back arrow's bar, on the very spot Search's own field has.
    static let tileFieldTop: CGFloat = sportsTitle + sportsFieldTop - PageMetric.bar
    /// Under that field, the first of the rows the typed words find.
    static let tileResultsTop: CGFloat = 14
}

/// A tile's photos, one a day, and how each sits in its tile.
nonisolated enum SearchTile {
    struct Photo: Equatable {
        /// `search-tile-<name>.jpg` in the app; its foot colour is `Hue.searchTileFoot[name]`.
        let name: String
        /// Where the photo is held when its tile cuts it, as CSS's `object-position`: 0 the left or top, 1 the right or foot.
        let x: CGFloat
        let y: CGFloat
    }

    /// Each pill's photos, first to last (the ticket's table). The dusk shot waits for its photographer's yes.
    static func photos(_ chip: SearchChip) -> [Photo] {
        switch chip {
        case .all: []
        case .calendar: [Photo(name: "calendar-fair", x: 0.5, y: 0.5), Photo(name: "calendar-parade", x: 0.5, y: 0.5)]
        case .businesses: [Photo(name: "businesses-baskets", x: 0.5, y: 0.15), Photo(name: "businesses-middy", x: 0.4, y: 0.08),
                           Photo(name: "businesses-badhabit", x: 0.5, y: 0.12)]
        case .sports: [Photo(name: "sports-goalie", x: 0.5, y: 0.28), Photo(name: "sports-dunk", x: 0.5, y: 0.12),
                       Photo(name: "sports-football", x: 0.5, y: 0.12)]
        case .schools: [Photo(name: "schools-bus", x: 0.5, y: 0.18), Photo(name: "schools-sju", x: 0.5, y: 0.15),
                        Photo(name: "schools-sjcs", x: 0.5, y: 0.45)]
        case .events: [Photo(name: "events-rocktoberfest", x: 0.5, y: 0.92), Photo(name: "events-stone", x: 0.5, y: 0.38),
                       Photo(name: "events-bingo", x: 0.5, y: 0.3)]
        }
    }

    /// Town midnight on Jan 1, 2026: day 0.
    private static let firstDay = Town.gregorian.date(from: DateComponents(year: 2026, month: 1, day: 1))!

    /// The town's day count: the same all day, one more at each of the town's midnights. Counted between town midnights,
    /// as `ordinality(of: .day, in: .era)` stepped at midnight in Greenwich, 6 PM in St. Joseph.
    static func day(_ now: Date) -> Int {
        Town.gregorian.dateComponents([.day], from: firstDay, to: Town.gregorian.startOfDay(for: now)).day ?? 0
    }

    /// The photo a tile wears on `now`'s day: the day count round its photos, so every tile changes at midnight, in step.
    static func photo(_ chip: SearchChip, on now: Date) -> Photo? {
        let photos = photos(chip)
        guard !photos.isEmpty else { return nil }
        // Never negative, for a clock set before day 0.
        return photos[(day(now) % photos.count + photos.count) % photos.count]
    }
}

/// The tiles: the pills worth showing, All left out. With all five the Event calendar stands tall at the left,
/// Businesses and Sports at its right, Schools and Events under; with fewer they fill two columns in order. They take
/// the height the page has left.
struct SearchTiles: View {
    let now: Date
    @Environment(SearchModel.self) private var model

    var body: some View {
        GeometryReader { box in
            grid(SearchMetric.tile(in: box.size.height))
        }
        .frame(minHeight: SearchMetric.tileRows * SearchMetric.tileLeast + (SearchMetric.tileRows - 1) * SearchMetric.tileGap)
        .padding(.horizontal, SearchMetric.side)
        .padding(.top, SearchMetric.tilesTop)
    }

    private func grid(_ height: CGFloat) -> some View {
        let chips = model.chips.filter { $0 != .all }
        return Group {
            if chips.first == .calendar, chips.count == 5 {
                VStack(spacing: SearchMetric.tileGap) {
                    HStack(alignment: .top, spacing: SearchMetric.tileGap) {
                        tile(chips[0], SearchMetric.tallTile(height), tall: true)
                        VStack(spacing: SearchMetric.tileGap) {
                            tile(chips[1], height)
                            tile(chips[2], height)
                        }
                    }
                    HStack(spacing: SearchMetric.tileGap) {
                        tile(chips[3], height)
                        tile(chips[4], height)
                    }
                }
            } else {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: SearchMetric.tileGap), count: 2),
                          spacing: SearchMetric.tileGap) {
                    ForEach(chips, id: \.self) { tile($0, height) }
                }
            }
        }
    }

    private func tile(_ chip: SearchChip, _ height: CGFloat, tall: Bool = false) -> some View {
        PhotoTile(chip: chip, photo: SearchTile.photo(chip, on: now), height: height, tall: tall)
    }
}

/// One tile: its photo filling it, faded from the foot into the photo's own dark, the pill's word over the foot. It
/// takes the Picture press and pushes its pill's page.
private struct PhotoTile: View {
    let chip: SearchChip
    let photo: SearchTile.Photo?
    let height: CGFloat
    let tall: Bool
    @Environment(\.dynamicTypeSize) private var typeSize

    private var foot: Color { photo.flatMap { Hue.searchTileFoot[$0.name] } ?? Hue.poster }

    var body: some View {
        NavigationLink(value: chip) {
            ZStack(alignment: .bottomLeading) {
                foot
                if let photo { FocusedPhoto(photo: photo).pictureGrows() }
                LinearGradient(stops: fade, startPoint: .bottom, endPoint: .top)
                Text(chip.title)
                    .font(.tileWord(tall ? SearchMetric.tallTileWord : SearchMetric.tileWord))
                    .foregroundStyle(.white)
                    // "Event calendar" fills its tile to the point on a 393 pt phone, so a narrower one shrinks it a
                    // little; large text takes its second line.
                    .lineLimit(typeSize > .large ? 2 : 1)
                    .minimumScaleFactor(0.9)
                    .padding(.leading, SearchMetric.tileWordLead)
                    .padding(.trailing, SearchMetric.tileWordTrail)
                    .padding(.bottom, tall ? SearchMetric.tallTileWordFoot : SearchMetric.tileWordFoot)
            }
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .clipShape(RoundedRectangle(cornerRadius: Radius.tile, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: Radius.tile, style: .continuous))
        }
        .buttonStyle(.press(.picture(corner: Radius.tile)))
        .accessibilityLabel(chip.title)
    }

    /// The mock's fade: on a short tile the photo's dark at the foot, 66% at 30% of the way up, gone by 70%; on the
    /// tall one 70% a fifth of the way up, gone by half.
    private var fade: [Gradient.Stop] {
        let (mid, at, gone) = tall ? (0.7, 0.2, 0.52) : (0.66, 0.3, 0.7)
        return [.init(color: foot, location: 0), .init(color: foot.opacity(mid), location: at),
                .init(color: foot.opacity(0), location: gone)]
    }
}

/// A bundled photo filling its frame, held at its `x`, `y` as CSS's `object-position` holds it.
private struct FocusedPhoto: View {
    let photo: SearchTile.Photo

    var body: some View {
        GeometryReader { box in
            if let image = UIImage(named: "search-tile-\(photo.name).jpg"), image.size.width > 0, image.size.height > 0 {
                let scale = max(box.size.width / image.size.width, box.size.height / image.size.height)
                let shown = CGSize(width: image.size.width * scale, height: image.size.height * scale)
                Image(uiImage: image)
                    .resizable()
                    .frame(width: shown.width, height: shown.height)
                    .offset(x: -(shown.width - box.size.width) * photo.x, y: -(shown.height - box.size.height) * photo.y)
                    .frame(width: box.size.width, height: box.size.height, alignment: .topLeading)
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - The page a tile opens

/// A tile's page, pushed from the right as every page is: the app's top bar with the tile's word and the back arrow,
/// that pill's search field under it, staying while the page scrolls (backlog 137), and what the pill holds. Typed
/// words find only what is under that pill; Cancel puts the page back. Sports and Schools stay dark. The Event
/// calendar has its own search.
struct SearchTilePage: View {
    let chip: SearchChip

    var body: some View {
        if chip == .calendar { EventCalendarPage(title: chip.title) } else { SearchFieldPage(chip: chip) }
    }
}

private struct SearchFieldPage: View {
    let chip: SearchChip
    /// This page's own words: Search's stay as they were.
    @State private var words = ""
    @State private var searching = false
    @FocusState private var fieldFocused: Bool
    @State private var tilt = PhoneTilt()
    /// How far the page has scrolled under its header, up to the soft edge's height, as Search's.
    @State private var scrolled = BarTravel()
    /// The page's bottom safe area, for the logo wall's bottom edge.
    @State private var foot: CGFloat = 0
    @Environment(SearchModel.self) private var model
    @Environment(Opener.self) private var opener
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// From the field's foot to the page. On the whole page, never on its parts: a padding on several rows at once is
    /// added to each. The discs count their 24 pt from the header's foot, not the field's.
    private var pageTop: CGFloat {
        typed ? SearchMetric.tileResultsTop : chip.isDark ? SearchMetric.headBottom : 0
    }

    private var typed: Bool { !words.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    var body: some View {
        ZStack(alignment: .top) {
            SearchGround(dark: chip.isDark).ignoresSafeArea()
            page
            // Read before the page it lies over: Back, then the field.
            header.accessibilitySortPriority(1)
        }
        .environment(\.colorScheme, chip.isDark ? .dark : scheme)
        .following(tilt)
        .toolbar(.hidden, for: .navigationBar)
        .onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.bottom } action: { foot = $0 }
        .onChange(of: fieldFocused) { _, focused in
            if focused { searching = true }
        }
        // A page pushed over this one takes the keyboard down with it.
        .onChange(of: opener.path.count) { fieldFocused = false }
        #if DEBUG
        .onAppear {
            guard let debug = LaunchFlags.value(.searchTileWords), words.isEmpty else { return }
            words = debug
            searching = true
        }
        #endif
    }

    private var header: some View {
        VStack(spacing: 0) {
            // The header's one ground is behind both.
            PageBar(title: chip.title, ground: .clear) { dismiss() }
            SearchField(head: .of(chip), words: $words, searching: searching, focused: $fieldFocused,
                        submit: submit, cancel: cancel)
                .padding(.top, SearchMetric.tileFieldTop)
        }
        .padding(.bottom, SearchMetric.headBottom)
        // The header keeps its own touches: a logo that has slid under it takes none.
        .background { Color.clear.contentShape(Rectangle()) }
        .searchHeaderGround(dark: chip.isDark, scrolled: scrolled)
    }

    private var page: some View {
        // Its own stack, so the page the words replace leaves and comes back as Search's does.
        ZStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    if typed {
                        SearchResults(chip: chip, words: $words, typing: fieldFocused, submit: submit)
                    } else {
                        content
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, SearchMetric.fieldFoot + pageTop)
                .padding(.bottom, SearchMetric.tabBarClearance)
            }
            .scrollDismissesKeyboard(.immediately)
            .onScrollGeometryChange(for: CGFloat.self) { $0.contentOffset.y + $0.contentInsets.top } action: { _, y in
                let shown = min(max(y, 0), SearchMetric.softEdge)
                if scrolled.points != shown { scrolled.points = shown }
            }
            .id(typed)
            .transition(.asymmetric(insertion: .opacity.combined(with: .offset(y: SearchMetric.enterRise)),
                                    removal: .identity))
        }
        .animation(reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 1), value: typed)
        .onChange(of: typed) { scrolled.points = 0 }
    }

    private func submit() {
        let said = words.trimmingCharacters(in: .whitespacesAndNewlines)
        if !said.isEmpty { model.remember(SearchModel.queryID(said)) }
        fieldFocused = false
    }

    private func cancel() {
        searching = false
        words = ""
        fieldFocused = false
    }

    @ViewBuilder private var content: some View {
        switch chip {
        case .businesses: LogoWall(items: model.row(.business), head: SearchMetric.fieldFoot, foot: foot)
        case .sports: SportsGrid()
        case .schools: SchoolsGrid()
        case .events: KindShelves(kind: .event)
        case .all, .calendar: EmptyView()
        }
    }
}

/// A kind's rows, one per group its items name (the Events pill's), each titled, as the pill showed them in place.
private struct KindShelves: View {
    let kind: SearchItem.Kind
    @Environment(SearchModel.self) private var model

    var body: some View {
        let items = model.row(kind)
        let title = SearchPage.sectionTitle(kind)
        let groups = items.reduce(into: [String]()) { if !$0.contains($1.group ?? title) { $0.append($1.group ?? title) } }
        // Opened before any is read: a row's shapes, never a blank page (design.md, Loading).
        if groups.isEmpty && model.isLoading(kind) {
            ShelfSkeleton(kind: kind)
                .padding(.top, SearchMetric.titleTop)
        }
        ForEach(groups, id: \.self) { group in
            let shelf = items.filter { ($0.group ?? title) == group }
            if model.isLoading(kind) {
                ShelfTitle(title: group, shelf: nil)
                ShelfSkeleton(kind: kind)
            } else {
                ShelfTitle(title: group, shelf: SearchShelf(kind: kind, title: group, items: shelf))
                Shelf(kind: kind, items: shelf)
            }
        }
    }
}
