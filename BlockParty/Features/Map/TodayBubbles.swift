//
//  TodayBubbles.swift
//  Block Party — today's events on the map as Luma's photo cards.
//
//  Map cards (BP app backlog 104, references/map-cards/, Jesse 2026-12-22: "yes to all, grow and keep green dot"):
//  each spot is a small square photo card with a white edge, Luma's map copied (SPEC.md there), its Event's title
//  under it in bold over a white halo, Apple's green dot first while it's on. Spots that touch stack: the front card
//  tilts right, the next left, a third peeks over the top, and "+2 more" sits under the title. The card grows with
//  the zoom, 40 pt at the opening zoom. A title that would cover another card or title hides. The round bubble,
//  its glass ring, breath, countdown and Now tag below are gone; the touch, the pop-in and the friends stay.
//
//  The history it replaces:
//  Jesse's map-today idea (2026-10-22; References and the approved mock in BP app
//  `references/map-today/`, pulse.html). One bubble per place with an event today:
//  the event's photo, else the place's photo, else its logo. Since map-glass-ring
//  (2026-11-17, BP app `references/map-glass-ring/`, SPEC.md) it is the iPhone Camera's
//  record button: a ring of Apple's Liquid Glass, dark like the Camera's, with the photo
//  flat in the middle (0.845 of the button, Jesse's screenshot measured), and the ring
//  turns the Now dot's green while the event is on. In the last hour before its start a
//  bubble counts down and a black ring empties around it; further out it is the plain grey
//  ring, no tag (Jesse, 2026-11-17). While an event is on (EventWhen.isOn), the
//  bubble breathes 4% every 2.4 s with a dark shadow bleeding out, and its tag says
//  "Now" behind Apple's green dot (taste/town.md, 2026-10-20). The shadow bleed
//  replaces the plum live pulse for places that have a bubble (Jesse at Check-in 1).
//  Every bubble is squishy: it follows a drag a little, any direction, stretches
//  along it and springs back.
//
//  Map reset (BP app references/map-reset, 2026-10-30): one bubble per real spot, with
//  every Event there today behind it for the card to page through. It grows as you zoom
//  in, 36 pt zoomed out to 46 at the opening zoom to 72 (Jesse's picks); the tag under it
//  keeps its size. The tapped one grows 12% more and sits on top.
//
//  Friends on the map (BP app five-tabs 08, 2026-11-05): friends Going to an Event here today
//  sit on the bubble's top right, up to two faces and then how many more, never anyone's
//  location. The faces keep their size as the bubble grows, as the time tag does.
//
//  An Event its page asked for, of another day (BP app inside-cards 19): its tag says the day,
//  "Thu, Nov 19", or "Until Dec 15" while one that began before today is still on, never a
//  countdown, and it's first to pop in.
//

import SwiftUI
import CoreLocation
import UIKit

// MARK: - Rules (pure, tested in TodayBubblesTests)

enum TodayBubbleRules {
    /// Where an event stands at `now`.
    enum Phase: Equatable {
        case upcoming(secondsLeft: Int)
        case live
        case ended
        case untimed
    }

    /// The card's one rule (BP app codebase-health-3 09): over when called off, its final in or past its end; live
    /// while it's on, a long Event's live part too, as its card says Now (Jesse, 2026-12-01).
    static func phase(_ event: FeedCardItem, now: Date) -> Phase {
        if event.isOver(at: now) { return .ended }
        if event.isNow(at: now) { return .live }
        guard let when = event.when, when.timed else { return .untimed }
        if now < when.start { return .upcoming(secondsLeft: Int(when.start.timeIntervalSince(now).rounded(.up))) }
        // On, but a place being open rather than a real happening (town-feed 41): no live ring.
        return .untimed
    }

    /// Its start, for ordering; untimed ones last.
    static func starts(_ event: FeedCardItem) -> Date {
        event.when.flatMap { $0.timed ? $0.start : nil } ?? .distantFuture
    }

    /// The countdown as VoiceOver says it: "1 hour 23 minutes", "37 minutes", "under a minute".
    static func spokenCountdown(_ secondsLeft: Int) -> String {
        let m = max(0, secondsLeft) / 60, h = m / 60, rest = m % 60
        if m == 0 { return "under a minute" }
        let mins = rest == 1 ? "1 minute" : "\(rest) minutes"
        if h == 0 { return mins }
        let hours = h == 1 ? "1 hour" : "\(h) hours"
        return rest == 0 ? hours : "\(hours) \(mins)"
    }

