//
//  BusinessPage.swift
//  Block Party — a business opened from its logo in Search. Its backdrop grows out of
//  the tile, the logo flies to the left, and its page rises: laid out like a person's Profile
//  (Jesse, 2026-11-25, BP app profile-left 03): the photos Block Party saved of it swiping as the
//  cover, straight-edged at Luma's height, its own lettering see-through and whole on it, its whole
//  logo on a white disc at the left with its middle on the cover's foot, Follow and the round map
//  beside it, its name and what it is under it on the left, then its hours, street, own words, links
//  and Events. With no photo there is no cover: the logo sits at the top left of the plain page.
//  Back, or a drag down on the band under the clock, sends it home the way it came. Opened from a
//  photo (a card, an Around town tile), the photo itself grows into the page's top photo instead,
//  the page riding its foot (BP app place-photos 10).
//
//  Everything runs off one progress value (0 closed, 1 open), stepped by a spring that
//  always starts from where it is, so the page can stop and turn around anywhere and a
//  finger can take it over mid-flight. The values are the mockup's (Jesse's Search
//  mockup v7, 2026-10-02). Not Apple's zoom transition: that grows the whole page out
//  of the tile at once, and can't fly the logo to its corner on its own path.
//

import SwiftUI
import UIKit

/// The mockup's spring: response and damping ratio, Apple's two knobs, stepped every
/// frame from the live value and velocity. SwiftUI's own animations can't hand back
/// their live value, which a drag that grabs the page mid-flight has to start from.
@MainActor @Observable
final class LiveSpring: NSObject {
    private(set) var value: CGFloat
    @ObservationIgnored private var velocity: CGFloat = 0
    @ObservationIgnored private var target: CGFloat
    @ObservationIgnored private var response: CGFloat = 0.5
    @ObservationIgnored private var damping: CGFloat = 1
    @ObservationIgnored private var link: CADisplayLink?
    @ObservationIgnored private var last: CFTimeInterval = 0
    @ObservationIgnored private var done: (() -> Void)?

    init(_ value: CGFloat) {
        self.value = value
        target = value
    }

    /// Puts it somewhere at once: a finger dragging it, or Reduce Motion.
    func set(_ value: CGFloat) {
        stop()
        self.value = value
        target = value
        velocity = 0
    }

    /// Springs to `target` from the live value. A new call turns it around mid-flight,
    /// keeping its speed; `completion` runs only if it comes to rest at this target.
    func animate(to target: CGFloat, response: CGFloat, damping: CGFloat, velocity: CGFloat? = nil,
                 instant: Bool = false, completion: (() -> Void)? = nil) {
        self.target = target
        self.response = response
        self.damping = damping
        if let velocity { self.velocity = velocity }
        done = completion
        if instant {
            set(target)
            finish()
            return
        }
        guard link == nil else { return }
        last = CACurrentMediaTime()
        let link = CADisplayLink(target: self, selector: #selector(tick))
        link.preferredFrameRateRange = CAFrameRateRange(minimum: 80, maximum: 120, preferred: 120)
        link.add(to: .main, forMode: .common)
        self.link = link
    }

    @objc private func tick(_ link: CADisplayLink) {
        advance(by: link.timestamp - last)
        last = link.timestamp
    }

    /// One frame of the spring, in four steps. Long frames are cut to 34 ms, so a
    /// hitch never throws it.
    func advance(by seconds: CFTimeInterval) {
        let k = pow(2 * .pi / response, 2), c = 4 * .pi * damping / response
        let dt = min(0.034, max(0, seconds)) / 4
        var x = value
        for _ in 0..<4 {
            velocity += (-k * (x - target) - c * velocity) * dt
            x += velocity * dt
        }
        if abs(x - target) < 0.0005 && abs(velocity) < 0.005 {
            value = target
            velocity = 0
            stop()
            finish()
        } else {
            value = x
        }
    }

    private func finish() {
        let done = self.done
        self.done = nil
        done?()
    }

    private func stop() {
        link?.invalidate()
        link = nil
    }
}

/// Which business is open, where its logo came from, and how far open it is.
@MainActor @Observable
final class BusinessOpener {
    struct Source {
        /// The logo's square on screen, and the box the backdrop grows out of.
        var logo: CGRect
        var box: CGRect
        /// The box's corner. 0 means it came from a logo with no tile of its own (the
        /// wall, a result row): there the backdrop fades in instead of growing out.
        var radius: CGFloat
        var shadow: Color
        /// Opened from a photo (a card, an Around town tile): that photo grows out of `box` into the
        /// page's top photo and the page comes with it, with no backdrop growing and nothing rising
        /// from below (BP app place-photos 10). Nil opens from a logo.
        var photo: URL? = nil
        /// Opened from a round photo (a Following row), where the logo isn't on screen: the backdrop
        /// fades in over it and the logo fades in as it flies.
        var fades = false

        /// From a tile on Search: its photo grows when the tile shows it; a tile showing the logo instead
        /// (no photo saved, or it failed or hasn't landed) flies the logo out of its middle, as before.
        static func tile(_ item: SearchItem, box: CGRect, radius: CGFloat) -> Source {
            photo(item.cover, of: item, box: box, radius: radius)
        }

        /// From a photo on screen (a Search tile, a place to try at the Town feed's end, BP app backlog 20): it
        /// grows when its bitmap is in; one not landed or failed flies the logo out of its middle instead.
        static func photo(_ url: URL?, of item: SearchItem, box: CGRect, radius: CGFloat) -> Source {
            if let url, FeedCardImageLoader.shared.largest(for: url) != nil {
                return Source(logo: box, box: box, radius: radius, shadow: item.markShadow, photo: url)
            }
            let side = SearchMetric.logoOnTile
            return Source(logo: CGRect(x: box.midX - side / 2, y: box.midY - side / 2, width: side, height: side),
                          box: box, radius: radius, shadow: item.markShadow, fades: true)
        }
    }

    private(set) var item: SearchItem?
    private(set) var source: Source?
    /// Where it is headed: open, or home.
    private(set) var isOpen = false
    let progress = LiveSpring(0)
    @ObservationIgnored var reduceMotion = false

    func open(_ item: SearchItem, from source: Source) {
        self.item = item
        self.source = source
        // Opened from anywhere: the Town feed's next round of places puts it last (town-feed 23).
        OpenedPlaces.add(item.placeID)
        isOpen = true
        progress.animate(to: 1, response: SearchMetric.openResponse, damping: SearchMetric.openDamping, instant: reduceMotion)
    }

    /// Home, from wherever it is. `velocity` is the finger's, in progress per second.
    func close(velocity: CGFloat? = nil) {
        guard item != nil else { return }
        isOpen = false
        progress.animate(to: 0, response: SearchMetric.closeResponse, damping: 1, velocity: velocity,
                         instant: reduceMotion) { [weak self] in
            guard let self, !self.isOpen else { return }
            item = nil
            source = nil
        }
    }

