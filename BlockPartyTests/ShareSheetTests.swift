//
//  ShareSheetTests.swift
//  BlockPartyTests — the share sheet's card colours, what each share's card shows, and what Copy link copies
//  (BP app share-sheet 01).
//

import SwiftUI
import XCTest
@testable import BlockParty

@MainActor
final class ShareSheetTests: XCTestCase {

    // MARK: The card's colours

    /// The first look is the picture's hue at Hypelist's measured quiet: about 30% saturation and 31% brightness
    /// in the middle, greyer and lighter at the top, darker at the foot (SPEC.md, "Why it looks clean").
    func testColourLookIsThePicturesHueMutedToHypelists() {
        let orange: UInt32 = 0xE08A3C
        let look = ShareLook.colour(orange)
        let (hue, _, _) = ShareLook.hsv(of: orange)
        let (midHue, midS, midV) = ShareLook.hsv(of: look.mid)
        let (_, topS, topV) = ShareLook.hsv(of: look.top)
        let (_, _, footV) = ShareLook.hsv(of: look.foot)

        XCTAssertEqual(midHue, hue, accuracy: 0.02, "the picture's own hue")
        XCTAssertEqual(midS, 0.30, accuracy: 0.02)
        XCTAssertEqual(midV, 0.31, accuracy: 0.02)
        XCTAssertLessThan(topS, midS, "greyer at the top")
        XCTAssertGreaterThan(topV, midV, "lighter at the top")
        XCTAssertLessThan(footV, midV, "darker at the foot")
        XCTAssertTrue(look.dark, "white words on it")
    }

    /// The second look is a pale tint of the same hue, never the full BP yellow (Jesse: "not the harsh yellow").
    func testPaleLookIsALightTintOfTheSameHue() {
        let look = ShareLook.pale(0xE08A3C)
        for colour in [look.top, look.mid, look.foot] {
            let (_, s, v) = ShareLook.hsv(of: colour)
            XCTAssertLessThanOrEqual(s, 0.11 + 0.01)
            XCTAssertGreaterThanOrEqual(v, 0.92 - 0.01)
            XCTAssertNotEqual(colour, Hue.brandYellowHex)
        }
        XCTAssertFalse(look.dark, "ink words on it")
    }

    /// No picture, or a picture with no colourful hue (a called-off Event's grey): soft charcoal and a pale grey.
    func testNoColourTakesCharcoalAndPaleGrey() {
        XCTAssertEqual(ShareLook.colour(nil), .charcoal)
        XCTAssertEqual(ShareLook.colour(EventLook.grey), .charcoal)
        XCTAssertEqual(ShareLook.pale(nil), .paleGrey)
        XCTAssertEqual(ShareLook.pale(EventLook.grey), .paleGrey)
    }

    func testHSVRoundTrips() {
        for rgb: UInt32 in [0xE08A3C, 0x3C262D, 0x2E7D32, 0x1565C0] {
            let (h, s, v) = ShareLook.hsv(of: rgb)
            let back = ShareLook.hsv(h, s, v)
            for shift: UInt32 in [16, 8, 0] {
                XCTAssertEqual(Double(back >> shift & 0xFF), Double(rgb >> shift & 0xFF), accuracy: 1)
            }
        }
    }

    // MARK: What each share's card shows

    private static let photo = URL(string: "https://example.com/market.jpg")!

    private func item(imageUrl: String?) -> FeedCardItem {
        FeedCardItem(UpcomingEvent(id: "share-1", title: "Holiday Market", eventDate: "2033-12-06", startTime: "4:00 PM",
                                   location: "Minnesota St", goingCount: 3, createdAt: "2033-11-01T12:00:00Z",
                                   imageUrl: imageUrl, rsvpd: false))
    }

