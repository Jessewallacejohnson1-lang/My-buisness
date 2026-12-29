//
//  ShareCenter.swift
//  Block Party — the one entry point for every share in the app (BP app share-sheet 01).
//
//  Any share calls `ShareCenter.shared.present(...)`. It raises Apple's sheet in a window of its own, above the tab
//  bar and any sheet already up: the story card (`ShareCard`), the people to send it to in a chat, and the apps
//  (`ShareSheet`). Its References: Hypelist's share sheet (BP app `references/share-sheet/`), Luma's card
//  (`references/share-card-simpler/`).
//
//  To add a new share anywhere in the app, that's the whole integration:
//      ShareCenter.shared.present(SharePayload(story: ShareStory(title: "…", line: "…", photo: url, mark: …),
//                                              shareText: "…"))
//

import SwiftUI
import UIKit
import Combine
import LinkPresentation

/// What a share's card shows: its picture, or with none its mark; its title and line under it.
struct ShareStory: Equatable {
    var title: String
    /// An Event's day ("Dec 29"), ahead of the line and brighter; nil for anything else.
    var day: String? = nil
    var line: String
    var photo: URL?
    /// The photos to try, in order, when `photo` doesn't load: an Event's place's, as its page goes on to them
    /// (BP app break-it 10).
    var nextPhotos: [URL] = []
    /// The picture is a flyer: it keeps its shape, so none of its words are cut (Jesse, 2026-12-26, framed-card 09).
    var flyer = false
    /// A poll's choices: the card shows the poll in place of a picture (backlog 158). Empty for anything else.
    var choices: [String] = []
    /// What stands where the photo would be when there is none. No default, so no share forgets its own.
    var mark: ShareMark

    /// The same card once its photo didn't load: on its next photo, cut square, and with none left, its
    /// mark's picture, so no card shimmers without end (BP app break-it 10).
    var photoFailed: ShareStory {
        var story = self
        story.photo = nextPhotos.first
        story.nextPhotos = Array(nextPhotos.dropFirst())
        story.flyer = false
        return story
    }

    /// The same card with its mark's initials circle: its logo or picture didn't load.
    var lettered: ShareStory {
        var story = self
        story.mark = .letter(mark.name)
        return story
    }
}

/// What a share card shows where its photo would be when it has none, never the yellow (Jesse, 2026-12-16: "Never show
/// the yellow back ground always show the logo or profile picture instead", BP app framed-card 07).
enum ShareMark: Equatable {
    /// A place's logo on its own colour, as Search shows it.
    case logo(SearchLogo, name: String)
    /// A person's profile picture, round.
    case face(URL, name: String)
    /// No logo and no picture: the name's initials circle, as the Town card shows it.
    case letter(String)
    /// Invite friends, with no place or person: the BlockParty. name.
    case wordmark

    /// A place's or person's picture as the app holds it: a logo on its colour, a photo round; none, the initials circle.
    static func of(_ picture: PlacePicture?, name: String) -> ShareMark {
        guard let picture else { return .letter(name) }
        if let logo = FeedCardImageSource(picture).logo { return .logo(logo, name: name) }
        return .face(picture.url, name: name)
    }

    /// A person's photo, or none: their initials circle.
    static func of(face: URL?, name: String) -> ShareMark {
        face.map { .face($0, name: name) } ?? .letter(name)
    }

    /// The picture to load, if any.
    var url: URL? {
        switch self {
        case .logo(let logo, _): logo.url
        case .face(let url, _): url
        case .letter, .wordmark: nil
        }
    }

    var name: String {
        switch self {
        case .logo(_, let name), .face(_, let name), .letter(let name): name
        case .wordmark: "BlockParty"
        }
    }

    /// The ground's colour: a colourful logo's own hue, as a photo's is; anything else, grey (nil).
    var colour: UInt32? {
        guard case .logo(let logo, _) = self, logo.chroma else { return nil }
        return ShareLook.hsv(logo.hue / 360, 1, 1)
    }
}

/// One share: the card, the words that go with it, and for an Event, the Event a chat gets.
struct SharePayload: Identifiable {
    let id = UUID()
    var story: ShareStory
    let shareText: String
    /// An Event's share: it sends the Event's link alone (`sendsLinkAlone`).
    var isEvent = false
    /// A News's share: its link alone, as an Event's (share-sheet 04).
    var isNews = false
    /// The Event's id, so a share that went out counts in the weekly numbers (town-feed 26).
    var eventID: String?
    /// The Event itself: what a face in the people row sends (BP app five-tabs 05).
    var card: FeedCardItem?
    /// A neighbour's post: what a face in the people row sends (BP app backlog 73).
    var post: SentPost?

