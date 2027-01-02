//
//  SmallEventCard.swift
//  Block Party — the Town feed's small card (BP app town-feed 87; Jesse, 2026-12-09, version B of
//  `references/event-list-luma/`): Luma's Home row. An 80 pt picture on the left, then the host's face and
//  name, the title, when and the Place, a divider from the words to the screen's edge. Most Events are this;
//  at most one in six keeps the big photo card (`SmallCards.big`). The Going section at the feed's top and
//  the Going page list the same rows (a game: `SmallRow`), as does the mix past "You're all caught up" (town-feed 92).
//
//  It holds still under a finger as every Town card does (ticket 86); a tap opens the Event page and a hold
//  opens Apple's menu (`TownCardHold`). No heart and no faces on the row.
//

import SwiftUI

/// The measures, off the Luma Reference as the approved mock draws them.
enum SmallCardMetric {
    static let picture: CGFloat = 80
    static let corner: CGFloat = 8
    /// Between the picture and the words.
    static let gap: CGFloat = 13
    /// From the screen's left edge, and the words' room on the right (the mock's 20, Jesse at Check-in 1).
    static let side: CGFloat = 20
    /// Above the row and under its words, the divider at their foot.
    static let top: CGFloat = 18
    static let bottom: CGFloat = 18
    static let divider: CGFloat = 1
    /// The host's face beside its name.
    static let face: CGFloat = 14
    static let faceGap: CGFloat = 7
    /// Above and under the title, and between the when and place lines (Luma: baselines 27.7, 27 and 23.8 pt apart).
    static let titleTop: CGFloat = 8
    static let titleBottom: CGFloat = 9
    static let lineGap: CGFloat = 5.5
    static let glyphGap: CGFloat = 7
    /// Between the time and the place's pin when they share a line (Luma, measured off Jesse's iPhone, 2026-12-20).
    static let besideGap: CGFloat = 15
    /// The green Going tag: hanging 10 pt below the picture's foot, in a 2 pt white edge.
    static let tagDrop: CGFloat = 10
    static let tagEdge: CGFloat = 2
    static let tagSide: CGFloat = 9
    static let tagHeight: CGFloat = 22
    static let priceSide: CGFloat = 6
    static let priceHeight: CGFloat = 17.5
}

/// Which Event cards stay big (Jesse, 2026-12-09): one with its own photo or flyer, the first of them in the feed's
/// order, so the one that ranks highest for you, and then none for the next five Events. Games are not counted.
enum SmallCards {
    static let run = 6

    /// The ids of the big ones among `cards`, each with its id in the column, in the column's order.
    static func big(_ cards: [(id: String, item: FeedCardItem)]) -> Set<String> {
        var big = Set<String>()
        var since = run
        for card in cards where card.item.game == nil {
            if since >= run - 1, card.item.ownPicture {
                big.insert(card.id)
                since = 0
            } else {
                since += 1
            }
        }
        return big
    }
}

extension FeedCardItem {
    /// Its own photo or flyer: never its place's photo or a scene of its kind (town-feed 87).
    var ownPicture: Bool { game == nil && image.isPhoto && !coverOnly && !scene }

    /// The small card's square: a photo of the Event (its own, a scene of its kind, its flyer), never its place's cover
    /// (town-feed 40 and 100). Else the host's logo, then its place's, then the host's own photo (Jesse, 2026-12-27,
    /// town-feed 102). Both nil: the initials circle. Both: the host's logo is there for a photo that can't load.
    var smallSquare: (photo: URL?, logo: URL?) {
        let face = hostMark.picture
        if !coverOnly, let url = image.url { return (url, face?.kind == .logo ? face?.url : nil) }
        if face?.kind == .logo { return (nil, face?.url) }
        // A game's place only lends its floor (BP app watch-every-place 83): a team's logo, never the building's.
        if let game { return (nil, game.teams.lazy.compactMap(\.logo).first) }
        if case .placeLogo(let picture) = image { return (nil, picture.url) }
        if case .placeLogo(let picture)? = place { return (nil, picture.url) }
        if let placeLogo { return (nil, placeLogo) }
        // The host's own photo, a place's too when that place is the host. With no face of its own, the mark is a
        // neighbour's photo (`hostAvatar`), else a picture of the place behind it (`hostPicture`): a cover, never shown.
        let own = host?.face != nil || hostAvatar != nil
        return (own ? face?.url : nil, nil)
    }

