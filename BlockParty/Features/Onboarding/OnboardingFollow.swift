//
//  OnboardingFollow.swift
//  Block Party — "Follow 3 or more places you like.", onboarding's step 8 (BP app onboarding 22, 26, 50): Spotify's
//  "Choose 3 or more artists" grid of the Town's Places and pages in rows of 3, on a night sky (measures in
//  BP app `references/follow-spotify/SPEC.md`). The ones with a spot in line (`follow_spot`) lead, further up when they
//  fit the interests just picked; then the rest that fit, busiest first. Following one pulls places like it up to right after it. The picks wait on the phone (`OnboardingStore.follows`) and go up once a signed-up account can
//  take them (`RealLifeActions.followOn`), as following needs one (follows spec).
//

import SwiftUI

/// One thing Follow 3 suggests: what to follow, how its tile reads, the interests it fits, what it is,
/// and how many upcoming Events it has, which is how popular it counts as.
struct FollowSuggestion: Identifiable, Equatable {
    let target: FollowTarget
    var name: String
    /// A school's team id or a page's slug, which `Town.schoolTypes` names; empty on a Place.
    var key = ""
    /// "Coffee shop", "School", "City government".
    let kind: String?
    /// Search's cut-out logo, bare with its own cast shadow: a Place's from Search, a school's crest.
    var logo: SearchLogo? = nil
    /// With no cut-out logo: a logo inset on white or a photo filling the circle.
    let picture: URL?
    /// A photo that fills Follow 3's circle ahead of any logo: its spot's, or its saved photo when it has no logo.
    var photo: URL? = nil
    /// Where it stands in line; nil for many.
    var line: FollowSpot? = nil
    /// What following it follows too: a school that is also a Place (Kennedy), whose News comes with the Place.
    var twin: FollowTarget? = nil
    var isLogo = true
    /// The Town's own page draws the app's Town logo.
    var isTown = false
    var interests: Set<String> = []
    /// What it is, from its kind alone (Coffee shops and `type:coffee_shop`, School, Campus): the places
    /// like it that following it pulls up (Jesse, 2026-11-02: "similar ones appear category wise").
    var categories: Set<String> = []
    var events = 0
    /// 18 and over (`places.adults_only`): for adults only.
    var adultsOnly = false
    /// A Thin place taken out (`POI.thinAt`, BP app thin-places 03): no circle of its own, but the search box finds it.
    var takenOut = false

    var id: FollowTarget { target }
    var isSchool: Bool { categories.contains("school") }
    /// On the Schools step rather than Follow 3 (onboarding 61): a school, or a team the step names.
    var schoolLike: Bool { isSchool || Town.schoolsStep.contains { $0.key == key } }
    /// A bar, brewery or distillery by its kind, not a bar and grill.
    var isBar: Bool { categories.contains("bars") && !categories.contains("dining") }
    /// Somebody under 18 never sees it in Follow 3: a bar by its kind, or a Place for 18 and over.
    var forAdults: Bool { isBar || adultsOnly }
    /// "CS" of "City of St. Joseph": the first two capitals that start a word, so "of" is skipped.
    var initials: String {
        String(name.split(separator: " ").compactMap { $0.first }.filter(\.isUppercase).prefix(2))
    }
}

enum FollowSuggestions {
    /// The interests a Place's kind (Google's type) fits on its own, before its Events say more.
    /// Any `_restaurant` is Food & dining and any `_store` Markets & shopping.
    static let kinds: [String: [String]] = [
        "coffee_shop": ["coffee"], "cafe": ["coffee"], "bakery": ["coffee", "dining"],
        "restaurant": ["dining"], "sandwich_shop": ["dining"], "ice_cream_shop": ["dining", "families_kids"],
        "bar": ["bars"], "pub": ["bars"], "wine_bar": ["bars"], "brewery": ["bars"], "cidery": ["bars"],
        "bar_and_grill": ["bars", "dining"],
        "market": ["markets"], "florist": ["markets"], "gift_shop": ["markets"], "butcher_shop": ["markets"],
        "garden_center": ["markets", "outdoors"], "farm": ["markets", "outdoors"],
        "park": ["outdoors"], "campground": ["outdoors"], "hiking_area": ["outdoors"],
        "bicycle_store": ["lakes_biking"], "marina": ["lakes_biking"], "beach": ["lakes_biking"],
        "gym": ["health"], "fitness_center": ["health"], "yoga_studio": ["health"], "spa": ["health"],
        "church": ["faith"], "place_of_worship": ["faith"],
        "art_gallery": ["art_theater"], "museum": ["art_theater"], "movie_theater": ["art_theater"],
        "performing_arts_theater": ["art_theater"],
        "library": ["books"], "book_store": ["books"],
        "bowling_alley": ["games", "play_sports"], "golf_course": ["play_sports"], "sports_complex": ["play_sports"],
        "day_care_center": ["families_kids"], "playground": ["families_kids"],
    ]

    /// How many places like it a follow pulls up, as Spotify adds about three artists.
    static let likeIt = 3
    /// The two rows under the one followed are already in sight: places like it come from further down,
    /// so a follow always shows something new rather than reshuffling what's on screen.
    static let rowsInSight = 2