    func testAnEventsCardIsItsTitleDayAndPhoto() {
        let card = item(imageUrl: Self.photo.absoluteString)
        let payload = SharePayload.event(card)

        XCTAssertEqual(payload.story.title, "Holiday Market")
        XCTAssertEqual(payload.story.photo, Self.photo)
        XCTAssertTrue(payload.story.line.hasPrefix("Tue, Dec 6"), "the day written out, not the feed's capitals: \(payload.story.line)")
        XCTAssertTrue(payload.story.line.hasSuffix("4 PM"), payload.story.line)
        XCTAssertEqual(payload.card?.id, "share-1", "an Event goes to a chat")
        XCTAssertTrue(payload.isEvent)
    }

    func testAnEventWithNoPhotoHasTheYellowFace() {
        XCTAssertNil(SharePayload.event(item(imageUrl: nil)).story.photo)
    }

    /// A flyer that says its own name is the card itself (BP app framed-card 05); a lineup's flyer names other
    /// Events too, so its card keeps our title, and a photo is never bare.
    func testOnlyAFlyerThatSaysItsNameIsBare() {
        var flyer = item(imageUrl: Self.photo.absoluteString)
        flyer.whole = true
        XCTAssertTrue(SharePayload.event(flyer).story.bare)

        flyer.lineup = true
        XCTAssertFalse(SharePayload.event(flyer).story.bare, "a lineup's flyer keeps our title")
        XCTAssertFalse(SharePayload.event(item(imageUrl: Self.photo.absoluteString)).story.bare, "a photo")
    }

    // MARK: The card's shape (BP app framed-card 05, references/share-card-shape/SPEC.md)

    /// The face keeps the picture's own shape between 9:16 and 2:1, always about 150 x 188's area.
    func testTheFaceKeepsThePicturesShapeAtOneArea() {
        XCTAssertEqual(ShareShape.face(aspect: 1), CGSize(width: 168, height: 168))
        XCTAssertEqual(ShareShape.face(aspect: 960.0 / 540), CGSize(width: 224, height: 126))
        XCTAssertEqual(ShareShape.face(aspect: 9.0 / 16), CGSize(width: 126, height: 224))
        for aspect: CGFloat in [0.5, 1, 1.5, 2] {
            let face = ShareShape.face(aspect: aspect)
            XCTAssertEqual(face.width * face.height, 150 * 188, accuracy: 150 * 188 * 0.02, "\(aspect)")
        }
    }

    /// Past 9:16 or 2:1 the picture's ends are cut, never shrunk into bars.
    func testPastTheLimitsTheEndsAreCut() {
        XCTAssertEqual(ShareShape.face(aspect: 3), ShareShape.face(aspect: 2))
        XCTAssertEqual(ShareShape.face(aspect: 0.3), ShareShape.face(aspect: 9.0 / 16))
    }

    /// No picture yet, or none at all: today's 150 x 188 face on today's 216 x 385 card.
    func testNoPictureKeepsTodaysCard() {
        XCTAssertEqual(ShareShape.face(aspect: nil), CGSize(width: 150, height: 188))
        XCTAssertEqual(ShareShape.card(aspect: nil, bare: false), CGSize(width: 216, height: 385))
        XCTAssertEqual(ShareShape.card(aspect: nil, bare: true), CGSize(width: 216, height: 385))
    }

    /// 33 pt of the look around the face, the name 16 pt under it and 33 under the name.
    func testTheLookWrapsTheFace() {
        XCTAssertEqual(ShareShape.card(aspect: 1, bare: false), CGSize(width: 234, height: 33 + 168 + 16 + 17.25 + 33))
    }