    struct SentPost {
        let id: String
        /// Only its poster's friends can open it: it goes one to one, to them alone, and only from its poster
        /// (Jesse at backlog 73's Check-in 1).
        let friendsOnly: Bool
        let mine: Bool
    }

    /// What the people row sends, if anything: an Event, or a post anyone it reaches can open. A Friends Event goes as a
    /// Friends post does (Jesse, backlog 101): only from its poster, one to one, to a friend.
    var sends: ChatDraft? {
        if let card {
            let me = AuthStore.shared.userId?.lowercased()
            guard !card.friendsOnly || (me != nil && card.host?.targetId.lowercased() == me) else { return nil }
            return .event(card.id)
        }
        guard let post, !post.friendsOnly || post.mine else { return nil }
        return .post(post.id)
    }

    init(story: ShareStory, shareText: String) {
        self.story = story
        self.shareText = shareText
    }

    /// Its own page on the website: a Group's, already in `shareText` (start-a-group 07), an Event's (share-sheet 03) or
    /// a News's (share-sheet 04).
    var link: URL?

    /// An Event or a News with its own page sends that link and nothing else: Messages, WhatsApp and Messenger draw it as
    /// one bubble with its photo and title, as Partiful's does (Jesse, share-sheet 03, 2026-12-01; News, 2026-12-28).
    var sendsLinkAlone: Bool { (isEvent || isNews) && link != nil }

    /// What Copy link copies: an Event's or a News's link; a Group's words with its link; else the words and the website.
    var copied: String {
        if sendsLinkAlone, let link { return link.absoluteString }
        // A poll's choices are lines of their own: the website goes on one after them, not on the last choice's.
        return link == nil ? shareText + (shareText.contains("\n") ? "\n" : " ") + FriendsInvite.link.host()! : shareText
    }
}

@MainActor
final class ShareCenter: ObservableObject {
    static let shared = ShareCenter()
    private init() {}

    @Published private(set) var payload: SharePayload?
    /// The sheet is up; false lets it go down, and its going tears the window down.
    @Published var showing = false
    /// Send to's Sent pill is down (`SentPill`).
    @Published private(set) var sentShowing = false
    private var sentHides: Task<Void, Never>?

    /// Send to went: the sheet goes down and the Sent pill drops for a moment (backlog 48).
    func sent() {
        showing = false
        sentShowing = true
        Haptics.success()
        AccessibilityNotification.Announcement("Sent").post()
        sentHides?.cancel()
        sentHides = Task { [weak self] in
            try? await Task.sleep(for: SentPill.Metric.stays)
            guard !Task.isCancelled else { return }
            self?.sentShowing = false
        }
    }

    private var window: UIWindow?
    /// The sheet's height: Hypelist's, its top 88 pt down the screen.
    private(set) var sheetHeight: CGFloat = 0

    /// Who the people row lists and sends through; the shell sets them. Signed out, or without them, the row hides.
    weak var chats: ChatBook?
    weak var friends: FriendsBook?
    weak var groups: GroupsModel?

    /// The card's picture, once decoded: what Save image sends, and Messages and More for all but an Event with a link.
    var shownPhoto: CGImage?
    /// With no photo, its mark's picture once decoded; nil while it loads or when it failed (its initials circle).
    var shownMark: CGImage?

    func present(_ payload: SharePayload) {
        guard self.payload == nil else { return }   // one at a time
        var payload = payload
        // A Group's Event has its link only when the Group is public, which only the Town's list of Groups knows.
        if payload.isEvent, let card = payload.card { payload.link = SharePayload.eventLink(card, groups: groups?.all) }
        self.payload = payload
        shownPhoto = nil
        shownMark = nil
        guard showWindow() else {
            // No foreground window scene to present into: don't wedge the singleton for future shares.
            self.payload = nil
            return
        }
        Haptics.light()
        // The window is up with nothing in it; the sheet rises on the next turn, as Apple's does.
        DispatchQueue.main.async { self.showing = true }
    }

    /// The card's photo didn't load: the share goes on as the card the sheet now shows, its next photo or its mark's
    /// face (`ShareCard.firstPicture`), so what's saved and sent is that card.
    func show(_ story: ShareStory) { payload?.story = story }

