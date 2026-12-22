//
//  MapFitTests.swift
//  BlockPartyTests — where the full map opens from Search's map card (`MapFit`, BP app happening-now 14): every
//  bubble the card showed on screen, never closer than the opening zoom nor farther than the card's.
//

import CoreLocation
import XCTest
@testable import BlockParty

@MainActor
final class MapFitTests: XCTestCase {

    /// The BP Build simulator's screen, its clock's band and the map's top bar over it.
    private let screen = CGSize(width: 420, height: 912)
    private let top: CGFloat = 62 + MapFit.topBar
    private let house = CLLocationCoordinate2D(latitude: 45.5640, longitude: -94.3192)
    private let trobecs = CLLocationCoordinate2D(latitude: 45.5709, longitude: -94.2878)

    /// Downtown alone: today's opening camera already shows it whole, so the map opens exactly as now.
    func testDowntownOpensAsToday() {
        XCTAssertNil(MapFit.camera(showing: [house], in: screen, top: top, home: MapSpots.center))
        XCTAssertNil(MapFit.camera(showing: [], in: screen, top: top, home: MapSpots.center))
    }

    /// Downtown and Trobec's 2.5 km east: out far enough that both sit inside the padding and under the top bar.
    func testFarBubbleFitsOnScreen() throws {
        let fit = try XCTUnwrap(MapFit.camera(showing: [house, trobecs], in: screen, top: top, home: MapSpots.center))
        XCTAssertLessThan(fit.zoom, SJMapView.openZoom)
        XCTAssertGreaterThanOrEqual(fit.zoom, NowMapFrame.zoom)
        for spot in [house, trobecs] {
            let p = MapFit.point(spot, center: fit.center, zoom: fit.zoom, in: screen)
            XCTAssertGreaterThanOrEqual(p.x, MapFit.pad - 0.5)
            XCTAssertLessThanOrEqual(p.x, screen.width - MapFit.pad + 0.5)
            XCTAssertGreaterThanOrEqual(p.y, top + MapFit.pad - 0.5)
            XCTAssertLessThanOrEqual(p.y, screen.height - MapFit.pad + 0.5)
        }
    }

    /// The zoom clamp: one far spot alone opens on it at the opening zoom, never closer; spots wider apart than the
    /// card's own frame open at the card's zoom, never farther.
    func testZoomClamp() throws {
        let alone = try XCTUnwrap(MapFit.camera(showing: [trobecs], in: screen, top: top, home: MapSpots.center))
        XCTAssertEqual(alone.zoom, SJMapView.openZoom)
        XCTAssertEqual(alone.center.longitude, trobecs.longitude, accuracy: 1e-6)
        let west = CLLocationCoordinate2D(latitude: 45.5638, longitude: -94.38)
        let east = CLLocationCoordinate2D(latitude: 45.5638, longitude: -94.26)
        let wide = try XCTUnwrap(MapFit.camera(showing: [west, east], in: screen, top: top, home: MapSpots.center))
        XCTAssertEqual(wide.zoom, NowMapFrame.zoom)
    }
}
