//
//  MapFit.swift
//  Block Party — where the full map opens from Search's map card (BP app happening-now 14): far enough out to show
//  every bubble the card showed, none under the top bar, never closer than the opening zoom and never farther than
//  the card's own. A day the opening camera already shows whole opens exactly as before.
//
//  Maths, not Mapbox's own fit: `Viewport.overview` takes a closest zoom but no farthest, and `camera(for:)` needs the
//  map drawn, so the map would open at 14.6 and then jump.
//

import CoreGraphics
import CoreLocation
import Foundation

nonisolated enum MapFit {
    /// At each edge: the open map's 46 pt bubble plus 16 pt (Picked in the ticket).
    static let pad: CGFloat = 62
    /// The map's top bar under the clock's band: 8 pt over its 44 pt circles (`SJMapView.chrome`).
    static let topBar: CGFloat = 8 + 44
    /// Half the open map's bubble: one this far in from every edge shows whole.
    private static let half: CGFloat = 23

    /// The camera that shows every spot in a map `size` big whose top `top` points (the clock's band and the top bar)
    /// sit under chrome. Nil when there's none, or when the opening camera over `home` already shows each one whole.
    static func camera(showing spots: [CLLocationCoordinate2D], in size: CGSize, top: CGFloat,
                       home: CLLocationCoordinate2D) -> (center: CLLocationCoordinate2D, zoom: Double)? {
        guard !spots.isEmpty, size.width > 0, size.height > 0 else { return nil }
        let open = SJMapView.openZoom
        let whole = spots.allSatisfy { spot in
            let p = point(spot, center: home, zoom: open, in: size)
            return p.x >= half && p.x <= size.width - half && p.y >= top + half && p.y <= size.height - half
        }
        if whole { return nil }

        let xs = spots.map { x($0.longitude) }, ys = spots.map { y($0.latitude) }
        let (minX, maxX, minY, maxY) = (xs.min()!, xs.max()!, ys.min()!, ys.max()!)
        let room = (width: Double(size.width - 2 * pad), height: Double(size.height - top - 2 * pad))
        // Spots on one line across or down fit at any zoom that way: the division gives infinity.
        let fit = log2(min(room.width / ((maxX - minX) * 512), room.height / ((maxY - minY) * 512)))
        let zoom = min(max(fit, NowMapFrame.zoom), open)
        // The spots' middle sits in the middle of the room under the top bar: half the top bar below the screen's.
        let world = 512 * pow(2, zoom)
        let cy = (minY + maxY) / 2 - Double(top) / 2 / world
        return (CLLocationCoordinate2D(latitude: latitude(cy), longitude: (minX + maxX) / 2 * 360 - 180), zoom)
    }

    /// Where a spot falls on a map `size` big with this camera, north up, in points.
    static func point(_ spot: CLLocationCoordinate2D, center: CLLocationCoordinate2D, zoom: Double,
                      in size: CGSize) -> CGPoint {
        let world = 512 * pow(2, zoom)
        return CGPoint(x: size.width / 2 + (x(spot.longitude) - x(center.longitude)) * world,
                       y: size.height / 2 + (y(spot.latitude) - y(center.latitude)) * world)
    }

    // Mapbox's Web Mercator on a world 1 wide, 512 pt tiles.
    private static func x(_ lng: Double) -> Double { (lng + 180) / 360 }
    private static func y(_ lat: Double) -> Double {
        let s = sin(lat * .pi / 180)
        return 0.5 - log((1 + s) / (1 - s)) / (4 * .pi)
    }
    private static func latitude(_ y: Double) -> Double { atan(sinh(.pi * (1 - 2 * y))) * 180 / .pi }
}