    static func interests(ofKind type: String?) -> [String] {
        guard let type else { return [] }
        if let fit = kinds[type] { return fit }
        if type.hasSuffix("_restaurant") { return ["dining"] }
        if type.hasSuffix("_store") { return ["markets"] }
        return []
    }

    /// The Town's pages by what they are: its City's meetings, its own festivals, a college's campus.
    static func interests(ofPage page: TownPageRow) -> [String] {
        switch page.slug {
        case "city": ["town_meetings"]
        case "town": ["festivals"]
        default: page.kind == "College" ? ["campus"] : []
        }
    }

    /// Every Place, school and page (a school that is a Place too is one, the school's), each with the interests its kind fits and its upcoming Events
    /// bring (an Event is a Place's by its registry entry, a school's by its games and activities, a
    /// page's by the source it names), and how many Events it has.
    static func build(places: [POI], photos: [String: [PlacePicture]] = [:], schools: [LocalSchool],
                      pages: [TownPageRow], events: [UpcomingTags]) -> [FollowSuggestion] {
        var byPlace: [String: [UpcomingTags]] = [:], byTeam: [String: [UpcomingTags]] = [:],
            bySource: [String: [UpcomingTags]] = [:]
        for event in events {
            if let place = event.place { byPlace[place, default: []].append(event) }
            for team in Set(event.teams) { byTeam[team, default: []].append(event) }
            if let source = event.source { bySource[source, default: []].append(event) }
        }
        func with(_ s: FollowSuggestion, _ fit: [String], _ mine: [UpcomingTags]) -> FollowSuggestion {
            var s = s
            // A school fits no pick: its concert doesn't make it a Live music place (`ordered`).
            s.interests = s.isSchool ? [] : Set(fit + mine.flatMap { Interests.ofEvent($0.interests) })
            s.events = mine.count
            return s
        }
        var fromPlaces = places.map { poi in
            let fit = interests(ofKind: poi.primaryType)
            return with(FollowSuggestion(target: .init(type: .place, id: poi.id), name: placeName(poi.name),
                                         kind: poi.primaryType.flatMap(SearchModel.label),
                                         logo: poi.searchLogo.map { SearchLogo(placeId: poi.placeId ?? poi.id, row: $0) },
                                         picture: poi.logoURL,
                                         photo: photo(of: poi, live: poi.entryId.flatMap { photos[$0] } ?? []),
                                         line: poi.followSpot,
                                         categories: Set(fit + (poi.primaryType.map { ["type:\($0)"] } ?? [])),
                                         adultsOnly: poi.adultsOnly == true, takenOut: poi.thinAt != nil),
                        fit, poi.entryId.flatMap { byPlace[$0] } ?? [])
        }
        let fromSchools = schools.map { school in
            let crest = school.logoUrl.flatMap(URL.init(string:)), name = school.schoolName ?? school.name
            let place = fromPlaces.firstIndex { $0.name == name }.map { fromPlaces.remove(at: $0) }
            return with(FollowSuggestion(target: .init(type: .team, id: school.uuid), name: name,
                                         key: school.id, kind: "School", logo: place?.logo ?? school.crest,
                                         picture: crest, photo: place?.photo, line: place?.line,
                                         twin: place?.target,
                                         // A college is like a college too, not like a high school alone.
                                         categories: (place?.categories ?? []).union(["school"])),
                        [], byTeam[school.id] ?? [])
        }
        let fromPages = pages.map { page in
            let picture = page.picture.flatMap(URL.init(string:))
            let logo = page.pictureKind == "logo" ? picture : nil
            return with(FollowSuggestion(target: .init(type: .page, id: page.id), name: page.name, key: page.slug, kind: page.kind,
                                         // A page's logo (the City's) bare with its shadow, as a place's.
                                         logo: logo.map { SearchLogo(placeId: "page-\(page.id)", row: .init(url: $0, hue: 0, chroma: false)) },
                                         picture: picture, line: page.followSpot, isLogo: logo != nil, isTown: page.slug == "town",
                                         categories: [page.kind == "College" ? "campus" : page.kind == "School" ? "school" : "town"]),
                        interests(ofPage: page), page.sourceName.flatMap { bySource[$0] } ?? [])
        }
        return fromPlaces + fromSchools + fromPages
    }

    /// The photo that fills a place's circle: its spot's, while it is still one of the place's live photos (one taken
    /// down on request goes from here too), else the first of a place with no logo.
    static func photo(of poi: POI, live: [PlacePicture]) -> URL? {
        if let chosen = live.first(where: { $0.url == poi.followSpot?.photo }) { return chosen.url }
        return poi.searchLogo == nil && poi.logoURL == nil ? live.first?.url : nil
    }

    /// A place's name as its tile says it: Search's, without a trailing "Inc".
    static func placeName(_ name: String) -> String {
        SearchModel.shown(name).replacing(/,? Inc\.?$/, with: "")
    }

    /// How many of the tiles are followed: one that follows two things counts once.
    static func followed(_ all: [FollowSuggestion], _ follows: [FollowTarget]) -> Int {
        all.count { follows.contains($0.target) }
    }