    /// The sheet has gone: so do its window and its share.
    func sheetGone() {
        window?.isHidden = true
        window = nil
        payload = nil
        shownPhoto = nil
        shownMark = nil
    }

    private func showWindow() -> Bool {
        guard let scene = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .first(where: { $0.activationState == .foregroundActive })
            ?? UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first
        else { return false }

        let window = UIWindow(windowScene: scene)
        window.windowLevel = .alert + 1          // above the tab bar and any .sheet
        window.backgroundColor = .clear
        // A second window, so `RootView`'s `.preferredColorScheme` does not reach it. `.unspecified` is the
        // `.system` case. Read at creation rather than observed: the window exists only for one share.
        window.overrideUserInterfaceStyle = AppearanceStore.shared.choice.interfaceStyle
        sheetHeight = max(0, window.bounds.height - ShareMetric.sheetTop)
        let host = UIHostingController(rootView: ShareHost())
        host.view.backgroundColor = .clear
        window.rootViewController = host
        window.isHidden = false
        self.window = window
        return true
    }

    /// The topmost controller in the share window, the sheet itself once it's up: the presenter for Messages and
    /// Apple's share sheet.
    var presenter: UIViewController? {
        var top = window?.rootViewController
        while let next = top?.presentedViewController { top = next }
        return top
    }

    /// The picture that goes out, drawn at 3x: the card with square corners, so none shows a background (Jesse,
    /// 2026-12-02, BP app framed-card 05), and our name small at its foot (framed-card 09).
    /// nil while its photo is still on its way, so a loading shimmer is never sent; a mark's picture not yet in, or that
    /// failed, sends its initials circle, so a text still gets the card alone.
    func renderedImage() -> UIImage? {
        guard let payload, payload.story.photo == nil || shownPhoto != nil else { return nil }
        let story = payload.story.photo == nil && payload.story.mark.url != nil && shownMark == nil
            ? payload.story.lettered : payload.story
        let look = ShareCard.look(story, photo: shownPhoto, cancelled: payload.card?.cancelled == true)
        let r = ImageRenderer(content: ShareCard(story: story, look: look, photo: shownPhoto, markPicture: shownMark, sent: true))
        r.scale = 3
        return r.uiImage
    }

    private func activityItems() -> [Any] {
        guard let payload else { return [] }
        if payload.sendsLinkAlone, let link = payload.link { return [link] }
        // The card alone, no words and no link (Jesse, 2026-12-16, framed-card 07); the words only while it isn't ready.
        guard let card = renderedImage() else { return [payload.shareText] }
        return [ShareCardItem(card: card, title: payload.story.title)]
    }

    /// "More": Apple's share sheet, over this one.
    func shareMore() {
        guard let presenter else { return }
        Haptics.light()
        let vc = UIActivityViewController(activityItems: activityItems(), applicationActivities: nil)
        let id = payload?.eventID
        vc.completionWithItemsHandler = { _, completed, _, _ in
            if completed { Task { @MainActor in Self.recordShare(id) } }
        }
        vc.popoverPresentationController?.sourceView = presenter.view
        vc.popoverPresentationController?.sourceRect = CGRect(x: presenter.view.bounds.midX,
                                                              y: presenter.view.bounds.maxY - 60,
                                                              width: 1, height: 1)
        presenter.present(vc, animated: true)
    }

    /// "Messages": Apple's composer with an Event's link alone, else the card alone (Jesse, 2026-12-16: "only have the
    /// blockparty. johnnys cards nothing else", framed-card 07); the words only while the card isn't ready.
    func sendMessages() {
        guard let presenter, let payload else { return }
        Haptics.light()
        let id = payload.eventID
        let alone = payload.sendsLinkAlone
        let card = alone ? nil : renderedImage()
        MessagesComposer.present(from: presenter,
                                 text: alone ? payload.copied : card == nil ? payload.shareText : "",
                                 image: card,
                                 sent: {
                                     Self.recordShare(id)
                                 })
    }

    /// "Copy link": an Event's link, else the words and the website.
    func copyLink() {
        guard let payload else { return }
        UIPasteboard.general.string = payload.copied
        Haptics.light()
    }

    /// "Save image": the card's picture, to Photos (add-only). True only once Photos has it (`PhotoSaver.save`).
    func saveImage() async -> Bool { await PhotoSaver.save(renderedImage()) }

    /// WhatsApp and Messenger, each only where it's on the phone (`LSApplicationQueriesSchemes`).
    enum OtherApp {
        case whatsApp, messenger

