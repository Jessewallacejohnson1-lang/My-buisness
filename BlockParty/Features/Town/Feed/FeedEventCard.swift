//
//  FeedEventCard.swift
//  Block Party — reusable static visual for a normalized feed event.
//
//  Instagram's layout, Apple News's type (Jesse, 2026-09-19). No row above the
//  photograph: the host — the business, parish or neighbour putting the event on —
//  rides the photo's top right as its logo or photo, as Apple News marks a story with
//  its paper's (Jesse, 2026-10-29, BP app references/found-posts); the headline is set
//  OVER the photograph, ranged left off its bottom-left corner. The host's picture
//  opens its own page (follows 08); one with no page of its own opens the Event's.
//
//  The card has no container of its own: no fill, no border, no shadow. The only
//  edge on screen is the PICTURE's: it is inset by `inset` like everything
//  else on the card, carries a 20pt corner and takes the photo's own shape, so an
//  event reads as a cut card sunk into the page rather than a photo running off both
//  bezels. The title, when, the place and who's going stay over it (Jesse, 2026-10-19, BP app
//  docs/plans/event-card; 2026-11-07, inside-cards 24), when in plain words just under the title
//  with no chip (inside-cards 26). A card with no photo, the white card and a game's, has who's going in the
//  line under it. Nothing else is under a card: holding it opens Apple's menu, Share first
//  (`TownCardHold`). Attend is the Event page's, and the Event of the day poster's (Jesse,
//  event-card 07).
//
//  The headline face is the SYSTEM face (`.sansBold`), not the display face: Apple
//  News sets its headlines in SF, and that is the reference Jesse gave.
//

import SwiftUI
import UIKit
import UIKit.UIGestureRecognizerSubclass

struct FeedEventCard: View {
    let item: FeedCardItem
    /// Share in the card's hold menu.
    let onShare: (() -> Void)?
    let debugAutoplay: Bool
    /// Its sides: the Town feed's 8 (`TownFeedMetric.cardInset`).
    let inset: CGFloat
    /// On a school's page (BP app school-feed 02, Mock 4): a game is 257 pt tall, with "vs" between its logos; the
    /// Town card's is 208.
    let schoolGame: Bool

    @Environment(\.accessibilityReduceMotion) private var accessibilityReduceMotion
    /// Read so the card's one-line labels can take a second line at accessibility
    /// sizes. The same trade `PostingCard`'s header already makes: a clipped line is
    /// worse than a taller card.
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    /// The photos whose bitmaps are on screen: a credit waits for its photo.
    @State private var shownPhotos: Set<URL> = []
    /// A single photo that could not be loaded (taken down, or offline): the card turns to ink.
    @State private var failedPhoto: URL?
    /// Report from the hold menu: the ••• sheet, opened at its reasons.
    @State private var menuPresented = false
    @State private var likeBurst = FeedLikeBurst()
    /// Two fingers have lifted the card's face (`pinchToZoom`): its buttons step aside.
    @State private var faceLifted = false
    /// Going and Heart, shared with the event page, so a Join there shows here at once.
    @Environment(RealLifeActions.self) private var actions
    /// The collab menu's logos, by URL, drawn once each is in (town-feed 58; Jesse at Check-in 2: "add logos to names").
    @State private var menuLogos: [URL: Image] = [:]
    @State private var hostTapped = Date.distantPast
    @Environment(\.hostOpener) private var hostOpener
    /// Marks this card as the one its page zooms out of (card-opens-luma 03).
    @Environment(Opener.self) private var opener: Opener?
    /// This card's own zoom key: the same Event can show twice in the feed.
    @State private var zoomKey = UUID()
    /// A tap on its host goes up with the Town feed's views (feed-learns 02).
    @Environment(\.feedViews) private var taps