    /// A spot's events in the order its bubble and card show them: the ones on now (earliest
    /// start first), then the ones still to start (soonest first), then untimed ones. Ended
    /// events drop off. The first is the one the bubble shows. `first`, the Event an Event page
    /// asked for (inside-cards 19), leads whatever its day, over or called off.
    static func order(_ events: [FeedCardItem], now: Date, first: String? = nil) -> [FeedCardItem] {
        func rank(_ p: Phase) -> Int? {
            switch p {
            case .live: 0
            case .upcoming: 1
            case .untimed: 2
            case .ended: nil
            }
        }
        return events
            .compactMap { e in (e.id == first ? -1 : rank(phase(e, now: now))).map { (e, $0) } }
            .sorted { $0.1 != $1.1 ? $0.1 < $1.1 : starts($0.0) < starts($1.0) }
            .map(\.0)
    }

    /// The tag under another day's bubble (inside-cards 19): "Tomorrow", "Thu, Nov 19", or "Until Dec 15"
    /// while one that began before today is still on; never a countdown. nil for today's.
    static func dayTag(_ event: FeedCardItem, now: Date) -> String? {
        guard let when = event.when, Town.days(from: now, to: when.start) != 0 else { return nil }
        if let until = event.row(at: now, when: when).until { return until }
        return when.dayWord(now) ?? Town.format(when.start, "EEEMMMd")
    }

    /// Everyone Going to any of a spot's events, each once, in the card's order. The Town feed
    /// already leaves out a friend with "Show my plans to friends" off. One event's friends are
    /// all different people, even two Sams with no photo; across events only a name and photo say so.
    static func friends(_ events: [FeedCardItem]) -> [FeedFriend] {
        if events.count == 1 { return events[0].friendsGoing }
        var seen = Set<FeedFriend>()
        return events.flatMap(\.friendsGoing).filter { seen.insert($0).inserted }
    }

    /// The page a bubble's card opens on: the first event friends are Going to, else the first.
    static func firstPage(_ events: [FeedCardItem]) -> Int {
        events.firstIndex { !$0.friendsGoing.isEmpty } ?? 0
    }

    /// A card's side at a zoom, in points: Luma's 40 at the opening zoom, 12 more a zoom step in up to 64, 4 fewer a
    /// step out down to 34, held past either end (Jesse's pick on the map-cards mock, "grow", 2026-12-22).
    static func side(zoom: Double) -> CGFloat {
        let open = SJMapView.openZoom
        if zoom >= open { return min(64, 40 + CGFloat(zoom - open) * 12) }
        return max(34, 40 - CGFloat(open - zoom) * 4)
    }

    /// Rubber-band pull: follows the finger at first, then resists. A 40 pt drag moves it about
    /// 11 pt, a 100 pt drag 16 pt (Jesse's tuned mock, 2026-10-22: "move half as much").
    static func rubber(_ distance: CGFloat, dimension: CGFloat = 23, constant: CGFloat = 0.55) -> CGFloat {
        (distance * dimension * constant) / (dimension + constant * abs(distance))
    }
}

// MARK: - Clock

enum TodayBubbleClock {
    /// Now. In DEBUG, `-map-now HH:MM` pins the map's clock there at launch and lets it
    /// tick on, so recordings can show a live bubble and a countdown at any hour; `HH:MM+1`
    /// is that time a day on, for tomorrow's real Events when today's are over.
    static func now(_ real: Date = Date()) -> Date { real.addingTimeInterval(offset) }

    private static let offset: TimeInterval = {
        #if DEBUG
        guard let now = LaunchFlags.value(.mapNow) else { return 0 }
        let day = now.split(separator: "+")
        let parts = (day.first ?? "").split(separator: ":").compactMap { Int($0) }
        guard parts.count == 2 else { return 0 }
        let target = (day.count == 2 ? Int(day[1]) ?? 0 : 0) * 86_400 + parts[0] * 3600 + parts[1] * 60
        return Town.gregorian.startOfDay(for: Date()).addingTimeInterval(TimeInterval(target)).timeIntervalSinceNow
        #else
        return 0
        #endif
    }()
}

// MARK: - Model

struct TodayBubble: Identifiable {
    let id: String              // its spot, "lat,lng"
    let coordinate: CLLocationCoordinate2D
    /// Every event here not yet over, in `TodayBubbleRules.order`; never empty.
    var events: [FeedCardItem]
    /// Its place in the opening pop-in, earliest start first.
    var order = 0

