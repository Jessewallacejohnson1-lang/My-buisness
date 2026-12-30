//
//  SearchNowMap.swift
//  Block Party — the map first on Search's All pill (BP app happening-now 09): a still of the middle of town with
//  today's Events on it as the map's own bubbles, "Today" and the weather in one Liquid Glass chip at its top left.
//  Once today's last Event is over it shows tomorrow's and says "Tomorrow"; with nothing on either day it stays, the
//  town with no cards (BP app backlog 137, Jesse's yes, 2026-12-25). A tap grows it into the full
//  map (Apple's zoom transition); a tap on a bubble opens the map on that Event, its card up.
//
//  Reference: the round 6 mock Jesse said yes to (2026-12-10, BP app references/search-now-map,
//  https://claude.ai/artifact/6k2PeuDSsaegbGRqANpi8k), after Meetup's map under its pills. The chip, the expand
//  button and the zoom: happening-now 13 (round 3 Jesse said yes to, 2026-12-20, BP app references/search-map-lighter,
//  https://claude.ai/artifact/9gpp9UKWNP9dbtyPi1wFBU), after Apple Maps' weather chip and map buttons (iOS 26).
//

import SwiftUI
import CoreLocation

/// The still's frame: the middle of town, zoomed out to the town and its edges (happening-now 13: about 4.8 km either
/// side, 2.1 km up and down), so an Event out of downtown gets its card too; the cards stay 34 pt.
nonisolated enum NowMapFrame {
    static let center = CLLocationCoordinate2D(latitude: 45.56382, longitude: -94.3197)
    static let zoom = 11.2
    static let height: CGFloat = 160
    static let corner: CGFloat = 20
    /// The day's chip and the expand button, in from the corners, and their height (the Post button's 38, made smaller).
    static let inset: CGFloat = 12
    static let pill: CGFloat = 30
    static let growGlyph: CGFloat = 13
    /// The day's chip: Apple Maps' weather chip, 30 pt tall with 10 pt corners, SF Pro; the day and the weather 9 pt
    /// apart, 10 pt in from its sides.
    static let chipCorner: CGFloat = 10
    static let chipPad: CGFloat = 10
    static let chipGap: CGFloat = 9
    static let chipWords: CGFloat = 17
    /// The weather's symbol to its temperature.
    static let weatherGap: CGFloat = 6
    /// Under Search's field, as the mock measures (BP app backlog 130).
    static let top: CGFloat = 15

    /// Where a spot falls on a still `size` big, in points (Mapbox's Web Mercator, 512 pt tiles, north up).
    static func point(_ spot: CLLocationCoordinate2D, in size: CGSize) -> CGPoint {
        let world = 512 * pow(2, zoom)
        func x(_ lng: Double) -> Double { (lng + 180) / 360 * world }
        func y(_ lat: Double) -> Double {
            let s = sin(lat * .pi / 180)
            return (0.5 - log((1 + s) / (1 - s)) / (4 * .pi)) * world
        }
        return CGPoint(x: size.width / 2 + x(spot.longitude) - x(center.longitude),
                       y: size.height / 2 + y(spot.latitude) - y(center.latitude))
    }
}

/// The glass chip at a small map's top left: the day and the weather on Search's (happening-now 13), the weather alone on
/// an Event page's (inside-cards 48). Apple Maps' weather chip.
struct MapGlassChip: View {
    var day: String?
    let weather: EventWeather?

    var body: some View {
        GlassEffectContainer {
            HStack(spacing: NowMapFrame.chipGap) {
                if let day { Text(day) }
                if let weather {
                    HStack(spacing: NowMapFrame.weatherGap) {
                        Image(systemName: weather.symbol)
                            .symbolRenderingMode(.multicolor)
                            .font(.glyph(NowMapFrame.chipWords))
                        Text(weather.temperature)
                    }
                    .transition(.opacity)
                }
            }
            // Fixed, as map chrome (`.glyph`): the chip's 30 pt holds it at every text size, and a long press
            // shows it larger. Ink for a light ground in dark mode too: the map stays light.
            .font(.glyph(NowMapFrame.chipWords, weight: .semibold))
            .foregroundStyle(Hue.ink.onLightCanvas)
            .padding(.horizontal, NowMapFrame.chipPad)
            .frame(height: NowMapFrame.pill)
            .glassEffect(.regular, in: .rect(cornerRadius: NowMapFrame.chipCorner, style: .continuous))
            .accessibilityShowsLargeContentViewer()
        }
        // The map is light in dark mode too, and on the Event page's dark one.
        .environment(\.colorScheme, .light)
        .padding(NowMapFrame.inset)
    }
}

struct SearchNowMap: View {
    /// The map's clock (`TodayBubbleClock`), from Search's minute tick.
    let now: Date