        var scheme: URL { URL(string: self == .whatsApp ? "whatsapp://" : "fb-messenger://")! }

        /// WhatsApp takes the words; Messenger only a link.
        func url(for payload: SharePayload) -> URL? {
            var parts = URLComponents()
            switch self {
            case .whatsApp:
                parts.scheme = "whatsapp"; parts.host = "send"
                parts.queryItems = [URLQueryItem(name: "text", value: payload.copied)]
            case .messenger:
                parts.scheme = "fb-messenger"; parts.host = "share"
                parts.queryItems = [URLQueryItem(name: "link", value: (payload.link ?? FriendsInvite.link).absoluteString)]
            }
            return parts.url
        }
    }

    func onPhone(_ app: OtherApp) -> Bool { UIApplication.shared.canOpenURL(app.scheme) }

    func open(_ app: OtherApp) {
        guard let payload, let url = app.url(for: payload) else { return }
        Haptics.light()
        UIApplication.shared.open(url)
    }

    /// A share that went out, sent straight away; one that fails is dropped, as a lost view is.
    private static func recordShare(_ eventID: String?) {
        guard let eventID else { return }
        Task {
            do {
                try await CommunityAPI(.app).recordFeedActions([FeedAction(itemID: eventID, kind: .share)])
            } catch {
                Log.network("ShareCenter: share not recorded: \(error)")
            }
        }
    }

    /// Messages only makes sense on a device that can send texts.
    var canSendMessages: Bool { MessagesComposer.canSend }
}

extension SharePayload {
    /// A neighbour's post: its words over its photo, the poster's name and picture; from its card's share and from the
    /// pill's Send after Post (BP app backlog 72). A poll: its question over its choices, in the words too (backlog 158).
    static func post(words: String, name: String, photo: URL?, face: URL?, choices: [String] = [],
                     sends: SentPost? = nil) -> SharePayload {
        let text = words.isEmpty ? "\(name) posted on BlockParty." : "\(name): \(words)"
        var payload = SharePayload(story: ShareStory(title: words.isEmpty ? name : words, line: name, photo: photo,
                                                     choices: choices, mark: .of(face: face, name: name)),
                                   shareText: ([text] + choices.map { "• \($0)" }).joined(separator: "\n"))
        payload.post = sends
        return payload
    }

    static func event(title: String, dateLabel: String, time: String?, location: String?) -> SharePayload {
        var text = "Come to \(title) with me. \(dateLabel)"
        if let time, !time.isEmpty { text += " at \(time)" }
        if let location, !location.isEmpty { text += ", \(location)" }
        text += ". Shared from BlockParty."
        var payload = SharePayload(story: ShareStory(title: title, day: dateLabel, line: location ?? "", mark: .letter(title)),
                                   shareText: text)
        payload.isEvent = true
        return payload
    }

    /// A feed card's Event: the card's share, and its Event page's. The card says the day and the place, as Luma's
    /// does, and no time (Jesse, 2026-12-26, framed-card 09).
    static func event(_ item: FeedCardItem) -> SharePayload {
        var payload = SharePayload.event(title: item.title, dateLabel: item.dateChip, time: item.shareTime,
                                         location: item.shareLocation)
        let picture = photo(item.image)
        payload.story = ShareStory(title: item.title, day: day(item), line: place(item), photo: picture,
                                   nextPhotos: nextPhotos(item), flyer: picture != nil && item.whole, mark: mark(item))
        payload.eventID = item.id
        payload.card = item
        return payload
    }

    /// "Dec 29", never "Today": it's a picture that's kept. Its year when it's more than half a year off, as
    /// `EventWhen.date`.
    static func day(_ item: FeedCardItem, now: Date = .now) -> String {
        guard let date = item.eventDate.flatMap(Town.midnight) else { return item.dateChip }
        return Town.format(date, abs(Town.days(from: now, to: date)) > 183 ? "MMMdyyyy" : "MMMd")
    }

    /// The place as its Town card says it, "Sal's Bar & Grill"; with none written, its host, unless that's a calendar.
    static func place(_ item: FeedCardItem) -> String {
        let venue = FeedCardItem.shortPlace(item.whereLine).venue
        return venue.isEmpty && !item.hostName.hasSuffix("Events") ? item.hostName : venue
    }

