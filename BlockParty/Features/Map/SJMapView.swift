//
//  SJMapView.swift
//  Block Party — the Town's map: today's events, and nothing else.
//
//  Presented full screen from the Town bar's yellow disc. Jesse's map reset (BP app
//  references/map-reset, 2026-10-30): the map shows only today's events, one glass photo
//  bubble per real spot (TodayBubbles.swift), sized by the zoom; a tap raises Airbnb's map
//  card (MapEventCard), and the card opens the Event page on the map's own stack, so Back
//  comes back to the map. Bubbles that touch on screen (tags included) merge into one, whose card pages
//  through all their events. The chrome is two circles, close and recenter, the compass
//  once the map is turned, and one pill that says the day is over or the read failed.
//  Business pins, chips, search, the help button, the town pill and the bottom sheet went
//  with the reset; Search has the businesses.
//
//  An Event page's small map, or a held Town card's View on Map, opens it on one Event of any
//  day with a spot (BP app inside-cards 19): it flies in from a little way out over that spot,
//  the Event's bubble first and its card up, the card's Directions opening Apple Maps. Closed,
//  or with that card tapped when its own page asked, it lands back where you were.
//
//  One static basemap (BasemapPalette, Uber's colours), Mapbox's wordmark hidden and its
//  ⓘ attribution kept (Jesse's 2026-08-14 call), rotate and tilt 0–70°, 120 Hz.
//

import SwiftUI
import UIKit
// `@_spi(Restricted)`: the ONE restricted symbol used is `LogoViewOptions.visibility`,
// which hides the Mapbox wordmark (Jesse's 2026-08-14 call).
@_spi(Restricted) import MapboxMaps

struct SJMapView: View {
    /// Leaves the map; nil draws no close circle.
    var onClose: (() -> Void)?
    /// The Event an Event page or a held Town card asked for (inside-cards 19 and 24): its bubble's card opens.
    var request: EventMapOpener? = nil
    /// Search's map (BP app happening-now 10): a grab handle under the clock, and a drag down from the top strip closes
    /// the map with the zoom transition's own swipe.
    var swipeDown = false

    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(TownFeed.self) private var townFeed
    @Environment(SearchModel.self) private var searchModel
    @Environment(LiveGames.self) private var liveGames
    // The map's clock decides which day is today, so `-map-now` can move it in DEBUG.
    @StateObject private var model: MapModel

    /// The zoom the map opens at: downtown and Saint Ben's fill the screen, so their bubbles
    /// don't pile up (Jesse at Check-in 1).
    /// Nonisolated, as `SmallMapShot.make`'s default zoom reads it off the main actor (GitHub's Xcode refused it).
    nonisolated static let openZoom: Double = 14.6

    @State private var viewport: Viewport
    /// The Event whose own page asked for the map: a tap on its card closes the map back onto that page. State,
    /// so it outlives the ask, which the map takes once.
    @State private var cameFrom: String?