    /// What's sent is the picture alone (Jesse, 2026-12-02: "a picture with no background"): the flyer card's size,
    /// with square edges, so no corner shows a background; with no picture, the yellow face alone.
    func testTheSentPictureHasNoBackground() throws {
        for (name, width, height, bare) in [("flyer", 1600, 900, true), ("photo", 1200, 1200, false), ("none", 150, 188, false)] {
            let picture = name == "none" ? nil : Self.solid(width: width, height: height)
            let story = ShareStory(title: "Market at the Meadow", line: "Tue, Dec 8 · 3 PM",
                                   photo: picture == nil ? nil : Self.photo, bare: bare)
            let renderer = ImageRenderer(content: ShareCard(story: story, look: nil, photo: picture))
            renderer.scale = 3
            let sent = try XCTUnwrap(renderer.cgImage)
            let size = ShareShape.card(aspect: CGFloat(width) / CGFloat(height), bare: true)
            XCTAssertEqual(sent.width, Int(size.width * 3), name)
            XCTAssertEqual(sent.height, Int(size.height * 3), name)
            XCTAssertEqual(Self.alpha(sent, x: 0, y: 0), 255, "\(name): the top left corner is picture, not background")
            XCTAssertEqual(Self.alpha(sent, x: sent.width - 1, y: 0), 255, name)
            if let data = UIImage(cgImage: sent).pngData() {
                try? data.write(to: FileManager.default.temporaryDirectory.appending(path: "share-sent-\(name).png"))
            }
        }
    }

    private static func solid(width: Int, height: Int) -> CGImage? {
        let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        context?.setFillColor(CGColor(red: 0.2, green: 0.5, blue: 0.3, alpha: 1))
        context?.fill(CGRect(x: 0, y: 0, width: width, height: height))
        return context?.makeImage()
    }