    /// What stands in for its place's cover where its small card isn't drawn, a pill or the Event page's small map (Jesse,
    /// 2027-01-01, town-feed 111): that card's logo, else its host's own photo. nil: neither. Read only when `coverOnly`.
    var coverStandIn: (url: URL, isLogo: Bool)? {
        let square = smallSquare
        return square.logo.map { ($0, true) } ?? square.photo.map { ($0, false) }
    }

    /// That logo as Search draws one, bare on the page: what typing finds shows (town-feed 111).
    var coverLogo: SearchLogo? {
        smallSquare.logo.flatMap { FeedCardImageSource.placeLogo(PlacePicture(url: $0, kind: .logo)).logo }
    }

    /// The logo its square falls to on `school`'s page, and the name its initials come from: the page's school when a
    /// school hosts the Event, never another one (ROCORI's skiers race on Apollo's team; Jesse, 2026-12-28, BP app
    /// school-feed 07).
    func squareFace(on school: SmallCardSchool?) -> (logo: URL?, name: String) {
        if let school, let logo = school.logo, host?.targetType == .team { return (logo, school.name) }
        return (smallSquare.logo, hostMark.name.isEmpty ? title : hostMark.name)
    }

    /// The logo an `EventSquare` falls to: the small card's, else a game's first team's (a club team has no page to
    /// bring one).
    var squareLogo: URL? { smallSquare.logo ?? game?.teams.lazy.compactMap(\.logo).first }
}

/// The row's shape, its picture and words given.
struct SmallCardLayout<Picture: View, Words: View>: View {
    /// The divider: the hairline on paper, a school page's light line on its colour.
    var divider = Hue.hairline
    /// The row's least height from the picture's top: a Going row's is the picture and the tag's drop, so its hanging
    /// tag clears the next row's picture on a short row (town-feed 99).
    var least: CGFloat = 0
    @ViewBuilder let picture: Picture
    @ViewBuilder let words: Words

    var body: some View {
        HStack(alignment: .top, spacing: SmallCardMetric.gap) {
            picture
                .frame(width: SmallCardMetric.picture, height: SmallCardMetric.picture)
            VStack(alignment: .leading, spacing: 0) { words }
                .frame(maxWidth: .infinity, minHeight: max(least - SmallCardMetric.bottom, 0), alignment: .topLeading)
                .padding(.trailing, SmallCardMetric.side)
                .padding(.bottom, SmallCardMetric.bottom)
                .overlay(alignment: .bottom) {
                    Rectangle().fill(divider).frame(height: SmallCardMetric.divider)
                }
        }
        .padding(.top, SmallCardMetric.top - TownFeedMetric.cardGap)
        .padding(.leading, SmallCardMetric.side)
        .contentShape(Rectangle())
    }
}

extension EnvironmentValues {
    /// The Town feed alone cuts an Event's picture to fill its square; everywhere else it shows whole over its own blur
    /// (Jesse, 2026-12-31, BP app event-photos 39).
    @Entry var cutsPictures = false
}

/// The 80 pt square: its photo or flyer whole, on the Town feed (`cutsPictures`) a photo cut from its middle and a flyer
/// from its top; with none, a logo (`FeedCardItem.smallSquare`), else its name's initials on a circle
/// (`InitialsCircle`), in the square's place, as when neither can load.
struct SmallCardPicture: View {
    let photo: URL?
    var flyer = false
    var logo: URL? = nil
    let name: String
    var size = SmallCardMetric.picture
    var corner = SmallCardMetric.corner
    @Environment(\.cutsPictures) private var cuts

    var body: some View {
        PhotoOr(photo) { url, failed in
            FeedCardURLPhoto(url: url, onFailure: failed, loadingFill: Hue.fill, whole: cuts ? nil : 0, centered: true,
                             anchor: flyer ? .top : nil)
                .settlesAtLaunch()
                .modifier(SmallCardSquare(size: size, corner: corner))
        } fallback: {
            if let logo {
                SmallCardLogo(logo: logo, name: name, size: size, corner: corner)
            } else {
                InitialsCircle(name: name, size: size)
            }
        }
        .frame(width: size, height: size)
    }
}