    /// The photos an Event's card goes on to when its own doesn't load, in its page's order: an exhibit's other pieces
    /// (`EventPage.heroPages`), then its place's (`FeedCardItem.pagePhotos`).
    static func nextPhotos(_ item: FeedCardItem) -> [URL] {
        guard let first = photo(item.image) else { return [] }
        var failed: Set<URL> = [first]
        var next = (item.whole ? [] : item.pieces).compactMap { photo($0) }.filter { failed.insert($0).inserted }
        while let url = item.pagePhotos(failed: failed).first.flatMap({ photo($0) }), failed.insert(url).inserted { next.append(url) }
        return next
    }

    /// An Event's mark with no photo: the place logo its card shows, else its host's, as its Event page's circle.
    static func mark(_ item: FeedCardItem) -> ShareMark {
        if case .placeLogo(let picture) = item.image { return .of(picture, name: item.hostMark.name) }
        let host = item.hostMark
        return .of(host.picture, name: host.name.isEmpty ? item.title : host.name)
    }

    /// An Event's own page, for one anyone may see (share-sheet 03): none for a Group's Event unless that Group is
    /// public and approved, nor for a Friends Event, since its page would show nothing to anyone outside it.
    static func eventLink(_ item: FeedCardItem, groups: [TownGroup]?) -> URL? {
        guard !item.friendsOnly else { return nil }
        if let groupID = item.groupID?.lowercased() {
            guard let group = groups?.first(where: { $0.id.lowercased() == groupID }),
                  !group.isPrivate, group.status == .approved else { return nil }
        }
        return EventLink.link(for: item.id)
    }

    /// A group, from its Group page or Invite friends: what it is, when and where it meets, and its own link
    /// (start-a-group 07), the one link in the words. When and where a private Group meets, or one still waiting on its
    /// checks, is its members' to know (Jesse, 2026-11-23, start-a-group 09).
    static func group(_ group: TownGroup) -> SharePayload {
        let detail = group.isPrivate || group.status != .approved ? nil : GroupPage.whenLine(group)
        let link = GroupLink.link(for: group.id)
        var text = "Come to \(group.name) with me"
        if let detail { text += ": \(detail)" }
        if let link { text += ". \(link.absoluteString)" }
        let line = detail ?? GroupPage.kindLine(group)
        var payload = SharePayload(story: ShareStory(title: group.name, line: line,
                                                     photo: group.photos.first { $0.kind == .photo }?.url,
                                                     mark: .of(group.logo, name: group.name)),
                                   shareText: text)
        payload.link = link
        return payload
    }

    /// A place, from its page (BP app place-pages 11): its name and what it is over its cover. Copy link adds the
    /// website, as a place has no page of its own there yet.
    static func place(_ item: SearchItem) -> SharePayload {
        SharePayload(story: ShareStory(title: item.name, line: item.sub ?? "\(Town.everyday), \(Town.state)",
                                       photo: item.photos.first { $0.kind == .photo }?.url ?? item.cover,
                                       mark: item.logo.map { .logo($0, name: item.name) } ?? .letter(item.name)),
                     shareText: "\(item.name) in \(Town.everyday). Shared from BlockParty.")
    }

    static func appInvite() -> SharePayload {
        SharePayload(story: ShareStory(title: "Come see what's happening in town", line: "\(Town.everyday), \(Town.state)",
                                       mark: .wordmark),
                     shareText: "Come see what's happening in \(Town.everyday). BlockParty has today's events, the town calendar, and a live map.")
    }

    /// A photo the card can show: an Event's own or its place's; a logo isn't one.
    static func photo(_ image: FeedCardImageSource) -> URL? {
        switch image {
        case .eventPhoto(let url), .placePhoto(let url, _, _, _): url
        case .placeLogo, .fallback: nil
        }
    }
}

/// An Event's own link, the website's `/e/<id>` (share-sheet 03): its page for someone without the app, the Event in
/// the app for someone with it (Associated Domains, BP app backlog 10).
nonisolated enum EventLink {
    static let host = "event"
    static let webPath = "e"

    /// nil for an id that isn't a real Event's (a sample's).
    static func link(for eventID: String) -> URL? {
        guard let id = UUID(uuidString: eventID)?.uuidString.lowercased() else { return nil }
        var parts = URLComponents()
        parts.scheme = "https"
        parts.host = YourCode.webHost
        parts.path = "/\(webPath)/\(id)"
        return parts.url
    }

    /// The Event a link names, as a lowercase id. Anything else is nil.
    static func eventID(from url: URL) -> String? {
        YourCode.id(in: url, appHost: host, webPath: webPath)
    }
}