    @Environment(TownFeed.self) private var townFeed
    @Environment(EventCalendarModel.self) private var calendar
    @Environment(\.displayScale) private var displayScale
    @Namespace private var zoomSpace
    @State private var width: CGFloat = 0
    @State private var shot: UIImage? = SearchNowMap.lastShot?.image
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var open = false
    /// The bubble under a finger: it sinks alone, the map still.
    @State private var held: TodayBubble.ID?
    /// The Town's weather beside the day in its chip (happening-now 12, 13): now, or tomorrow's high on "Tomorrow".
    /// Nil until it reads, or when WeatherKit or Apple's mark fails: no pill and no mark.
    @State private var weather: EventWeather? = SearchNowMap.lastWeather?.weather
    /// Where the small map sits on screen: the full map's swipe down shrinks it back into here. A plain box, so
    /// Search's scroll moving it never redraws the page; the cover reads it as it opens.
    @State private var slot = Slot()
    private final class Slot { var frame: CGRect = .zero }
    /// What the map opens on: a tapped bubble's Event, or nothing.
    @State private var door = EventMapOpener(show: { _ in })
    /// The map cards at the still's zoom: 34 pt.
    @State private var beads: MapZoom = {
        let zoom = MapZoom()
        zoom.update(NowMapFrame.zoom)
        return zoom
    }()

    /// The still, kept for the next visit to Search.
    private static var lastShot: (width: CGFloat, image: UIImage)?
    /// The weather, kept for the next visit to Search within its hour, so the pill is there at a glance.
    private static var lastWeather: (key: String, weather: EventWeather)?

    var body: some View {
        let cards = townFeed.cards + [Town.day(now), TodayPlaces.dayAfter(now)]
            .flatMap { calendar.games(on: $0, without: townFeed.cards, hides: townFeed.hides).map(\.item) }
        let shown = TodayPlaces.shown(cards, now: now)
        // "Tomorrow" only with something on tomorrow: a day with nothing on is still today.
        let tomorrow = shown.tomorrow && !shown.events.isEmpty
        card(bubbles(shown.events), title: tomorrow ? "Tomorrow" : "Today")
            .padding(.horizontal, SearchMetric.side)
            .padding(.top, NowMapFrame.top)
            // Read again each hour, and when the card turns to tomorrow.
            .task(id: weatherKey(tomorrow: tomorrow)) {
                #if DEBUG
                if LaunchFlags.has(.eventWeather) { weather = .sample(); return }
                #endif
                let key = weatherKey(tomorrow: tomorrow)
                if let last = Self.lastWeather, last.key == key { weather = last.weather; return }
                let read = await EventWeather.town(at: NowMapFrame.center, tomorrow: tomorrow)
                guard !Task.isCancelled else { return }
                if let read { Self.lastWeather = (key, read) }
                withAnimation(Motion.smooth) { weather = read }
            }
    }

    /// The bubbles on the still: one per spot, merged where they touch (no tags under them here, so a bead apart, as
    /// the mock), those off its edges left out.
    private func bubbles(_ events: [FeedCardItem]) -> [(bubble: TodayBubble, point: CGPoint)] {
        let size = CGSize(width: width, height: NowMapFrame.height)
        guard width > 0 else { return [] }
        let spots = Dictionary(events.compactMap { e in e.spot?.coordinate.map { (e.id, $0) } }, uniquingKeysWith: { a, _ in a })
        let all = TodayPlaces(events: events, spots: spots).bubbles(now: now)
        let merged = TodayPlaces.merge(all, at: all.map { NowMapFrame.point($0.coordinate, in: size) },
                                       within: beads.side, now: now)
        return merged.map { ($0, NowMapFrame.point($0.coordinate, in: size)) }
            .filter { CGRect(origin: .zero, size: size).contains($0.point) }
    }