/// An Event's square in a list off the Town feed (the Event calendar, a Place page, an Event page's More this week, You's
/// Agenda): its photo whole over its own blur (event-photos 39), never its place's cover (`DailyEvent.squarePhoto`); with
/// none, or one that can't load, what its small card shows there: its host's logo, its place's, a game's first team's,
/// else the initials circle. Never an empty grey square (Jesse, 2026-12-28, town-feed 106).
struct EventSquare: View {
    let event: DailyEvent
    let size: CGFloat
    let corner: CGFloat
    var ground = Hue.fill
    var loading = Hue.fill

    var body: some View {
        PhotoOr(event.squarePhoto) { url, failed in
            ground
                .frame(width: size, height: size)
                .overlay { FeedCardURLPhoto(url: url, onFailure: failed, loadingFill: loading, whole: 0) }
                .pictureGrows()
                .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
        } fallback: {
            let square = event.item.smallSquare
            let host = event.item.hostMark.name
            SmallCardPicture(photo: event.squarePhoto == nil ? square.photo : nil,
                             logo: event.item.squareLogo,
                             name: host.isEmpty ? event.item.title : host, size: size, corner: corner)
                .pictureGrows()
                // A logo is drawn for white, and an Event page is always dark.
                .environment(\.colorScheme, .light)
        }
        .frame(width: size, height: size)
    }
}

/// The logo on its white square, which waits blank while it loads; one that can't load, the initials circle. Its own
/// view, so a card with a photo doesn't draw again as each logo lands.
private struct SmallCardLogo: View {
    let logo: URL
    let name: String
    let size: CGFloat
    let corner: CGFloat

    @ObservedObject private var logos = POILogoCache.shared

    var body: some View {
        ZStack {
            if logos.failed.contains(logo) {
                InitialsCircle(name: name, size: size)
            } else {
                Hue.surface
                    .overlay {
                        LogoDisc(logo: logo, initial: "", logoSide: size * 0.75,
                                 letter: .displaySemi(size * 0.4), fits: true, disc: false)
                    }
                    .modifier(SmallCardSquare(size: size, corner: corner))
            }
        }
        // Each time the card comes on, a logo that failed gets another try. On the stack, not the circle: there the
        // retry would take the circle away and bring it back without end.
        .task(id: logo) { logos.prefetch([logo]) }
    }
}

/// The small card's square: its side, corners and hairline.
private struct SmallCardSquare: ViewModifier {
    let size: CGFloat
    let corner: CGFloat

    func body(content: Content) -> some View {
        content
            .frame(width: size, height: size)
            .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: corner, style: .continuous)
                    .strokeBorder(Hue.hairline, lineWidth: 0.5)
            }
    }
}

/// A green tag: "Going" on the picture's foot, the price at the host line's end (Jesse picked green).
struct SmallCardTag: View {
    let text: String
    var going = false

    var body: some View {
        Text(text)
            .font(.sansMedium(going ? 12 : 11))
            .foregroundStyle(Hue.goingTag)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, going ? SmallCardMetric.tagSide : SmallCardMetric.priceSide)
            .frame(height: going ? SmallCardMetric.tagHeight : SmallCardMetric.priceHeight)
            .background {
                Capsule().fill(Hue.goingTagWash)
                    .overlay { if going { Capsule().strokeBorder(Hue.surface, lineWidth: SmallCardMetric.tagEdge) } }
            }
    }
}

struct SmallEventCard: View {
    let item: FeedCardItem
    /// The clock its when line goes by: the column's, which ticks each minute.
    var now = Date()
    var onShare: (() -> Void)? = nil
    /// On a school's page (BP app school-feed 02): its look there; nil is the Town feed's.
    var school: SmallCardSchool? = nil
    /// Under "Today / Sunday ›" and on the Today page (BP app town-feed 96): the when line without its day, as Luma's.
    var timeOnly = false
    /// With `timeOnly`, under a dated day line (the Town page, BP app backlog 102): any day's words go.
    var anyDay = false

