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

    /// An Event with no photo shows its host's logo, else its host's first letter (BP app framed-card 07).
    func testAnEventWithNoPhotoShowsItsHostsLogo() {
        var card = item(imageUrl: nil)
        card.hostName = "SJU Athletic Activities"
        XCTAssertNil(SharePayload.event(card).story.photo)
        XCTAssertEqual(SharePayload.event(card).story.mark, .letter("SJU Athletic Activities"))
        card.hostPicture = PlacePicture(url: Self.logo, kind: .logo, hue: 347)
        guard case .logo(let logo, let name) = SharePayload.event(card).story.mark else {
            return XCTFail("the host's logo: \(SharePayload.event(card).story.mark)")
        }
        XCTAssertEqual(logo.url, Self.logo)
        XCTAssertEqual(name, "SJU Athletic Activities")
    }

    // MARK: No photo: the logo or profile picture, never the yellow (BP app framed-card 07)

    private static let logo = URL(string: "https://example.com/logo.webp")!

    /// A logo on its colour, a photo round, nothing: the first letter.
    func testAMarkIsTheLogoElseThePictureElseTheLetter() {
        guard case .logo(let logo, _) = ShareMark.of(PlacePicture(url: Self.logo, kind: .logo, hue: 347), name: "SJU") else {
            return XCTFail("a logo")
        }
        XCTAssertTrue(logo.chroma)
        XCTAssertEqual(ShareMark.of(PlacePicture(url: Self.photo, kind: .photo), name: "Dale"), .face(Self.photo, name: "Dale"))
        XCTAssertEqual(ShareMark.of(nil, name: "Sunday Walkers"), .letter("Sunday Walkers"))
        XCTAssertEqual(ShareMark.of(face: nil, name: "Dale"), .letter("Dale"))
        XCTAssertEqual(SharePayload.appInvite().story.mark, .wordmark)
    }

    /// The card takes a colourful logo's own hue, as a photo's card takes the photo's; a grey logo or a person, charcoal.
    func testTheLookTakesAColourfulLogosHue() throws {
        let colour = try XCTUnwrap(ShareMark.of(PlacePicture(url: Self.logo, kind: .logo, hue: 347), name: "SJU").colour)
        XCTAssertEqual(ShareLook.hsv(of: colour).0 * 360, 347, accuracy: 1)
        XCTAssertNil(ShareMark.of(PlacePicture(url: Self.logo, kind: .logo), name: "Grey").colour)
        XCTAssertNil(ShareMark.face(Self.photo, name: "Dale").colour)
        XCTAssertEqual(ShareLook.colour(nil), .charcoal)
    }

    /// No card with no photo is yellow: not the held card, not the picture that's sent, whatever its mark (Jesse,
    /// 2026-12-16: "Never show the yellow back ground").
    func testACardWithNoPhotoIsNeverYellow() throws {
        let red = try XCTUnwrap(Self.solid(width: 300, height: 120, red: 0.75))
        let marks: [(ShareMark, CGImage?)] = [
            (.of(PlacePicture(url: Self.logo, kind: .logo, hue: 347), name: "SJU"), red),
            (.face(Self.photo, name: "Dale"), Self.solid(width: 200, height: 200)),
            (.letter("Sunday Walkers"), nil), (.wordmark, nil),
        ]
        for (mark, picture) in marks {
            for look in [ShareLook?.none, .colour(mark.colour), .pale(mark.colour)] {
                let story = ShareStory(title: "Johnnies football season ends", line: "News · SJU", mark: mark)
                let renderer = ImageRenderer(content: ShareCard(story: story, look: look, photo: nil, markPicture: picture))
                renderer.scale = 1
                let card = try XCTUnwrap(renderer.cgImage)
                XCTAssertEqual(Self.yellowShare(card), 0, accuracy: 0.002, "\(mark), \(String(describing: look))")
            }
        }
    }

    /// The share of a picture's pixels within a few levels of BP yellow #FCE804.
    private static func yellowShare(_ image: CGImage) -> Double {
        let w = image.width, h = image.height
        var bytes = [UInt8](repeating: 0, count: w * h * 4)
        let context = CGContext(data: &bytes, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        context?.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        var yellow = 0
        for i in stride(from: 0, to: bytes.count, by: 4)
        where abs(Int(bytes[i]) - 0xFC) < 24 && abs(Int(bytes[i + 1]) - 0xE8) < 24 && Int(bytes[i + 2]) < 60 {
            yellow += 1
        }
        return Double(yellow) / Double(w * h)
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
    /// with square edges, so no corner shows a background; with no picture, the mark's face alone.
    func testTheSentPictureHasNoBackground() throws {
        for (name, width, height, bare) in [("flyer", 1600, 900, true), ("photo", 1200, 1200, false), ("none", 150, 188, false)] {
            let picture = name == "none" ? nil : Self.solid(width: width, height: height)
            let story = ShareStory(title: "Market at the Meadow", line: "Tue, Dec 8 · 3 PM",
                                   photo: picture == nil ? nil : Self.photo, bare: bare, mark: .letter("Market"))
            let renderer = ImageRenderer(content: ShareCard(story: story, look: nil, photo: picture))
            renderer.scale = 3
            let sent = try XCTUnwrap(renderer.cgImage)
            let size = ShareShape.card(aspect: CGFloat(width) / CGFloat(height), bare: true)
            XCTAssertEqual(sent.width, Int(size.width * 3), name)
            XCTAssertEqual(sent.height, Int(size.height * 3), name)
            XCTAssertEqual(Self.alpha(sent, x: 0, y: 0), 255, "\(name): the top left corner is picture, not background")
            XCTAssertEqual(Self.alpha(sent, x: sent.width - 1, y: 0), 255, name)
        }
    }

    private static func solid(width: Int, height: Int, red: CGFloat = 0.2) -> CGImage? {
        let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        context?.setFillColor(CGColor(red: red, green: red == 0.2 ? 0.5 : 0.1, blue: 0.3, alpha: 1))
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

    /// A Friends Event (backlog 101) has no website link, and goes to a chat only from its poster: never from someone else.
    func testAFriendsEventHasNoLinkAndGoesOnlyFromItsPoster() throws {
        var card = real()
        XCTAssertNotNil(SharePayload.eventLink(card, groups: nil))
        XCTAssertNotNil(SharePayload.event(card).sends, "a Public one goes from anyone")
        card.friendsOnly = true
        XCTAssertNil(SharePayload.eventLink(card, groups: nil))
        XCTAssertNil(SharePayload.event(card).sends, "not the poster's (no one signed in here)")
        let row = try Supabase.decode(Data("""
            {"id": "e1", "title": "Birthday", "event_date": "2033-12-02", "going_count": 0,
             "created_at": "2033-11-01T12:00:00Z", "friends_only": true}
            """.utf8), as: UpcomingEvent.self)
        XCTAssertTrue(FeedCardItem(row).friendsOnly, "the card's friends_only reaches the share")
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

    /// A post's link (backlog 80) is the website's `/p/<id>` and reads back as its post; nothing else does.
    func testAPostsLinkNamesItAndNothingElse() {
        XCTAssertEqual(PostLink.link(for: Self.realID.uppercased())?.absoluteString, "https://blockpartymn.com/p/\(Self.realID)")
        XCTAssertEqual(PostLink.postID(from: URL(string: "https://www.blockpartymn.com/p/\(Self.realID)")!), Self.realID)
        XCTAssertNil(PostLink.postID(from: EventLink.link(for: Self.realID)!))
        XCTAssertNil(EventLink.eventID(from: PostLink.link(for: Self.realID)!))
        XCTAssertNil(PostLink.link(for: "sample-post-1"), "a sample has no link")
    }

    /// Its ••• names a friend's Friends-only post's poster by first name, else the town (backlog 80).
    func testAPostsMenuSaysWhyItIsThere() {
        var post = TownPost(id: "p1", poster: .init(id: "a", name: "Avery Test"), words: "Snow day", posted: .now,
                            leavesAt: .now)
        XCTAssertEqual(PostMenu.why(post), "Posted in \(Town.everyday)")
        post.friendsOnly = true
        XCTAssertEqual(PostMenu.why(post), "You're friends with Avery")
        XCTAssertTrue(PostMenu.mail(link: PostLink.link(for: Self.realID)).absoluteString.hasPrefix("mailto:"))
    }

    // MARK: A place (BP app place-pages 11)

    /// A place's share shows its name and what it is over its own photo, never its logo, and Copy link adds the website.
    func testAPlacesShareShowsItsNameKindAndPhotoNotItsLogo() {
        let logo = URL(string: "https://x.co/logo.png")!, photo = URL(string: "https://x.co/photo.webp")!
        var item = SearchItem(id: "p:1", kind: .restaurant, name: "Flour & Flower")
        item.sub = "Bakery"
        item.photos = [PlacePicture(url: logo, kind: .logo), PlacePicture(url: photo, kind: .photo)]
        let payload = SharePayload.place(item)

        XCTAssertEqual(payload.story, ShareStory(title: "Flour & Flower", line: "Bakery", photo: photo,
                                                 mark: .letter("Flour & Flower")))
        XCTAssertTrue(payload.copied.hasPrefix("Flour & Flower"))
        XCTAssertTrue(payload.copied.hasSuffix("blockpartymn.com"))
        XCTAssertFalse(payload.isEvent, "not an Event's share")
    }

    /// Report a wrong detail mails us, naming the place even with an "&" in it.
    func testReportAWrongDetailMailsUsThePlace() throws {
        let parts = try XCTUnwrap(URLComponents(url: PhotoReport.wrongDetail(place: "Flour & Flower"),
                                                resolvingAgainstBaseURL: false))
        XCTAssertEqual(parts.scheme, "mailto")
        XCTAssertEqual(parts.path, "blockparty.mn.app@gmail.com")
        XCTAssertEqual(parts.queryItems?.first { $0.name == "subject" }?.value, "Wrong detail on Flour & Flower")
        XCTAssertEqual(parts.queryItems?.count, 2)
    }

    // MARK: A photo that doesn't load (BP app break-it 10)

    private static let placePhoto = URL(string: "https://example.com/hall.jpg")!
    private static let placePhoto2 = URL(string: "https://example.com/hall-2.jpg")!

    /// An Event's card goes on to an exhibit's other pieces, then its place's photos, when its own doesn't load, as
    /// its page does; a place's cover isn't a photo of the Event, so there is none to go on to.
    func testAnEventsNextPhotosAreItsPlaces() {
        var card = item(imageUrl: Self.photo.absoluteString)
        XCTAssertEqual(SharePayload.event(card).story.nextPhotos, [], "no place photo")

        card.place = .placePhoto(Self.placePhoto, credit: nil)
        card.placeMore = [.placePhoto(Self.placePhoto2, credit: nil)]
        XCTAssertEqual(SharePayload.event(card).story.photo, Self.photo)
        XCTAssertEqual(SharePayload.event(card).story.nextPhotos, [Self.placePhoto, Self.placePhoto2])

        card.placeCover = true
        XCTAssertEqual(SharePayload.event(card).story.nextPhotos, [], "the place's cover")

        card.pieces = [.eventPhoto(Self.logo), .eventPhoto(Self.photo)]
        card.placeCover = false
        XCTAssertEqual(SharePayload.event(card).story.nextPhotos, [Self.logo, Self.placePhoto, Self.placePhoto2],
                       "an exhibit's other pieces first, each photo once")
    }

    /// A dead photo link: the card leaves the shimmer for the next photo that loads, under our title.
    func testACardWhosePhotoIsDeadGoesOnToItsNextPhoto() async throws {
        var flyer = item(imageUrl: Self.photo.absoluteString)
        flyer.whole = true
        flyer.place = .placePhoto(Self.placePhoto, credit: nil)
        flyer.placeMore = [.placePhoto(Self.placePhoto2, credit: nil)]
        let story = SharePayload.event(flyer).story
        XCTAssertTrue(story.bare)
        let picture = try XCTUnwrap(Self.solid(width: 4, height: 4))

        var asked: [URL] = []
        let found = await ShareCard.firstPicture(story) { url in
            asked.append(url)
            return url == Self.placePhoto2 ? picture : nil
        }

        XCTAssertEqual(asked, [Self.photo, Self.placePhoto, Self.placePhoto2], "each once, in the page's order")
        XCTAssertEqual(found.story.photo, Self.placePhoto2)
        XCTAssertNotNil(found.photo)
        XCTAssertFalse(found.story.bare, "our title is back: the flyer that said its name is gone")
    }

    /// No photo of its loads: the card is its no-photo face (its mark), never a shimmer without end, and that card
    /// has a picture to save and send.
    func testACardWhosePhotosAreAllDeadShowsItsMark() async {
        var card = item(imageUrl: Self.photo.absoluteString)
        card.hostName = "SJU Athletic Activities"
        card.place = .placePhoto(Self.placePhoto, credit: nil)
        let story = SharePayload.event(card).story

        let found = await ShareCard.firstPicture(story) { _ in nil }

        XCTAssertNil(found.photo)
        XCTAssertNil(found.story.photo, "no photo to wait for: `ShareCard` draws its mark, not a shimmer")
        XCTAssertEqual(found.story.nextPhotos, [])
        XCTAssertEqual(found.story.mark, .letter("SJU Athletic Activities"))
        let sent = ImageRenderer(content: ShareCard(story: found.story, look: nil, photo: nil))
        XCTAssertNotNil(sent.uiImage, "Save image has its card")
    }

    /// A photo that loads is the card as it always was.
    func testACardWhosePhotoLoadsKeepsIt() async throws {
        let story = SharePayload.event(item(imageUrl: Self.photo.absoluteString)).story
        let picture = try XCTUnwrap(Self.solid(width: 4, height: 4))
        let found = await ShareCard.firstPicture(story) { _ in picture }
        XCTAssertEqual(found.story, story)
        XCTAssertNotNil(found.photo)
    }

    // MARK: Save image (BP app break-it 09)

    /// "Saved" is only for a picture Photos took.
    func testSaveImageIsSavedOnceTheWriteWorks() async throws {
        let card = UIImage(cgImage: try XCTUnwrap(Self.solid(width: 4, height: 4)))
        var wrote: [UIImage] = []
        let saved = await PhotoSaver.save(card) { wrote.append($0); return true }
        XCTAssertTrue(saved)
        XCTAssertEqual(wrote, [card], "the card itself went to Photos, once")
    }

    /// Photos turned the write down (its access set to None): no "Saved".
    func testSaveImageIsNotSavedWhenPhotosTurnsItDown() async throws {
        let card = UIImage(cgImage: try XCTUnwrap(Self.solid(width: 4, height: 4)))
        let saved = await PhotoSaver.save(card) { _ in false }
        XCTAssertFalse(saved)
    }

    /// The card's photo is still on its way, so there is no picture yet: nothing is written and nothing says "Saved".
    func testSaveImageIsNotSavedWhileTheCardStillLoads() async {
        var wrote = 0
        let saved = await PhotoSaver.save(nil) { _ in wrote += 1; return true }
        XCTAssertFalse(saved)
        XCTAssertEqual(wrote, 0)
    }
}