    /// The one the front card shows.
    var event: FeedCardItem { events[0] }

    /// The front card's picture, as the map card's first photo.
    var picture: (url: URL, isLogo: Bool)? { Self.picture(of: event) }

    /// Every one of its events' pictures, for the prefetch: a stack shows up to three.
    var pictures: [URL] { events.compactMap { Self.picture(of: $0)?.url } }

    /// An event's picture: its own, else its place's photo, else its place's logo (`isLogo` sits a logo on white).
    /// `cover` off: never its place's cover, a logo in its place (the Event page's small map, town-feed 111).
    static func picture(of event: FeedCardItem, cover: Bool = true) -> (url: URL, isLogo: Bool)? {
        if !cover, event.coverOnly { return event.coverStandIn }
        return switch event.photos().first {
        case .eventPhoto(let url), .placePhoto(let url, _, _, _): (url, false)
        case .placeLogo(let logo): (logo.url, true)
        case .fallback, nil: nil
        }
    }
}

/// The map's zoom as the cards size themselves by it, kept out of the map view so a pinch
/// redraws only the cards (as `CompassHeading` keeps the bearing to the compass).
@Observable
final class MapZoom {
    private(set) var side: CGFloat = 40

    func update(_ zoom: Double) {
        let new = TodayBubbleRules.side(zoom: zoom)
        if abs(new - side) >= 0.25 { side = new }
    }
}

// MARK: - The stack (pure, tested in TodayBubblesTests)

/// How a spot's cards lie, measured off Jesse's Luma screenshot (BP app references/map-cards/SPEC.md).
enum MapCardStack {
    /// One card's place: its offset from the stack's centre as shares of the card's side, and its tilt.
    struct Lay: Equatable {
        let dx: CGFloat, dy: CGFloat, degrees: Double
    }

    /// Front first: up to three cards. Luma's front card tilts 5° right of the stack's middle, the next 5° left,
    /// the third sits upright over the top.
    static func lays(_ count: Int) -> [Lay] {
        switch count {
        case ...1: [Lay(dx: 0, dy: 0, degrees: 0)]
        case 2: [Lay(dx: 0.29, dy: 0, degrees: 5), Lay(dx: -0.29, dy: 0, degrees: -5)]
        default: [Lay(dx: 0.29, dy: 0.17, degrees: 5), Lay(dx: -0.29, dy: 0.12, degrees: -5), Lay(dx: 0, dy: -0.2, degrees: 0)]
        }
    }

    /// The stack's reach from its centre at `side`: half its width, its top and its bottom (a tilted card's
    /// corner dips about 2 pt).
    static func reach(_ count: Int, side: CGFloat) -> (half: CGFloat, top: CGFloat, bottom: CGFloat) {
        let lays = lays(count), tilt: CGFloat = count > 1 ? 2 : 0
        return (side / 2 + (lays.map { abs($0.dx) }.max() ?? 0) * side + tilt,
                (lays.map(\.dy).min() ?? 0) * side - side / 2 - tilt,
                (lays.map(\.dy).max() ?? 0) * side + side / 2 + tilt)
    }

    /// The title's top under the stack: Luma's card bottom to the cap's top is 8.5 pt, so the line box 6 below.
    static func titleTop(_ count: Int, side: CGFloat) -> CGFloat { reach(count, side: side).bottom + 6 }

    /// The title's widest line, as Luma's (SPEC.md: 122 to 126 pt).
    static let titleWidth: CGFloat = 128

    /// A stack's title as `TodayEventBubble.title` draws it, for `titled`: SF Bold at caption2, two lines at most in
    /// Luma's 128 pt, the green dot first while it's on, and a line each for another day's day and "+2 more".
    static func titleSize(_ bubble: TodayBubble, now: Date) -> CGSize {
        let base = UIFont.preferredFont(forTextStyle: .caption2)
        let font = base.fontDescriptor.withSymbolicTraits(.traitBold).map { UIFont(descriptor: $0, size: 0) } ?? base
        let live = TodayBubbleRules.phase(bubble.event, now: now) == .live
        let box = ((live ? "\u{25CF} " : "") + bubble.event.title as NSString).boundingRect(
            with: CGSize(width: titleWidth, height: font.lineHeight * 2),
            options: .usesLineFragmentOrigin, attributes: [.font: font], context: nil)
        let day = live ? nil : TodayBubbleRules.dayTag(bubble.event, now: now)
        let extra = (day == nil ? 0 : 1) + (bubble.events.count > 1 ? 1 : 0)
        return CGSize(width: ceil(box.width), height: ceil(box.height) + CGFloat(extra) * (font.lineHeight + 1.5))
    }