    /// The first circles, which hold the mix, and the most food among them (a guess; BP app community-value spec).
    static let mixed = 12
    static let mostFood = 5
    /// What the mix has one at least of.
    static let mix: Set = ["food", "shop", "help", "outdoors", "learn"]

    /// The grid before a search, every place in it: the line first (`follow_spot`; the places that give the Town the
    /// most, BP app community-value 04), one that fits a pick at its `fit`, the rest at their `spot`; then what fits
    /// the picks, then the rest, each of those two busiest first (Jesse, 2026-11-02: "show popular ones first"), A to
    /// Z between equals. Schools are left out: they have a step of their own next (onboarding 61).
    /// Somebody under 18 gets no bar and no 18+ Place at all, so search and a follow's pull, which work over this
    /// order, never show one either (BP app owner-judge 07).
    static func ordered(_ all: [FollowSuggestion], picked: [String], under18: Bool = false) -> [FollowSuggestion] {
        let all = all.filter { !$0.schoolLike && !(under18 && $0.forAdults) }
        let picks = Set(picked)
        let fits = { (s: FollowSuggestion) in !s.interests.isDisjoint(with: picks) }
        let spot = { (s: FollowSuggestion) in (fits(s) ? s.line?.fit : nil) ?? s.line?.spot }
        let rank = { (s: FollowSuggestion) in spot(s) != nil ? 1 : fits(s) ? 2 : 3 }
        let sorted = all.sorted { a, b in
            let ra = rank(a), rb = rank(b)
            if ra != rb { return ra < rb }
            if ra == 1, let sa = spot(a), let sb = spot(b), sa != sb { return sa < sb }
            if a.events != b.events { return a.events > b.events }
            return a.name.localizedCaseInsensitiveCompare(b.name) == .orderedAscending
        }
        let line = sorted.prefix { rank($0) == 1 }
        return mixing(Array(line)) + sorted.dropFirst(line.count)
    }

    /// The line with its mix: the first 12 hold one at least of each group there is, five food at most and none that is
    /// `late`. Whatever it passes over follows in its order.
    private static func mixing(_ line: [FollowSuggestion]) -> [FollowSuggestion] {
        var rest = line, first: [FollowSuggestion] = []
        while first.count < mixed {
            let here = Set(first.compactMap(\.line?.group))
            let missing = mix.intersection(rest.filter { $0.line?.late != true }.compactMap(\.line?.group)).subtracting(here)
            let fullOfFood = first.count { $0.line?.group == "food" } >= mostFood
            let tight = mixed - first.count <= missing.count
            guard let i = rest.firstIndex(where: {
                let group = $0.line?.group
                return $0.line?.late != true && !(fullOfFood && group == "food") && (!tight || missing.contains(group ?? ""))
            }) else { break }
            first.append(rest.remove(at: i))
        }
        return first + rest
    }

    /// Following `target` pulls up to `likeIt` places like it (sharing a category, most in common first,
    /// then busiest) from below the two rows in sight to right after it, as Spotify adds artists after
    /// the one you pick. Places above it, in sight and already followed stay put. `moved` is what was
    /// pulled.
    static func pull(_ order: [FollowSuggestion], after target: FollowTarget,
                     follows: Set<FollowTarget>) -> (order: [FollowSuggestion], moved: [FollowTarget]) {
        guard let i = order.firstIndex(where: { $0.target == target }) else { return (order, []) }
        let tapped = order[i].categories
        // From the row after the rows in sight under the followed one's row (3 to a row).
        let picks = order.indices.dropFirst((i / 3 + 1 + rowsInSight) * 3)
            .filter { !follows.contains(order[$0].target) && !order[$0].categories.isDisjoint(with: tapped) }
            .sorted { a, b in
                let sa = order[a].categories.intersection(tapped).count, sb = order[b].categories.intersection(tapped).count
                if sa != sb { return sa > sb }
                if order[a].events != order[b].events { return order[a].events > order[b].events }
                return a < b
            }
            .prefix(likeIt)
        let pulled = picks.map { order[$0] }
        let ids = Set(pulled.map(\.target))
        var next = order.filter { !ids.contains($0.target) }
        next.insert(contentsOf: pulled, at: i + 1)
        return (next, pulled.map(\.target))
    }

    /// The circles before a search: the order without a Thin place taken out, which only the search box finds.
    static func circles(_ order: [FollowSuggestion]) -> [FollowSuggestion] { order.filter { !$0.takenOut } }