    init(item: FeedCardItem, onShare: (() -> Void)? = nil, debugAutoplay: Bool = false,
         inset: CGFloat = TownFeedMetric.contentInset, schoolGame: Bool = false) {
        self.item = item
        self.onShare = onShare
        self.debugAutoplay = debugAutoplay
        self.inset = inset
        self.schoolGame = schoolGame
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // The photo is the link to the event's page. The line under it stays outside it, so
            // "Can't go?" keeps its own tap. A Town card holds still under a finger (Jesse, 2026-12-08: "I want it
            // to be stagnant"; BP app town-feed 86): only a hold lifts it, into its share card.
            NavigationLink(value: item) {
                VStack(alignment: .leading, spacing: 0) {
                    face
                        // The white card with no photo is too low for a like's floating hearts, which rise past its
                        // top: it zooms from here, so the zoom's clip never cuts them (BP app backlog 150, 160).
                        .cardZoomSource(item.isPhotoless ? zoomKey : nil, corner: Radius.card)
                        // Two fingers lift the photo where it sits; its words and buttons step aside (BP app photo-zoom).
                        .pinchToZoom(corner: Radius.card, slot: Hue.paper, lifted: $faceLifted)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(FeedCardLinkStyle())
            // Beside the link's own tap, never instead of it, and before the buttons over it, so theirs mark nothing.
            .simultaneousGesture(TapGesture().onEnded { opener?.markZoom(zoomKey, for: item.id) })
            .accessibilityIdentifier("event-card-link")
            // The heart in the card's bottom right corner, over the link as its own button: one spot on
            // the photo, the white card and the game card, in glass on the game's colors (event-card 06; inside-cards 24;
            // game-card 33).
            .overlay(alignment: .bottomTrailing) {
                if actions.canAct {
                    TownCardHeart(item: item, onWhite: item.isPhotoless)
                        .wakesAtLaunch(2)
                        .padding(TownCardHeart.inset)
                        .stepsAside(faceLifted)
                }
            }
            // On the white card with no photo, its logo is the host's mark, its own button over the
            // link in the same way, at the card's left (no-photo-cards).
            .overlay(alignment: .leading) {
                if item.isPhotoless, marksHost {
                    whiteCardMark
                        .padding(.leading, NoPhotoCard.Metric.horizontal)
                }
            }
            // The host's mark on the photo's top right, its own button over the link, as the heart is:
            // it opens the host's page (follows 08), not the Event's.
            .overlay(alignment: .topTrailing) {
                if showsHostMark {
                    hostMark
                        .padding(PhotoChip.inset)
                        .stepsAside(faceLifted)
                }
            }
            // Its page grows out of this card and shrinks back into it (card-opens-luma 03), the heart and host's mark
            // with it: on the picture alone they hung over the gap until it landed (BP app backlog 160).
            .cardZoomSource(item.isPhotoless ? nil : zoomKey, corner: Radius.card)
            // Held: Apple's menu, the card lifted in its share card's look (framed-card 02).
            .modifier(TownCardHold(id: item.id, hostName: item.hostName, why: item.why, share: onShare,
                                   story: { SharePayload.event(item).story }, report: item.why == nil ? nil : $menuPresented, event: item))
            // The feed's side insets, outside the card and its buttons, so it lifts as the card alone.
            .padding(.horizontal, inset)

            // The line under a card with no photo, or called off: the faces and the count, its middle
            // 24 pt under the card as Instagram's is (event-card 07); "You're going!" once you are.
            // Called off, the red Canceled 12 pt below and no count. Nothing to say, no line.
            if !item.goingOverPhoto, let rsvp = actions.rsvp(item, card: true) {
                RSVPArea(item: item, words: rsvp, onInvite: nil)
                    .frame(minHeight: MeetupPillStyle.minTarget)
                    .padding(.top, rsvp.pill == nil ? 2 : 12)
                    .padding(.horizontal, inset)
                    .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .modifier(FeedCardMenuSheet(isPresented: $menuPresented, item: item,
                                    // On the white card no photo is up to report.
                                    report: item.isPhotoless ? nil : displayImage.report(place: item.whereLine)))
        // On screen: a heart or RSVP that fails may shake here. Scrolled away or covered
        // by the Event page, it turns back without a shake or a buzz.
        .onAppear { actions.cardOpened(item.id, group: item.groupID) }
        .onDisappear { actions.cardClosed(item.id, group: item.groupID) }
        .task { await runDebugAutoplay() }
        .task { await openMenuForDebug() }
    }

    // MARK: - Host

    /// Whose it is, on the photo's top right: the business's logo or the person's photo, never
    /// Block Party's (Jesse, 2026-10-29: no row above the photo). A game's teams are on the card
    /// itself, and a card showing a logo instead of a photo already says whose it is (the same
    /// school's or shop's logo twice, read 2026-10-29), so they have none.
    private var showsHostMark: Bool {
        !item.hostName.isEmpty && item.game == nil && !item.isPhotoless
    }

    /// The mark's width and height: one disc, or the collab stack.
    private var markWidth: CGFloat { item.collabs.isEmpty ? HostMarkDisc.side : HostStack.side }

    /// The host's picture at the date chip's height in a white ring, so a person's photo stands off
    /// the event's, lifted off it by the credit's shadow; its touch area grown to 44 pt without
    /// moving it. Read before the title, as the row it replaced was.
    @ViewBuilder
    private var hostMark: some View {
        if let partner = item.collabs.first {
            collabMark(partner)
        } else {
            soloMark
        }
    }

    /// Two businesses, one Event (town-feed 58): Instagram's collab avatars, the host in front and the business it was
    /// made with behind, at the one mark's spot. A tap opens Apple's menu naming each; a pick opens its page (Jesse,
    /// 2026-11-10: "i agree" to the menu on the Check-in 1 page).
    @ViewBuilder
    private func collabMark(_ partner: EventCollab) -> some View {
        let stack = HostStack(host: HostMarkDisc(picture: item.hostMark.picture, name: item.hostMark.name),
                              partner: HostMarkDisc(picture: partner.picture, name: partner.name))
            .shadow(color: .black.opacity(0.25), radius: 4, y: 1)
        if hostOpener == nil {
            stack.accessibilityLabel(collabNames).accessibilitySortPriority(1)
        } else {
            collabMenu(stack)
        }
    }

    private var collabNames: String { ([item.hostMark.name] + item.collabs.map(\.name)).formatted(.list(type: .and)) }

    private func collabMenu(_ stack: some View) -> some View {
        Menu {
            Button(action: openHost) { menuRow(item.hostMark.name, logo: item.hostMark.picture) }
            ForEach(item.collabs, id: \.id) { collab in
                Button { openCollab(collab) } label: { menuRow(collab.name, logo: collab.picture) }
            }
        } label: {
            stack.contentShape(Rectangle())
        }
        .task(id: item.collabs) { await loadMenuLogos() }
        .menuStyle(.button)
        .buttonStyle(.press(.squish))
        .accessibilityLabel(collabNames)
        .accessibilitySortPriority(1)
    }

    /// A name in the collab menu with its logo on white, as the mark draws it, once the logo is in; the name alone till then.
    @ViewBuilder
    private func menuRow(_ name: String, logo: PlacePicture?) -> some View {
        if let url = logo?.url, let icon = menuLogos[url] {
            Label { Text(name) } icon: { icon }
        } else {
            Text(name)
        }
    }

    /// Each logo in the collab menu, read once (the marks already asked, so it's usually cached) and drawn round.
    private func loadMenuLogos() async {
        let urls = ([item.hostMark.picture] + item.collabs.map(\.picture)).compactMap { $0?.kind == .logo ? $0?.url : nil }
            .filter { $0 != Town.logoURL }
        for url in urls where menuLogos[url] == nil {
            guard let (data, _) = try? await URLSession.shared.data(from: url), let logo = UIImage(data: data) else { continue }
            menuLogos[url] = TownBar.menuIcon {
                Circle().fill(.white).overlay {
                    Image(uiImage: logo).resizable().scaledToFit().padding(HostMarkDisc.ring * 2)
                }
            }
        }
    }

    /// A business the Event was made with: its page, as the host's opens; one Search can't open opens the Event.
    private func openCollab(_ collab: EventCollab) {
        guard let opener = hostOpener else { return }
        if opener.opens(collab.row) {
            taps?.tapped(item.id, .place)
            opener.open(collab.row)
        } else {
            opener.push(item)
        }
    }

    @ViewBuilder
    private var soloMark: some View {
        let host = item.hostMark
        let mark = HostMarkDisc(picture: host.picture, name: host.name)
            .shadow(color: .black.opacity(0.25), radius: 4, y: 1)
            .contentShape(Circle().inset(by: -(MeetupPillStyle.minTarget - HostMarkDisc.side) / 2))
            .accessibilityLabel(host.name)
            .accessibilitySortPriority(1)
        if hostOpener != nil {
            Button(action: openHost) { mark }
                .buttonStyle(.press(.squish))
        } else {
            mark
        }
    }

    /// The host's own page (follows 08): the card's Group, else the host the card carries (codebase-health-3 10), with no
    /// read; one with no page of its own opens the Event's.
    private func openHost() {
        guard let opener = hostOpener, Date().timeIntervalSince(hostTapped) > HostOpener.again else { return }
        hostTapped = Date()
        if let id = item.groupID {
            if let group = opener.group(id) {
                taps?.tapped(item.id, .place)
                opener.push(group)
            } else {
                opener.push(item)
            }
            return
        }
        if opener.openCarried(item) { taps?.tapped(item.id, .place) }
    }

    // MARK: - Image

    /// The photo, or with none the short white card (no-photo-cards).
    @ViewBuilder
    private var face: some View {
        if item.isPhotoless { whiteCard } else { imageSection }
    }

    /// No photo: the place's logo on the left, and when under the title as on a photo card (inside-cards
    /// 26), turning to Now at the start minute.
    private var whiteCard: some View {
        TimelineView(.everyMinute) { context in
            let line = item.cardWhen(at: context.date)
            NoPhotoCard(logo: whiteCardFace.logo, photo: whiteCardFace.photo,
                        name: whiteCardFace.name.isEmpty ? item.title : whiteCardFace.name,
                        when: line?.text, whenSpoken: line?.spoken, now: item.isNow(at: context.date),
                        part: item.partOn(at: context.date)?.title,
                        title: item.title, factsTries: item.smallLines,
                        trailingRoom: actions.canAct ? Self.whiteHeartRoom : 0, drawsMark: !marksHost)
        }
        // Called off: grey, as the photo goes (Jesse, 2026-10-15).
        .grayscale(item.cancelled ? 1 : 0)
        // A double tap likes, as on a photo; a tap opens the Event once that has failed.
        .gesture(PhotoDoubleTap { _ in performImageLike(at: nil) })
    }

    /// The white card's logo opens the host's page, as the mark on a photo does, wherever a host
    /// opener is (the Town feed); elsewhere it is drawn in the card.
    private var marksHost: Bool { hostOpener != nil && !item.hostName.isEmpty }

    /// The white card's logo as a button over the link, the host's page behind it; read before the title.
    private var whiteCardMark: some View {
        Button(action: openHost) {
            NoPhotoCardMark(logo: whiteCardFace.logo, photo: whiteCardFace.photo, name: whiteCardFace.name)
                .grayscale(item.cancelled ? 1 : 0)
                .contentShape(Rectangle())
        }
        .buttonStyle(.press(.squish))
        .accessibilitySortPriority(1)
    }

    /// The white card's mark: the place's logo the card would have shown, else the host's mark, as on a photo card.
    private var whiteCardFace: (logo: URL?, photo: URL?, name: String) {
        if case .placeLogo(let picture) = item.image { return (picture.url, nil, item.hostMark.name) }
        let host = item.hostMark
        return (host.picture?.kind == .logo ? host.picture?.url : nil, host.picture?.kind == .photo ? host.picture?.url : nil,
                host.name)
    }

    /// What the card shows: its picture, or ink once that picture has failed to load.
    private var displayImage: FeedCardImageSource {
        // A game draws its split card (`SplitGameCard`), never its place's photo or logo.
        if item.game != nil { return .fallback }
        if let url = item.image.url, url == failedPhoto { return .fallback }
        return item.image
    }

    /// The credit for the photo on screen, in the array form `PhotoCredit` takes. Empty
    /// until the photo itself has decoded, so a credit never sits on ink.
    private var creditNames: [String] {
        guard let url = displayImage.url, PhotoPager.isShown(url, in: shownPhotos),
              let credit = displayImage.attribution
        else { return [] }
        return [credit]
    }

    /// A flyer shows whole and uncovered, as on its Event page: shrunk inside the card with rounded corners over its own
    /// blur, under the host's mark and credit, the words under it (Jesse, 2026-11-10, BP app town-feed 57: "shrink the
    /// flyers down so nothing is covering them"). One that fails to load is the ink card instead.
    private var wholeFlyer: Bool { item.whole && item.game == nil && displayImage.isPhoto }
    /// The flyer on screen says the title, so the card sets none (town-feed 82); one that fails to load gets it back.
    private var flyerSaysIt: Bool { wholeFlyer && item.flyerSaysIt }
    private var photoArea: some View {
        shaped(GeometryReader { proxy in
            ZStack(alignment: .bottom) {
                imageContent
                    .frame(width: proxy.size.width, height: proxy.size.height)
                    // What a photo rubber-banding sideways shows beside it: the ink it loads on;
                    // beside the white game card, white.
                    .background(item.game == nil ? Hue.ink : Hue.surface.onLightCanvas)
                    .clipped()
                    // Called off: the photo goes grey (Jesse, 2026-10-15).
                    .grayscale(item.cancelled ? 1 : 0)

                if displayImage.isPhoto {
                    FeedCardPhotoScrim(imageHeight: proxy.size.height)
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        })
    }

    /// The title, when and small line, ranged left, clear of the heart in the bottom right corner.
    private var copyRow: some View {
        HStack(alignment: .bottom, spacing: 0) {
            imageCopy
            // Without this the HStack shrinks to its content and the overlay CENTRES
            // it — a short headline ("Farmers Market") floated to the middle of the
            // photograph. The copy is ranged left off the picture's bottom-left
            // corner, always.
            Spacer(minLength: 0)
        }
        .padding(16)
        // Clear of the heart in the bottom right corner.
        .padding(.trailing, actions.canAct ? TownCardHeart.side + TownCardHeart.inset - 8 : 0)
        // Words only: a swipe that starts on the title pages the photo under it (Jesse, 2026-10-23).
        .allowsHitTesting(false)
    }

    /// The flyer at its own shape, rounded, inside the card's sides and under its top row: nothing sits on it.
    private var wholeArea: some View {
        Color.clear
            .aspectRatio(CGFloat(item.image.flyerAspect), contentMode: .fit)
            .overlay {
                imageContent
                    .aspectRatio(CGFloat(item.image.ownAspect), contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: Radius.button, style: .continuous))
                    .grayscale(item.cancelled ? 1 : 0)
            }
            .padding(.top, Self.flyerTop + markWidth - HostMarkDisc.side)
            .padding(.horizontal, Self.flyerSide)
    }

    /// Behind a whole flyer and its words: the flyer blurred to fill the card, darkening down to the words.
    @ViewBuilder
    private var flyerWash: some View {
        ZStack {
            Hue.ink
            if let url = displayImage.url {
                // Clipped before the blur, or the filled photo runs past the card.
                FeedCardURLPhoto(url: url)
                    .clipped()
                    .blur(radius: Self.washBlur, opaque: true)
                    .grayscale(item.cancelled ? 1 : 0)
            }
            LinearGradient(colors: [.black.opacity(Self.washTop), .black.opacity(Self.washBottom)],
                           startPoint: .top, endPoint: .bottom)
        }
    }

    /// The flyer starts under the host's mark and credit (10 pt in, 30 pt tall) and 8 pt more, and keeps 16 pt in from
    /// the sides, the words' own inset. PICKED: the wash is the Event page's 30 pt blur, 20% dark at the top to 80% at
    /// the words.
    private static let flyerTop: CGFloat = PhotoChip.inset + HostMarkDisc.side + 8
    private static let flyerSide: CGFloat = 16
    private static let washBlur: CGFloat = 30
    private static let washTop: Double = 0.2
    private static let washBottom: Double = 0.8

    private var imageSection: some View {
        Group {
            if wholeFlyer {
                VStack(spacing: 0) {
                    wholeArea
                    copyRow.stepsAside(faceLifted)
                }
                .background { flyerWash }
            } else {
                photoArea
            }
        }
        .frame(maxWidth: .infinity)
        // INSIDE the clip — the picture's own edge is what takes the heart away.
        .feedCardLikeBurst(likeBurst, reduceMotion: motionIsReduced)
        .clipShape(RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
        // The white game card stands off the paper on the mock's hairline and soft shadow.
        .overlay {
            if item.game != nil {
                RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
                    .strokeBorder(.black.opacity(0.08), lineWidth: 0.5)
            }
        }
        .shadow(color: .black.opacity(item.game == nil ? 0 : 0.07), radius: 10, y: 6)
        // Along the top, only the photo's credit, before the host's mark at the right, so the title has
        // the photo's whole width below (picked 2026-10-19: under the narrower inset card, a credit beside
        // the title cut "Plant Bingo for Angel Reins" short). When sits under the title (inside-cards 26);
        // the white game card says it under its VS (game-card 06).
        .overlay(alignment: .top) {
            HStack(alignment: .center, spacing: 8) {
                Spacer(minLength: 0)
                // Without its own edge inset, so it sits as far in as the chip and, shorter
                // than the chip, never moves the row when the photo lands and it appears.
                PhotoCredit(names: creditNames)
                    .padding(-PhotoCredit.edgeInset)
                    // Fades in with its photo, and across to the next one's on a swipe.
                    .animation(motionIsReduced ? nil : Motion.smooth, value: creditNames)
                    // The host's mark rides above the photo in its own layer (`hostMark`).
                    .padding(.trailing, showsHostMark ? markWidth + HostMarkDisc.gap : 0)
            }
            // Level with the host's mark beside it.
            .frame(minHeight: showsHostMark ? HostMarkDisc.side : PhotoChip.height)
            .padding(PhotoChip.inset)
            // VoiceOver reads the title and when first, then the credit.
            .accessibilitySortPriority(-1)
            .allowsHitTesting(false)
            .stepsAside(faceLifted)
        }
        // The game card sets its own sport (game-card 06, 33).
        // A whole flyer has them under it, in the stack.
        .overlay(alignment: .bottom) {
            if item.game == nil && !wholeFlyer { copyRow.stepsAside(faceLifted) }
        }
        .contentShape(Rectangle())
        // The heart in the photo's corner is the double-tap's control to mirror, and
        // something on screen you can undo it with (event-card 06).
        // The link waits for this to fail before it pushes, so a single tap on the
        // photo opens the page `PhotoDoubleTap.window` after the finger lifts, and a
        // double tap likes without opening it (`EventCardPhotoTapTests`).
        .gesture(PhotoDoubleTap { performImageLike(at: $0) })
    }

    /// The photo's own shape, known before it loads (`cardAspect`), so the card never jumps when it
    /// lands. Square at accessibility sizes: the headline and where line are set over the picture, and
    /// at AX5 they outgrew a 3:2 frame and ran up over the host row (measured 2026-09-24). The event's
    /// first photo sets it, failed or not, so the card keeps its height. A game keeps the white card's
    /// 196 pt at every width (game-card 06; inside-cards 24): shrunk with a 375 pt phone, its corner
    /// heart sat on the right team's name.
    @ViewBuilder
    private func shaped(_ card: some View) -> some View {
        if dynamicTypeSize.isAccessibilitySize {
            card.aspectRatio(1, contentMode: .fit)
        } else if item.game != nil {
            card.frame(height: schoolGame ? SplitGameCard.Metric.schoolHeight : SplitGameCard.Metric.height)
        } else {
            card.aspectRatio(CGFloat(item.image.cardAspect), contentMode: .fit)
        }
    }

    @ViewBuilder
    private var imageContent: some View {
        if let game = item.game {
            SplitGameCard(item: item, game: game, place: item.smallLines, vs: schoolGame)
        } else if let url = displayImage.url {
            // The Event page's carousel with the Event's one photo: it rubber-bands (a sideways swipe
            // used to open the Event page as if it were a tap, 2026-10-20). The place's other photos stay
            // on its page (Jesse, 2026-11-04, BP app town-feed 40). Waits on ink, and stays out of
            // VoiceOver here: the card reads as one link, and its page has the carousel.
            PhotoPager(urls: [url], page: .constant(0), shown: $shownPhotos,
                       value: "", onFailure: { failedPhoto = $0 }, skeleton: false, bounces: true)
                .accessibilityHidden(true)
        } else {
            Rectangle().fill(Hue.ink)
        }
    }

    // MARK: - Copy over the photograph

    private var imageCopy: some View {
        // Called off: the photo goes black and white and the red pill under it says so; no
        // tag over the photo (Jesse, 2026-10-17).
        VStack(alignment: .leading, spacing: 4) {
            if !flyerSaysIt {
                Text(item.title)
                    // 28, the `.title` step. 22 measured ~20% smaller than the Apple News
                    // reference relative to card width, and the token scale has nothing
                    // between the two (`nearestTextStyle` snaps 24–31 to `.title`).
                    .font(.display(28))
                    // No `.tracking`: Font Dubai carries its own tight spacing.
                    // Its own line is 1.19 em, airy next to the reference's ~1.1 em; card
                    // titles sit 1.08 em apart (BP app font-dubai 01).
                    .lineHeight(Font.cardTitleLine)
                    .foregroundStyle(.white)
                    // Two lines on a photo wider than 3:2: with the time under it, a third ran up into the
                    // credit on a 1.91:1 photo (BP app inside-cards 26's review). A square at accessibility
                    // sizes keeps three.
                    .lineLimit(!dynamicTypeSize.isAccessibilitySize && item.image.cardAspect > 1.5 ? 2 : 3)
                    .fixedSize(horizontal: false, vertical: true)
            }

            // When, 4 pt under the title in plain white words, turning to Now at the start minute while
            // you look at it (Jesse, 2026-11-07, BP app inside-cards 26). It took over from the white chip
            // on the photo's top left (2026-10-19), which replaced a when line, which replaced the yellow
            // date banner (2026-09-24).
            if let when = item.whenLine {
                TimelineView(.everyMinute) { context in
                    // Who it's for by age after the time, "Tonight · 7 PM · 21+" (inside-cards 30).
                    let line = item.cardWhen(at: context.date) ?? when
                    CardTime(text: line.text, spoken: line.spoken, now: item.isNow(at: context.date),
                             part: item.partOn(at: context.date)?.title, item: item, color: .white,
                             friends: item.friendsOnly, tight: item.whenLine(at: context.date)?.text)
                }
            }

            // What it is and a short place: "Lecture · Escher Auditorium".
            let lines = item.smallLines
            if !lines.isEmpty {
                SmallLine(tries: lines, wraps: true)
                    .font(.sans(13))
                    .foregroundStyle(.white.opacity(0.85))
            }

            if item.goingOverPhoto, let top = actions.rsvp(item, card: true)?.top {
                goingLine(top)
                    .padding(.top, 4)
            }
        }
        // Under a flyer that says it, VoiceOver still reads the title first.
        .background {
            if flyerSaysIt {
                Color.clear.accessibilityElement().accessibilityLabel(item.title).accessibilitySortPriority(1)
            }
        }
        .feedCardPhotoTypeShadow()
    }

    /// Who's going, 8 pt under the small line, as the poster says it (Jesse, 2026-11-07: "1 going sits
    /// inside cards unless if there no photo", then "yeah over photo"): friends' faces, else neighbours',
    /// in the host mark's white ring, then the count or "You're going!".
    private func goingLine(_ top: String) -> some View {
        HStack(spacing: 8) {
            if !item.friendsGoing.isEmpty {
                FriendFaces(friends: item.friendsGoing, ring: .white)
            } else if !item.goingAvatars.isEmpty {
                FeedCardFacepile(neighborAvatars: item.goingAvatars, goingCount: actions.going(item).count,
                                 reduceMotion: motionIsReduced, ring: .white)
            }
            Text(top)
                .font(.displaySemi(15))
                .foregroundStyle(.white)
                .monospacedDigit()
                .contentTransition(.numericText())
                .id(top == "You're going!")
        }
        // At least the poster's 24 pt; taller once the words grow with the phone's text size.
        .frame(minHeight: 24)
    }

    // MARK: - Actions

    /// On the white card the words keep 9 pt clear of the heart in its corner, as they did of the
    /// heart halfway down (26 pt then): it sits 8 pt further in.
    static let whiteHeartRoom: CGFloat = 34

    private var motionIsReduced: Bool {
        accessibilityReduceMotion
    }

    /// No heart to mirror without an account, so no double tap either.
    private func performImageLike(at point: CGPoint?) {
        guard actions.canAct else { return }
        withAnimation(motionIsReduced ? .easeInOut(duration: 0.15) : Motion.snappy) {
            actions.heartOn(item)
        }
        likeBurst.fire(at: point)
    }

    /// DEBUG-only: `-town-menu-open` opens the first sample card's Report sheet, what Report in its hold
    /// menu opens, so the phone, which nothing here can tap or hold, shows it for a screenshot.
    private func openMenuForDebug() async {
        #if DEBUG
        guard item.id == "e1", LaunchFlags.has(.townMenuOpen) else { return }
        try? await Task.sleep(for: .seconds(1))
        menuPresented = true
        #endif
    }

    /// DEBUG-only gallery driver: the double tap's like and its burst.
    private func runDebugAutoplay() async {
        #if DEBUG
        guard debugAutoplay else { return }
        try? await Task.sleep(for: .milliseconds(2_000))
        guard !Task.isCancelled else { return }
        performImageLike(at: nil)
        #endif
    }
}

extension FeedCardItem {
    /// Who's going sits over the photo, under its small line (inside-cards 24): not on the white card
    /// or a game's, which have it in the line under them, nor on a called-off card, whose line keeps
    /// the red Canceled.
    var goingOverPhoto: Bool { game == nil && !isPhotoless && !cancelled }
}

/// A host's picture on a Town card's photo, top right (Jesse, 2026-10-29): a place's logo on a white disc, as Town news
/// shows a place (2026-10-23), else a person's or the place's photo, else its initials circle, in a white ring. The Event
/// card makes it a button to its host's page; a News card shows it alone (BP app town-feed 53). Which picture is the
/// host's: `FeedCardItem.hostMark`, `FollowRow.face`.
struct HostMarkDisc: View {
    let picture: PlacePicture?
    let name: String
    /// Across: a Town card's, else a page's own (the News page's 40 pt, as a post's picture; town-feed 65).
    var size: CGFloat = HostMarkDisc.side
    /// The ring's colour: the page's, else white where the page behind it isn't (a game page's grey host card).
    var ringColor: Color = Hue.surface
    /// A rounded square with these corners instead of a circle, no ring (a small card's host, as Luma; town-feed 87).
    var corner: CGFloat? = nil

    /// The photo chip's height and 15% more, room for a square logo inside the circle (Jesse,
    /// 2026-11-10). A mark, not text, so it does not scale.
    static let side: CGFloat = PhotoChip.height * 1.15
    /// Between the photo's credit and the mark beside it.
    static let gap: CGFloat = 8
    /// The white ring: Instagram's story ring, at its own 1.5 pt.
    static let ring: CGFloat = 1.5
    /// The circle a logo's ink stays inside: within the ring.
    static let logoSide: CGFloat = side - 2 * ring

    var body: some View {
        if let corner { square(corner) } else { disc }
    }

    private func square(_ corner: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: corner, style: .continuous)
        return Group {
            if let picture, picture.kind == .logo {
                Hue.surface.overlay {
                    LogoDisc(logo: picture.url, name: name, size: size, logoSide: size, fits: true, disc: false)
                }
            } else {
                Avatar(picture?.url, size: size, blank: .initials(name), corner: corner)
            }
        }
        .frame(width: size, height: size)
        .clipShape(shape)
        // The initials circle stands bare, with no square round it.
        .overlay { if picture != nil { shape.strokeBorder(Hue.hairline.onLightCanvas, lineWidth: 0.5) } }
    }

    private var disc: some View {
        Group {
            if let picture, picture.kind == .logo {
                LogoDisc(logo: picture.url, name: name, size: size, logoSide: size - 2 * Self.ring, fits: true)
                    .frame(width: size, height: size)
                    .overlay(Circle().strokeBorder(Hue.hairline.onLightCanvas, lineWidth: 0.5))
            } else {
                Avatar(picture?.url, size: size, blank: .initials(name))
            }
        }
        .overlay(Circle().strokeBorder(ringColor, lineWidth: Self.ring))
    }
}

/// Two businesses' marks as Instagram stacks a collab post's two authors (BP app town-feed 58, measured on
/// `references/business-collab/ig-collab-post.jpg`: two 24 pt pictures 8 pt apart each way): the host in front at the
/// bottom left, the business it was made with behind at the top right, each the one mark's size, so the step is a third
/// of it. A third business shows only in the menu, as Instagram's "and 2 others".
struct HostStack: View {
    let host: HostMarkDisc
    let partner: HostMarkDisc

    static let step: CGFloat = HostMarkDisc.side / 3
    static let side: CGFloat = HostMarkDisc.side + step

    var body: some View {
        ZStack(alignment: .topLeading) {
            partner.offset(x: Self.step)
            host.offset(y: Self.step)
        }
        .frame(width: Self.side, height: Self.side, alignment: .topLeading)
    }
}

/// A Town card's heart (event-card 06; inside-cards 24): one spot on every Town card, 12 pt in from
/// the card's bottom right corner, and the poster's at the right of its Attend row. Over a picture,
/// a 38 pt grey glass circle with the white heart; on white, the ink heart alone; red once yours.
/// It pumps on a like (`HeartPumpGlyph`), and shakes once when the server turns a heart back. News has the white
/// card's (inside-cards 22), written to the story's own table.
struct TownCardHeart: View {
    private enum Target {
        case event(FeedCardItem)
        case news(TownNews)
    }
    private let target: Target
    let onWhite: Bool
    /// The no-photo Event page's: its own short pill beside the page's buttons (Jesse, 2026-12-11: "move the heart down in
    /// its own pill next to instagram", BP app inside-cards 39).
    private var pill = false

    init(item: FeedCardItem, onWhite: Bool = false) {
        target = .event(item)
        self.onWhite = onWhite
    }

    init(item: FeedCardItem, pill: Bool) {
        target = .event(item)
        onWhite = false
        self.pill = pill
    }

    /// On the white card, or over its post's own photo (town-feed 53).
    init(news: TownNews, onWhite: Bool = true) {
        target = .news(news)
        self.onWhite = onWhite
    }

    static let side: CGFloat = 38
    static let inset: CGFloat = 12
    static let glyph: CGFloat = 20

    @Environment(RealLifeActions.self) private var actions
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// `actions.heartFailureCount` at the last tap: a tap mid-shake stills it.
    @State private var tappedAt = 0

    private var heart: RealLifeActions.Heart {
        switch target {
        case .event(let item): actions.heart(item)
        case .news(let news): actions.heart(news)
        }
    }

    private var failures: Int {
        switch target {
        case .event(let item): actions.heartFailureCount(item.id)
        case .news(let news): actions.newsHeartFailureCount(news.id)
        }
    }

    private func toggle() {
        switch target {
        case .event(let item): actions.toggleHeart(item)
        case .news(let news): actions.toggleHeart(news)
        }
    }

    var body: some View {
        let heart = heart
        let hearted = heart.isHearted
        let failures = failures
        Button {
            tappedAt = failures
            withAnimation(reduceMotion ? .easeInOut(duration: 0.15) : .spring(response: 0.3, dampingFraction: 0.5)) {
                toggle()
            }
        } label: {
            if pill {
                HeartPumpGlyph(hearted: hearted, size: EventLook.musicHeartGlyph, tint: .white)
                    .frame(width: EventLook.musicHeart)
                    .frame(minHeight: EventLook.musicButton, maxHeight: .infinity)
                    .eventPill()
            } else {
                glass(hearted: hearted)
            }
        }
        .buttonStyle(HeartPress(pill: pill))
        .turnBackShake(failures: failures, shakes: !reduceMotion && tappedAt != failures)
        .accessibilityLabel("Like, \(heart.count) likes")
        .accessibilityValue(hearted ? "Liked" : "Not liked")
        .accessibilityAddTraits(hearted ? .isSelected : [])
    }

    private func glass(hearted: Bool) -> some View {
        HeartPumpGlyph(hearted: hearted, size: Self.glyph, tint: onWhite ? Hue.ink.onLightCanvas : .white)
            .frame(width: Self.side, height: Self.side)
            // Grey glass: the photo blurred through a dark tint, a line of light inside the top.
            .background {
                if !onWhite {
                    Circle()
                        .fill(.black.opacity(0.22))
                        .background(.ultraThinMaterial, in: Circle())
                        .overlay { Circle().strokeBorder(.white.opacity(0.18), lineWidth: 0.5) }
                        .environment(\.colorScheme, .dark)
                }
            }
            .frame(width: MeetupPillStyle.minTarget, height: MeetupPillStyle.minTarget)
            .contentShape(Circle())
            .padding(-(MeetupPillStyle.minTarget - Self.side) / 2)
    }
}

/// A neighbour's post's •••, beside its send (Jesse, 2026-10-29: the row above the photo it sat at
/// the end of is gone; a Town card's went into its hold menu, inside-cards 24): the app's Lucide
/// ellipsis at 20 pt, whose dots span 15 pt (Instagram's 14.7), in the send's 28 pt width, reaching
/// Apple's 44 pt.
struct FeedCardMenuButton: View {
    var color: Color = Hue.ink
    let action: () -> Void

    var body: some View {
        Button(action: action) { FeedCardMenuGlyph(color: color) }
            .buttonStyle(MenuPressStyle())
            .accessibilityLabel("More options")
    }
}

/// The ••• itself, 20 pt in a 28 pt column with a 44 pt target: the button's, and your own post's menu's (town-feed 44).
struct FeedCardMenuGlyph: View {
    /// Ink, else white over a photo (a neighbour's post card, BP app post-card 04).
    var color: Color = Hue.ink
    private static let glyph: CGFloat = 20
    private static let width: CGFloat = 28

    var body: some View {
        Image("Lucide/ellipsis")
            .resizable()
            .frame(width: Self.glyph, height: Self.glyph)
            .foregroundStyle(color)
            .frame(width: Self.width, height: MeetupPillStyle.minTarget)
            .contentShape(Rectangle().inset(by: (Self.width - MeetupPillStyle.minTarget) / 2))
    }
}

/// The •••'s press, as the approved Check-in 1 mock drew it: it shrinks over a faint disc on
/// touch-down and springs back the way it went.
struct MenuPressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(Hue.ink.opacity(configuration.isPressed ? 0.06 : 0), in: Circle())
            .scaleEffect(configuration.isPressed && !reduceMotion ? Press.deepest : 1)
            .animation(Press.animation(down: configuration.isPressed, reduceMotion: reduceMotion), value: configuration.isPressed)
    }
}

/// The heart's press: the •••'s disc round the round one; in a pill the whole pill sinks, as the buttons beside it.
private struct HeartPress: ButtonStyle {
    let pill: Bool

    func makeBody(configuration: Configuration) -> some View {
        if pill {
            configuration.label.press(.squish, down: configuration.isPressed)
        } else {
            MenuPressStyle().makeBody(configuration: configuration)
        }
    }
}

/// The link draws nothing on press: a Town card holds still under a finger (BP app town-feed 86).
struct FeedCardLinkStyle: ButtonStyle {
    /// Ticks on touch-down, for a card that commits something.
    var haptic = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .onChange(of: configuration.isPressed) { _, down in if haptic && down { Haptics.light() } }
    }
}

/// Double-tap-to-like on the photo, with a window the card owns. The link waits for
/// this to fail before it pushes, so the window IS a single tap's delay. SwiftUI's own
/// double tap waited ~0.5 s after the finger lifted (measured 2026-09-25); this one
/// fails `window` after it.
struct PhotoDoubleTap: UIGestureRecognizerRepresentable {
    let onDoubleTap: (CGPoint) -> Void