    private static func alpha(_ image: CGImage, x: Int, y: Int) -> UInt8 {
        var pixel = [UInt8](repeating: 0, count: 4)
        let context = CGContext(data: &pixel, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        context?.draw(image, in: CGRect(x: -x, y: y - image.height + 1, width: image.width, height: image.height))
        return pixel[3]
    }

    /// A bare flyer is as wide as its framed card would be, in the flyer's own shape; every card fits today's slot.
    func testABareFlyerIsTheCard() {
        XCTAssertEqual(ShareShape.card(aspect: 960.0 / 540, bare: true), CGSize(width: 290, height: 163))
        for aspect: CGFloat in [0.3, 9.0 / 16, 0.65, 1, 2, 3] {
            for bare in [false, true] {
                XCTAssertLessThanOrEqual(ShareShape.card(aspect: aspect, bare: bare).height, ShareMetric.cardHeight)
            }
        }
    }

    func testOnlyAnEventGoesToAChat() {
        XCTAssertNil(SharePayload.appInvite().card)
        XCTAssertNil(SharePayload.event(title: "Farmers Market", dateLabel: "Sat", time: nil, location: nil).card)
    }

    // MARK: Copy link

    /// A sample Event has no web page, so Copy link copies the share's words and the website (Jesse, round 2).
    func testCopyLinkCopiesTheWordsAndTheWebsite() {
        let payload = SharePayload.event(item(imageUrl: nil))
        XCTAssertEqual(payload.copied, payload.shareText + " blockpartymn.com")
    }

    // MARK: An Event's own link (share-sheet 03)

    private static let realID = "263e5bba-dc2e-4261-91e9-055f412e5edd"

    private func real(groupID: String? = nil) -> FeedCardItem {
        var card = FeedCardItem(UpcomingEvent(id: Self.realID.uppercased(), title: "Santa and Mrs. Claus Arrive",
                                              eventDate: "2033-12-02", startTime: "4 PM", location: "College Ave",
                                              goingCount: 0, createdAt: "2033-11-01T12:00:00Z", imageUrl: nil,
                                              rsvpd: false))
        card.groupID = groupID
        return card
    }

    /// An Event's share sends its own page and nothing else: Messages, Copy link, WhatsApp and More all get the link.
    func testAnEventsShareSendsItsOwnLinkAlone() throws {
        var payload = SharePayload.event(real())
        XCTAssertNil(payload.link, "present(_:) gives it, from the Town's Groups")
        payload.link = SharePayload.eventLink(real(), groups: nil)
        let link = try XCTUnwrap(payload.link)
        XCTAssertEqual(link.absoluteString, "https://blockpartymn.com/e/\(Self.realID)")
        XCTAssertTrue(payload.sendsLinkAlone)
        XCTAssertEqual(payload.copied, link.absoluteString)
        let whatsApp = try XCTUnwrap(ShareCenter.OtherApp.whatsApp.url(for: payload))
        XCTAssertEqual(URLComponents(url: whatsApp, resolvingAgainstBaseURL: false)?.queryItems?.first?.value, link.absoluteString)
        let messenger = try XCTUnwrap(ShareCenter.OtherApp.messenger.url(for: payload))
        XCTAssertEqual(URLComponents(url: messenger, resolvingAgainstBaseURL: false)?.queryItems?.first?.value, link.absoluteString)
    }

    /// A Group's Event has a link only when the Town's list says its Group is public and approved.
    func testAGroupsEventHasALinkOnlyWhenTheGroupIsPublic() {
        var open = TownGroup(id: "sewing", name: "Sewing", photos: [])
        var closed = TownGroup(id: "quilts", name: "Quilts", photos: [])
        closed.isPrivate = true
        XCTAssertNil(SharePayload.eventLink(real(groupID: "sewing"), groups: nil), "not known yet: no link")
        XCTAssertNotNil(SharePayload.eventLink(real(groupID: "SEWING"), groups: [open, closed]))
        XCTAssertNil(SharePayload.eventLink(real(groupID: "quilts"), groups: [open, closed]))
        open.status = .pending
        XCTAssertNil(SharePayload.eventLink(real(groupID: "sewing"), groups: [open]))
        XCTAssertNil(SharePayload.eventLink(real(groupID: "gone"), groups: [open, closed]))
    }

    /// The link reads back as its Event; nothing else does.
    func testAnEventsLinkNamesItAndNothingElse() {
        XCTAssertEqual(EventLink.eventID(from: URL(string: "https://www.blockpartymn.com/e/\(Self.realID.uppercased())")!), Self.realID)
        XCTAssertEqual(EventLink.eventID(from: URL(string: "blockparty://event/\(Self.realID)")!), Self.realID)
        for words in ["https://blockpartymn.com/g/\(Self.realID)", "http://blockpartymn.com/e/\(Self.realID)",
                      "https://evil.com/e/\(Self.realID)", "https://blockpartymn.com/e/share-1"] {
            XCTAssertNil(EventLink.eventID(from: URL(string: words)!), words)
        }
        XCTAssertNil(EventLink.link(for: "share-1"), "a sample has no page")
        XCTAssertNil(GroupLink.groupID(from: EventLink.link(for: Self.realID)!))
        XCTAssertNil(YourCode.userID(from: EventLink.link(for: Self.realID)!))
    }

    // MARK: A place (BP app place-pages 11)

    /// A place's share shows its name and what it is over its own photo, never its logo, and Copy link adds the website.
    func testAPlacesShareShowsItsNameKindAndPhotoNotItsLogo() {
        let logo = URL(string: "https://x.co/logo.png")!, photo = URL(string: "https://x.co/photo.webp")!
        var item = SearchItem(id: "p:1", kind: .restaurant, name: "Flour & Flower")
        item.sub = "Bakery"
        item.photos = [PlacePicture(url: logo, kind: .logo), PlacePicture(url: photo, kind: .photo)]
        let payload = SharePayload.place(item)

        XCTAssertEqual(payload.story, ShareStory(title: "Flour & Flower", line: "Bakery", photo: photo))
        XCTAssertTrue(payload.copied.hasPrefix("Flour & Flower"))
        XCTAssertTrue(payload.copied.hasSuffix("blockpartymn.com"))
        XCTAssertFalse(payload.isEvent, "not an Event's share")
    }

    /// Report a wrong detail mails us, naming the place even with an "&" in it.
    func testReportAWrongDetailMailsUsThePlace() throws {
        let parts = try XCTUnwrap(URLComponents(url: PhotoReport.wrongDetail(place: "Flour & Flower"),
                                                resolvingAgainstBaseURL: false))
        XCTAssertEqual(parts.scheme, "mailto")
        XCTAssertEqual(parts.path, "contact@blockpartyapp.com")
        XCTAssertEqual(parts.queryItems?.first { $0.name == "subject" }?.value, "Wrong detail on Flour & Flower")
        XCTAssertEqual(parts.queryItems?.count, 2)
    }
}