    /// Search's map opens it (BP app happening-now 09): tomorrow's Events once today's last is over.
    init(onClose: (() -> Void)?, request: EventMapOpener? = nil, afterToday: Bool = false, swipeDown: Bool = false) {
        self.onClose = onClose
        self.request = request
        self.swipeDown = swipeDown
        _model = StateObject(wrappedValue: MapModel(now: { TodayBubbleClock.now() }, afterToday: afterToday))
        let ask = request?.ask
        _cameFrom = State(initialValue: ask?.fromPage == true ? ask?.event.id : nil)
        // An Event asked for opens over its spot, a little way out, and flies in (`MapFocus.arrive`).
        _viewport = State(initialValue: .camera(
            center: ask?.spot ?? SJMapView.debugCenter() ?? MapSpots.center,
            zoom: ask.map { _ in MapFocus.arriveFrom } ?? SJMapView.debugZoom() ?? SJMapView.openZoom,
            bearing: SJMapView.debugDouble(.mapBearing) ?? 0,
            pitch: SJMapView.debugDouble(.mapPitch) ?? 0
        ))
    }
    /// The bearing and pitch for the compass, the zoom for the bubbles: each observed only
    /// by what draws it, so a pinch or a twist never redraws the whole map.
    @State private var compass = CompassHeading()
    @State private var zoom = MapZoom()
    /// Today's bubbles as drawn: merged where they touch at the zoom the camera last settled at.
    @State private var shown: [TodayBubble] = []
    /// The open card and the camera moves it makes (MapFocus.swift).
    @State private var focus = MapFocus()
    @State private var path: [FeedCardItem] = []
    @State private var mapSize: CGSize = .zero
    /// What an Event page pushed on the map's own stack opens: back to the map, its card still up.
    @State private var backToMap: EventMapOpener?
    /// The map has drawn its first frame: a fly started before it, as the style loads, was lost (inside-cards 19).
    @State private var drawn = false
    /// The Event asked for, whose card opens as the camera flies in once its bubble is drawn: the shell's ask as the
    /// map opens, or an Event page's on the map's own stack.
    @State private var arriving: String?

    private var selected: TodayBubble? { shown.first { $0.id == focus.selectedID } }