    @Environment(RealLifeActions.self) private var actions
    /// Opens its Event page on the shell's stack.
    @Environment(Opener.self) private var opener: Opener?
    /// Report from the hold menu: the ••• sheet, opened at its reasons.
    @State private var menuPresented = false
    /// This card's own zoom key: Going's card can show under the Going page too (card-opens-luma 03).
    @State private var zoomKey = UUID()

    var body: some View {
        Group {
            SmallCardLayout(divider: school == nil ? Hue.hairline : SmallCardSchool.divider,
                            least: actions.going(item).isGoing ? SmallCardMetric.picture + SmallCardMetric.tagDrop : 0) {
                picture
                    .grayscale(item.cancelled ? 1 : 0)
                    // Its page grows out of this picture and shrinks back into it (card-opens-luma 03).
                    .cardZoomSource(zoomKey, corner: showsInitials ? SmallCardMetric.picture / 2 : SmallCardMetric.corner)
                    // After the zoom source: its clip to the picture's corners cut the hanging tag in half
                    // (town-feed 99).
                    .overlay(alignment: .bottom) {
                        if actions.going(item).isGoing {
                            SmallCardTag(text: "Going", going: true)
                                .grayscale(item.cancelled ? 1 : 0)
                                .offset(y: SmallCardMetric.tagDrop)
                        }
                    }
            } words: {
                words(now: now)
            }
            // A tap, not a button: a sideways drag across the row (an edge swipe back) lifted inside it and opened the
            // page. A tap fails once the finger moves.
            .onTapGesture {
                opener?.markZoom(zoomKey, for: item.id)
                opener?.open(.event(item))
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(spoken(now: now))
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { opener?.open(.event(item)) }
        }
        .accessibilityIdentifier("small-event-card")
        // Held: Apple's menu, the row lifted as itself.
        .modifier(TownCardHold(id: item.id, hostName: item.hostName, why: item.why, share: onShare,
                               story: { SharePayload.event(item).story }, report: item.why == nil ? nil : $menuPresented,
                               event: item))
        .modifier(FeedCardMenuSheet(isPresented: $menuPresented, item: item, report: item.image.report(place: item.whereLine)))
        .onAppear { actions.cardOpened(item.id, group: item.groupID) }
        .onDisappear { actions.cardClosed(item.id, group: item.groupID) }
    }

    /// Its photo, else a logo (`FeedCardItem.smallSquare`), else its initials; a game on a school's page, its two
    /// teams.
    @ViewBuilder
    private var picture: some View {
        if school != nil, let game = item.game, game.teams.count == 2 {
            SchoolGamePicture(game: game)
        } else {
            ownPicture
        }
    }

    /// The initials circle is round, so its page's zoom is too.
    private var showsInitials: Bool {
        item.smallSquare.photo == nil && item.squareFace(on: school).logo == nil
            && !(school != nil && item.game?.teams.count == 2)
    }

    private var ownPicture: some View {
        let square = item.smallSquare
        let face = item.squareFace(on: school)
        return SmallCardPicture(photo: square.photo, flyer: item.whole && square.photo == item.image.url,
                                logo: face.logo, name: face.name)
    }

    @ViewBuilder
    private func words(now: Date) -> some View {
        let host = item.hostMark
        let price = PlaceEvents.priceTag(item.price)
        if let school {
            if let label = school.label {
                Text(label)
                    .font(.sansSemibold(13))
                    .foregroundStyle(secondary)
                    .lineLimit(1)
            }
        } else if !host.name.isEmpty || price != nil {
            HStack(spacing: SmallCardMetric.faceGap) {
                if !host.name.isEmpty {
                    HostMarkDisc(picture: host.picture, name: host.name, size: SmallCardMetric.face, ringColor: .clear,
                                 corner: Radius.hostSquare)
                    Text(host.name)
                        .font(.sansSemibold(13))
                        .foregroundStyle(Hue.inkSecondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                if let price { SmallCardTag(text: price) }
            }
        }
        Text(school?.title ?? item.title)
            .font(.sansBold(17))
            .foregroundStyle(school == nil ? Hue.ink : SmallCardSchool.title)
            .lineLimit(2)
            .multilineTextAlignment(.leading)
            .padding(.top, SmallCardMetric.titleTop)
            .padding(.bottom, SmallCardMetric.titleBottom)
        let place = school?.place ?? Self.place(item)
        if let when = when(at: now) {
            let time = line("clock", when.text, tight: tight(at: now), now: item.isNow(at: now))
            if place.isEmpty {
                time
            } else {
                // The place after the time when both fit on one line, as Luma's (Jesse, 2026-12-20), else under it.
                // Only its whole words go beside: under the time it keeps its town where that fits (taste/town.md).
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: SmallCardMetric.besideGap) {
                        time
                        placeLine { Text(place[0]).lineLimit(1) }
                    }
                    VStack(alignment: .leading, spacing: SmallCardMetric.lineGap) {
                        time
                        placeLine { SmallLine(tries: place, runsOn: true) }
                    }
                }
            }
        } else if !place.isEmpty {
            placeLine { SmallLine(tries: place, runsOn: true) }
                .padding(.top, SmallCardMetric.lineGap)
        }
    }

    /// The pin and the place's words. A place too long for one line takes two, the pin beside the first: never a pin
    /// alone (Jesse, 2026-12-28, BP app school-feed 07).
    private func placeLine<Words: View>(@ViewBuilder _ words: () -> Words) -> some View {
        HStack(alignment: .firstLineMiddle, spacing: SmallCardMetric.glyphGap) {
            PinGlyph()
                .stroke(glyphInk, lineWidth: 1.3)
                .frame(width: 11, height: 13.5)
                .frame(width: SmallCardMetric.face)
            words().font(.sansSemibold(15)).foregroundStyle(secondary)
        }
    }

    /// Where, as the Town card's small line says a place ("Gorecki Family Theater, Collegeville", else without
    /// its town), never cut off.
    static func place(_ item: FeedCardItem) -> [String] {
        let (venue, town) = FeedCardItem.shortPlace(item.whereLine)
        guard !venue.isEmpty else { return [] }
        return town.isEmpty ? [venue] : ["\(venue), \(town)", venue]
    }

    /// On now, "HAPPENING NOW" in the small line's grey, as every Town card says it (BP app happening-now 08); a game,
    /// which reaches a small card only on the Town page and a school's, says "Now" (BP app codebase-health-4 11).
    @ViewBuilder
    private func line(_ glyphName: String, _ text: String, tight: String?, now: Bool) -> some View {
        if now {
            HappeningNow(item: item, onPicture: false)
        } else {
            HStack(alignment: .firstLineMiddle, spacing: SmallCardMetric.glyphGap) {
                glyph(glyphName)
                // A Friends Event's line ends with the Friends mark; with no room on one line even without its age,
                // the time goes down with the mark, the clock staying beside the first line (BP app backlog 113).
                WhenWords(text: text, tight: tight, friends: item.friendsOnly)
                    .font(.sansSemibold(15))
                    .foregroundStyle(secondary)
                    .lineLimit(item.friendsOnly ? 2 : 1)
            }
        }
    }

    private func glyph(_ name: String) -> some View {
        Image(systemName: name)
            .font(.sans(14))
            .foregroundStyle(glyphInk)
            .frame(width: SmallCardMetric.face)
    }

    /// Its when line at `now`; under Today, without its day (`timeOnly`).
    private func when(at now: Date) -> FeedWhenLine? {
        item.cardWhen(at: now).map { timeOnly ? TodaySection.timeAlone($0, anyDay: anyDay) : $0 }
    }

    /// Its when line without its age, which gives way when a Friends Event's mark has no room.
    private func tight(at now: Date) -> String? {
        item.whenLine(at: now).map { timeOnly ? TodaySection.timeAlone($0, anyDay: anyDay) : $0 }?.text
    }

    /// The when and place words, and their glyphs: the Town feed's greys, a school page's light on its colour.
    private var secondary: Color { school == nil ? Hue.inkSecondary : SmallCardSchool.secondary }
    private var glyphInk: Color { school == nil ? Hue.rowGlyph : SmallCardSchool.glyph }

    private func spoken(now: Date) -> String {
        [school?.label, school?.title ?? item.title, when(at: now)?.spoken, item.friendsOnly ? WhenWords.spoken : nil,
         (school?.place ?? Self.place(item)).first, item.hostName.isEmpty ? nil : item.hostName,
         PlaceEvents.priceTag(item.price), actions.going(item).isGoing ? "Going" : nil]
            .compactMap { $0 }.joined(separator: ", ")
    }
}

extension VerticalAlignment {
    /// The middle of a text's first line, and of anything else its own middle: where a line's glyph sits when its
    /// words wrap. One line's is its middle, as `.center`.
    private enum FirstLineMiddle: AlignmentID {
        static func defaultValue(in d: ViewDimensions) -> CGFloat {
            (d.height - (d[.lastTextBaseline] - d[.firstTextBaseline])) / 2
        }
    }
    static let firstLineMiddle = VerticalAlignment(FirstLineMiddle.self)
}

/// A small card on a school's page (BP app school-feed 02, Mock 4): the Town feed's colours made light on the school's
/// dark colour, its activity in place of the host when the title doesn't name it, and its place as the page says it.
struct SmallCardSchool {
    /// The page's school and its logo, for an Event another school hosts (`FeedCardItem.squareFace(on:)`).
    let name: String
    let logo: URL?
    /// "Robotics", over a title that doesn't say it; nil says nothing.
    let label: String?
    let title: String
    /// Where, as `SmallEventCard.place` tries it; empty says nothing.
    let place: [String]