    /// A search: every name or kind that has the words, busiest first.
    static func search(_ all: [FollowSuggestion], _ query: String) -> [FollowSuggestion] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return all.filter { $0.name.localizedStandardContains(q) || ($0.kind?.localizedStandardContains(q) ?? false) }
            .sorted { $0.events != $1.events ? $0.events > $1.events : $0.name < $1.name }
    }

    /// A kind of school's tiles in the Town's order, under the Town's short names.
    static func tiles(_ type: Town.SchoolType, in all: [FollowSuggestion]) -> [FollowSuggestion] {
        type.schools.compactMap { school in
            guard var tile = all.first(where: { $0.key == school.key }) else { return nil }
            tile.name = school.name
            return tile
        }
    }

    /// Everything the interests step's Schools can follow, each once: a school can be two kinds.
    static func schoolTargets(in all: [FollowSuggestion]) -> [FollowTarget] {
        var seen = Set<FollowTarget>()
        return Town.schoolTypes.flatMap { tiles($0, in: all) }.map(\.target).filter { seen.insert($0).inserted }
    }

    static func collegeTargets(in all: [FollowSuggestion]) -> Set<FollowTarget> {
        Set(Town.schoolTypes.filter(\.isCollege).flatMap { tiles($0, in: all) }.map(\.target))
    }

    /// The Places, schools and pages, read together, with the upcoming Events the step read.
    static func load(events: [UpcomingTags]) async throws -> [FollowSuggestion] {
        let api = CommunityAPI(.app)
        async let places = api.getPlaces()
        // Without them a place shows its logo, or its letters.
        async let photos = try? api.getPlacePhotos()
        let (s, p) = try await api.followableSchoolsAndPages()
        return build(places: try await places, photos: await photos ?? [:], schools: s, pages: p, events: events)
    }

    /// The first three rows' pictures, read while the steps before are up so the circles come with theirs.
    static func readAhead(_ all: [FollowSuggestion], picked: [String], under18: Bool, width: CGFloat, scale: CGFloat) {
        let side = FollowCircleMetric.side(width)
        let first = circles(ordered(all, picked: picked, under18: under18)).prefix(9)
        for url in first.compactMap(\.photo) {
            FeedCardImageLoader.shared.readAhead(url, box: CGSize(width: side, height: side), scale: scale)
        }
        POILogoCache.shared.prefetch(first.filter { $0.photo == nil }.compactMap { $0.logo?.url })
    }

    /// The schools and pages alone, for Edit Profile's Schools: its tiles need no Place or Event.
    static func loadSchools() async throws -> [FollowSuggestion] {
        let (s, p) = try await CommunityAPI(.app).followableSchoolsAndPages()
        return build(places: [], schools: s, pages: p, events: [])
    }
}

/// Step 8: Spotify's question and white search box over rows of 3 large circles. The question scrolls away with
/// the grid while the search stays pinned under the dashes. Shimmering circles while the read is out; a failed read says so and lets the Next bar go on
/// (`OnboardingFlow.nextAllowed`).
struct OnboardingFollowGrid: View {
    /// nil while reading; empty when the read failed.
    let suggestions: [FollowSuggestion]?
    let interests: [String]
    let under18: Bool
    let follows: [FollowTarget]
    @AccessibilityFocusState.Binding var focused: Bool
    let toggle: (FollowTarget) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var query = ""
    @State private var scroll = ScrollPosition()
    /// The grid's order once read, which follows rearrange: its circles, so no Thin place taken out is pulled up.
    @State private var order: [FollowSuggestion]?
    /// Bumped for a place a follow pulls up, so it arrives as a new tile growing out of the one
    /// followed instead of sliding up from far down the grid.
    @State private var showing: [FollowTarget: Int] = [:]
    @State private var arrivals: [FollowTarget: Arrival] = [:]
    /// The search field's top in the scroll, read only down to just past the pin line (`scrollTop`), so
    /// scrolling further doesn't redraw the grid every frame.
    @State private var searchTop: CGFloat = FollowGridMetric.scrollTop + FollowCircleMetric.heading

    /// One spring for every move (the mock's: 0.42 s, a little bounce), 44 ms between arrivals
    /// (Search's logo stagger).
    private static let spring = Animation.spring(response: 0.42, dampingFraction: 0.72)
    private static let stagger = 0.044
    private static let space = "follow-grid"

    private func reorder() {
        order = suggestions.map {
            FollowSuggestions.circles(FollowSuggestions.ordered($0, picked: interests, under18: under18))
        }
        showing = [:]
    }

    var body: some View {
        GeometryReader { geo in
            let side = FollowCircleMetric.side(geo.size.width)
            let pinned = searchTop <= FollowGridMetric.scrollTop
            ZStack(alignment: .top) {
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 0) {
                        heading
                        FollowSearchField(query: $query)
                            .opacity(pinned ? 0 : 1)
                            .onGeometryChange(for: CGFloat.self) {
                                max($0.frame(in: .named(Self.space)).minY, FollowGridMetric.scrollTop - 16)
                            } action: { searchTop = $0 }
                        tiles(side)
                            .padding(.top, FollowCircleMetric.gridGap)
                    }
                    .padding(.horizontal, FollowCircleMetric.margin)
                    .padding(.bottom, 230)
                    // While searching, room to stay pinned however few the results, so the field never
                    // drops away under the typing.
                    .frame(minHeight: query.isEmpty ? 0 : geo.size.height + 240, alignment: .top)
                }
                .scrollPosition($scroll)
                .scrollDismissesKeyboard(.immediately)
                .padding(.top, FollowGridMetric.scrollTop)

                // Once pinned, the backdrop closes over the tiles behind and just under the field.
                OnboardingBackdrop(night: true)
                    .mask {
                        VStack(spacing: 0) {
                            Color.clear.frame(height: FollowGridMetric.scrollTop)
                            Color.black.frame(height: FollowCircleMetric.search + 2)
                            LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom).frame(height: 20)
                            Spacer(minLength: 0)
                        }
                    }
                    // Comes in over the first 16 pt past the pin, so nothing under the field pops away.
                    .opacity(min(1, max(0, (FollowGridMetric.scrollTop - searchTop) / 16)))
                    .allowsHitTesting(false)