    var body: some View {
        NavigationStack(path: $path) {
            ZStack(alignment: .top) {
                // Mapbox's map a moment after the screen comes on, on the map's own ground till then (tab-lag 02).
                MadeAfterOpen(ground: Hue.mapLand) { MapReader { proxy in mapLayer(proxy) } }
                if swipeDown { swipeStrip }
                chrome
                if let bubble = selected {
                    MapEventCard(events: bubble.events, page: $focus.page,
                                 directions: { event in model.today.spots[event.id].flatMap { Directions.url(to: $0) } },
                                 onOpen: { item in
                                     if item.id == cameFrom { onClose?() } else { open(item) }
                                 }, onClose: { select(nil) })
                        .id(bubble.id)
                        .padding(.horizontal, MapEventCard.sideInset)
                        .padding(.bottom, MapEventCard.bottomInset)
                        .frame(maxHeight: .infinity, alignment: .bottom)
                        .ignoresSafeArea(edges: .bottom)
                        .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
                        .zIndex(2)
                }
            }
            .onGeometryChange(for: CGSize.self) { $0.size } action: { mapSize = $0 }
            // Back from an Event page on the map's own stack that asked for it: the fly starts once the map shows
            // again, since one asked while the page covered it was lost.
            .onAppear { openEvent(in: shown) }
            .toolbar(.hidden, for: .navigationBar)
            .background { SwipeBack().frame(width: 0, height: 0) }
            .navigationDestination(for: FeedCardItem.self) {
                EventPage(item: $0, goingChat: false).environment(\.viewOnMap, backToMap)
            }
        }
        .onAppear {
            if backToMap == nil {
                backToMap = EventMapOpener(show: { ask in
                    arrive(ask)
                    path.removeAll()
                })
            }
            if let ask = request?.ask {
                arrive(ask)
                request?.ask = nil
            }
            // Today's games stay on the map though they left the Town feed (BP app game-card 38); one you hid or whose
            // host you muted stays off it, as on Town.
            model.games = Self.games(searchModel, townFeed)
            model.start(feed: townFeed, live: liveGames)
            Haptics.prepare()
        }
        .onDisappear { model.stop() }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active:     model.onForeground()
            case .background: model.onBackground()
            default:          break
            }
        }
        .onChange(of: townFeed.cards) { _, cards in model.show(cards) }
        // Search's calendar read can land after the map opens: its games come on then.
        .onChange(of: searchModel.calendar?.count) { model.show(townFeed.cards) }
    }

    /// A Town day's games from Search's Event calendar, but one you hid or whose host you muted, as on Town.
    static func games(_ searchModel: SearchModel, _ townFeed: TownFeed) -> (String) -> [FeedCardItem] {
        { [searchModel, townFeed] day in
            (Town.midnight(day).flatMap { searchModel.calendarDays?[$0] } ?? []).map(\.item)
                .filter { $0.game != nil && !townFeed.hides.isHidden($0) }
        }
    }

    // MARK: Map

    private func mapLayer(_ proxy: MapProxy) -> some View {
        Map(viewport: $viewport) {
            ForEvery(shown) { bubble in
                MapViewAnnotation(coordinate: bubble.coordinate) {
                    TodayEventBubble(bubble: bubble, zoom: zoom, selected: bubble.id == focus.selectedID) {
                        select(bubble)
                    }
                }
                .allowOverlap(true)
                // The tapped one sits on top.
                .priority(bubble.id == focus.selectedID ? 1 : 0)
            }
            // A tap on the map itself, past any bubble, closes the card.
            TapInteraction { _ in
                select(nil)
                return false
            }
        }
        .mapStyle(MapStyle(uri: BasemapPalette.style))
        // Rotate and tilt pivot around the two fingers; a pinch doesn't drift into a turn.
        .gestureOptions(GestureOptions(rotateEnabled: true,
                                       simultaneousRotateAndPinchZoomEnabled: true,
                                       pitchEnabled: true,
                                       panDecelerationFactor: 0.998))
        // Wordmark hidden, ⓘ attribution kept top left under close (the card covers the bottom),
        // scale bar and Mapbox's own compass off (`MapCompass` replaces it: our ink, and it
        // levels the tilt too).
        .ornamentOptions(OrnamentOptions(
            scaleBar: ScaleBarViewOptions(visibility: .hidden),
            compass: CompassViewOptions(visibility: .hidden),
            logo: Self.hiddenLogoOptions,
            attributionButton: AttributionButtonOptions(position: .topLeading,
                                                        margins: CGPoint(x: 26, y: 62))
        ))
        .frameRate(range: 80...120, preferred: 120)
        .onStyleLoaded { _ in
            BasemapPalette.recolor(proxy.map)
            clampPitch(proxy.map)
            relayout(proxy.map)
        }
        // A second recolour: `onStyleLoaded` alone sometimes lost the race and left the map
        // Mapbox's grey; `recolor` is idempotent.
        .onMapLoaded { _ in
            BasemapPalette.recolor(proxy.map)
            drawn = true
            openEvent(in: shown)
        }
        .onCameraChanged {
            compass.update(cameraState: $0.cameraState)
            zoom.update(Double($0.cameraState.zoom))
        }
        // Merges and splits wait for the camera to settle, then glide.
        .onMapIdle { _ in relayout(proxy.map) }
        .onChange(of: model.today.events) { _, _ in relayout(proxy.map) }
        .onChange(of: model.today.spots.count) { _, _ in relayout(proxy.map) }
        .onChange(of: model.clockTick) { _, _ in relayout(proxy.map) }
        .ignoresSafeArea()
    }

    /// Today's bubbles at this camera: ended events off, touching bubbles merged. A card whose
    /// bubble is gone closes; one merged into another stays open on the merged bubble.
    private func relayout(_ map: MapboxMap?) {
        let now = TodayBubbleClock.now()
        let bubbles = model.today.bubbles(now: now)
        let merged = map.map { map in
            // Closer than a bead and a half: their time tags would run into each other.
            TodayPlaces.merge(bubbles, at: bubbles.map { map.point(for: $0.coordinate) },
                              within: zoom.bead * 1.5, now: now, first: model.today.asked?.id)
        } ?? bubbles
        // The Event on the open card, which it keeps however the bubbles merge or split.
        let onCard = selected.map { $0.events[min(max(focus.page, 0), $0.events.count - 1)].id }
        withAnimation(reduceMotion ? nil : .spring(response: 0.4, dampingFraction: 0.8)) { shown = merged }
        openEvent(in: merged)
        #if DEBUG
        debugOpenBubble()
        #endif
        guard let onCard else { return }
        if let into = merged.first(where: { $0.events.contains { $0.id == onCard } }) {
            focus.follow(into, on: onCard)
        } else if selected == nil {
            select(nil)
        }
    }

    // MARK: Chrome

    private var chrome: some View {
        VStack(spacing: 8) {
            HStack(spacing: 10) {
                if let onClose {
                    Button {
                        Haptics.light()
                        onClose()
                    } label: { chromeCircle("xmark") }
                    .buttonStyle(.press(.squish))
                    .accessibilityLabel("Close the map")
                }
                Spacer(minLength: 8)
                pill
                Spacer(minLength: 8)
                Button { flyHome() } label: { chromeCircle("location") }
                    .buttonStyle(.press(.squish))
                    .accessibilityLabel("Recenter map")
            }
            HStack {
                Spacer()
                MapCompass(heading: compass, reduceMotion: reduceMotion, onReset: resetNorth)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .overlay(alignment: .top) { if swipeDown { handle } }
    }

    /// The clock's band and the close row, kept from Mapbox: a drag there never reaches the map's pan, so the zoom
    /// transition's own swipe down takes it and shrinks the map back into Search's. The map keeps every other drag.
    private var swipeStrip: some View {
        Color.clear
            .contentShape(Rectangle())
            .frame(height: 8 + 44)
            .frame(maxWidth: .infinity)
            .ignoresSafeArea(edges: .top)
            .accessibilityHidden(true)
    }

    /// Apple's sheet handle, 36 x 5 pt, under the clock and 13 pt above the close row.
    private var handle: some View {
        Capsule()
            .fill(Hue.mapHandle)
            .frame(width: 36, height: 5)
            // From the chrome's padded top, the clock's band's lower edge: 8 pt over the row, so 13 pt over its circles.
            .offset(y: -5)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    /// The one pill: a read failed with nothing to show (tap to try again, as the Town bar's
    /// pill words it), or every one of today's events is over ("Nothing today" on a day with none),
    /// which hides while a card is up: it may be another day's (inside-cards 19).
    @ViewBuilder
    private var pill: some View {
        let _ = model.clockTick
        if townFeed.entries == nil && townFeed.failed || model.spotsFailed {
            Button {
                Haptics.light()
                model.readAgain()
            } label: {
                pillText(FeedStateCopy.offline)
                    .frame(height: 44)
                    .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityHint(FeedStateCopy.retryAction)
        } else if townFeed.entries != nil, focus.selectedID == nil, model.today.dayIsOver(now: TodayBubbleClock.now()) {
            pillText(model.today.events.isEmpty ? "Nothing today" : "Nothing else today")
        }
    }

    private func pillText(_ words: String) -> some View {
        Text(words)
            .font(.sansSemibold(15))
            .foregroundStyle(Hue.ink.onLightCanvas)
            .padding(.horizontal, 18)
            .frame(height: 40)
            .glassEffect(.regular, in: Capsule())
            .transition(.opacity)
    }

    /// A 44 pt glass circle with an ink glyph, the map's chrome.
    private func chromeCircle(_ icon: String) -> some View {
        Image(systemName: icon)
            .font(.sansMedium(16))
            .foregroundStyle(Hue.ink)
            .frame(width: 44, height: 44)
            .glassEffect(.regular, in: Circle())
            // The glass isn't hit-tested: without this only the glyph took a tap.
            .contentShape(Circle())
    }

    // MARK: Actions

    /// Open a bubble's card and lift the bubble into the map above it; nil closes the card and
    /// lets the map settle level again (no move when no card is up).
    private func select(_ bubble: TodayBubble?) {
        if bubble != nil { Haptics.light() }
        let move: MapFocus.Move? = withAnimation(cardSpring) {
            guard let bubble else { return focus.close(from: camera) }
            return focus.open(bubble, from: camera, mapWidth: mapSize.width)
        }
        if let move { fly(move) }
    }

    private func open(_ item: FeedCardItem) {
        Haptics.light()
        path.append(item)
    }

    /// Back to the opening view over the Town, card closed.
    private func flyHome() {
        Haptics.light()
        fly(withAnimation(cardSpring) { focus.home() })
    }

    /// An Event asked for: on the map whatever its day, its card opening as the camera flies in to it once the map is
    /// on screen (`openEvent`).
    private func arrive(_ ask: EventMapOpener.Ask) {
        model.ask(ask.event, at: ask.spot)
        arriving = ask.event.id
    }

    /// The Event asked for: once its bubble is drawn, its card opens on it as the camera flies in, once.
    private func openEvent(in bubbles: [TodayBubble]) {
        guard drawn, let eventID = arriving,
              let bubble = bubbles.first(where: { $0.events.contains { $0.id == eventID } }) else { return }
        arriving = nil
        fly(withAnimation(cardSpring) { focus.arrive(bubble, on: eventID, mapWidth: mapSize.width) })
    }

    /// The compass's tap: face north and level, in place.
    private func resetNorth() {
        Haptics.light()
        fly(focus.level(from: camera))
    }

    /// The one camera move: animated as the move says, or a jump when Reduce Motion is on.
    private func fly(_ move: MapFocus.Move) {
        if reduceMotion {
            viewport = move.viewport
        } else {
            withViewportAnimation(move.animation) { viewport = move.viewport }
        }
    }

    /// Where the camera is now, as the map last reported it.
    private var camera: MapFocus.Camera { MapFocus.Camera(center: compass.center, zoom: compass.zoom) }

    /// The card's rise and fall.
    private var cardSpring: Animation? { reduceMotion ? nil : .spring(response: 0.42, dampingFraction: 0.86) }

    /// Tilt stops at 70°: past it the horizon smears. `setCameraBounds` throws, so the failure
    /// is logged rather than swallowed.
    private func clampPitch(_ map: MapboxMap?) {
        guard let map else { return }
        do {
            try map.setCameraBounds(with: CameraBoundsOptions(maxPitch: 70, minPitch: 0))
        } catch {
            print("[SJMapView] setCameraBounds(pitch 0–70) failed: \(error)")
        }
    }

    /// The wordmark hidden (Jesse's 2026-08-14 call). `visibility` isn't in the public
    /// initializer, so it's set on a copy.
    private static var hiddenLogoOptions: LogoViewOptions {
        var options = LogoViewOptions()
        options.visibility = .hidden
        return options
    }

    // MARK: DEBUG camera and card

    /// `-map-center <lat>,<lon>` and `-map-zoom <z>` start the camera elsewhere,
    /// `-map-bearing <deg>` and `-map-pitch <deg>` turned or tilted, for screenshots.
    private static func debugCenter() -> CLLocationCoordinate2D? {
        #if DEBUG
        let parts = (LaunchFlags.value(.mapCenter) ?? "").split(separator: ",").compactMap { Double($0) }
        if parts.count == 2 { return CLLocationCoordinate2D(latitude: parts[0], longitude: parts[1]) }
        #endif
        return nil
    }

    private static func debugZoom() -> Double? { debugDouble(.mapZoom) }

    private static func debugDouble(_ flag: LaunchFlags.Flag) -> Double? {
        #if DEBUG
        return LaunchFlags.value(flag).flatMap(Double.init)
        #else
        return nil
        #endif
    }

    #if DEBUG
    /// `-map-open-bubble <n>` opens the card of the nth bubble (0 the soonest) once there is
    /// one, for screenshots of the card.
    private func debugOpenBubble() {
        guard focus.selectedID == nil, !Self.debugOpened,
              let n = LaunchFlags.value(.mapOpenBubble).flatMap(Int.init), shown.indices.contains(n) else { return }
        Self.debugOpened = true
        select(shown[n])
    }
    private static var debugOpened = false
    #endif
}