/// A News's own link, the website's `/news/<id>` (share-sheet 04): its page for someone without the app, the News in the
/// app for someone with it.
nonisolated enum NewsLink {
    static let host = "news"
    static let webPath = "news"

    /// nil for an id that isn't a real News's (a sample's).
    static func link(for newsID: String) -> URL? {
        guard let id = UUID(uuidString: newsID)?.uuidString.lowercased() else { return nil }
        var parts = URLComponents()
        parts.scheme = "https"
        parts.host = YourCode.webHost
        parts.path = "/\(webPath)/\(id)"
        return parts.url
    }

    /// The same page for someone already in the app, a News its feed no longer holds: with no waitlist bar.
    static func inApp(for newsID: String) -> URL? {
        link(for: newsID)?.appending(queryItems: [URLQueryItem(name: "app", value: "1")])
    }

    /// The News a link names, as a lowercase id. Anything else is nil.
    static func newsID(from url: URL) -> String? {
        YourCode.id(in: url, appHost: host, webPath: webPath)
    }
}

/// A neighbour's post's link (BP app backlog 80, Jesse 2026-12-18): the website's `/p/<id>`, which goes to its front page
/// without the app and opens the post in it. The post opens only for whoever may already see it (`get_post`).
nonisolated enum PostLink {
    static let host = "post"
    static let webPath = "p"

    /// nil for an id that isn't a real post's (a sample's).
    static func link(for postID: String) -> URL? {
        guard let id = UUID(uuidString: postID)?.uuidString.lowercased() else { return nil }
        var parts = URLComponents()
        parts.scheme = "https"
        parts.host = YourCode.webHost
        parts.path = "/\(webPath)/\(id)"
        return parts.url
    }

    /// The post a link names, as a lowercase id. Anything else is nil.
    static func postID(from url: URL) -> String? {
        YourCode.id(in: url, appHost: host, webPath: webPath)
    }
}

/// The card for Apple's share sheet: the picture alone, with its title and picture on the sheet's header, so you see
/// what goes.
private final class ShareCardItem: NSObject, UIActivityItemSource {
    let card: UIImage
    let title: String

    init(card: UIImage, title: String) {
        self.card = card
        self.title = title
    }

    func activityViewControllerPlaceholderItem(_ controller: UIActivityViewController) -> Any { card }

    func activityViewController(_ controller: UIActivityViewController,
                                itemForActivityType activityType: UIActivity.ActivityType?) -> Any? { card }

    func activityViewControllerLinkMetadata(_ controller: UIActivityViewController) -> LPLinkMetadata? {
        let metadata = LPLinkMetadata()
        metadata.title = title
        metadata.imageProvider = NSItemProvider(object: card)
        metadata.iconProvider = NSItemProvider(object: card)
        return metadata
    }
}

#if DEBUG
extension ShareCenter {
    /// `-share-demo [<words>]`: the share sheet on the Town feed's first Event with a photo, once the feed is in; else a
    /// plain one. With words, the first whose title holds them, for each picture shape (BP app framed-card 05), or first
    /// a News whose headline holds them, photo or not (framed-card 07: its logo, never the yellow). Once a launch.
    static func demoAtLaunch(feed townFeed: TownFeed) {
        guard LaunchFlags.has(.shareDemo), !demoed else { return }
        demoed = true
        let words = LaunchFlags.value(.shareDemo).flatMap { $0.hasPrefix("-") ? nil : $0 }
        let wanted: (FeedCardItem) -> Bool = { card in
            SharePayload.photo(card.image) != nil && (words.map { card.title.localizedCaseInsensitiveContains($0) } ?? true)
        }
        let story: () -> TownNews? = {
            guard let words else { return nil }
            return ((townFeed.entries ?? []) + townFeed.later).lazy.compactMap(\.news)
                .first { $0.headline.localizedCaseInsensitiveContains(words) }
        }
        Task {
            for _ in 0..<40 where !townFeed.cards.contains(where: wanted) && story() == nil {
                try? await Task.sleep(for: .milliseconds(250))
            }
            if let news = story() {
                TownNewsCard.share(news)
            } else if let card = townFeed.cards.first(where: wanted) {
                shared.present(.event(card))
            } else {
                shared.present(.event(title: "Farmers Market", dateLabel: "Saturday, Jul 12",
                                      time: "9:00 AM", location: "College Ave"))
            }
        }
    }

    private static var demoed = false
}
#endif