    /// Longest gap between the first lift and the second touch that still counts as a
    /// double tap. Shorter opens the page sooner, and a slower double tap reads as a
    /// tap. Jesse asked for ~0.3 s from lift to push (2026-09-25).
    static let window: TimeInterval = 0.2

    final class Recognizer: UITapGestureRecognizer {
        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
            NSObject.cancelPreviousPerformRequests(withTarget: self)
            super.touchesBegan(touches, with: event)
        }

        override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
            super.touchesEnded(touches, with: event)
            if state == .possible {
                // `.common`, so the window still closes while a scroll is tracking.
                perform(#selector(windowClosed), with: nil, afterDelay: PhotoDoubleTap.window,
                        inModes: [.common])
            }
        }

        override func reset() {
            NSObject.cancelPreviousPerformRequests(withTarget: self)
            super.reset()
        }

        @objc private func windowClosed() {
            if state == .possible { state = .failed }
        }
    }

    func makeUIGestureRecognizer(context: Context) -> Recognizer {
        let recognizer = Recognizer()
        recognizer.numberOfTapsRequired = 2
        return recognizer
    }

    func handleUIGestureRecognizerAction(_ recognizer: Recognizer, context: Context) {
        if recognizer.state == .ended { onDoubleTap(context.converter.localLocation) }
    }
}
