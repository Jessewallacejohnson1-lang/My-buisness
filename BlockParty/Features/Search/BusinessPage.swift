//
//  BusinessPage.swift
//  Block Party — a Place's page, pushed onto the shell's stack as every other page is, sliding in
//  whole from the side (Jesse, 2026-12-08, BP app place-page-open 01: "copy Instagram"): laid out like
//  a person's Profile (Jesse, 2026-11-25, BP app profile-left 03): the photos Block Party saved of it
//  swiping as the cover, straight-edged at Places' height under a band where it runs on blurred (BP app
//  backlog 67), its own lettering see-through and whole on it, its whole logo on a white disc at the left with
//  its middle on the cover's foot, Follow and the round
//  map beside it, its name and what it is under it on the left, then its hours, street, own words, links
//  and Events. With no photo there is no cover: the logo sits at the top left of the plain page. Back, or
//  the edge swipe, slides it out the way it came.
//

import SwiftUI
import UIKit

/// A Place's page on the shell's stack.
struct PlaceRoute: Hashable {
    let item: SearchItem
}

/// The open business, over the whole screen. Draws nothing while nothing is open.
struct BusinessPage: View {
    let item: SearchItem
    @Environment(\.feedViews) private var taps
    /// Back from an Event pushed on top shows the page again: still one open.
    @State private var counted = false

    var body: some View {
        BusinessPageBody(item: item)
            .timesOpen("place")
            // Each open counts for its Insights (business-accounts 10), whichever tab or card it came from.
            .onAppear {
                guard !counted else { return }
                counted = true
                if let place = item.placeID { taps?.insight(place, .place, .open) }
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
                  let site = LinkSite(url)
            else { return nil }
            switch kind {
            case "website": return LinkRow(kind: .website, glyph: "globe", text: site.name, url: url)
            case "facebook": return LinkRow(kind: .facebook, glyph: "f.circle", text: LinkSite.App.facebook.word, url: url)
            default: return LinkRow(kind: .instagram, glyph: "camera", text: LinkSite.App.instagram.word, url: url)
            }
        }
    }