    /// A drag let go short of closing: back open, carrying the finger's speed.
    func settleOpen(velocity: CGFloat) {
        isOpen = true
        progress.animate(to: 1, response: SearchMetric.settleResponse, damping: SearchMetric.settleDamping,
                         velocity: velocity, instant: reduceMotion)
    }

    /// Hides the logo it flew from while it is away, so there is only ever one.
    func isAway(_ item: SearchItem) -> Bool { self.item?.id == item.id }

    /// The same, for a tile whose photo grew: only the tile it grew from, when the place shows twice on
    /// Search (the open-now row and Around town).
    func isAway(_ item: SearchItem, from box: CGRect) -> Bool { isAway(item) && source?.box == box }
}

/// The open business, over the whole screen. Draws nothing while nothing is open.
struct BusinessPage: View {
    @Environment(BusinessOpener.self) private var opener
    @Environment(\.feedViews) private var taps

    var body: some View {
        if let item = opener.item, let source = opener.source {
            BusinessPageBody(item: item, source: source, opener: opener)
                .timesOpen("place")
                // A new business starts on its first photo, at the top.
                .id(item.id)
                // Each open counts for its Insights (business-accounts 10), whichever tab or card it came from.
                .onAppear { if let place = item.placeID { taps?.insight(place, .place, .open) } }
        }
    }

    /// A row under the page's About: the glyph, its words, what it opens.
    struct LinkRow: Hashable {
        /// What its tap counts as for Insights: website, facebook or instagram.
        let kind: FeedAction.Kind
        let glyph: String
        let text: String
        let url: URL
    }

    /// The links a page draws, website first, then Facebook, then Instagram, one of each: a
    /// website by its name without "www." ("krewemn.com"), a social page by the app's. A kind it
    /// doesn't know, or an address that isn't a web page, is left out.
    static func rows(_ links: [PlaceLink]) -> [LinkRow] {
        ["website", "facebook", "instagram"].compactMap { kind in
            guard let link = links.first(where: { $0.kind == kind && !$0.url.isEmpty }),
                  let url = URL(string: link.url), ["http", "https"].contains(url.scheme?.lowercased() ?? ""),
                  let host = url.host(), !host.isEmpty
            else { return nil }
            switch kind {
            case "website": return LinkRow(kind: .website, glyph: "globe",
                                           text: host.hasPrefix("www.") ? String(host.dropFirst(4)) : host, url: url)
            case "facebook": return LinkRow(kind: .facebook, glyph: "f.circle", text: "Facebook", url: url)
            default: return LinkRow(kind: .instagram, glyph: "camera", text: "Instagram", url: url)
            }
        }
    }

    /// A line's glyph in the glyph column, in the middle of its first line however large the text,
    /// so a line that wraps keeps its dot or pin beside its first words.
    static func onFirstLine(@ViewBuilder _ glyph: () -> some View) -> some View {
        Text(verbatim: " ")
            .font(.sans(16))
            .frame(width: SearchMetric.bizGlyphBox)
            .overlay { glyph() }
            .accessibilityHidden(true)
    }

    /// The cover, Luma's (profile-left 03): 223 pt tall on a 393 pt phone, 228 on a 402, with a straight
    /// edge. Its own shape: the Group, Town and school pages keep `GroupPage.Metric.heroAspect`.
    static let heroAspect: CGFloat = 393.0 / 223.0

    /// With no cover, the logo's middle this far under the safe area's top: a person's picture's spot
    /// (`ProfileMetric.pictureTop`), the mock's 158 pt on a 402 pt phone with a 62 pt safe area.
    static let bareEdge: CGFloat = ProfileMetric.pictureTop + ProfileMetric.picture / 2

    /// The logo inside its 80 pt white disc, 5 pt in from the disc's edge all round (4 pt and its 1 pt
    /// line), whole: a round logo fills it, a wide one keeps its width, nothing is cut.
    static let logoSide = ProfileMetric.picture - 10

    /// The logo's ink, its file's empty border left out, at most this wide or tall: the mock's 66 pt.
    static let logoInk: CGFloat = 66

    /// How much bigger than `logoSide` the logo's file is drawn at rest, so its ink shows as the mock's:
    /// at most `logoInk` across, and never past `logoSide`'s circle (a square sits smaller, `LogoFit`).
    @MainActor static func logoGrow(_ image: UIImage, url: URL) -> CGFloat {
        let fit = LogoFit.of(image, url: url)
        let ink = fit.image.size, file = max(image.size.width, image.size.height)
        guard ink.width > 0, ink.height > 0, file > 0 else { return 1 }
        let across = min(logoInk * min(1, ink.width / ink.height), logoSide / 2 / max(fit.reach, 0.5))
        return across * file / ink.width / logoSide
    }

    /// Where the logo's middle sits: on the cover's foot, or with none at a person's picture's spot.
    static func edge(width: CGFloat, top: CGFloat, cover: Bool) -> CGFloat {
        cover ? width / heroAspect : top + bareEdge
    }

    /// Where the logo rests: at the left, 20 pt from the side, its middle on `edge`, as a person's picture.
    static func logo(width: CGFloat, top: CGFloat, cover: Bool) -> CGRect {
        let mid = edge(width: width, top: top, cover: cover)
        return CGRect(x: ProfileMetric.pictureSide + (ProfileMetric.picture - logoSide) / 2, y: mid - logoSide / 2,
                      width: logoSide, height: logoSide)
    }

    /// Where a photo opened from a card is at `progress`: from the card's `box` to the page's cover (full
    /// width, down to its straight foot), scrolled up by `scrollY`. Not clamped: the
    /// open's overshoot grows it a touch past its spot and back.
    static func flight(from box: CGRect, width: CGFloat, scrollY: CGFloat, progress p: CGFloat) -> CGRect {
        let to = CGRect(x: 0, y: -max(0, scrollY), width: width, height: width / heroAspect)
        return CGRect(x: box.minX + (to.minX - box.minX) * p, y: box.minY + (to.minY - box.minY) * p,
                      width: box.width + (to.width - box.width) * p, height: box.height + (to.height - box.height) * p)
    }

    /// While a photo opened from a card is on its way (in or home, or held by a drag), the page's own
    /// photos wait under it; at rest open, they take over from it.
    static func inFlight(_ progress: CGFloat) -> Bool { progress != 1 }
}

/// What the page's scroll tells the logo over it: how far down the page is, whether a photo is left
/// for it to rest on (none, and it sits at the top instead), and which photo is on
/// screen, which goes home into the card it came from (Jesse, 2026-11-15, place-photos 10).
@MainActor @Observable
private final class PageState {
    var scrollY: CGFloat = 0
    var hasPhotos: Bool
    var photo: URL?
    /// Someone else runs it (business-accounts 04): its ••• can report the owner.
    var taken = false