                if pinned {
                    // VoiceOver keeps the field in its slot, which it scrolls back to.
                    FollowSearchField(query: $query)
                        .padding(.horizontal, FollowCircleMetric.margin)
                        .offset(y: FollowGridMetric.scrollTop)
                        .accessibilityHidden(true)
                }
            }
            .coordinateSpace(.named(Self.space))
        }
        .ignoresSafeArea(.container)
        .onChange(of: suggestions, initial: true) { reorder() }
        // A birthday changed behind the grid takes the bars out, or puts them back (BP app backlog 20).
        .onChange(of: under18) { reorder() }
        // A tile a search hid and brought back doesn't grow out of an old follow again.
        .onChange(of: query) { old, new in
            arrivals = [:]
            // The first letter takes the field up under the dashes, so the results have the room. A point short of
            // the pin: the field being typed in stays the one in sight, with its caret.
            if old.isEmpty, !new.isEmpty, searchTop > FollowGridMetric.scrollTop {
                withAnimation(reduceMotion ? nil : .smooth(duration: 0.3)) { scroll.scrollTo(y: FollowCircleMetric.heading - 1) }
            }
        }
    }

    /// Spotify's question: two lines of 31 pt bold, 38.3 pt apart.
    private var heading: some View {
        Text(OnboardingStep.follow.question)
            .appleFont(31, weight: .bold)
            .tracking(FollowCircleMetric.titleTracking)
            .lineSpacing(FollowCircleMetric.titleLead)
            .foregroundStyle(Color.white)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
            .accessibilityFocused($focused)
            .padding(.top, 1 + FollowCircleMetric.titleLead / 2)
            .frame(maxWidth: .infinity, minHeight: FollowCircleMetric.heading, alignment: .topLeading)
    }

    @ViewBuilder private func tiles(_ side: CGFloat) -> some View {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if let order, !order.isEmpty {
            // The search box finds a Thin place taken out too: every place the order was made from.
            let shown = q.isEmpty ? order
                : FollowSuggestions.search(FollowSuggestions.ordered(suggestions ?? [], picked: interests, under18: under18), q)
            if shown.isEmpty {
                Text("No places found")
                    .font(.apple(15))
                    .foregroundStyle(Hue.deepOffWords)
                    .padding(.top, 4)
            }
            LazyVGrid(columns: FollowCircleMetric.columns(side), alignment: .leading, spacing: FollowCircleMetric.rowGap) {
                ForEach(shown.map { Tile(suggestion: $0, showing: showing[$0.target, default: 0]) }) { tile in
                    FollowCircle(suggestion: tile.suggestion, on: follows.contains(tile.suggestion.target), side: side) {
                        follow(tile.suggestion, side: side)
                    }
                    .transition(arrival(tile.suggestion.target))
                }
            }
        } else if suggestions != nil {
            // The Town feed's words for a read that failed.
            Text(FeedStateCopy.retryMessage)
                .font(.apple(15))
                .foregroundStyle(Hue.deepOffWords)
                .padding(.top, 4)
        } else {
            LazyVGrid(columns: FollowCircleMetric.columns(side), alignment: .leading, spacing: FollowCircleMetric.rowGap) {
                ForEach(0..<9, id: \.self) { _ in FollowCircleSkeleton(side: side) }
            }
        }
    }

    /// A tap on a tile: follow or unfollow, and a follow pulls places like it up to right after it.
    private func follow(_ s: FollowSuggestion, side: CGFloat) {
        let following = follows.contains(s.target)
        toggle(s.target)
        guard !following, let order else { return }
        let (next, moved) = FollowSuggestions.pull(order, after: s.target, follows: Set(follows + [s.target]))
        guard !moved.isEmpty, let at = next.firstIndex(where: { $0.target == s.target }) else { return }
        // Followed from a search: the grid behind it reorders unseen, and the results stay as they are.
        guard query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { self.order = next; return }
        // Each grows out of the tile followed: from its own new spot, how far that tile is.
        let pitch = CGSize(width: side + FollowCircleMetric.gap, height: FollowCircleMetric.tile(side) + FollowCircleMetric.rowGap)
        var arriving: [FollowTarget: Arrival] = [:]
        for (k, target) in moved.enumerated() {
            guard let i = next.firstIndex(where: { $0.target == target }) else { continue }
            arriving[target] = Arrival(offset: CGSize(width: CGFloat(at % 3 - i % 3) * pitch.width,
                                                      height: CGFloat(at / 3 - i / 3) * pitch.height),
                                       delay: Self.stagger * Double(k))
        }
        arrivals = arriving
        withAnimation(reduceMotion ? .easeOut(duration: 0.15) : Self.spring) {
            for target in moved { showing[target, default: 0] += 1 }
            self.order = next
        }
    }

    /// A pulled place grows out of the tile followed; anything else fades. Reduce Motion: only fades.
    private func arrival(_ target: FollowTarget) -> AnyTransition {
        guard let a = arrivals[target], !reduceMotion else { return .opacity }
        return .asymmetric(
            insertion: .modifier(active: Arrive(offset: a.offset, scale: 0.35, opacity: 0),
                                 identity: Arrive(offset: .zero, scale: 1, opacity: 1))
                .animation(Self.spring.delay(a.delay)),
            removal: .opacity)
    }

    private struct Tile: Identifiable {
        let suggestion: FollowSuggestion
        let showing: Int
        var id: String { "\(suggestion.target.type.rawValue)|\(suggestion.target.id)|\(showing)" }
    }

    private struct Arrival {
        let offset: CGSize
        let delay: Double
    }
}

