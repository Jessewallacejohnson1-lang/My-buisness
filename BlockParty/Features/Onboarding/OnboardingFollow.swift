//
//  OnboardingFollow.swift
//  Block Party — "Follow places around town." (BP app onboarding 76; "Follow 3 or more places you like." before), onboarding's step 8 (BP app onboarding 22, 26, 50): Spotify's
//  "Choose 3 or more artists" grid of the Town's Places and pages in rows of 3, on a night sky (measures in
//  BP app `references/follow-spotify/SPEC.md`). The ones with a spot in line (`follow_spot`) lead, further up when they
//  fit the interests just picked; then the rest that fit, busiest first. Only a Place or page with a picture and an Event or News in the app has a circle, a logo before a photo, and a
//  college's parts wait for its follow (BP app onboarding 79). Following one grows places like it out right beside it, as Spotify's
//  artists; a circle takes no tap while it slides (BP app backlog 63). The picks wait on the phone (`OnboardingStore.follows`) and go up once a signed-up account can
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
    /// A photo that fills Follow 3's circle, only when it has no logo (Jesse, 2026-12-30: "only do logos unless the
    /// place doesnt have a logog"): its spot's while that is live, else its first.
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
    /// Somebody under 18 never sees it in Follow 3: its row says so (`places.for_adults`), and nothing here decides it.
    var forAdults = false
    /// No circle of its own, but the search box finds it: a Thin place taken out (`POI.thinAt`, BP app thin-places 03),
    /// one with no picture, and one with no Event or News in the app, coming or past (BP app onboarding 79).
    var takenOut = false
    /// The whole it is a part of (`town_pages.part_of`): the college's Music is a part of CSB SJU. A part has no circle
    /// until its whole is followed, then stands beside it, still its own follow.
    var partOf: FollowTarget? = nil

    var id: FollowTarget { target }
    var isSchool: Bool { categories.contains("school") }
    /// On the Schools step rather than Follow 3 (onboarding 61): a school, or a team the step names. A school or a
    /// district that is a Place alone is on neither (Jesse, 2026-12-30: "schools are not on this page").
    var schoolLike: Bool {
        isSchool || !categories.isDisjoint(with: FollowSuggestions.schoolKinds) || Town.schoolsStep.contains { $0.key == key }
    }
    /// "CS" of "City of St. Joseph": the first two capitals that start a word, so "of" is skipped.
    var initials: String {
        String(name.split(separator: " ").compactMap { $0.first }.filter(\.isUppercase).prefix(2))
    }
}

enum FollowSuggestions {
    /// The app's one table of kinds: the interests a Place's kind (Google's type) fits on its own, before its Events
    /// say more. Any `_restaurant` is Food & dining and any `_store` Markets & shopping. Search's Coffee row and New
    /// post's drink places are read off it (`isCoffee`, `drinkKinds`). Which kinds are for adults is the database's
    /// (`places.for_adults`), not this table's.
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

    /// Search's Coffee row: a kind that fits Coffee.
    static func isCoffee(_ type: String) -> Bool { kinds[type]?.contains("coffee") == true }

    /// Somewhere to drink: every kind that fits Bars, and the drink kinds with no interest of their own.
    static let drinkKinds = Set(kinds.filter { $0.value.contains("bars") }.keys)
        .union(["cocktail_bar", "sports_bar", "brewpub", "taproom", "winery", "distillery"])

