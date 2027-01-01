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

    /// The ground is the picture's hue at the lightness of Luma's measured grey, lighter at the foot (BP app
    /// references/share-card-simpler/SPEC.md).
    func testTheGroundIsThePicturesHueAtLumasLightness() {
        let orange: UInt32 = 0xE08A3C
        let look = ShareLook.colour(orange)
        let (hue, _, _) = ShareLook.hsv(of: orange)
        for (ground, grey) in [(look.top, ShareLook.grey.top), (look.foot, ShareLook.grey.foot)] {
            let (h, s, v) = ShareLook.hsv(of: ground)
            XCTAssertEqual(h, hue, accuracy: 0.02, "the picture's own hue")
            XCTAssertLessThan(s, 0.30, "quiet")
            XCTAssertEqual(v, ShareLook.hsv(of: grey).2, accuracy: 0.01)
        }
        XCTAssertGreaterThan(ShareLook.hsv(of: look.foot).2, ShareLook.hsv(of: look.top).2)
    }

    /// No picture, or a picture with no colourful hue (a called-off Event's grey): Luma's grey.
    func testNoColourTakesLumasGrey() {
        XCTAssertEqual(ShareLook.colour(nil), .grey)
        XCTAssertEqual(ShareLook.colour(EventLook.grey), .grey)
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

    private nonisolated static let photo = URL(string: "https://example.com/market.jpg")!

    private func item(imageUrl: String?) -> FeedCardItem {
        FeedCardItem(UpcomingEvent(id: "share-1", title: "Holiday Market", eventDate: "2033-12-06", startTime: "4:00 PM",
                                   location: "Minnesota St", goingCount: 3, createdAt: "2033-11-01T12:00:00Z",
                                   imageUrl: imageUrl, rsvpd: false))
    }

    /// The day and the place, as Luma's card says them, and no time (Jesse, 2026-12-26, BP app framed-card 09).
    func testAnEventsCardIsItsTitleDayPlaceAndPhoto() {
        let card = item(imageUrl: Self.photo.absoluteString)
        let payload = SharePayload.event(card)

        XCTAssertEqual(payload.story.title, "Holiday Market")
        XCTAssertEqual(payload.story.photo, Self.photo)
        XCTAssertEqual(payload.story.day, "Dec 6, 2033", "its year, more than half a year off")
        XCTAssertEqual(payload.story.line, "Minnesota St")
        XCTAssertEqual(payload.card?.id, "share-1", "an Event goes to a chat")
        XCTAssertTrue(payload.isEvent)
    }

    /// Its year only when it's more than half a year off, and never "Today".
    func testTheDayIsWrittenOut() throws {
        let card = item(imageUrl: nil)
        XCTAssertEqual(SharePayload.day(card, now: try XCTUnwrap(Town.midnight("2033-12-06"))), "Dec 6")
        XCTAssertEqual(SharePayload.day(card, now: try XCTUnwrap(Town.midnight("2033-01-06"))), "Dec 6, 2033")
    }

    /// The place's name alone; with none written, the host, but never a calendar's name.
    func testThePlaceIsItsNameElseItsHost() {
        func card(_ location: String?, host: String = "") -> FeedCardItem {
            var card = FeedCardItem(UpcomingEvent(id: "p", title: "Bingo", eventDate: "2033-12-06", startTime: "4 PM", location: location,
                                                  goingCount: 0, createdAt: "2033-11-01T12:00:00Z", imageUrl: nil, rsvpd: false))
            card.hostName = host
            return card
        }
        XCTAssertEqual(SharePayload.place(card("Sal's Bar & Grill, 109 W Minnesota St", host: "Lions")), "Sal's Bar & Grill")
        XCTAssertEqual(SharePayload.place(card(nil, host: "Bad Habit Brewing")), "Bad Habit Brewing")
        XCTAssertEqual(SharePayload.place(card(nil, host: "CSB SJU Campus Events")), "")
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

    /// The card takes a colourful logo's own hue, as a photo's card takes the photo's; a grey logo or a person, grey.
    func testTheLookTakesAColourfulLogosHue() throws {
        let colour = try XCTUnwrap(ShareMark.of(PlacePicture(url: Self.logo, kind: .logo, hue: 347), name: "SJU").colour)
        XCTAssertEqual(ShareLook.hsv(of: colour).0 * 360, 347, accuracy: 1)
        XCTAssertNil(ShareMark.of(PlacePicture(url: Self.logo, kind: .logo), name: "Grey").colour)
        XCTAssertNil(ShareMark.face(Self.photo, name: "Dale").colour)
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
            for sent in [false, true] {
                let story = ShareStory(title: "Johnnies football season ends", line: "News · SJU", mark: mark)
                let renderer = ImageRenderer(content: ShareCard(story: story, look: .colour(mark.colour), photo: nil,
                                                                  markPicture: picture, sent: sent))
                renderer.scale = 1
                let card = try XCTUnwrap(renderer.cgImage)
                XCTAssertEqual(Self.yellowShare(card), 0, accuracy: 0.002, "\(mark), sent \(sent)")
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

    /// A photo takes the card's shape from its own, as a flyer does, so none of it is cut (BP app event-photos 43); a card
    /// with no photo stays square, and a very tall picture leaves the words their room.
    func testThePhotoGivesTheCardItsShape() throws {
        func card(_ width: Int, _ height: Int, photo: Bool = true) throws -> CGSize {
            let story = SharePayload.event(item(imageUrl: photo ? Self.photo.absoluteString : nil)).story
            let picture = photo ? Self.solid(width: width, height: height) : nil
            let renderer = ImageRenderer(content: ShareCard(story: story, look: .grey, photo: picture))
            renderer.scale = 3
            let drawn = try XCTUnwrap(renderer.cgImage)
            return CGSize(width: drawn.width, height: drawn.height)
        }
        let square = try card(1000, 1000)
        XCTAssertEqual(try card(1000, 1000, photo: false), square, "no photo: its mark's square")
        XCTAssertEqual(try card(2000, 1000), CGSize(width: square.width, height: square.height - 366), "a wide one: shorter")
        XCTAssertEqual(try card(1000, 2000).height, square.height)
        XCTAssertEqual(try card(750, 1000), CGSize(width: square.width - 183, height: square.height), "a tall one: narrower")
        XCTAssertEqual(try card(1000, 2000).width, try card(900, 1600).width, "past 9:16 the words keep their room")
    }

    // MARK: The card's shape (BP app framed-card 09, references/share-card-simpler/SPEC.md)

    /// 244 square for a mark; a photo or flyer is whole, never wider or taller than that (event-photos 43).
    func testThePicturesShape() {
        XCTAssertEqual(ShareShape.picture(aspect: nil), CGSize(width: 244, height: 244))
        XCTAssertEqual(ShareShape.picture(aspect: 1), CGSize(width: 244, height: 244))
        XCTAssertEqual(ShareShape.picture(aspect: 2), CGSize(width: 244, height: 122))
        XCTAssertEqual(ShareShape.picture(aspect: 0.75), CGSize(width: 183, height: 244))
        for aspect: CGFloat in [0.3, 0.46, 2.5, 3.48] {
            let size = ShareShape.picture(aspect: aspect)
            XCTAssertEqual(size.width / size.height, aspect, accuracy: 0.01, "whole, however wide or tall")
            XCTAssertEqual(max(size.width, size.height), 244)
        }
        XCTAssertLessThanOrEqual(ShareMetric.pad + 244 + ShareMetric.words, ShareMetric.cardRoom, "it fits its room in the sheet")
    }

    /// What's sent has square corners, so none shows a background (Jesse, 2026-12-02), and is wide enough that Messages
    /// cuts nothing off it, our name at its foot least of all (share-sheet 04): 4 wide by 5 tall, a wide picture's shorter.
    func testTheSentPictureHasNoBackground() throws {
        for (name, width, height, sentWidth, sentHeight) in [("wide", 1600, 800, 790, 844), ("tall", 1254, 1568, 968, 1210),
                                                             ("photo", 1600, 900, 790, 890), ("none", 1, 1, 968, 1210)] {
            let picture = name == "none" ? nil : Self.solid(width: width, height: height)
            let story = ShareStory(title: "Market at the Meadow", day: "Dec 8", line: "Millstream Park",
                                   photo: picture == nil ? nil : Self.photo, mark: .letter("Market"))
            let renderer = ImageRenderer(content: ShareCard(story: story, look: .grey, photo: picture, sent: true))
            renderer.scale = 3
            let sent = try XCTUnwrap(renderer.cgImage)
            XCTAssertEqual(sent.width, sentWidth, name)
            XCTAssertEqual(sent.height, sentHeight, name)
            XCTAssertGreaterThanOrEqual(Double(sent.width) / Double(sent.height), 0.799, "\(name): whole in Messages")
            for (x, y) in [(0, 0), (sent.width - 1, 0), (0, sent.height - 1), (sent.width - 1, sent.height - 1)] {
                XCTAssertEqual(Self.alpha(sent, x: x, y: y), 255, "\(name): the corner at \(x), \(y) is the card, not background")
            }
        }
    }

    /// No picture's shape gives the picture that's sent a see-through last row or column: its sides are whole pixels, and a
    /// sum a hair over one draws one more, empty (seen 2026-12-27).
    func testNoShapeLeavesASeeThroughEdge() throws {
        for width in stride(from: 300, through: 3500, by: 50) {
            let picture = Self.solid(width: width, height: 1000)
            let story = ShareStory(title: "Market", day: "Dec 8", line: "Millstream Park", photo: Self.photo,
                                   mark: .letter("Market"))
            let renderer = ImageRenderer(content: ShareCard(story: story, look: .grey, photo: picture, sent: true))
            renderer.scale = 3
            let sent = try XCTUnwrap(renderer.cgImage)
            XCTAssertEqual(Self.alpha(sent, x: sent.width - 1, y: sent.height - 1), 255,
                           "a picture \(width) wide, 1000 tall, came out \(sent.width) x \(sent.height)")
        }
    }

    // MARK: A poll (BP app backlog 158)

    /// A shared poll carries its choices, on the card and in the words, from its card and from the pill's Send.
    func testASharedPollCarriesItsChoices() throws {
        let payload = SharePayload.post(words: "First post!", name: "Sam", photo: nil, face: nil, choices: ["Pizza", "Burger"])
        XCTAssertEqual(payload.story.title, "First post!")
        XCTAssertEqual(payload.story.choices, ["Pizza", "Burger"])
        XCTAssertEqual(payload.shareText, "Sam: First post!\n• Pizza\n• Burger")
        XCTAssertEqual(payload.copied, "Sam: First post!\n• Pizza\n• Burger\n" + FriendsInvite.link.host()!, "the website on its own line")
        XCTAssertEqual(SharePayload.post(words: "Hi", name: "Sam", photo: nil, face: nil).shareText, "Sam: Hi", "a plain post as before")

        var draft = NewPostDraft()
        draft.words = "First post!"
        draft.poll = PollDraft(choices: ["Pizza", " Burger ", ""], days: 3)
        let pill = HelloItem.Post(PostOutbox.Sent(id: "p1", draft: draft, photos: [], name: "Sam", picture: nil), up: true)
        let kept = try JSONDecoder().decode(HelloItem.Post.self, from: JSONEncoder().encode(pill))
        XCTAssertEqual(kept.share?.payload.story.choices, ["Pizza", "Burger"])
    }

    /// The poll's card at its shortest and its longest: it keeps to its room in the sheet, and the picture that's sent
    /// has no see-through edge and is wide enough for Messages.
    func testAPollsCardFitsItsRoomAndSendsWhole() throws {
        let long = String(repeating: "Saturday morning at the park ", count: 3).prefix(TownPoll.choiceLimit)
        let question = String(repeating: "Where should we hold the summer party? ", count: 7).prefix(TownPoll.questionLimit)
        for count in TownPoll.fewest...TownPoll.most {
            for (title, choice) in [("First post!", "Pizza"), (String(question), String(long))] {
                let story = ShareStory(title: title, line: "Sam", choices: Array(repeating: choice, count: count), mark: .letter("Sam"))
                for sent in [false, true] {
                    let renderer = ImageRenderer(content: ShareCard(story: story, look: .grey, photo: nil, sent: sent))
                    renderer.scale = 3
                    let card = try XCTUnwrap(renderer.cgImage)
                    let name = "\(count) of \(choice.count) letters, sent \(sent): \(card.width) x \(card.height)"
                    if sent {
                        XCTAssertGreaterThanOrEqual(Double(card.width) / Double(card.height), 0.799, name)
                        XCTAssertEqual(Self.alpha(card, x: card.width - 1, y: card.height - 1), 255, name)
                    } else {
                        XCTAssertEqual(card.width, 790, name)
                        XCTAssertLessThanOrEqual(CGFloat(card.height) / 3, ShareMetric.cardRoom, name)
                    }
                }
            }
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

    private nonisolated static let realID = "263e5bba-dc2e-4261-91e9-055f412e5edd"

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

    // MARK: A News's own link (share-sheet 04)

    private func news(id: String = ShareSheetTests.realID.uppercased()) -> TownNews {
        TownNews(id: id, place: "Bad Habit Brewing", words: "8% ABV.", post: URL(string: "https://www.instagram.com/p/1/")!,
                 leavesAt: .distantFuture, title: "Gingerbread Latte Seltzer", photo: Self.photo)
    }

    /// A News's share sends its own page alone everywhere, never its words with two links in them.
    func testANewsShareSendsItsOwnLinkAlone() throws {
        let payload = TownNewsCard.payload(news())
        let link = "https://blockpartymn.com/news/\(Self.realID)"
        XCTAssertTrue(payload.sendsLinkAlone)
        XCTAssertEqual(payload.copied, link)
        for app in [ShareCenter.OtherApp.whatsApp, .messenger] {
            let url = try XCTUnwrap(app.url(for: payload))
            XCTAssertEqual(URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first?.value, link)
        }
        XCTAssertFalse(TownNewsCard.payload(news(id: "n1")).sendsLinkAlone, "a sample has no page")
    }

    /// The link reads back as its News; nothing else does. Its page inside the app asks for no waitlist bar.
    func testANewsLinkNamesItAndNothingElse() {
        let link = NewsLink.link(for: Self.realID)!
        XCTAssertEqual(NewsLink.newsID(from: link), Self.realID)
        XCTAssertNil(NewsLink.newsID(from: EventLink.link(for: Self.realID)!))
        XCTAssertNil(EventLink.eventID(from: link))
        XCTAssertNil(YourCode.userID(from: link), "/news/ isn't a neighbour's /n/")
        XCTAssertEqual(NewsLink.inApp(for: Self.realID)?.absoluteString, link.absoluteString + "?app=1")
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

    /// A dead photo link: the card leaves the shimmer for the next photo that loads.
    func testACardWhosePhotoIsDeadGoesOnToItsNextPhoto() async throws {
        var flyer = item(imageUrl: Self.photo.absoluteString)
        flyer.whole = true
        flyer.place = .placePhoto(Self.placePhoto, credit: nil)
        flyer.placeMore = [.placePhoto(Self.placePhoto2, credit: nil)]
        let story = SharePayload.event(flyer).story
        XCTAssertEqual(story.photo, Self.photo)
        let picture = try XCTUnwrap(Self.solid(width: 4, height: 4))

        var asked: [URL] = []
        let found = await ShareCard.firstPicture(story) { url in
            asked.append(url)
            return url == Self.placePhoto2 ? picture : nil
        }

        XCTAssertEqual(asked, [Self.photo, Self.placePhoto, Self.placePhoto2], "each once, in the page's order")
        XCTAssertEqual(found.story.photo, Self.placePhoto2)
        XCTAssertNotNil(found.photo)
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
        let sent = ImageRenderer(content: ShareCard(story: found.story, look: .grey, photo: nil, sent: true))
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
