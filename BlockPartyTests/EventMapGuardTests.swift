//
//  EventMapGuardTests.swift
//  Block Party — holds two of Jesse's fixes on the Event page (2026-12-27, BP app inside-cards 48: "make sure that both
//  of these are permanent fixes"): the weather shows on the small map alone, and the picture there is the map's square
//  card, never a circle.
//
//  If one fails, draw it with `MapGlassChip` or `MapPhotoCard`; don't add a file to the list.
//

import CoreLocation
import SwiftUI
import XCTest
@testable import BlockParty

@MainActor
final class EventMapGuardTests: XCTestCase {

    /// The one file that turns a temperature or its symbol into something to look at: the glass chip's. The Event page
    /// can only hand its weather to the small map.
    func testOnlyTheMapsChipDrawsTheWeather() throws {
        let sources = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("BlockParty")
        let walker = try XCTUnwrap(FileManager.default.enumerator(at: sources, includingPropertiesForKeys: nil))
        var drawn: Set<String> = [], chips: Set<String> = []
        for case let url as URL in walker where url.pathExtension == "swift" {
            let code = try String(contentsOf: url, encoding: .utf8).components(separatedBy: .newlines)
                .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }.joined(separator: "\n")
            if code.range(of: #"eather[?!]?\.(temperature|symbol)\b"#, options: .regularExpression) != nil {
                drawn.insert(url.lastPathComponent)
            }
            if code.contains("MapGlassChip(") { chips.insert(url.lastPathComponent) }
        }
        XCTAssertEqual(drawn, ["SearchNowMap.swift"], "the weather is drawn outside the map's glass chip")
        XCTAssertEqual(chips, ["SearchNowMap.swift", "EventLook.swift"], "the chip sits on a small map and nowhere else")
    }

    /// The small map as the page draws it: 17 pt out from its middle both ways is the square card's white corner, where
    /// the old round photo let the map show.
    func testTheSmallMapsPictureIsSquare() throws {
        let logo = try XCTUnwrap(URL(string: "https://example.com/logo.png"))
        var item = FeedCardItem(id: "e48", title: "Breakfast", dateChip: "", metaLine: "", image: .eventPhoto(logo),
                                recurrence: nil, goingCount: 0, goingAvatars: [], likeCount: 0, isLiked: false, isJoined: false)
        item.spot = .at(CLLocationCoordinate2D(latitude: 45.56, longitude: -94.32))
        let renderer = ImageRenderer(content: EventSmallMap(item: item, shot: nil) {}.frame(width: 370, height: EventLook.smallMap))
        let map = try XCTUnwrap(renderer.cgImage)
        XCTAssertEqual(map.width, 370)
        let middle = CGPoint(x: 185, y: EventLook.smallMap / 2)
        for (dx, dy) in [(-17.0, -17.0), (17, -17), (-17, 17), (17, 17)] {
            XCTAssertEqual(try pixel(map, middle.x + dx, middle.y + dy), [255, 255, 255], "\(dx), \(dy) out")
        }
        XCTAssertNotEqual(try pixel(map, middle.x - 40, middle.y), [255, 255, 255], "the map's ground beside it")
    }

    private func pixel(_ image: CGImage, _ x: CGFloat, _ y: CGFloat) throws -> [UInt8] {
        var bytes = [UInt8](repeating: 0, count: 4)
        let space = try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB))
        try bytes.withUnsafeMutableBytes { raw in
            let context = try XCTUnwrap(CGContext(data: raw.baseAddress, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                                                  space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            context.draw(image, in: CGRect(x: -x, y: y - CGFloat(image.height) + 1, width: CGFloat(image.width),
                                           height: CGFloat(image.height)))
        }
        return Array(bytes.prefix(3))
    }
}