    static let title = Hue.nameOnDark
    static let secondary = Hue.nameOnDark.opacity(0.6)
    static let glyph = Hue.nameOnDark.opacity(0.4)
    static let divider = Hue.nameOnDark.opacity(0.12)
}

/// A game's square on a school's page (Mock 4): the two teams' colours split on the diagonal, the host's top left,
/// each team's logo 38 pt in its corner.
struct SchoolGamePicture: View {
    let game: Game

    static let logo: CGFloat = 38

    var body: some View {
        let colors = GameMatchup.splitColors(game.teams).map { $0.map { Color(hex: $0) } ?? Hue.poster }
        ZStack {
            colors[1]
            colors[0].clipShape(HostHalf())
            LogoDisc(logo: game.teams[0].logo, initial: game.teams[0].initial, logoSide: Self.logo,
                     letter: .display(20), fits: true, disc: false, lift: .page)
                .frame(width: Self.logo, height: Self.logo)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .padding(4)
            LogoDisc(logo: game.teams[1].logo, initial: game.teams[1].initial, logoSide: Self.logo,
                     letter: .display(20), fits: true, disc: false, lift: .page)
                .frame(width: Self.logo, height: Self.logo)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                .padding(4)
        }
        .frame(width: SmallCardMetric.picture, height: SmallCardMetric.picture)
        .clipShape(RoundedRectangle(cornerRadius: SmallCardMetric.corner, style: .continuous))
        .environment(\.colorScheme, .light)
    }

