//
//  EventPageModel.swift
//  Block Party — what an Event page reads, and when what it read lands (BP app codebase-health-5 14). The page
//  (`EventPage`) draws and scrolls; this starts its reads and holds the Schedule's until the page rests.
//

import CoreLocation
import SwiftUI
import UIKit

@MainActor @Observable
final class EventPageModel {
    /// What it reads from outside, so a test hands it fakes (`live` for the app).
    struct Reads {
        /// A long Event's parts for its Schedule (BP app happening-now 06); none when the read fails.
        var parts: @MainActor (_ event: String) async -> [EventPart]
        /// A neighbour's Event's places after the first (BP app town-feed 54).
        var morePlaces: @MainActor (_ event: String) async -> [String]
        /// A basketball game's player lines (game-card 35); nil when it has none or the read fails.
        var players: @MainActor (_ event: String) async -> [Game.Box]?
        /// The weather for the Event's hour and Apple's mark (inside-cards 38); nil when WeatherKit or the mark failed.
        var weather: @MainActor (EventPage.WeatherAsk) async -> EventWeather?
        /// The small map's still (inside-cards 19); nil when the style or the tiles couldn't load.
        var map: @MainActor (_ at: CLLocationCoordinate2D, _ size: CGSize, _ scale: CGFloat) async -> UIImage?

        /// The server's, WeatherKit's and Mapbox's, or what a DEBUG flag gives in their place, sample or live, on a page whose
        /// guards in `open` let the read happen (no parts or other places on a game's page).
        @MainActor static func live() -> Reads {
            let api = CommunityAPI(.app)
            return Reads(parts: { id in
                #if DEBUG
                if let late = LaunchFlags.value(.lateRows).flatMap(Double.init) { try? await Task.sleep(for: .seconds(late)) }
                if LaunchFlags.has(.townPartDay) { return EventSchedule.oneDaySamples(.now) }
                if LaunchFlags.has(.townPart) { return EventSchedule.samples(.now) }
                #endif
                return await api.parts(event: id)
            }, morePlaces: { id in
                #if DEBUG
                if let names = LaunchFlags.value(.eventMorePlaces) { return names.split(separator: "|").map(String.init) }
                #endif
                return await api.morePlaces(event: id)
            }, players: { await api.playerStats(event: $0) },
            weather: { ask in
                #if DEBUG
                if LaunchFlags.has(.eventWeather) { return .sample(dark: ask.photo) }
                #endif
                return await EventWeather.load(at: CLLocationCoordinate2D(latitude: ask.latitude, longitude: ask.longitude),
                                               hour: ask.hour, day: ask.day, dark: ask.photo)
            }, map: { await SmallMapShot.make(at: $0, size: $1, scale: $2) })
        }
    }

    private(set) var parts: [EventPart] = []
    private(set) var morePlaces: [String] = []
    /// As the page read them on opening; a live game's realtime row brings newer ones on its `game`.
    private(set) var players: [Game.Box]?
    private(set) var weather: EventWeather?
    /// WeatherKit or Apple's mark failed for this hour: the place gets its full width back.
    private(set) var weatherFailed = false
    /// Made the first time the small map opens: a page whose Map is never tapped makes none.
    private(set) var mapShot: UIImage?
    /// The still was asked for and came back, made or not: with none (offline, no style), the pin lands on the plain ground.
    private(set) var mapTried = false

    /// A finger or a fling is moving the page: the Schedule's parts wait (card-opens-luma 02). The page reads it only in
    /// closures, so it isn't observed.
    @ObservationIgnored private(set) var moving = false
    /// The Schedule's read has just landed, so its next change in height is held still (a picked day's isn't). The page
    /// clears it once it has.
    @ObservationIgnored var partsLanding = false
    /// The parts read while the page moved: they land once it rests.
    @ObservationIgnored private var waitingParts: [EventPart]?

    private let reads: Reads

    /// `reads`: a test's fakes; nil for the app's (`Reads.live`).
    init(reads: Reads? = nil) {
        self.reads = reads ?? .live()
    }

    /// The reads as the page opens, side by side: a long Event's parts (a game has none), a neighbour's own Event's other
    /// places (a found one or a game never has any), and a college basketball game's player lines (only when its file has
    /// plays and the card brought no lines).
    func open(_ item: FeedCardItem, game: Game?, animation: Animation?) async {
        async let parts: Void = openParts(item, game: game)
        async let places: Void = openPlaces(item, game: game)
        async let players: Void = openPlayers(item, game: game, animation: animation)
        _ = await (parts, places, players)
    }

    private func openParts(_ item: FeedCardItem, game: Game?) async {
        guard game == nil else { return }
        land(await reads.parts(item.id))
    }

    private func openPlaces(_ item: FeedCardItem, game: Game?) async {
        guard game == nil, !item.found else { return }
        morePlaces = await reads.morePlaces(item.id)
    }

    private func openPlayers(_ item: FeedCardItem, game: Game?, animation: Animation?) async {
        guard let game, game.isBasketball, !game.plays.isEmpty, game.players == nil else { return }
        let read = await reads.players(item.id)
        withAnimation(animation) { players = read }
    }

    /// The page started or stopped moving: parts read meanwhile land once it rests.
    func scroll(moving: Bool) {
        self.moving = moving
        if !moving, let waiting = waitingParts {
            waitingParts = nil
            land(waiting)
        }
    }

    /// The Schedule's parts are here: now, or once the page rests.
    private func land(_ read: [EventPart]) {
        if moving { waitingParts = read } else if read != parts { partsLanding = true; parts = read }
    }

    /// The weather for this ask, read again when the hour turns; none once its hour has gone (over while open).
    func readWeather(_ ask: EventPage.WeatherAsk?, animation: Animation?) async {
        weather = nil
        weatherFailed = false
        guard let ask else { return }
        let read = await reads.weather(ask)
        withAnimation(animation) {
            weather = read
            weatherFailed = read == nil
        }
    }

    /// The small map's still, until one is made (a width not laid out yet makes none and tries nothing).
    func map(at spot: CLLocationCoordinate2D, size: CGSize, scale: CGFloat) async {
        guard mapShot == nil else { return }
        mapShot = await reads.map(spot, size, scale)
        mapTried = size.width > 0
    }
}