private struct Arrive: ViewModifier {
    let offset: CGSize
    let scale: CGFloat
    let opacity: Double

    func body(content: Content) -> some View {
        content.scaleEffect(scale).offset(offset).opacity(opacity)
    }
}

/// Follow 3's sizes, Spotify's, at the share of the width they have on its 393 pt phone (`references/follow-spotify/`):
/// 112 pt circles 17 apart on a 402 pt phone, 168 from row to row. The Schools step's too (onboarding 61).
enum FollowCircleMetric {
    static let margin: CGFloat = 16
    static let gap: CGFloat = 17
    /// The question's block, down to the search box.
    static let heading: CGFloat = 88
    /// SF's line at 31 pt is 37: the rest of Spotify's 38.3.
    static let titleLead: CGFloat = 1.3
    /// The mock's width: 321 pt for the first line.
    static let titleTracking: CGFloat = -0.7
    static let search: CGFloat = 44
    static let gridGap: CGFloat = 28
    static let check: CGFloat = 33
    static let ring: CGFloat = 3
    /// Two lines of 13 pt names, 19 pt apart, 8 under the circle.
    static let nameGap: CGFloat = 8
    static let nameLine: CGFloat = 19
    static let nameLead: CGFloat = nameLine - 15.5
    static let rowGap: CGFloat = 10
    /// A logo's share of its white circle.
    static let logo: CGFloat = 0.68

    static func side(_ width: CGFloat) -> CGFloat { (width - 2 * margin - 2 * gap) / 3 }
    static func tile(_ side: CGFloat) -> CGFloat { side + nameGap + 2 * nameLine }
    static func columns(_ side: CGFloat) -> [GridItem] { Array(repeating: GridItem(.fixed(side), spacing: gap, alignment: .top), count: 3) }
}

/// Follow 3's search: a 44 pt capsule of Apple's clear glass over the night sky, white words, as the approved mock
/// draws it (BP app onboarding-fixes 06), round like the Schools sheet's search.
private struct FollowSearchField: View {
    @Binding var query: String
    @FocusState private var searching: Bool

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(.glyph(18, weight: .regular))
                .frame(width: 19)
                .accessibilityHidden(true)
            TextField("Search places", text: $query, prompt: Text("Search").foregroundStyle(Hue.nameOnDark.opacity(0.85)))
                .font(.apple(17))
                .foregroundStyle(Hue.nameOnDark)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .submitLabel(.search)
                .focused($searching)
        }
        .foregroundStyle(Hue.nameOnDark.opacity(0.85))
        .tint(Hue.nameOnDark)
        .padding(.horizontal, 16)
        // 44 pt, growing with large text so its words aren't cut.
        .padding(.vertical, 6)
        .frame(minHeight: FollowCircleMetric.search)
        // Apple's glass press answers the touch, as the Welcome's glass pills do (taste.md, 2026-11-04).
        .glassEffect(.clear.interactive(), in: Capsule())
        // The whole box takes the tap, not only the line of text.
        .contentShape(Capsule())
        .onTapGesture { searching = true }
    }
}

/// One place: a large circle with its photo, or its logo on milky glass (dark glass for a pale logo), and its name
/// under it in white. The press squashes the circle alone; following adds Interests' white ring and green check, at Spotify's 33 pt in the
/// circle's top right corner. The Schools step's schools too.
struct FollowCircle: View {
    let suggestion: FollowSuggestion
    let on: Bool
    let side: CGFloat
    /// The Schools step's school that opens its sheet: VoiceOver says so rather than Follow.
    var opens = false
    /// Every logo on dark glass, as the Schools step has them (Jesse, 2026-12-07: "behind the glass like Sartell is").
    var dark = false
    let tap: () -> Void