    /// A link's mark in its 21 pt box: Facebook's and Instagram's own logos in colour at the glyphs' measured 18 pt
    /// (Meta's files, unchanged; business-accounts 22), the website's globe in the page's grey.
    @ViewBuilder static func mark(_ link: LinkRow) -> some View {
        switch link.kind {
        case .facebook, .instagram:
            Image(link.kind == .facebook ? "FacebookLogo" : "InstagramGlyph")
                .resizable()
                .scaledToFit()
                .frame(width: SearchMetric.bizIconGlyph, height: SearchMetric.bizIconGlyph)
                .frame(width: SearchMetric.bizIcon, height: SearchMetric.bizIcon)
        default:
            Image(systemName: link.glyph)
                .font(.glyph(SearchMetric.bizIconGlyph))
                .foregroundStyle(Hue.weekday)
                .frame(width: SearchMetric.bizIcon, height: SearchMetric.bizIcon)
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

    /// A business page's photo, Places' (BP app backlog 67, Mock 3; profile-middle SPEC): 234 pt tall on a 393 pt
    /// phone, 239 on a 402, under a 24 pt band where the same photo runs on blurred (Jesse: "a blend blur at the very
    /// top tip ... move the photo slightly more down"), so the cover is 263 pt on a 402. `heroAspect` stays the
    /// Town page's.
    static let photoAspect: CGFloat = 393.0 / 234.0
    static let blurBand: CGFloat = 24

    /// The logo's white disc, Places' photo: 96 pt, in its 4 pt ring of paper (104 pt in all).
    static let logoDisc: CGFloat = 96

    /// With no cover, the logo's disc starts where a person's picture does (`ProfileMetric.pictureTop`) (picked).
    static let bareEdge: CGFloat = ProfileMetric.pictureTop + logoDisc / 2

    /// The logo inside its 96 pt white disc, 5 pt in from the disc's edge all round (4 pt and its 1 pt
    /// line), whole: a round logo fills it, a wide one keeps its width, nothing is cut.
    static let logoSide = logoDisc - 10

    /// The logo's ink, its file's empty border left out, at most this wide or tall: Mock 3's, Bad Habit's badge
    /// 71 pt across on the 96 pt disc (its file drawn 86 pt, 211 of its 256 px inked).
    static let logoInk: CGFloat = 71

    /// How much bigger than `logoSide` the logo's file is drawn at rest, so its ink shows as the mock's:
    /// at most `logoInk` across, and never past `logoSide`'s circle (a square sits smaller, `LogoFit`).
    @MainActor static func logoGrow(_ image: UIImage, url: URL) -> CGFloat {
        let fit = LogoFit.of(image, url: url)
        let ink = fit.image.size, file = max(image.size.width, image.size.height)
        guard ink.width > 0, ink.height > 0, file > 0 else { return 1 }
        return fit.across(disc: logoDisc) * file / ink.width / logoSide
    }

    /// Where the logo's middle sits: on the cover's foot (the blurred band and the photo under it), or with
    /// none at a person's picture's spot.
    static func edge(width: CGFloat, top: CGFloat, cover: Bool) -> CGFloat {
        cover ? blurBand + width / photoAspect : top + bareEdge
    }

    /// Where the logo rests: at the left, its disc 20 pt from the side, its middle on `edge`, as a person's picture.
    static func logo(width: CGFloat, top: CGFloat, cover: Bool) -> CGRect {
        let mid = edge(width: width, top: top, cover: cover)
        return CGRect(x: ProfileMetric.pictureSide + (logoDisc - logoSide) / 2, y: mid - logoSide / 2,
                      width: logoSide, height: logoSide)
    }

    /// The line under the name (BP app backlog 67): what it is, for its chip, and its real follower count; nil with
    /// neither, so there is no line.
    static func kindLine(kind: String?, followers: Int) -> (chip: String?, count: String?)? {
        let chip = kind.flatMap { $0.isEmpty ? nil : $0 }, count = FollowWords.count(followers)
        return chip == nil && count == nil ? nil : (chip, count)
    }

}

/// What the page's scroll tells the logo over it: how far down the page is, and whether a photo is left
/// for it to rest on (none, and it sits at the top instead).
@MainActor @Observable
private final class PageState {
    var scrollY: CGFloat = 0
    var hasPhotos: Bool
    /// Someone else runs it (business-accounts 04): its ••• can report the owner.
    var taken = false

    init(hasPhotos: Bool) {
        self.hasPhotos = hasPhotos
    }
}

private struct BusinessPageBody: View {
    /// The page as last saved: an Owner's edit shows at once (business-accounts 17).
    @State private var item: SearchItem
    @State private var page: PageState
    @Environment(\.dismiss) private var dismiss

    init(item: SearchItem) {
        _item = State(initialValue: item)
        _page = State(initialValue: PageState(hasPhotos: !item.photos.isEmpty))
    }

    var body: some View {
        // Measured inside the safe area, drawn over the whole screen: a reader that ignores the
        // safe area reports no insets, and the page needs the top one.
        GeometryReader { geo in
            let insets = geo.safeAreaInsets
            let full = CGSize(width: geo.size.width + insets.leading + insets.trailing,
                              height: geo.size.height + insets.top + insets.bottom)
            ZStack(alignment: .topLeading) {
                Hue.paper
                BusinessPageContent(item: item, page: page, size: full, top: insets.top) { item = $0 }
                PlaceLogo(item: item, width: full.width, top: insets.top, page: page)
                // Over the logo, which scrolls up under it.
                TopButtons(item: item, page: page, top: insets.top) { dismiss() }
            }
            .frame(width: full.width, height: full.height, alignment: .topLeading)
            .offset(x: -insets.leading, y: -insets.top)
            .accessibilityElement(children: .contain)
        }
        .ignoresSafeArea(.keyboard)
        // Hidden, never `navigationBarBackButtonHidden`: `SwipeBack` (RootView) keeps the swipe.
        .toolbar(.hidden, for: .navigationBar)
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
    /// The Owner saved the page (business-accounts 17).
    let saved: (SearchItem) -> Void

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
    /// Edit page is open.
    @State private var editing = false
    @Environment(SearchModel.self) private var search
    @Environment(EventCalendarModel.self) private var calendar: EventCalendarModel?

    /// Where its Claim stands for you: your own Claim at once (no Follow before Post), else the page's read.
    private var state: ClaimState? {
        if let mine = owner.claim(place: item.entryId) { return mine.state }
        return claim?.state
    }

    /// What its Follow follows: the place itself.
    private var follow: FollowTarget? { item.placeID.map { FollowTarget(type: .place, id: $0) } }

    /// "Is this yours?" shows under About: nobody runs the Place, and you run or wait on none (a second Claim would
    /// replace yours).
    private var asksClaim: Bool { state == .open && owner.mine == nil && item.entryId != nil }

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
            CoverPhotoViewer(photos: photos, page: $viewerPage, fallbackAspect: BusinessPage.photoAspect)
                .navigationTransition(.zoom(sourceID: "cover", in: zoom))
        }
        .onChange(of: photos.isEmpty) { _, none in page.hasPhotos = !none }
        .sheet(isPresented: $editing) {
            EditPlaceSheet(item: item) { shown in
                withAnimation(Motion.smooth) { saved(shown) }
                // Search, the map and every other page read it fresh.
                Task { await search.reloadPlaces() }
            }
        }
    }

    /// The cover, Places' height with a straight foot, under its blurred band (Mock 3). With no photo it is only
    /// the room above the logo's middle: the page's paper fills it.
    private var hero: some View {
        Color.clear
            .frame(height: BusinessPage.edge(width: size.width, top: top, cover: !photos.isEmpty))
            .overlay(alignment: .top) {
                if !photos.isEmpty {
                    GeometryReader { proxy in
                        PhotoPager(urls: photos.map(\.url), page: $cover.page, shown: $cover.shown,
                                   value: cover.spoken(photos), onFailure: { cover.fail($0, of: item.photos) },
                                   topBlur: BusinessPage.blurBand, open: openPhotos)
                        .frame(width: proxy.size.width, height: proxy.size.height)
                        .accessibilityAction(named: "Open photos") { openPhotos() }
                    }
                }
            }
            // The photos open whole from the sharp photo under the blurred band and land back on it: from the whole
            // cover the photo landed sharp over the band and then shifted (backlog 67 review).
            .overlay(alignment: .bottom) {
                if !photos.isEmpty {
                    Color.clear
                        .frame(height: size.width / BusinessPage.photoAspect)
                        .matchedTransitionSource(id: "cover", in: zoom)
                        .allowsHitTesting(false)
                }
            }
            .pullStretch()
            // Its name in its own lettering, white and see-through, low on the cover and whole, the logo
            // beside it at the left (profile-left 03). Only lettering: an emblem shows nothing here.
            .overlay(alignment: .bottom) {
                if let name = item.nameArt, !name.emblem, !photos.isEmpty {
                    PlaceNameArt(name: name, spoken: item.name)
                        // Its top no higher than the safe area's under the blurred band, clear of the clock and the
                        // island, and on the sharp photo: the size it was before the band, 24 pt lower (Mock 3).
                        .frame(maxHeight: max(0, BusinessPage.edge(width: size.width, top: top, cover: true)
                                                - BusinessPage.blurBand - PlaceNameArt.bottom - top))
                        .opacity(PlaceNameArt.seeThrough)
                        .padding(.bottom, PlaceNameArt.bottom)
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
            }
    }

    /// Once the photo on screen has landed (VoiceOver's Open photos too): before, the viewer opened on black.
    private func openPhotos() {
        let page = cover.page ?? 0
        guard photos.indices.contains(page), PhotoPager.isShown(photos[page].url, in: cover.shown) else { return }
        Haptics.light()
        viewerPage = cover.page
        showingPhotos = true
    }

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
                AboutPill(text: about)
                    .padding(.top, SearchMetric.bizPillTop - overhang)
            }

            // One line under About while nobody runs the Place (07's screen 3, from Google Maps), About or not.
            if asksClaim, let entry = item.entryId {
                Button {
                    owner.setup = .place(PlaceMatch(entryId: entry, name: item.name, address: item.street,
                                                    logoUrl: nil, emailDomain: claim?.emailDomain))
                } label: {
                    Text("Is this yours?")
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

            // Its latest News (BP app area-news 11), then its Events, last on the page (profile-left 05): no section when
            // it has none.
            if let entry = item.entryId {
                // The first of them right under the About pill, its hairline 20 pt under it.
                let first = item.about != nil && !asksClaim ? SearchMetric.bizPillBottom : PlaceEventsMetric.sectionTop
                let hasNews = calendar?.latestNews[.place(entry)]?.isEmpty == false
                LatestNewsSection(from: .place(entry), top: first)
                PlaceEventsSection(entryId: entry, top: hasNews ? PlaceEventsMetric.sectionTop : first)
            }
        }
        .padding(.horizontal, Metric.inset)
        .padding(.bottom, SearchMetric.tabBarClearance)
        // Paper to the bottom of the screen, however little the page says, and a screen further,
        // so pushing the page up past its end never shows what is under it.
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

    /// A person's head (`ProfilePage`, profile-left 03): the logo's lower half at the left (`PlaceLogo`
    /// draws it over the page), Follow and the round map beside it, their middle 27 pt under its middle,
    /// then on the left the name 12 pt under the logo and what it is in its chip with its real count (backlog 67).
    private var head: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Beside the logo, or under it once they no longer fit (the largest text sizes).
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: 0) {
                    logoRoom
                    Spacer(minLength: ProfileMetric.sideGap)
                    // Where they were beside the 80 pt disc: Mock 3 keeps them there.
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

            SwitchName(name: item.name)
                .padding(.top, ProfileMetric.nameUnder)

            kindRow
                .padding(.top, SearchMetric.bizKindTop)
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

    /// Website, Facebook, Instagram as small icons (the mock's `.ics`), each its link in its own 44 pt
    /// box round its 21 pt glyph, the boxes side by side, and named for VoiceOver ("badhabitbeer.com", "Facebook").
    private func linkIcons(_ links: [BusinessPage.LinkRow]) -> some View {
        HStack(spacing: 0) {
            ForEach(links, id: \.self) { link in
                Button {
                    if let place = item.placeID { taps?.insight(place, .place, link.kind) }
                    openURL(link.url)
                } label: {
                    BusinessPage.mark(link)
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

    /// Edit page, at once.
    private func openEdit() {
        Haptics.light()
        editing = true
    }

    /// Apple Maps on the place, counted for its Insights as directions (business-accounts 10).
    private func openDirections(_ map: URL) {
        if let place = item.placeID { taps?.insight(place, .place, .directions) }
        openURL(map)
    }

    /// The room the logo's disc takes under its middle.
    private var logoRoom: some View {
        Color.clear.frame(width: BusinessPage.logoDisc, height: BusinessPage.logoDisc / 2)
    }

    /// What it is in Nextdoor's outlined chip and its real follower count beside it (Jesse, 2026-12-16, BP app backlog
    /// 67): the chip 30 pt tall, 12 pt in, 8 pt corners and a 1 pt line, its word Apple 15 medium in ink; the count
    /// grey Apple 15, 10 pt after it, centred on it. Not a button. Both wrap at the largest text sizes rather than
    /// cut. No kind: the count alone, as before; neither: no line.
    @ViewBuilder private var kindRow: some View {
        let followers = follow.map { actions.follow($0).count } ?? 0
        if let line = BusinessPage.kindLine(kind: item.sub, followers: followers) {
            if let chip = line.chip {
                let shape = RoundedRectangle(cornerRadius: Radius.kindChip, style: .continuous)
                HStack(spacing: SearchMetric.bizChipGap) {
                    Text(chip)
                        .font(.sansMedium(15))
                        .foregroundStyle(Hue.ink)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, SearchMetric.bizChipSide)
                        .padding(.vertical, SearchMetric.bizChipTextPad)
                        .frame(minHeight: SearchMetric.bizChip)
                        .background(Hue.paper, in: shape)
                        .overlay(shape.strokeBorder(Hue.chipEdge, lineWidth: SearchMetric.bizChipLine))
                    if let count = line.count {
                        followerCount(count, font: .sans(15))
                    }
                }
                .accessibilityElement(children: .combine)
            } else if let count = line.count {
                followerCount(count, font: .sans(16))
            }
        }
    }

    private func followerCount(_ count: String, font: Font) -> some View {
        Text(count)
            .font(font)
            .foregroundStyle(Hue.inkSecondary)
            .fixedSize(horizontal: false, vertical: true)
            .contentTransition(.numericText())
            .animation(Motion.smooth, value: count)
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
                // Beside Post, as Instagram's Edit profile beside Share profile (business-accounts 17, mock frame 1).
                if item.entryId != nil {
                    Button { openEdit() } label: {
                        SideCapsule(light: true) { Text("Edit") }
                    }
                    .buttonStyle(.press(.squish))
                    .accessibilityLabel("Edit page")
                }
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

/// Its own words in one pill with no heading (Jesse, 2026-12-16, BP app backlog 67: "remove the about and make a pill
/// that the words are in"): Apple 17 in ink on 22 pt lines, in the kind chip's 1 pt line with 22 pt corners, 16 pt in at
/// the sides and 13 at top and foot, the page's width, three lines at most, cut with "…". A tap on a cut pill opens the
/// rest in place and a second shuts it, the box moving and the words switching at once (as `AboutSection`); one that
/// fits is no button.
private struct AboutPill: View {
    let text: String

    @State private var expanded = false
    /// The words' height in full and at three lines, so the pill is a button only when the clamp cuts them.
    @State private var fullHeight: CGFloat = 0
    @State private var clampedHeight: CGFloat = 0

    var body: some View {
        if fullHeight > clampedHeight + 1 {
            Button {
                withAnimation(Motion.smooth) { expanded.toggle() }
            } label: {
                pill
            }
            .buttonStyle(.press(.squish))
            .accessibilityLabel(text)
            .accessibilityHint(expanded ? "Shows less" : "Shows all of it")
        } else {
            pill.accessibilityElement(children: .combine)
        }
    }

    private var pill: some View {
        let shape = RoundedRectangle(cornerRadius: Radius.aboutPill, style: .continuous)
        return words(lines: expanded ? nil : SearchMetric.bizPillLines)
            .animation(nil, value: expanded)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background { probe }
            .frame(height: boxHeight, alignment: .top)
            .clipped()
            .padding(.horizontal, SearchMetric.bizPillSide)
            .padding(.vertical, SearchMetric.bizPillPad)
            .background(Hue.paper, in: shape)
            .overlay(shape.strokeBorder(Hue.chipEdge, lineWidth: SearchMetric.bizChipLine))
    }

    private func words(lines: Int?) -> some View {
        Text(text)
            .font(.sans(17))
            .foregroundStyle(Hue.ink)
            .lineSpacing(SearchMetric.bizPillLineGap)
            .lineLimit(lines)
            .fixedSize(horizontal: false, vertical: true)
    }

    /// The full height open, three lines' shut; nil until the probe has measured, so the first frame lays out naturally.
    private var boxHeight: CGFloat? {
        guard fullHeight > 0 else { return nil }
        return expanded ? fullHeight : clampedHeight
    }

    /// The words set twice out of sight, in full and at three lines. Text measuring text: nothing reads the scroll.
    private var probe: some View {
        ZStack(alignment: .top) {
            words(lines: nil)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { fullHeight = $0 }
            words(lines: SearchMetric.bizPillLines)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { clampedHeight = $0 }
        }
        .hidden()
        .accessibilityHidden(true)
    }
}

/// Back, Share and •••, the Profile's glass circles where the Profile has them (BP app place-pages 11, the
/// place-pages 08 mock): white glass on the cover, solid white with a hairline on a page with no photo. They
/// stay put while the page scrolls under them. Share opens the app's share sheet; ••• Apple's menu, whose one
/// row mails us the wrong detail (as Report photo does). On your own page, switched to it, ☰ for Settings in its place.
private struct TopButtons: View {
    let item: SearchItem
    let page: PageState
    let top: CGFloat
    let back: () -> Void
    @Environment(\.openURL) private var openURL
    @Environment(\.ownerYou) private var ownerYou

    var body: some View {
        let flat = !page.hasPhotos
        HStack(spacing: ProfileMetric.glassBoxGap) {
            TopBack(flat ? .white : .frost, action: back)
            Spacer(minLength: 0)
            // Opened as your Profile, switched to it (business-accounts 14, you-tab 17): Messages at the right too, as on
            // your Profile, since an Owner's bar has no Friends tab.
            if ownerYou { MessagesPlane(circled: true, flat: flat) }
            TopButton(glyph: Image(systemName: "square.and.arrow.up"), label: "Share \(item.name)", ground: flat ? .white : .frost) {
                ShareCenter.shared.present(.place(item))
            }
            // Your own page: ☰ for Settings, as your Profile's (business-accounts 31). Nobody reports their own.
            if ownerYou {
                SettingsButton(ground: flat ? .white : .frost)
            } else {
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
                    TopCircle(glyph: Image(systemName: "ellipsis"), ground: flat ? .white : .frost)
                }
                .menuStyle(.button)
                .buttonStyle(.press(.squish))
                .accessibilityLabel("More options, \(item.name)")
            }
        }
        .padding(.horizontal, PageMetric.backLead)
        .padding(.top, top)
        // Every photo failing turns the glass solid white with the page, not in one frame.
        .animation(Motion.smooth, value: flat)
        // VoiceOver reads them first, as they sit.
        .accessibilityElement(children: .contain)
        .accessibilitySortPriority(1)
    }
}

/// The logo at its spot at the left, a person's picture's, on its white disc with its ring of paper
/// (profile-left 03): its middle on the cover's foot, or at the top with no cover. It scrolls with the
/// page. A place with no logo yet shows its initials circle (Jesse, 2026-12-28).
private struct PlaceLogo: View {
    let item: SearchItem
    let width: CGFloat
    let top: CGFloat
    let page: PageState

    @ObservedObject private var logos = POILogoCache.shared

    var body: some View {
        let rest = BusinessPage.logo(width: width, top: top, cover: page.hasPhotos)
        // Search's tile draws the file with its border; the disc shows the ink at the mock's size.
        let grow = item.logo.flatMap { logo in
            logos.image(for: logo.url).map { BusinessPage.logoGrow($0, url: logo.url) }
        } ?? 1
        Group {
            if let logo = item.logo {
                CastLogo(logo: logo, side: rest.width * grow, shadow: item.markShadow, strength: 0)
            } else {
                InitialsCircle(name: item.name, size: rest.width)
            }
        }
            // The file's empty border spills past the disc's box; the disc stays centred on it.
            .frame(width: rest.width, height: rest.width)
            .background {
                Circle()
                    .fill(Hue.surface)
                    .overlay { Circle().strokeBorder(Hue.ink.opacity(0.16), lineWidth: FriendsMetric.ring) }
                    .padding(ProfileMetric.ring)
                    .background(Hue.paper, in: Circle())
                    .frame(width: BusinessPage.logoDisc + 2 * ProfileMetric.ring,
                           height: BusinessPage.logoDisc + 2 * ProfileMetric.ring)
                    // On the cover's foot: a press on the cover dims it whole, with the page.
                    .dimsOverPicture()
            }
            // With the page as it scrolls, and down with it when pulled past its top.
            .offset(x: rest.minX, y: rest.minY - page.scrollY)
            // Every photo failed: it moves to the top, not jumps.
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
    /// Cut the file's empty margin first, so `side` is the logo's own size: on a white circle (`SeatedLogo`).
    var trim = false

    @ObservedObject private var cache = POILogoCache.shared
    /// Handed down by a page that follows the phone's tilt; none, or a logo that isn't `lit` (a school's or a
    /// team's), and the logo has no shine.
    @Environment(PhoneTilt.self) private var tilt: PhoneTilt?

    var body: some View {
        let image = cache.image(for: logo.url).map { trim ? LogoFit.of($0, url: logo.url).image : $0 }
        ZStack {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .interpolation(.high)
                    // Search's logos are square; a school's crest isn't, and kept its shape.
                    .scaledToFit()
                    .castShadow(shadow ?? logo.shadow, side: side, stretch: stretch, strength: strength)
                    // Over the shadows, not under them: a new lean then redraws the light alone.
                    .overlay { if let tilt, logo.lit { LogoShine(image: image, side: side, tilt: tilt) } }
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

extension UIImage {
    private static let inkedCache = NSCache<UIImage, UIImage>()

    /// The image without its empty margin, where nothing is drawn: Search's logo files leave from none of it to a
    /// third of each side (measured 2026-12-11), so a logo cut this way fills the size it's given. Made once per image.
    var inked: UIImage {
        if let done = Self.inkedCache.object(forKey: self) { return done }
        guard let cg = cgImage, let box = cg.inkBox, box.size != CGSize(width: cg.width, height: cg.height),
              let cut = cg.cropping(to: box) else {
            // Kept too, so a logo with no margin isn't scanned again on every draw (a held card's, framed-card 07).
            Self.inkedCache.setObject(self, forKey: self)
            return self
        }
        let done = UIImage(cgImage: cut, scale: scale, orientation: imageOrientation)
        Self.inkedCache.setObject(done, forKey: self)
        return done
    }
}

extension CGImage {
    /// The smallest box, in pixels from the top left, that holds every pixel drawn at more than 8% opacity.
    var inkBox: CGRect? {
        let w = width, h = height
        var alpha = [UInt8](repeating: 0, count: w * h)
        let drawn = alpha.withUnsafeMutableBytes { bytes -> Bool in
            guard let ctx = CGContext(data: bytes.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w,
                                      space: CGColorSpaceCreateDeviceGray(),
                                      bitmapInfo: CGImageAlphaInfo.alphaOnly.rawValue) else { return false }
            ctx.draw(self, in: CGRect(x: 0, y: 0, width: w, height: h))
            return true
        }
        guard drawn else { return nil }
        var minX = w, minY = h, maxX = -1, maxY = -1
        for y in 0..<h {
            for x in 0..<w where alpha[y * w + x] > 20 {
                minX = min(minX, x); maxX = max(maxX, x); minY = min(minY, y); maxY = max(maxY, y)
            }
        }
        guard maxX >= 0 else { return nil }
        return CGRect(x: minX, y: minY, width: maxX - minX + 1, height: maxY - minY + 1)
    }
}

extension View {
    /// `CastLogo`'s shadow, the view's own outline cast straight down in three layers, each a share of `side`: Search's
    /// logos and a game's team logos (game-card 26). `stretch` and `strength` lift it mid-flight; a game's page casts it
    /// stronger to show on the team colors.
    func castShadow(_ color: Color, side: CGFloat, stretch: CGFloat = 1, strength: Double = 1) -> some View {
        shadow(color: color.opacity(0.32 * strength), radius: max(1.4, side * 0.02) * stretch / 2, y: side * 0.016 * stretch)
            .shadow(color: color.opacity(0.20 * strength), radius: side * 0.10 * stretch / 2, y: side * 0.055 * stretch)
            .shadow(color: color.opacity(0.13 * strength), radius: side * 0.26 * stretch / 2, y: side * 0.13 * stretch)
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