    /// Which stacks keep their title (Luma's): in `stacks`' order, a title shows when it would cover no other stack's
    /// cards and no title shown before it. `title` is each title's size, measured.
    static func titled(_ stacks: [(id: String, at: CGPoint, count: Int, title: CGSize)], side: CGFloat) -> Set<String> {
        let cards = stacks.map { s -> CGRect in
            let r = reach(s.count, side: side)
            return CGRect(x: s.at.x - r.half, y: s.at.y + r.top, width: 2 * r.half, height: r.bottom - r.top)
        }
        var shown: [CGRect] = [], ids = Set<String>()
        for (i, s) in stacks.enumerated() {
            let title = CGRect(x: s.at.x - s.title.width / 2, y: s.at.y + titleTop(s.count, side: side),
                               width: s.title.width, height: s.title.height)
            let covers = cards.enumerated().contains { $0.offset != i && $0.element.intersects(title) }
                || shown.contains { $0.intersects(title) }
            if !covers { shown.append(title); ids.insert(s.id) }
        }
        return ids
    }
}

// MARK: - The cards

struct TodayEventBubble: View {
    let bubble: TodayBubble
    let zoom: MapZoom
    var selected = false
    /// On Search's small map (BP app happening-now 09): the cards alone, no title and no faces, and the map under them
    /// takes the touch.
    var still = false
    /// Its title under it; off where it would cover another stack (`MapCardStack.titled`).
    var titled = true
    let onTap: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var shown = false
    @State private var pull: CGSize = .zero
    @State private var pressed = false

    /// Drawn at Luma's 40 pt and scaled as a whole, so a pinch never redraws the photos.
    private static let card = MapPhotoCard.side

    var body: some View {
        let count = min(3, bubble.events.count)
        let lays = MapCardStack.lays(count)
        // The tapped one grows 15% (the mock's), a pressed one gives 5%.
        let side = zoom.side * (selected ? 1.15 : 1) * (pressed ? 0.95 : 1)
        let friends = still ? [] : TodayBubbleRules.friends(bubble.events)
        let reach = MapCardStack.reach(count, side: zoom.side)
        let titleTop = MapCardStack.titleTop(count, side: zoom.side)
        // Room for the title under it, mirrored above so the stack's centre stays on the spot, and for the faces.
        let width = max(MapCardStack.titleWidth, 2 * (reach.half * 1.15 + BubbleFaces.reach))
        let height = 2 * (titleTop + 64)
        TimelineView(.everyMinute) { tick in
            let now = TodayBubbleClock.now(tick.date)
            let phase = TodayBubbleRules.phase(bubble.event, now: now)
            // Another day's Event, its page's ask (inside-cards 19): its day, unless it's on now.
            let day = phase == .live ? nil : TodayBubbleRules.dayTag(bubble.event, now: now)
            ZStack {
                ZStack {
                    ForEach(Array(lays.enumerated().reversed()), id: \.offset) { i, lay in
                        MapPhotoCard(event: bubble.events[i])
                            .rotationEffect(.degrees(lay.degrees))
                            .offset(x: lay.dx * Self.card, y: lay.dy * Self.card)
                    }
                    // The stack takes the touch, at least 44 pt to the finger however small the zoom draws it.
                    let at40 = MapCardStack.reach(count, side: Self.card), least = 44 * Self.card / side
                    Color.clear
                        .frame(width: max(2 * at40.half, least), height: max(at40.bottom - at40.top, least))
                        .contentShape(Rectangle())
                        .offset(y: (at40.top + at40.bottom) / 2)
                        .gesture(squish)
                }
                .scaleEffect(side / Self.card)
                .offset(pull)
                if !friends.isEmpty, let front = lays.first {
                    BubbleFaces(friends: friends)
                        // A touch on a face is a touch on the card.
                        .gesture(squish)
                        // The first face's centre on the front card's top edge, a fifth in from its right: Luma has
                        // none, so today's spot on the bubble's top right, kept (Jesse, map-cards Check-in 1).
                        .offset(x: front.dx * side + side * 0.18 + 10 + pull.width,
                                y: front.dy * side - side / 2 + pull.height)
                }
                if !still && titled {
                    Color.clear
                        .frame(width: 0, height: 0)
                        .overlay(alignment: .top) { title(phase: phase, day: day) }
                        .offset(x: pull.width, y: titleTop + pull.height)
                        // A title that hides or comes back fades, as the mock's (0.2 s).
                        .transition(.opacity)
                }
            }
            .frame(width: width, height: height)
            .animation(reduceMotion ? nil : .spring(response: 0.35, dampingFraction: 0.65), value: selected)
            .animation(.spring(response: 0.18, dampingFraction: 0.8), value: pressed)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(a11yLabel(phase, day: day, friends: friends))
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { onTap() }
        }
        .allowsHitTesting(!still)
        .accessibilityHidden(still)
        .scaleEffect(shown ? 1 : 0.01)
        .onAppear {
            let pop = reduceMotion ? Motion.smooth : Animation.spring(response: 0.34, dampingFraction: 0.6)
            withAnimation(pop.delay(0.65 + Double(bubble.order) * 0.11)) { shown = true }
        }
    }