    var body: some View {
        Button {
            Haptics.light()
            tap()
        } label: {
            VStack(spacing: FollowCircleMetric.nameGap) {
                FollowCircleArt(suggestion: suggestion, on: on, side: side, dark: dark)
                Text(suggestion.name)
                    .font(.apple(13, weight: .semibold))
                    .lineSpacing(FollowCircleMetric.nameLead)
                    .foregroundStyle(Color.white)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, FollowCircleMetric.nameLead / 2)
                    .frame(width: side + 8)
                    .frame(minHeight: 2 * FollowCircleMetric.nameLine, alignment: .top)
                    // A caption a third of the width: past this size a word like "College" breaks in half
                    // (picked, onboarding 36; the Welcome caps the same way).
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            }
            .frame(width: side)
            .contentShape(Rectangle())
        }
        .buttonStyle(CirclePress())
        // Read as before: what it does and whose it is, and Selected once followed.
        .accessibilityLabel(opens ? suggestion.name : "\(on ? "Following" : "Follow"), \(suggestion.name)")
        .accessibilityHint(opens ? "Shows its activities" : "")
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

private struct FollowCircleArt: View {
    let suggestion: FollowSuggestion
    let on: Bool
    let side: CGFloat
    var dark = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.circlePressed) private var pressed
    @ObservedObject private var logos = POILogoCache.shared
    /// No picture came: its logo, else its letters.
    @State private var photoFailed = false

    private var photo: URL? { photoFailed ? nil : suggestion.photo }
    private var logoSide: CGFloat { side * FollowCircleMetric.logo }
    /// A logo whose ink vanishes on the milky glass sits on dark glass instead (`LogoInk`; Jesse, 2026-12-04:
    /// "everything must be readable"). Milky until the logo has loaded.
    private var faint: Bool {
        guard let logo = suggestion.logo, let image = logos.image(for: logo.url) else { return false }
        return LogoInk.isFaint(image, url: logo.url, on: UIColor(Hue.followGlassSeen))
    }
    private var glass: Glass {
        guard photo == nil else { return .identity }
        return .regular.tint(dark || faint ? Hue.followGlassDark : Hue.followGlass)
    }

    var body: some View {
        // Glass behind a logo, the Town's mark or letters (BP app follow3-glass); a photo still loading is a
        // faint disc on the night.
        Circle().fill(photo == nil ? Color.clear : Hue.deepTrack)
            .glassEffect(glass, in: Circle())
            .overlay {
                if let photo {
                    FeedCardURLPhoto(url: photo, onFailure: { photoFailed = true }, loadingFill: .clear, centered: true)
                } else if let logo = suggestion.logo, !logos.failed.contains(logo.url) {
                    TrimmedLogo(logo: logo).frame(width: logoSide, height: logoSide)
                } else if suggestion.isTown {
                    Image(Town.logo).resizable().interpolation(.high).scaledToFit().frame(width: logoSide, height: logoSide)
                } else if let url = suggestion.picture, suggestion.logo == nil {
                    FeedCardURLPhoto(url: url, loadingFill: .clear)
                        .padding(suggestion.isLogo ? side * 0.16 : 0)
                } else {
                    Text(suggestion.initials)
                        .font(.apple(28, weight: .bold))
                        .foregroundStyle(Hue.deepPillWords)
                }
            }
            .clipShape(Circle())
            .overlay(Circle().strokeBorder(Color.white, lineWidth: on ? FollowCircleMetric.ring : 0))
            .overlay(alignment: .topTrailing) { PickCheck(on: on, side: FollowCircleMetric.check, glyph: 14) }
            .frame(width: side, height: side)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: on)
            .animation(reduceMotion ? nil : Motion.smooth, value: faint)
            .press(.squish, down: pressed)
            .accessibilityHidden(true)
    }
}

/// A logo without the empty border its file carries, so every one fills its share of the circle. Kept only while
/// its tile is up: `LogoFit`'s own cache never lets go, and the Town has 200 of them.
private struct TrimmedLogo: View {
    let logo: SearchLogo
    @ObservedObject private var cache = POILogoCache.shared
    @State private var trimmed: UIImage?

    var body: some View {
        ZStack {
            if let trimmed {
                Image(uiImage: trimmed).resizable().interpolation(.high).scaledToFit().transition(.opacity)
            }
        }
        .animation(Motion.smooth, value: trimmed != nil)
        .onChange(of: cache.image(for: logo.url), initial: true) { _, image in
            if trimmed == nil { trimmed = image.map { LogoFit($0).image } }
        }
        // A logo whose fetch failed asks again when it is next on screen, as `CastLogo`'s.
        .task(id: logo.url) { cache.prefetch([logo.url]) }
    }
}

/// A place while they are read: a shimmering circle and a name.
struct FollowCircleSkeleton: View {
    let side: CGFloat

    var body: some View {
        VStack(spacing: FollowCircleMetric.nameGap) {
            SkeletonBlock(cornerRadius: side / 2, color: Hue.deepTrack).frame(width: side, height: side)
            SkeletonBlock(cornerRadius: 6, color: Hue.deepTrack)
                .frame(width: side * 0.7, height: 12)
                .frame(height: 2 * FollowCircleMetric.nameLine, alignment: .top)
        }
        .shimmering()
        .accessibilityHidden(true)
    }
}