    /// How many places like it a follow pulls up, as Spotify adds about three artists.
    static let likeIt = 3
    /// The rows under the one followed that a phone can show (about 3.7 rows fit between the search and Next on any
    /// phone, so 4 leaves a margin): places like it come from below them, so no circle in sight vanishes to grow
    /// again beside the one followed (BP app onboarding 79).
    static let rowsInSight = 4
    /// A Place that is a school by its kind alone: never on Follow places.
    static let schoolKinds: Set = ["type:school_district", "type:school", "type:place_of_learning"]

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
    /// page's by the source it names), and how many Events it has. `items` says which have an Event or News in the app,
    /// coming or past: one without is taken out of the circles, as one with no picture is; nil when that read failed, and
    /// then nobody is taken out for it. A whole counts what its parts have.
    static func build(places: [POI], photos: [String: [PlacePicture]] = [:], schools: [LocalSchool],
                      pages: [TownPageRow], events: [UpcomingTags], items: FollowItems? = nil) -> [FollowSuggestion] {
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
        let bare = { (s: FollowSuggestion) in s.photo == nil && s.logo == nil && s.picture == nil && !s.isTown }
        var fromPlaces = places.map { poi in
            let fit = interests(ofKind: poi.primaryType), live = poi.entryId.flatMap { photos[$0] } ?? []
            var s = with(FollowSuggestion(target: .init(type: .place, id: poi.id), name: placeName(poi.name),
                                          kind: poi.primaryType.flatMap(SearchModel.label),
                                          logo: poi.searchLogo.map { SearchLogo(placeId: poi.placeId ?? poi.id, row: $0) },
                                          // Its plain logo, else a photo: what the circle shows when the cut-out logo won't load.
                                          picture: poi.logoURL ?? live.first?.url,
                                          photo: photo(of: poi, live: live),
                                          line: poi.followSpot, isLogo: poi.logoURL != nil,
                                          categories: Set(fit + (poi.primaryType.map { ["type:\($0)"] } ?? [])),
                                          forAdults: poi.forAdults == true, takenOut: poi.thinAt != nil),
                         fit, poi.entryId.flatMap { byPlace[$0] } ?? [])
            let item = items.map { known in poi.entryId.map { known.entries.contains($0) } ?? false } ?? true
            s.takenOut = s.takenOut || bare(s) || !item
            return s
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
        var fromPages = pages.map { page in
            let picture = page.picture.flatMap(URL.init(string:))
            let logo = page.pictureKind == "logo" ? picture : nil
            return with(FollowSuggestion(target: .init(type: .page, id: page.id), name: page.name, key: page.slug, kind: page.kind,
                                         // A page's logo (the City's) bare with its shadow, as a place's.
                                         logo: logo.map { SearchLogo(placeId: "page-\(page.id)", row: .init(url: $0, hue: 0, chroma: false)) },
                                         picture: picture, line: page.followSpot, isLogo: logo != nil, isTown: page.slug == "town",
                                         categories: [page.kind == "College" ? "campus" : page.kind == "School" ? "school" : "town"],
                                         partOf: page.partOf.map { FollowTarget(type: .page, id: $0) }),
                        interests(ofPage: page), page.sourceName.flatMap { bySource[$0] } ?? [])
        }
        // A whole stands for its parts until it is followed, so what they have is its own too. A part has no parts.
        let has = { (page: TownPageRow) in items.map { known in page.sourceName.map { known.sources.contains($0) } ?? false } ?? true }
        for (i, page) in pages.enumerated() {
            let parts = pages.indices.filter { pages[$0].partOf == page.id }
            let theirs = parts.reduce(0) { $0 + fromPages[$1].events }
            fromPages[i].events += theirs
            fromPages[i].takenOut = bare(fromPages[i]) || !(has(page) || parts.contains { has(pages[$0]) })
        }
        return fromPlaces + fromSchools + fromPages
    }

    /// The photo that fills a place's circle, for a place with no logo alone: its spot's, while it is still one of the
    /// place's live photos (one taken down on request goes from here too), else its first.
    static func photo(of poi: POI, live: [PlacePicture]) -> URL? {
        guard poi.searchLogo == nil, poi.logoURL == nil else { return nil }
        return (live.first { $0.url == poi.followSpot?.photo } ?? live.first)?.url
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

    /// Following `target` brings up to `likeIt` places like it (sharing a category, most in common first,
    /// then busiest) from out of sight further down to right after it, as Spotify adds artists beside the one you
    /// pick. A whole brings its `parts` instead, every one not yet in the grid (a college's Music, Libraries and the
    /// rest). Places above it and already followed stay put. `moved` is what came.
    static func pull(_ order: [FollowSuggestion], after target: FollowTarget, follows: Set<FollowTarget>,
                     parts: [FollowSuggestion] = []) -> (order: [FollowSuggestion], moved: [FollowTarget]) {
        guard let i = order.firstIndex(where: { $0.target == target }) else { return (order, []) }
        let here = Set(order.map(\.target)), coming = parts.filter { !here.contains($0.target) }
        guard coming.isEmpty else {
            var next = order
            next.insert(contentsOf: coming, at: i + 1)
            return (next, coming.map(\.target))
        }
        let tapped = order[i].categories
        // From the row after the rows in sight under the followed one's row (3 to a row).
        let start = (i / 3 + 1 + rowsInSight) * 3
        let picks = order.indices.dropFirst(start)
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
        next.insert(contentsOf: pulled, at: i + 1)  // every one pulled stood after it
        return (next, pulled.map(\.target))
    }

    /// The circles before a search, from everything read: only what has a circle (`takenOut`), in `ordered`'s order, so
    /// the first circles' mix is made of those. A whole's parts stand right after it once it is followed, and are in
    /// no grid before.
    static func grid(_ all: [FollowSuggestion], picked: [String], under18: Bool = false,
                     follows: Set<FollowTarget>? = nil) -> [FollowSuggestion] {  // nil: a Set default is built off the main actor
        let shown = ordered(all.filter { !$0.takenOut }, picked: picked, under18: under18)
        return shown.filter { $0.partOf == nil }.flatMap { whole -> [FollowSuggestion] in
            follows?.contains(whole.target) == true ? [whole] + shown.filter { $0.partOf == whole.target } : [whole]
        }
    }

    /// A whole's parts that have a circle, in the order they were read: what following it brings out.
    static func parts(of target: FollowTarget, in all: [FollowSuggestion]) -> [FollowSuggestion] {
        all.filter { $0.partOf == target && !$0.takenOut }
    }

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
        // Without them nobody is left out for having nothing in the app: the grid is never empty for a failed read.
        async let items = try? api.followItems()
        let (s, p) = try await api.followableSchoolsAndPages()
        return build(places: try await places, photos: await photos ?? [:], schools: s, pages: p, events: events,
                     items: await items)
    }

    /// The first three rows' pictures, read while the steps before are up so the circles come with theirs.
    static func readAhead(_ all: [FollowSuggestion], picked: [String], under18: Bool, width: CGFloat, scale: CGFloat) {
        let side = FollowCircleMetric.side(width)
        let first = grid(all, picked: picked, under18: under18).prefix(9)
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
    /// The suggestions read again.
    var retry: () async -> Void = {}
    let under18: Bool
    let follows: [FollowTarget]
    /// The question has typed: the search and the circles come in, one after another (BP app onboarding 76).
    @Binding var typed: Bool
    @AccessibilityFocusState.Binding var focused: Bool
    let toggle: (FollowTarget) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var query = ""
    @State private var scroll = ScrollPosition()
    /// The grid's order once read, which follows rearrange: its circles, so nothing taken out is pulled up.
    @State private var order: [FollowSuggestion]?
    /// Bumped for a place a follow brings, so it arrives as a new tile growing out of the one followed instead of
    /// sliding up from far down the grid.
    @State private var showing: [FollowTarget: Int] = [:]
    @State private var arrivals: [FollowTarget: Arrival] = [:]
    /// The circles a follow is moving, each under that follow's number: one takes no tap until it has landed, so a quick
    /// next tap never follows a place that slid under the finger (BP app backlog 63).
    @State private var sliding: [FollowTarget: Int] = [:]
    @State private var moves = 0
    /// The search field's top in the scroll, read only down to just past the pin line (`scrollTop`), so
    /// scrolling further doesn't redraw the grid every frame.
    @State private var searchTop: CGFloat = FollowGridMetric.scrollTop + FollowCircleMetric.heading

    private static let space = "follow-grid"
    /// One spring for every move (the follow-grid Ship's, 2026-11-02: 0.42 s, a little bounce), 44 ms between arrivals
    /// (Search's logo stagger).
    private static let spring = Animation.spring(response: 0.42, dampingFraction: 0.72)
    private static let stagger = 0.044

    private func reorder() {
        showing = [:]
        arrivals = [:]
        sliding = [:]
        order = suggestions.map {
            FollowSuggestions.grid($0, picked: interests, under18: under18, follows: Set(follows))
        }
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
                            .typedRest(typed)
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
        .onChange(of: query) { old, new in
            // The first letter takes the field up under the dashes, so the results have the room. A point short of
            // the pin: the field being typed in stays the one in sight, with its caret.
            // A tile a search hid and brought back doesn't grow out of an old follow again.
            arrivals = [:]
            if old.isEmpty, !new.isEmpty, searchTop > FollowGridMetric.scrollTop {
                withAnimation(reduceMotion ? nil : .smooth(duration: 0.3)) { scroll.scrollTo(y: FollowCircleMetric.heading - 1) }
            }
        }
    }

    /// The question, typed as on every sign-up page (BP app onboarding 76), 10 pt over the search.
    private var heading: some View {
        TypedWords(script: TypedScript.timed(TypedScript.question(OnboardingStep.follow.question), lead: TypedScript.lead),
                   spoken: OnboardingStep.follow.question, typed: $typed, focused: $focused)
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            .padding(.top, FollowCircleMetric.titleTop)
            .frame(maxWidth: .infinity, minHeight: FollowCircleMetric.heading, alignment: .topLeading)
    }

    @ViewBuilder private func tiles(_ side: CGFloat) -> some View {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if let order, !order.isEmpty {
            // The search box finds what was taken out too, and a part before its whole is followed: everything read.
            let shown = q.isEmpty ? order
                : FollowSuggestions.search(FollowSuggestions.ordered(suggestions ?? [], picked: interests, under18: under18), q)
            if shown.isEmpty {
                Text(PageNoteCopy.noResults(q))
                    .font(.apple(15))
                    .foregroundStyle(Hue.deepOffWords)
                    .padding(.top, 4)
            }
            LazyVGrid(columns: FollowCircleMetric.columns(side), alignment: .leading, spacing: FollowCircleMetric.rowGap) {
                ForEach(shown.enumerated().map { Tile(suggestion: $1, index: $0, showing: showing[$1.target, default: 0]) }) { tile in
                    let s = tile.suggestion
                    FollowCircle(suggestion: s, on: follows.contains(s.target), side: side) { follow(s, side: side) }
                        .typedEntrance(typed, index: tile.index)
                        .allowsHitTesting(sliding[s.target] == nil)
                        .transition(arrival(s.target))
                }
            }
        } else if suggestions != nil {
            SectionFailedLine(side: 0, ink: Hue.nameOnDark, lineInk: Hue.deepOffWords, buttonFont: .apple(15, weight: .semibold)) { await retry() }
                .padding(.top, 4)
                .typedRest(typed)
        } else {
            LazyVGrid(columns: FollowCircleMetric.columns(side), alignment: .leading, spacing: FollowCircleMetric.rowGap) {
                ForEach(0..<9, id: \.self) { index in FollowCircleSkeleton(side: side).typedEntrance(typed, index: index) }
            }
        }
    }

    /// A tap on a tile: follow or unfollow. A follow brings places like it, or its own parts, out right beside it,
    /// each growing out of the tile followed; the circles that make room take no tap until they have landed.
    private func follow(_ s: FollowSuggestion, side: CGFloat) {
        let following = follows.contains(s.target)
        toggle(s.target)
        guard !following, let order else { return }
        let (next, moved) = FollowSuggestions.pull(order, after: s.target, follows: Set(follows + [s.target]),
                                                   parts: FollowSuggestions.parts(of: s.target, in: suggestions ?? []))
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
        // Whatever changes its spot, and what arrives: every circle after the one followed down to the last one pulled.
        moves += 1
        let move = moves
        for (i, tile) in next.enumerated() where i >= order.count || order[i].target != tile.target { sliding[tile.target] = move }
        withAnimation(reduceMotion ? .easeOut(duration: 0.15) : Self.spring) {
            for target in moved { showing[target, default: 0] += 1 }
            self.order = next
        } completion: {
            // The move's own end, not a timer; a later follow's circles wait for theirs.
            sliding = sliding.filter { $0.value != move }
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
        let index: Int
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
    /// The question's block, down to the search box: its top 1 pt under the scroll's, one 34 pt line, 10 over the
    /// search (BP app onboarding 76, the mock's `.roll-y` and `.find`).
    static let titleTop: CGFloat = 1
    static let heading: CGFloat = titleTop + TypedMetric.line + 10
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
                } else {
                    // A cut-out logo that won't load: the place's other picture before its letters.
                    PhotoOr(suggestion.picture) { url, failed in
                        FeedCardURLPhoto(url: url, onFailure: failed, loadingFill: .clear)
                            .padding(suggestion.isLogo ? side * 0.16 : 0)
                    } fallback: {
                        Text(suggestion.initials)
                            .font(.apple(28, weight: .bold))
                            .foregroundStyle(Hue.deepPillWords)
                    }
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
                    SeatedLogo(logo: logo, disc: Self.side)
                } else if suggestion.isTown {
                    Image(Town.logo).resizable().interpolation(.high).scaledToFit()
                        .padding(Self.inset)
                } else {
                    PhotoOr(suggestion.picture) { url, failed in
                        FeedCardURLPhoto(url: url, onFailure: failed, loadingFill: Hue.surface)
                            .padding(suggestion.isLogo ? Self.side * 0.16 : 0)
                    } fallback: {
                        Text(suggestion.initials)
                            .font(.apple(22, weight: .bold))
                            .foregroundStyle(Hue.ink)
                    }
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