    // MARK: Parts

    /// The title under the cards, Luma's: two lines at most, bold, ink over a white halo, Apple's green dot first
    /// while it's on (Jesse: "keep green dot"); another day's day under it, then "+2 more" for a stack, in grey.
    private func title(phase: TodayBubbleRules.Phase, day: String?) -> some View {
        let dot = Text(Image(systemName: "circle.fill")).font(.glyph(6)).foregroundStyle(Hue.now)
        let more = bubble.events.count - 1
        return VStack(spacing: 1.5) {
            (phase == .live ? Text("\(dot) \(bubble.event.title)") : Text(bubble.event.title))
                .font(.sansBold(11))
                .foregroundStyle(MapBubbleInk.ink.opacity(0.88))
                .lineLimit(2)
            if let day { Text(day).font(.sansBold(11)).foregroundStyle(MapBubbleInk.ink.opacity(0.75)) }
            if more > 0 { Text("+\(more) more").font(.sansBold(11)).foregroundStyle(MapBubbleInk.ink.opacity(0.75)) }
        }
        .multilineTextAlignment(.center)
        .frame(width: MapCardStack.titleWidth)
        .fixedSize(horizontal: false, vertical: true)
        // The halo: map labels' white edge, so the words read over roads and parks.
        .shadow(color: MapBubbleInk.paper, radius: 0.6)
        .shadow(color: MapBubbleInk.paper, radius: 0.6)
        .shadow(color: MapBubbleInk.paper.opacity(0.9), radius: 1.5)
        .allowsHitTesting(false)
    }

    // MARK: Touch

    /// Any direction: the cards follow the finger with rubber-band resistance and spring home with one small wobble.
    /// A touch that barely moves is a tap.
    private var squish: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { v in
                if !pressed { pressed = true }
                let raw = v.translation
                let d = hypot(raw.width, raw.height)
                let f = d > 0 ? TodayBubbleRules.rubber(d) / d : 0
                pull = CGSize(width: raw.width * f, height: raw.height * f)
            }
            .onEnded { v in
                let moved = hypot(v.translation.width, v.translation.height)
                // Stiffness 300, damping 15: home in about half a second with one small overshoot.
                withAnimation(.interpolatingSpring(stiffness: 300, damping: 15)) {
                    pull = .zero
                    pressed = false
                }
                if moved < 6 { onTap() }
            }
    }

    private func a11yLabel(_ phase: TodayBubbleRules.Phase, day: String?, friends going: [FeedFriend]) -> String {
        let more = bubble.events.count > 1 ? ", and \(bubble.events.count - 1) more here" : ""
        // "here": they may be Going to another of the spot's events than the one just named.
        let friends = RSVPWords.friendsLine(going.map(\.name), bar: false).map { ", \($0) here" } ?? ""
        if let day { return "\(bubble.event.title), \(day)\(more)\(friends)" }
        switch phase {
        case .live: return "\(bubble.event.title), happening now\(more)\(friends)"
        case .upcoming(let left): return "\(bubble.event.title), starts in \(TodayBubbleRules.spokenCountdown(left))\(more)\(friends)"
        default: return bubble.event.title + more + friends
        }
    }
}