/// Sizes the question steps share, and Edit Profile's school tiles: 88 pt logos on white with a plus on each.
enum FollowGridMetric {
    static let gutter: CGFloat = 20
    static let rowGap: CGFloat = 22
    static let art: CGFloat = 88
    /// Two lines of 13 pt names at the default text size.
    static let name: CGFloat = 34
    /// The scroll's top, under the back chevron and progress line (mock v8's 98).
    static let scrollTop: CGFloat = 98
    /// The question's icon circle sits 110 pt down on every step (mock v8 `.screen`).
    static let headingTop: CGFloat = 110
}

/// One school in Edit Profile: its logo on white with a small plus on it, its name under it (mock v8, onboarding 36). The
/// whole tile is the button and sinks under the finger; following turns the plus to an ink check that
/// pops to 112% and back.
struct FollowTile: View {
    let suggestion: FollowSuggestion
    let on: Bool
    /// The ring around the plus, the colour behind the tile.
    let ring: Color
    let tap: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pop: CGFloat = 1

    private static let badge: CGFloat = 28

    var body: some View {
        Button {
            Haptics.light()
            tap()
            guard !reduceMotion else { return }
            withAnimation(.easeOut(duration: 0.11)) { pop = 1.12 } completion: {
                withAnimation(.easeOut(duration: 0.11)) { pop = 1 }
            }
        } label: {
            VStack(spacing: 8) {
                FollowTileArt(suggestion: suggestion)
                    .overlay(alignment: .bottomTrailing) { badge.offset(x: 1, y: 1) }
                Text(suggestion.name)
                    .font(.apple(13, weight: .semibold))
                    .foregroundStyle(Hue.ink)
                    .multilineTextAlignment(.center)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .top)
                    // A caption under an 88 pt logo, a third of the width: past this size a word like
                    // "College" breaks in half (picked, onboarding 36; the Welcome caps the same way).
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.press(.squish))
        // Read as before: what it does and whose it is, and Selected once followed.
        .accessibilityLabel("\(on ? "Following" : "Follow"), \(suggestion.name)")
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    /// The plus, or an ink check once followed: a 28 pt white circle ringed in the colour behind it.
    private var badge: some View {
        Image(systemName: on ? "checkmark" : "plus")
            .font(.glyph(13, weight: .bold))
            .foregroundStyle(on ? Hue.surface : Hue.ink)
            .frame(width: Self.badge, height: Self.badge)
            .background(on ? Hue.ink : Hue.surface, in: Circle())
            .background(Circle().fill(ring).padding(-2.5))
            .shadow(color: Hue.ink.opacity(0.16), radius: 2, y: 1)
            .scaleEffect(pop)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: on)
    }
}

/// A tile while the places are read: a shimmering circle and a name.
struct FollowTileSkeleton: View {
    var body: some View {
        VStack(spacing: 8) {
            SkeletonBlock(cornerRadius: FollowGridMetric.art / 2)
                .frame(width: FollowGridMetric.art, height: FollowGridMetric.art)
            SkeletonBlock(cornerRadius: 6)
                .frame(width: FollowGridMetric.art * 0.8, height: 12)
                .frame(height: FollowGridMetric.name, alignment: .top)
        }
        .frame(maxWidth: .infinity)
        .shimmering()
        .accessibilityHidden(true)
    }
}

/// A place's picture at 88 pt, always on a white circle with a hairline (mock v8): Search's cut-out
/// logo inset without its cast shadow, the Town's logo, a logo or photo, or its initials.
private struct FollowTileArt: View {
    let suggestion: FollowSuggestion
    private static let side = FollowGridMetric.art
    /// A logo's margin inside the circle, so its corners stay clear of the edge.
    private static let inset = side * 0.14

    var body: some View {
        Circle().fill(Hue.surface)
            .overlay {
                if let logo = suggestion.logo {
                    CastLogo(logo: logo, side: Self.side - 2 * Self.inset, strength: 0)
                } else if suggestion.isTown {
                    Image(Town.logo).resizable().interpolation(.high).scaledToFit()
                        .padding(Self.inset)
                } else if let url = suggestion.picture {
                    FeedCardURLPhoto(url: url, loadingFill: Hue.surface)
                        .padding(suggestion.isLogo ? Self.side * 0.16 : 0)
                } else {
                    Text(suggestion.initials)
                        .font(.apple(22, weight: .bold))
                        .foregroundStyle(Hue.ink)
                }
            }
            .clipShape(Circle())
            .overlay(Circle().strokeBorder(Hue.hairline, lineWidth: 1))
            .frame(width: Self.side, height: Self.side)
            .accessibilityHidden(true)
    }
}

/// Six shimmering rows of faces while Contacts is read.
struct OnboardingLoadingRows: View {
    var body: some View {
        ForEach(0..<6, id: \.self) { _ in
            HStack(spacing: 12) {
                SkeletonBlock(cornerRadius: 48 * Radius.faceShare).frame(width: 48, height: 48)
                SkeletonBlock(cornerRadius: 6).frame(width: 140, height: 12)
                Spacer(minLength: 0)
            }
            .padding(.vertical, 8)
            .shimmering()
            .accessibilityHidden(true)
        }
        .padding(.top, 36)
    }
}