    private func card(_ bubbles: [(bubble: TodayBubble, point: CGPoint)], title: String) -> some View {
        let shape = RoundedRectangle(cornerRadius: NowMapFrame.corner, style: .continuous)
        return Button { show(nil) } label: {
            // The still and the bubbles over the ground, never sizing it: a still made at a first, too-wide
            // measure once pushed the whole page wider.
            Hue.mapLand
                .frame(maxWidth: .infinity)
                .frame(height: NowMapFrame.height)
                .overlay {
                    if let shot {
                        Image(uiImage: shot)
                            .resizable()
                            .scaledToFill()
                            .transition(.opacity)
                    }
                }
                .overlay {
                    // The map's cards, no titles (map cards, BP app backlog 104).
                    ZStack {
                        ForEach(bubbles, id: \.bubble.id) { b in
                            TodayEventBubble(bubble: b.bubble, zoom: beads, still: true) {}
                                .scaleEffect(held == b.bubble.id && !reduceMotion ? Press.deepest : 1)
                                .animation(Press.animation(down: held == b.bubble.id, reduceMotion: reduceMotion), value: held)
                                .position(b.point)
                        }
                    }
                }
            .pictureGrows()
            // The day's chip and the expand button in Apple Maps' clear glass, the map showing through; inside the
            // card's clip in their own container, as the map once drew its bubbles (happening-now 11). The card takes their tap.
            .overlay(alignment: .topLeading) {
                MapGlassChip(day: title, weather: weather)
            }
            .overlay(alignment: .bottomTrailing) {
                GlassEffectContainer {
                    Image(systemName: "arrow.up.left.and.arrow.down.right")
                        .font(.glyph(NowMapFrame.growGlyph, weight: .semibold))
                        .foregroundStyle(Hue.ink.onLightCanvas)
                        .frame(width: NowMapFrame.pill, height: NowMapFrame.pill)
                        .glassEffect(.regular, in: Circle())
                }
                .padding(NowMapFrame.inset)
            }
            .clipShape(shape)
            .overlay { shape.strokeBorder(.white.opacity(EventLook.hairline), lineWidth: 0.5) }
            .contentShape(shape)
        }
        .buttonStyle(.press(.picture(corner: NowMapFrame.corner)))
        .accessibilityLabel("\(title), \(bubbles.count == 1 ? "1 place" : "\(bubbles.count) places") on the map\(weather.map { ", \(title == "Tomorrow" ? "tomorrow's high, " : "")\($0.spoken)" } ?? "")")
        .accessibilityHint("Opens the map")
        .matchedTransitionSource(id: "map", in: zoomSpace)
        // Apple's Weather mark and Legal whenever the weather shows, then Mapbox's ⓘ, at the top right and level with the
        // day's chip: at the foot, on the way to the tiles, a finger opened them by accident (Jesse, 2026-12-28, BP app
        // backlog 148). Under the bubbles' taps, so a bubble in that corner still opens its Event.
        .overlay(alignment: .topTrailing) {
            HStack(spacing: 0) {
                if let weather { WeatherCredit(weather: weather, onTop: true) }
                MapCredit()
            }
            .frame(height: MeetupPillStyle.minTarget)
            .padding(.top, NowMapFrame.inset + (NowMapFrame.pill - MeetupPillStyle.minTarget) / 2)
            .padding(.trailing, NowMapFrame.inset - (EventLook.smallMapCredit - EventLook.smallMapCreditGlyph) / 2)
        }
        // A bubble opens the map on its Event: Apple's 44 pt to the finger.
        .overlay {
            ZStack {
                ForEach(bubbles, id: \.bubble.id) { b in
                    Button { show(b.bubble) } label: {
                        Circle().fill(.clear).frame(width: 44, height: 44).contentShape(Circle())
                    }
                    .buttonStyle(PressReport(down: Binding { held == b.bubble.id } set: { held = $0 ? b.bubble.id : nil }))
                    .position(b.point)
                        .accessibilityHidden(true)
                }
            }
        }
        .animation(Motion.smooth, value: shot != nil)
        // Never past the screen's: Search's page first measures far wider (SearchAtRest).
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { new in
            let screen = (UIApplication.shared.connectedScenes.first { $0 is UIWindowScene } as? UIWindowScene)?
                .screen.bounds.width ?? new
            width = min(new, screen - 2 * SearchMetric.side)
        }
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { slot.frame = $0 }
        .task(id: width) { await makeShot() }
        // Each bubble's picture, every card of a stack, so it comes on with its photos, not blank.
        .task(id: bubbles.map(\.bubble.id)) {
            POILogoCache.shared.prefetch(bubbles.flatMap(\.bubble.pictures))
        }
        .fullScreenCover(isPresented: $open, onDismiss: { door.ask = nil }) {
            // `fits`: far enough out to show every bubble the card shows (happening-now 14); a tapped bubble's Event wins.
            SJMapView(onClose: { open = false }, request: door, afterToday: true, landsIn: slot.frame, landsOn: shot, onLanded: {
                // It has already shrunk into the small map: no zoom on top.
                var still = Transaction()
                still.disablesAnimations = true
                withTransaction(still) { open = false }
            }, fits: bubbles.flatMap { $0.bubble.events.compactMap { $0.spot?.coordinate } })
                .environment(\.hostOpener, nil)
                .timesOpen("map")
                // The map's ground (`SJMapView`'s own, which its swipe down moves) as it grows, not a white sheet before
                // Mapbox draws; Search shows behind it while it is pulled down.
                .presentationBackground(.clear)
                .navigationTransition(.zoom(sourceID: "map", in: zoomSpace))
                // The zoom's own pinch-to-close took a pinch in before Mapbox could zoom out with it (happening-now
                // 11). The map closes by its X and its own swipe down (`swipeStrip`), never the zoom's.
                .interactiveDismissDisabled()
        }
    }

    /// The weather's hour and day: it reads again when either turns.
    private func weatherKey(tomorrow: Bool) -> String {
        "\(tomorrow) \(Calendar.current.component(.hour, from: now))"
    }

    /// The full map, on a bubble's Event with its card up, or as it opens from the Town bar.
    private func show(_ bubble: TodayBubble?) {
        door.ask = bubble.map { EventMapOpener.Ask(event: $0.event, spot: $0.coordinate, fromPage: false) }
        Haptics.light()
        open = true
    }

    private func makeShot() async {
        guard width > 0 else { return }
        if let last = Self.lastShot, last.width == width { shot = last.image; return }
        let asked = width
        let image = await SmallMapShot.make(at: NowMapFrame.center, size: CGSize(width: asked, height: NowMapFrame.height),
                                            scale: displayScale, zoom: NowMapFrame.zoom)
        guard let image, asked == width else { return }
        Self.lastShot = (width, image)
        shot = image
    }
}