    init(hasPhotos: Bool, photo: URL?) {
        self.hasPhotos = hasPhotos
        self.photo = photo
    }
}

private struct BusinessPageBody: View {
    let item: SearchItem
    let source: BusinessOpener.Source
    let opener: BusinessOpener
    @State private var page: PageState

    init(item: SearchItem, source: BusinessOpener.Source, opener: BusinessOpener) {
        self.item = item
        self.source = source
        self.opener = opener
        _page = State(initialValue: PageState(hasPhotos: !item.photos.isEmpty, photo: source.photo))
    }

    var body: some View {
        // Measured inside the safe area, drawn over the whole screen: a reader that ignores the
        // safe area reports no insets, and the page needs the top one. Nothing here reads the
        // spring, so each of its frames redraws only the parts that move.
        GeometryReader { geo in
            let insets = geo.safeAreaInsets
            let full = CGSize(width: geo.size.width + insets.leading + insets.trailing,
                              height: geo.size.height + insets.top + insets.bottom)
            let frame = geo.frame(in: .global)
            let origin = CGPoint(x: frame.minX - insets.leading, y: frame.minY - insets.top)

            let box = source.box.offsetBy(dx: -origin.x, dy: -origin.y)
            ZStack(alignment: .topLeading) {
                // The page's paper grows out of the card it came from; under a photo, it fades in.
                GrowingBackdrop(box: box, radius: source.radius, photo: source.photo != nil, fades: source.fades,
                                screen: CGRect(origin: .zero, size: full), progress: opener.progress)

                if let photo = source.photo {
                    // The card's photo grows into the page's top photo, the page riding its foot.
                    GrowingPhoto(url: page.photo ?? photo, box: box, radius: source.radius, width: full.width,
                                 page: page, progress: opener.progress)
                    RidingPhoto(box: box, width: full.width, page: page, progress: opener.progress) {
                        BusinessPageContent(item: item, page: page, size: full, top: insets.top, flight: opener.progress)
                    }
                } else {
                    Rising(progress: opener.progress, travel: full.height) {
                        BusinessPageContent(item: item, page: page, size: full, top: insets.top)
                    }
                }

                FlyingLogo(item: item, source: source, from: source.logo.offsetBy(dx: -origin.x, dy: -origin.y),
                           width: full.width, top: insets.top, progress: opener.progress, page: page)

                // Over the logo, which scrolls up under it.
                TopButtons(item: item, opener: opener, page: page, top: insets.top)
            }
            .frame(width: full.width, height: full.height, alignment: .topLeading)
            .offset(x: -insets.leading, y: -insets.top)
            .accessibilityElement(children: .contain)
            .gesture(CoverClosePan(opener: opener, page: page, band: insets.top + SearchMetric.bizBand))
        }
        .ignoresSafeArea(.keyboard)
        .allowsHitTesting(opener.isOpen)
        // Over the whole screen: VoiceOver stays on the business, not the rows behind it, and
        // its two-finger scrub sends the page home.
        .accessibilityAddTraits(opener.isOpen ? .isModal : [])
        .accessibilityAction(.escape) { opener.close() }
    }
}

/// The page itself, laid out as a person's Profile (`ProfilePage`, profile-left 03): its photos as the
/// cover, the logo at the left on its foot with Follow and the map beside it, its name and what it is
/// under it on the left, then its hours, street, About, links and Events. Every row is absent when its
/// data is.
private struct BusinessPageContent: View {
    let item: SearchItem
    let page: PageState
    let size: CGSize
    /// The safe area's top: with no cover the sheet's edge sits under it.
    let top: CGFloat
    /// Opened from a photo: the open's progress, which holds the page's photos back while the card's
    /// photo is on its way and fades in the name and credit over it as it lands.
    var flight: LiveSpring? = nil

    @State private var cover = CoverPhotos()
    /// A tap on the cover opens its photos whole.
    @State private var showingPhotos = false
    /// The photo open whole: it starts on the cover's, and the cover stays where it was (a pager moved
    /// while covered showed one photo under the other's counter).
    @State private var viewerPage: Int? = 0
    @Namespace private var zoom

    private typealias Metric = EventPage.Metric

    private var photos: [PlacePicture] { cover.photos(item.photos) }

    @Environment(RealLifeActions.self) private var actions
    @Environment(\.openURL) private var openURL
    @Environment(\.feedViews) private var taps
    @Environment(OwnerModel.self) private var owner
    /// Where this Place's Claim stands for you, and its own email domain (business-accounts 03); nil until read.
    @State private var claim: (state: ClaimState, emailDomain: String?)?
    @State private var cancelling = false

    /// Where its Claim stands for you: your own Claim at once (no Follow before Post), else the page's read.
    private var state: ClaimState? {
        if let mine = owner.mine, mine.kind == "place", mine.target == item.entryId { return mine.state }
        return claim?.state
    }

    /// What its Follow follows: the place itself.
    private var follow: FollowTarget? { item.placeID.map { FollowTarget(type: .place, id: $0) } }