    /// The top-left half, cut corner to corner.
    private struct HostHalf: Shape {
        func path(in r: CGRect) -> Path {
            Path { p in
                p.move(to: CGPoint(x: r.minX, y: r.minY))
                p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
                p.addLine(to: CGPoint(x: r.minX, y: r.maxY))
                p.closeSubpath()
            }
        }
    }
}

/// Luma's place glyph: a pin's outline with a ring in its head (Apple has no outline pin).
struct PinGlyph: Shape {
    func path(in r: CGRect) -> Path {
        let w = r.width, c = CGPoint(x: r.midX, y: r.minY + w / 2)
        var p = Path()
        p.addArc(center: c, radius: w / 2, startAngle: .degrees(150), endAngle: .degrees(30), clockwise: false)
        p.addQuadCurve(to: CGPoint(x: r.midX, y: r.maxY), control: CGPoint(x: r.maxX - w * 0.12, y: r.minY + w * 0.95))
        p.addQuadCurve(to: CGPoint(x: c.x + (w / 2) * cos(.pi * 150 / 180), y: c.y + (w / 2) * sin(.pi * 150 / 180)),
                       control: CGPoint(x: r.minX + w * 0.12, y: r.minY + w * 0.95))
        p.addEllipse(in: CGRect(x: c.x - w * 0.18, y: c.y - w * 0.18, width: w * 0.36, height: w * 0.36))
        return p
    }
}