/// An Event on any of the app's maps, the big one, Search's and an Event page's small one: Luma's card, its picture square
/// in a white edge with a soft shadow (map cards, BP app backlog 104; inside-cards 48). Every map draws this one, so they
/// can't differ; `EventMapGuardTests` holds the Event page to it. Whoever shows it prefetches its picture, a `shrunk` photo
/// aside.
struct MapPhotoCard: View {
    let event: FeedCardItem
    /// Its photo comes from the page's own loader, decoded at the card's size and let go in turn: for an Event page, where
    /// the cache's full-size copies would pile up, one for each page opened.
    var shrunk = false
    /// Off on an Event page: never its place's cover (`TodayBubble.picture`).
    var cover = true

    @ObservedObject private var images = POILogoCache.shared

    static let side: CGFloat = 40
    /// Luma's white edge and corners (SPEC.md): 2 pt, 6.5 pt outside, 4.5 inside.
    private static let edge: CGFloat = 2
    private static let corner: CGFloat = 6.5

    var body: some View {
        let inner = Self.side - 2 * Self.edge
        picture(side: inner)
            .frame(width: inner, height: inner)
            .clipShape(RoundedRectangle(cornerRadius: Self.corner - Self.edge, style: .continuous))
            .padding(Self.edge)
            .background { RoundedRectangle(cornerRadius: Self.corner, style: .continuous).fill(MapBubbleInk.paper) }
            .compositingGroup()
            .shadow(color: MapBubbleInk.ink.opacity(0.16), radius: 2, x: 0, y: 1)
    }

    @ViewBuilder
    private func picture(side: CGFloat) -> some View {
        let picture = TodayBubble.picture(of: event, cover: cover)
        let image = shrunk && picture?.isLogo == false ? nil : picture.flatMap { images.image(for: $0.url) }
        if shrunk, let picture, !picture.isLogo {
            FeedCardURLPhoto(url: picture.url, loadingFill: Hue.fill, centered: true)
        } else if let image, picture?.isLogo == false {
            Image(uiImage: image)
                .resizable()
                .aspectRatio(contentMode: .fill)
                .frame(width: side, height: side)
        } else {
            // A logo, or no picture at all, sits on white.
            ZStack {
                MapBubbleInk.paper
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .padding(3)
                } else {
                    Image(systemName: (event.category ?? .other).glyph)
                        .font(.sans(15).weight(.semibold))
                        .foregroundStyle(MapBubbleInk.ink)
                }
            }
        }
    }
}

/// Friends Going, on a card's top right: up to two faces, then a white "+3". 20 pt, each tucked a third
/// under the one before as `FriendFaces` does, the first face centred on the spot it's offset to
/// (Jesse at five-tabs 08's Check-in 1, 2026-11-05: BP app references/friends-on-map).
private struct BubbleFaces: View {
    let friends: [FeedFriend]

    private static let side: CGFloat = 20
    private static let tuck: CGFloat = side * FriendFaces.overlap / FriendFaces.side
    /// How far the widest stack can reach from its first face's centre: "+99" included.
    static let reach: CGFloat = side / 2 + (side - tuck) + 40

    var body: some View {
        HStack(spacing: -Self.tuck) {
            ForEach(Array(friends.prefix(2).enumerated()), id: \.offset) { index, friend in
                Avatar(friend.photo, size: Self.side)
                    .background { FaceShape().fill(.white).padding(-1.5) }
                    .zIndex(Double(3 - index))
            }
            if friends.count > 2 {
                Text("+\(friends.count - 2)")
                    .font(.sansBold(11))
                    .monospacedDigit()
                    .foregroundStyle(MapBubbleInk.ink)
                    .padding(.leading, Self.tuck + 3)
                    .padding(.trailing, 5)
                    .frame(minWidth: Self.side, minHeight: Self.side)
                    .background { Capsule().fill(.white) }
            }
        }
        .compositingGroup()
        .shadow(color: MapBubbleInk.ink.opacity(0.3), radius: 1.5, x: 0, y: 1)
        .fixedSize()
        .contentShape(Capsule())
        .frame(width: Self.side, height: Self.side, alignment: .leading)
    }
}

/// The map is drawn light in both appearances, so the bubble's ink is the light-canvas ink.
private enum MapBubbleInk {
    static let ink = Hue.ink.onLightCanvas
    /// The cards' white edge and the titles' halo; under a logo, or a card with no picture.
    static let paper = Hue.surface.onLightCanvas
}