    private var kindLine: String? {
        let parts = [item.sub, follow.flatMap { FollowWords.count(actions.follow($0).count) }].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                hero
                sheet
            }
        }
        .onScrollGeometryChange(for: CGFloat.self) { $0.contentOffset.y + $0.contentInsets.top } action: { _, y in
            page.scrollY = y
        }
        .fullScreenCover(isPresented: $showingPhotos) {
            CoverPhotoViewer(photos: photos, page: $viewerPage,
                             fallbackAspect: size.width / BusinessPage.edge(width: size.width, top: top, cover: true))
                .navigationTransition(.zoom(sourceID: "cover", in: zoom))
        }
        .onChange(of: photos.isEmpty) { _, none in page.hasPhotos = !none }
        .onChange(of: cover.page) {
            // With no page, the photo last on screen stays the close's.
            if cover.page != nil, let photo = cover.current(photos) { page.photo = photo.url }
        }
    }

    /// The cover, Luma's height with a straight foot. With no photo it is only the room above the logo's
    /// middle: the backdrop fills it.
    private var hero: some View {
        Color.clear
            .frame(height: BusinessPage.edge(width: size.width, top: top, cover: !photos.isEmpty))
            .overlay(alignment: .top) {
                if !photos.isEmpty {
                    GeometryReader { proxy in
                        PhotoPager(urls: photos.map(\.url), page: $cover.page, shown: $cover.shown,
                                   value: cover.spoken(photos)) { cover.fail($0, of: item.photos) }
                        .frame(width: proxy.size.width, height: proxy.size.height)
                        .modifier(Landed(flight: flight, from: 1))
                        // Alongside the pager's swipe and the page's scroll, never instead of them.
                        .contentShape(Rectangle())
                        .simultaneousGesture(TapGesture().onEnded { openPhotos() })
                        .matchedTransitionSource(id: "cover", in: zoom)
                        .accessibilityAction(named: "Open photos") { openPhotos() }
                    }
                }
            }
            .pullStretch()
            // Its name in its own lettering, white and see-through, low on the cover and whole, the logo
            // beside it at the left (profile-left 03). Only lettering: an emblem shows nothing here.
            .overlay(alignment: .bottom) {
                if let name = item.nameArt, !name.emblem, !photos.isEmpty {
                    PlaceNameArt(name: name, spoken: item.name)
                        // Its top no higher than the safe area's, clear of the clock and the island.
                        .frame(maxHeight: max(0, BusinessPage.edge(width: size.width, top: top, cover: true)
                                                - PlaceNameArt.bottom - top))
                        .opacity(PlaceNameArt.seeThrough)
                        .padding(.bottom, PlaceNameArt.bottom)
                        .modifier(Landed(flight: flight, from: Self.lettersFrom))
                        // A tap through it opens the photo under it.
                        .allowsHitTesting(false)
                }
            }
            // The credit and the counter share the right side, the logo has the left (profile-left 03): the
            // credit's chip and the counter on one foot, the counter at the edge.
            .overlay(alignment: .bottomTrailing) {
                HStack(alignment: .bottom, spacing: Self.creditGap) {
                    credit
                    counter.allowsHitTesting(false)
                }
                .padding(.trailing, Metric.inset)
                .padding(.bottom, Self.chipsBottom)
                // Past this they would grow over the lettering's foot.
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .modifier(Landed(flight: flight, from: Self.lettersFrom))
            }
    }

    private func openPhotos() {
        Haptics.light()
        viewerPage = cover.page
        showingPhotos = true
    }

    /// Opened from a photo, the name, credit and counter fade in over its last 45% (the mock's).
    static let lettersFrom: CGFloat = 0.55
    /// The counter's foot 12 pt above the cover's (the mock's `.ctr`), the credit's chip 6 pt left of it (picked).
    static let chipsBottom: CGFloat = 12
    static let creditGap: CGFloat = 6

    /// The photo on screen's credit, once it is drawn: the site it came from, or a free photo's
    /// author and licence. Bottom right, beside the counter: the logo has the left. A tap on it
    /// reports the photo (BP app place-photos 06).
    @ViewBuilder private var credit: some View {
        if let credit = cover.credit(photos) {
            PhotoCredit(names: [credit.line], report: PhotoReport(place: item.name, photo: credit.photo),
                        spoken: credit.spoken)
                // Its chip's own edge inset off, so the chip's foot and right side line up.
                .padding(.trailing, -PhotoCredit.edgeInset)
                .padding(.bottom, -PhotoCredit.edgeInset)
        }
    }

    @ViewBuilder private var counter: some View {
        if let text = cover.counter(photos) {
            PhotoCounter(text: text)
        }
    }

    private var sheet: some View {
        let links = BusinessPage.rows(item.links)
        return VStack(alignment: .leading, spacing: 0) {
            head

            // Plain lines under the name, no grey cards (profile-left 04, the mock's `.pl`): each one the
            // Place has in its own 44 pt tap box, right under the last; one it hasn't leaves no line and no gap.
            if let hours = item.hours {
                HoursLine(hours: hours)
            }

            if let street = item.street {
                streetLine(street)
            }

            if !links.isEmpty {
                linkIcons(links)
            }

            // The last tap box reaches past its line: what follows keeps its gap from the line itself.
            let overhang = item.hours != nil || item.street != nil || !links.isEmpty ? SearchMetric.bizTapOverhang : 0
            if let follow {
                FollowedBy(target: follow, top: SearchMetric.bizFriendsTop - overhang)
            }

            if let about = item.about {
                AboutSection(text: about)
                    .padding(.top, SearchMetric.bizAboutTop - overhang)
            }

            // One line under About while nobody runs the Place (07's screen 3, from Google Maps), About or not.
            // Not for someone who already runs or waits on a Place: a second Claim would replace theirs.
            if state == .open, owner.mine == nil, let entry = item.entryId {
                Button {
                    owner.setup = .place(PlaceMatch(entryId: entry, name: item.name, address: item.street,
                                                    logoUrl: nil, emailDomain: claim?.emailDomain))
                } label: {
                    Text("Is this your business?")
                        .font(.sansSemibold(15))
                        .foregroundStyle(Hue.ink)
                        .underline(color: Hue.hairline)
                        .frame(minHeight: PageMetric.tapMin)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.press(.dim))
                .padding(.top, item.about == nil ? SearchMetric.bizAboutTop - overhang : 4)
                .transition(.opacity)
            }

            // Its Events, last on the page (profile-left 05): no section when nothing is coming up.
            if let entry = item.entryId {
                PlaceEventsSection(entryId: entry)
            }
        }
        .padding(.horizontal, Metric.inset)
        .padding(.bottom, SearchMetric.tabBarClearance)
        // Paper to the bottom of the screen, however little the page says, and a screen further,
        // so pushing the page up past its end never shows the backdrop under it.
        .frame(maxWidth: .infinity,
               minHeight: size.height - BusinessPage.edge(width: size.width, top: top, cover: !photos.isEmpty),
               alignment: .topLeading)
        // Square on the cover's straight foot.
        .background(alignment: .top) { Hue.paper.padding(.bottom, -size.height) }
        // The follower count on the kind line and the friends under the buttons.
        .task(id: follow) { if let follow { await actions.refreshFollow(follow) } }
        // Read again when your own Claim changes (the setup ends, Cancel request).
        .task(id: [item.entryId, owner.mine?.target, owner.mine?.state.rawValue]) {
            guard let entry = item.entryId, let read = try? await owner.api.state(entry) else { return }
            withAnimation(Motion.smooth) { claim = read }
            page.taken = read.state == .taken
        }
    }

    /// A person's head (`ProfilePage`, profile-left 03): the logo's lower half at the left (`FlyingLogo`
    /// draws it over the page), Follow and the round map beside it, their middle 27 pt under its middle,
    /// then on the left the name 16 pt under the logo and what it is with its real count ("Cajun · 128
    /// followers", follows 02).
    private var head: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Beside the logo, or under it once they no longer fit (the largest text sizes).
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: 0) {
                    logoRoom
                    Spacer(minLength: ProfileMetric.sideGap)
                    sideButtons
                        .padding(.top, ProfileMetric.sideMiddle(pictureTop: -ProfileMetric.picture / 2,
                                                                coverFoot: photos.isEmpty ? nil : 0)
                                 - ProfileMetric.side / 2)
                        .frame(minHeight: ProfileMetric.picture / 2 + ProfileMetric.sideOverhang, alignment: .top)
                        .padding(.bottom, -ProfileMetric.sideOverhang)
                }
                VStack(alignment: .leading, spacing: ProfileMetric.sideUnder) {
                    logoRoom
                    sideButtons
                }
            }

            Text(item.name)
                .font(.displaySemi(26))
                .tracking(ProfileMetric.nameTracking)
                .foregroundStyle(Hue.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .padding(.top, ProfileMetric.nameUnder)

            if let kind = kindLine {
                Text(kind)
                    .font(.sans(16))
                    .foregroundStyle(Hue.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .contentTransition(.numericText())
                    .animation(Motion.smooth, value: kind)
                    .padding(.top, SearchMetric.bizKindTop)
            }
            // Your own Place: its Insights (business-accounts 11).
            if state == .linked, let mine = owner.linked {
                InsightsStrip(mine: mine).padding(.top, 16)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// The street, its pin in the glyph column, opening Apple Maps as the map button does.
    private func streetLine(_ street: String) -> some View {
        Button {
            if let map = Directions.url(forPlace: street) { openDirections(map) }
        } label: {
            HStack(alignment: .firstTextBaseline, spacing: EventPage.Metric.pinGap) {
                BusinessPage.onFirstLine {
                    MapPinGlyph(size: SearchMetric.bizGlyphBox)
                        .foregroundStyle(Hue.weekday)
                }
                Text(street)
                    .font(.sans(16))
                    .foregroundStyle(Hue.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .frame(minHeight: PageMetric.tapMin)
            .contentShape(Rectangle())
        }
        .buttonStyle(.press(.squish))
        .accessibilityLabel(street)
        .accessibilityHint("Opens in Maps")
    }

    /// Website, Facebook, Instagram as small grey icons (the mock's `.ics`), each its link in its own 44 pt
    /// box round its 21 pt glyph, the boxes side by side, and named for VoiceOver ("badhabitbeer.com", "Facebook").
    private func linkIcons(_ links: [BusinessPage.LinkRow]) -> some View {
        HStack(spacing: 0) {
            ForEach(links, id: \.self) { link in
                Button {
                    if let place = item.placeID { taps?.insight(place, .place, link.kind) }
                    openURL(link.url)
                } label: {
                    // The mock's Facebook mark is the filled one.
                    Image(systemName: link.glyph == "f.circle" ? "f.circle.fill" : link.glyph)
                        .font(.glyph(SearchMetric.bizIconGlyph))
                        .foregroundStyle(Hue.weekday)
                        .frame(width: SearchMetric.bizIcon, height: SearchMetric.bizIcon)
                        .frame(width: PageMetric.tapMin, height: PageMetric.tapMin)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.press(.squish))
                .accessibilityLabel(link.text)
                .accessibilityHint("Opens the link")
            }
        }
        // The first glyph on the page's inset, its box past it.
        .padding(.leading, -SearchMetric.bizTapOverhang)
    }

    /// Apple Maps on the place, counted for its Insights as directions (business-accounts 10).
    private func openDirections(_ map: URL) {
        if let place = item.placeID { taps?.insight(place, .place, .directions) }
        openURL(map)
    }

    /// The room the logo's disc takes under its middle.
    private var logoRoom: some View {
        Color.clear.frame(width: ProfileMetric.picture, height: ProfileMetric.picture / 2)
    }

    /// Follow, then Apple Maps on the place as its street row opens (the town map shows Events, not
    /// places), the round button a person's map is. The squish without a haptic: opening a map is not
    /// a commit.
    private var sideButtons: some View {
        HStack(spacing: ProfileMetric.sideGap) {
            // Your own Place: Post once linked, "Waiting for approval" while Jesse checks (03, mock A and B).
            switch state {
            case .linked?:
                Button { owner.post() } label: {
                    SideCapsule { Image(systemName: "plus"); Text("Post") }
                }
                .buttonStyle(.press(.squish))
                .accessibilityLabel("Post")
            case .waiting?:
                Button { cancelling = true } label: {
                    SideCapsule(light: true) { Image(systemName: "clock"); Text("Waiting for approval") }
                }
                .buttonStyle(.press(.squish))
                .accessibilityLabel("Waiting for approval")
                .accessibilityHint("Cancels your request")
                .confirmationDialog("Cancel request?", isPresented: $cancelling, titleVisibility: .visible) {
                    Button("Cancel request", role: .destructive) { Task { try? await owner.cancel() } }
                    Button("Keep waiting", role: .cancel) {}
                } message: {
                    Text("You can ask again later.")
                }
            default:
                if let follow {
                    FollowButton(target: follow, name: item.name, size: .side)
                }
            }
            if let map = Directions.url(forPlace: item.street ?? item.name) {
                Button { openDirections(map) } label: {
                    SideCircle { Image(systemName: "map") }
                }
                .buttonStyle(.press(.squish))
                .accessibilityLabel("Map")
                .accessibilityHint("Opens in Maps")
            }
        }
    }
}

/// Whether it's open now, a plain line under the name (profile-left 04): a green dot "Open till 9 PM",
/// orange "Closes soon · 9 PM", red "Closed till Tue 4 PM" (Jesse, 2026-10-25; Reference Google
/// Maps, BP app references/business-hours), the first words in ink, the rest grey, a chevron after
/// them. A tap drops the week open under it, today first and in bold, and folds it back; the spring
/// turns around mid-way. It rereads the clock each minute. With no status it leaves no line and no gap.
/// The line is a 44 pt tap box.
private struct HoursLine: View {
    let hours: PlaceHours

    @State private var expanded = false

    private typealias Metric = EventPage.Metric

    var body: some View {
        TimelineView(.everyMinute) { context in
            if let status = hours.status(at: context.date) {
                Button {
                    withAnimation(Motion.bentoExpand) { expanded.toggle() }
                } label: {
                    VStack(alignment: .leading, spacing: 0) {
                        row(status)
                        if expanded {
                            week(context.date)
                                // Fades in place as the line grows: a slide drew the days over
                                // the status line on the way.
                                .transition(.opacity)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.press(.squish))
                .accessibilityLabel(PlaceHours.words(status))
                .accessibilityValue(expanded ? ([hours.seasonLine].compactMap { $0 }
                    + hours.week(from: context.date).map { "\($0.day) \($0.hours)" }).joined(separator: ", ") : "")
                .accessibilityHint(expanded ? "Hides the week's hours" : "Shows the week's hours")
            }
        }
    }

    private func row(_ status: PlaceHours.Status) -> some View {
        let words = PlaceHours.words(status)
        let lead = Self.lead(status)
        return HStack(alignment: .firstTextBaseline, spacing: Metric.pinGap) {
            BusinessPage.onFirstLine {
                Circle()
                    .fill(Self.dot(status))
                    .frame(width: Self.dotSize, height: Self.dotSize)
            }
            Text("\(Text(lead).font(.sansSemibold(16)).foregroundStyle(Hue.ink))\(String(words.dropFirst(lead.count)))")
                .font(.sans(16))
                .foregroundStyle(Hue.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Image(systemName: "chevron.down")
                .font(.sansSemibold(12))
                .foregroundStyle(Hue.weekday)
                .rotationEffect(.degrees(expanded ? 180 : 0))
            Spacer(minLength: 0)
        }
        .frame(minHeight: PageMetric.tapMin)
    }

    /// Tight rows, the hours lined up under the line's words (Jesse: "remove the excess space").
    private func week(_ now: Date) -> some View {
        VStack(alignment: .leading, spacing: Self.weekRowGap) {
            if let season = hours.seasonLine {
                Text(season)
                    .font(.sansSemibold(15))
                    .foregroundStyle(Hue.ink)
            }
            ForEach(hours.week(from: now), id: \.day) { day in
                HStack {
                    Text(day.day)
                    Spacer(minLength: Metric.pinGap)
                    Text(day.hours).monospacedDigit()
                }
                .font(day.today ? .sansSemibold(15) : .sans(15))
                .foregroundStyle(day.today ? Hue.ink : Hue.inkSecondary)
            }
        }
        .padding(.leading, SearchMetric.bizGlyphBox + Metric.pinGap)
        .padding(.top, Self.weekTop)
    }

    static let dotSize: CGFloat = 9
    static let weekRowGap: CGFloat = 6
    static let weekTop: CGFloat = 8

    static func dot(_ status: PlaceHours.Status) -> Color {
        switch status {
        case .open, .always: Hue.open
        case .closesSoon: Hue.closesSoon
        case .closed, .offSeason: Hue.closed
        }
    }

    /// The words set in bold: "Open", "Closes soon", "Closed", "Open 24 hours".
    static func lead(_ status: PlaceHours.Status) -> String {
        switch status {
        case .open: "Open"
        case .closesSoon: "Closes soon"
        case .closed, .offSeason: "Closed"
        case .always: "Open 24 hours"
        }
    }
}

/// The page's paper, growing out of the card it came from into the whole screen.
private struct GrowingBackdrop: View {
    let box: CGRect
    let radius: CGFloat
    /// Opened from a photo: no box grows, the paper fades in over the whole screen while the photo
    /// grows over it, gone from Search by 40% of the way (the mock's).
    let photo: Bool
    let fades: Bool
    let screen: CGRect
    let progress: LiveSpring

    var body: some View {
        let c = min(max(progress.value, 0), 1)
        if photo {
            Hue.paper.opacity(min(1, c * 2.5))
        } else {
            Hue.paper
                .clipShape(RoundedClip(rect: lerp(box, screen, c), radius: lerp(radius, 0, c)))
                .opacity(radius > 0 && !fades ? 1 : min(1, c * 4))
        }
    }
}

/// The photo a card showed, growing out of the card into the page's top photo and back, its corners
/// squaring off as it goes (Jesse, 2026-11-15: "yes I agree with the mockup 100%", place-photos 10).
/// Drawn as the card and the page draw it, filling its frame round the photo's focus, so the hand-over
/// to the page's own photos at rest can't be seen. It reads the largest bitmap already decoded: the
/// card's at first, the page's sharper one once the pager under it has loaded.
private struct GrowingPhoto: View {
    let url: URL
    let box: CGRect
    let radius: CGFloat
    let width: CGFloat
    let page: PageState
    let progress: LiveSpring

    var body: some View {
        let p = progress.value
        if BusinessPage.inFlight(p) {
            let f = BusinessPage.flight(from: box, width: width, scrollY: page.scrollY, progress: p)
            let loader = FeedCardImageLoader.shared
            ZStack {
                if let image = loader.largest(for: url) {
                    Image(decorative: image, scale: 1)
                        .resizable()
                        .scaledToFill()
                        .offset(FeedCardURLPhoto.offset(image: CGSize(width: image.width, height: image.height),
                                                        box: f.size, focus: loader.focus(for: url)))
                } else {
                    Hue.fill
                }
            }
            .frame(width: f.width, height: f.height)
            .clipShape(RoundedRectangle(cornerRadius: max(0, lerp(radius, 0, min(max(p, 0), 1))), style: .continuous))
            .offset(x: f.minX, y: f.minY)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}

/// The page under a growing photo: shrunk to the photo's width and riding its foot, so the paper's
/// straight edge sits on the photo the whole way, its words fading in from a third of the way (the mock's).
private struct RidingPhoto<Content: View>: View {
    let box: CGRect
    let width: CGFloat
    let page: PageState
    let progress: LiveSpring
    @ViewBuilder let content: Content

    var body: some View {
        let p = progress.value
        let c = min(max(p, 0), 1)
        let flying = BusinessPage.inFlight(p)
        let f = BusinessPage.flight(from: box, width: width, scrollY: page.scrollY, progress: p)
        let k = flying ? f.width / max(width, 1) : 1
        // Where the page's own cover (as tall as the flight's end, scrolled up by scrollY) puts its
        // foot on the flying photo's.
        let photo = width / BusinessPage.heroAspect - max(0, page.scrollY)
        content
            .scaleEffect(k, anchor: .topLeading)
            .offset(x: flying ? f.minX : 0, y: flying ? f.maxY - k * photo : 0)
            .opacity(flying ? min(max((c - 0.35) / 0.5, 0), 1) : 1)
    }
}

/// Opened from a photo, what waits for it to land: hidden while it's on its way, then fading in over
/// the end of the way from `from` (1: only once it rests). Nothing to wait for opens as before.
private struct Landed: ViewModifier {
    let flight: LiveSpring?
    let from: CGFloat

    func body(content: Content) -> some View {
        content.opacity(Self.opacity(flight?.value, from: from))
    }

    static func opacity(_ progress: CGFloat?, from: CGFloat) -> Double {
        guard let progress, BusinessPage.inFlight(progress) else { return 1 }
        guard from < 1 else { return 0 }
        return min(max((min(progress, 1) - from) / (1 - from), 0), 1)
    }
}

/// The page rises from below as it opens and sinks back as it closes.
private struct Rising<Content: View>: View {
    let progress: LiveSpring
    let travel: CGFloat
    @ViewBuilder let content: Content

    var body: some View {
        let p = progress.value
        content
            .offset(y: p >= 1 ? 0 : (1 - max(p, 0)) * travel)
            .opacity(p > 0.001 ? 1 : 0)
    }
}

/// A drag down that starts in the band under the clock and Back sends the page home, following the
/// finger, only while the page is at its top. UIKit's pan, not a SwiftUI drag over the band: that took
/// every touch there, so the cover under it never scrolled the page, swiped its photos or opened on a
/// tap. This one begins only for a finger moving down, more down than across; the page's scroll and the
/// photos' pager wait for it to say no, which it does at once for any other finger (`ChatTimesPan`).
private struct CoverClosePan: UIGestureRecognizerRepresentable {
    let opener: BusinessOpener
    let page: PageState
    /// How far down the screen the band reaches.
    let band: CGFloat

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator() }

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let pan = UIPanGestureRecognizer()
        pan.maximumNumberOfTouches = 1
        pan.delegate = context.coordinator
        return pan
    }

    func updateUIGestureRecognizer(_ pan: UIPanGestureRecognizer, context: Context) {
        context.coordinator.band = band
        context.coordinator.page = page
    }

    func handleUIGestureRecognizerAction(_ pan: UIPanGestureRecognizer, context: Context) {
        let c = context.coordinator
        switch pan.state {
        case .began, .changed:
            let from = c.from ?? opener.progress.value
            c.from = from
            let drop = pan.translation(in: nil).y
            opener.progress.set(min(max(from - drop / SearchMetric.bizDrag, 0), SearchMetric.bizOverDrag))
        case .ended, .cancelled:
            c.from = nil
            let down = pan.velocity(in: nil).y
            let speed = -down / SearchMetric.bizDrag
            if down > SearchMetric.bizFlick || opener.progress.value < SearchMetric.bizKeepOpen {
                opener.close(velocity: speed)
            } else {
                opener.settleOpen(velocity: speed)
            }
        default: c.from = nil
        }
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var band: CGFloat = 0
        var page: PageState?
        var from: CGFloat?

        func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
            guard let pan = recognizer as? UIPanGestureRecognizer, let page, page.scrollY <= 1 else { return false }
            let start = pan.location(in: nil).y - pan.translation(in: nil).y
            let speed = pan.velocity(in: nil)
            return start < band && speed.y > 0 && speed.y > abs(speed.x)
        }

        func gestureRecognizer(_ recognizer: UIGestureRecognizer, shouldBeRequiredToFailBy other: UIGestureRecognizer) -> Bool {
            other.view is UIScrollView
        }
    }
}

/// Back, Share and •••, the Profile's glass circles where the Profile has them (BP app place-pages 11, the
/// place-pages 08 mock): white glass on the cover, solid white with a hairline on a page with no photo. They
/// fade and grow in as the page opens, and stay put while the page scrolls under them. Share opens the app's
/// share sheet; ••• Apple's menu, whose one row mails us the wrong detail (as Report photo does).
private struct TopButtons: View {
    let item: SearchItem
    let opener: BusinessOpener
    let page: PageState
    let top: CGFloat
    @Environment(\.openURL) private var openURL

    var body: some View {
        let p = min(max(opener.progress.value, 0), 1)
        let flat = !page.hasPhotos
        // Each circle grows in about its own middle, as Back did alone.
        let grow = lerp(SearchMetric.bizBackFrom, 1, p)
        HStack(spacing: ProfileMetric.glassBoxGap) {
            ProfileGlassButton(glyph: Image(systemName: "arrow.left"), label: "Back", flat: flat) { opener.close() }
                .scaleEffect(grow)
            Spacer(minLength: 0)
            ProfileGlassButton(glyph: Image(systemName: "square.and.arrow.up"), label: "Share \(item.name)", flat: flat) {
                ShareCenter.shared.present(.place(item))
            }
            .scaleEffect(grow)
            Menu {
                Button("Report a wrong detail", systemImage: "exclamationmark.bubble") {
                    openURL(PhotoReport.wrongDetail(place: item.name))
                }
                // Only while someone runs it (business-accounts 04): an email to Jesse, as the line above.
                if page.taken {
                    Button("Report the owner", systemImage: "person.crop.circle.badge.exclamationmark") {
                        openURL(PhotoReport.wrongOwner(place: item.name))
                    }
                }
            } label: {
                ProfileGlassCircle(glyph: Image(systemName: "ellipsis"), flat: flat)
            }
            .menuStyle(.button)
            .buttonStyle(.press(.squish))
            .scaleEffect(grow)
            .accessibilityLabel("More options, \(item.name)")
        }
        .padding(.horizontal, ProfileMetric.glassSide - (PageMetric.tapMin - ProfileMetric.glass) / 2)
        .padding(.top, top - (PageMetric.tapMin - ProfileMetric.glass) / 2)
        // Every photo failing turns the glass solid white with the page, not in one frame.
        .animation(Motion.smooth, value: flat)
        .opacity(min(max(p * 2 - 1, 0), 1))
        // VoiceOver reads them first, as they sit.
        .accessibilityElement(children: .contain)
        .accessibilitySortPriority(1)
    }
}

/// The logo flies from where it was tapped to its spot at the left, a person's picture's, the white disc
/// and its ring of paper growing in round it (profile-left 03); its middle on the cover's foot, or at
/// the top with no cover. Mid-flight it lifts: its shadow stretches and fades a little, and goes as it
/// lands on the disc. Open, it scrolls with the page. A place with no logo yet flies its letter disc the
/// same way (place-pages 01).
private struct FlyingLogo: View {
    let item: SearchItem
    let source: BusinessOpener.Source
    let from: CGRect
    let width: CGFloat
    let top: CGFloat
    let progress: LiveSpring
    let page: PageState

    @ObservedObject private var logos = POILogoCache.shared

    var body: some View {
        let p = progress.value
        let c = min(max(p, 0), 1)
        // From a photo the logo was never on screen: it doesn't fly, it fades in where it rests as
        // the photo lands (Jesse, 2026-11-15, place-photos 10).
        let fromPhoto = source.photo != nil
        let lift = fromPhoto ? 0 : sin(.pi * c)
        let rest = BusinessPage.logo(width: width, top: top, cover: page.hasPhotos)
        let flying = lerp(fromPhoto ? rest : from, rest, p)
        let shown = fromPhoto ? Landed.opacity(p, from: BusinessPageContent.lettersFrom)
            : (source.fades ? min(1, c * 4) : 1)
        // The disc grows with the logo: 80 pt round the logo's 70 at rest.
        let k = flying.width / BusinessPage.logoSide
        // Search's tile draws the file with its border; the disc shows the ink at the mock's size.
        let grow = item.logo.flatMap { logo in
            logos.image(for: logo.url).map { BusinessPage.logoGrow($0, url: logo.url) }
        } ?? 1
        Group {
            if let logo = item.logo {
                CastLogo(logo: logo, side: flying.width * lerp(fromPhoto ? grow : 1, grow, p), shadow: source.shadow,
                         stretch: 1 + lift * SearchMetric.liftStretch,
                         strength: (1 - lift * SearchMetric.liftFade) * (1 - c))
            } else {
                LetterDisc(initial: item.initial, side: flying.width)
            }
        }
            // The file's empty border spills past the disc's box; the disc stays centred on it.
            .frame(width: flying.width, height: flying.width)
            .background {
                Circle()
                    .fill(Hue.surface)
                    .overlay { Circle().strokeBorder(Hue.ink.opacity(0.16), lineWidth: FriendsMetric.ring) }
                    .padding(ProfileMetric.ring * k)
                    .background(Hue.paper, in: Circle())
                    .frame(width: (ProfileMetric.picture + 2 * ProfileMetric.ring) * k,
                           height: (ProfileMetric.picture + 2 * ProfileMetric.ring) * k)
                    .opacity(fromPhoto ? 1 : c)
            }
            // With the page as it scrolls, and down with it when pulled past its top.
            .offset(x: flying.minX, y: flying.minY - page.scrollY * c)
            .opacity(shown)
            // Every photo failed after it landed: it moves to the top, not jumps.
            .animation(Motion.smooth, value: page.hasPhotos)
            .allowsHitTesting(false)
            // The page's title says the name.
            .accessibilityHidden(true)
    }
}

// MARK: - Drawing a logo on its set

/// A photo-shoot backdrop: a soft light centred near the top, as the mockup's CSS
/// `radial-gradient(130% 95% at 50% 24%, …)` draws it. The ellipse's radii are a
/// share of the box's own width and height, which no SwiftUI gradient takes.
struct SearchBackdrop: View {
    let colors: [Color]
    var stops: [CGFloat] = [0, 0.5, 1]
    var center = UnitPoint(x: 0.5, y: 0.24)
    var radii = CGSize(width: 1.3, height: 0.95)

    var body: some View {
        Canvas { context, size in
            let rx = size.width * radii.width, ry = size.height * radii.height
            guard rx > 0, ry > 0 else { return }
            let c = CGPoint(x: size.width * center.x, y: size.height * center.y)
            context.translateBy(x: c.x, y: c.y)
            context.scaleBy(x: 1, y: ry / rx)
            let gradient = Gradient(stops: zip(colors, stops).map { Gradient.Stop(color: $0, location: $1) })
            let all = CGRect(x: -c.x, y: -c.y * rx / ry, width: size.width, height: size.height * rx / ry)
            context.fill(Path(all), with: .radialGradient(gradient, center: .zero, startRadius: 0, endRadius: rx))
        }
    }
}

/// The floor under a logo: the backdrop darkens a touch toward the bottom, so the logo
/// stands on something.
struct SearchFloor: View {
    var body: some View {
        LinearGradient(stops: [.init(color: Hue.searchFloor.opacity(0), location: 0.6),
                               .init(color: Hue.searchFloor.opacity(0.05), location: 0.68),
                               .init(color: Hue.searchFloor.opacity(0.1), location: 1)],
                       startPoint: .top, endPoint: .bottom)
    }
}

/// The logo itself, with its own outline cast straight down onto the backdrop by an
/// overhead light: dark and tight at the edge, wider and fainter further out
/// (Photoroom's "Soft" shadow, taste.md 2026-10-02; lifted higher off the page 2026-11-08:
/// it falls further below the logo and spreads wider, a little fainter). Three layers, each a share of the
/// logo's size; the CSS blurs are halved, as a SwiftUI shadow radius blurs about as
/// much as a CSS blur twice its size. `stretch` and `strength` lift it mid-flight.
struct CastLogo: View {
    let logo: SearchLogo
    let side: CGFloat
    var shadow: Color? = nil
    var stretch: CGFloat = 1
    var strength: Double = 1

    @ObservedObject private var cache = POILogoCache.shared
    /// Handed down by a page that follows the phone's tilt; none, and the logo has no shine.
    @Environment(PhoneTilt.self) private var tilt: PhoneTilt?

    var body: some View {
        let image = cache.image(for: logo.url)
        ZStack {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .interpolation(.high)
                    // Search's logos are square; a school's crest isn't, and kept its shape.
                    .scaledToFit()
                    .castShadow(shadow ?? logo.shadow, side: side, stretch: stretch, strength: strength)
                    // Over the shadows, not under them: a new lean then redraws the light alone.
                    .overlay { if let tilt { LogoShine(image: image, side: side, tilt: tilt) } }
                    .transition(.opacity)
            }
        }
        .frame(width: side, height: side)
        // A logo that lands after its tile is showing fades in rather than popping; a cached
        // one is there on the first frame and never animates.
        .animation(Motion.smooth, value: image != nil)
        // A logo whose fetch failed (offline when the places loaded) asks again when it is
        // next on screen; one already loaded or in flight is skipped by the cache.
        .task(id: logo.url) { cache.prefetch([logo.url]) }
        #if DEBUG
        .onAppear { ReadAheadLog.cameOn("logo", ready: cache.image(for: logo.url) != nil, logo.url) }
        #endif
    }
}

extension View {
    /// `CastLogo`'s shadow, the view's own outline cast straight down in three layers, each a share of `side`: Search's
    /// logos and a game's team logos (game-card 26). `stretch` and `strength` lift it mid-flight; a game's page casts it
    /// stronger to show on the team colors. `drop` moves it further down, for a logo raised off it (framed-card 03).
    func castShadow(_ color: Color, side: CGFloat, stretch: CGFloat = 1, strength: Double = 1, drop: CGFloat = 0) -> some View {
        shadow(color: color.opacity(0.32 * strength), radius: max(1.4, side * 0.02) * stretch / 2, y: side * 0.016 * stretch + drop)
            .shadow(color: color.opacity(0.20 * strength), radius: side * 0.10 * stretch / 2, y: side * 0.055 * stretch + drop)
            .shadow(color: color.opacity(0.13 * strength), radius: side * 0.26 * stretch / 2, y: side * 0.13 * stretch + drop)
    }
}

/// A soft oval glow on a logo, in the logo's own shape: the reflection of a light straight
/// above, over the logo's middle while the phone is held level, moving whichever way it
/// tips (Jesse, 2026-10-11, taste.md: a 360 light, an oval, shining straight down). Its own
/// view, so a new lean redraws the glow and not the logo.
private struct LogoShine: View {
    let image: UIImage
    let side: CGFloat
    let tilt: PhoneTilt

    var body: some View {
        let m = SearchMetric.self
        // An oval wider than it is tall, its edge where the frame's is, centred where the
        // lean puts it, then cut to the logo.
        EllipticalGradient(stops: [
            .init(color: Hue.logoShine.opacity(m.shinePeak), location: 0),
            .init(color: Hue.logoShine.opacity(m.shineShoulder), location: m.shineShoulderAt),
            .init(color: Hue.logoShine.opacity(0), location: m.shineFadeAt),
        ], center: .center, endRadiusFraction: 0.5)
            .frame(width: side * 2 * m.shineReachX, height: side * 2 * m.shineReachY)
            .position(x: side * (0.5 + m.shineTravel * tilt.lean.x),
                      y: side * (0.5 + m.shineTravel * tilt.lean.y))
            .frame(width: side, height: side)
            .mask { Image(uiImage: image).resizable() }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// A rounded rectangle at a set place: the backdrop's window as it grows.
nonisolated struct RoundedClip: Shape {
    var rect: CGRect
    var radius: CGFloat

    func path(in _: CGRect) -> Path {
        Path(roundedRect: rect, cornerRadius: radius, style: .continuous)
    }
}

private func lerp(_ a: CGFloat, _ b: CGFloat, _ t: CGFloat) -> CGFloat { a + (b - a) * t }

private func lerp(_ a: CGRect, _ b: CGRect, _ t: CGFloat) -> CGRect {
    CGRect(x: lerp(a.minX, b.minX, t), y: lerp(a.minY, b.minY, t),
           width: lerp(a.width, b.width, t), height: lerp(a.height, b.height, t))
}
