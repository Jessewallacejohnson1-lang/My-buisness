//
//  FeedReadAhead.swift
//  Block Party — a list asks for the pictures of the cards below the screen before they scroll on, so a card
//  comes on with its photo, logos and faces already drawn (Jesse, 2026-11-17: "before you scroll, everything is
//  already preloaded for the next like 2 chunks"; BP app tab-lag 03).
//

import Network
import SwiftUI

/// What one card draws from the network: photos with the frame each fills (points), logos (`POILogoCache`) and
/// round faces.
struct FeedPictures: Equatable {
    struct Photo: Equatable {
        let url: URL
        let box: CGSize
        var fit = false
    }

    var photos: [Photo] = []
    var logos: [URL] = []
    var faces: [URL] = []
    /// About how tall the card stands, for how many cards make two screens.
    var height: CGFloat = 140
    /// The side its faces draw at: 56 on a Town card, a Friends row's 60 or 92 (one read serves every smaller one).
    var faceSide: CGFloat = FeedPictures.face.width

    /// The largest face a card draws (the white card's 56 pt mark): one read serves every smaller one.
    static let face = CGSize(width: 56, height: 56)

    /// Asks the loaders for each: photos and faces decoded for their frames, logos into `POILogoCache`. A logo that
    /// failed (a missing file) isn't asked again on every card that comes on.
    @MainActor func readAhead(scale: CGFloat) {
        for photo in photos {
            FeedCardImageLoader.shared.readAhead(photo.url, box: photo.box, scale: scale, fit: photo.fit)
        }
        let face = CGSize(width: faceSide, height: faceSide)
        for url in faces { FeedCardImageLoader.shared.readAhead(url, box: face, scale: scale) }
        POILogoCache.shared.prefetch(logos.filter { !POILogoCache.shared.failed.contains($0) })
    }

    /// An Event card `width` points wide: its photo at the card's own shape (a flyer whole, over its wash), else a
    /// game's two logos or its small card's square (`smallSquare`); the host's and its collaborators' logos; the faces going.
    static func of(_ item: FeedCardItem, width: CGFloat, aspect: Double? = nil) -> FeedPictures {
        var pictures = FeedPictures()
        if let game = item.game {
            pictures.logos += game.teams.compactMap(\.logo)
            pictures.height = 196 + 60
        } else if let url = item.image.url, !item.coverOnly {
            // A flyer shows whole, and its blurred wash draws that same bitmap at once.
            let box = item.whole ? CGSize(width: width, height: width / CGFloat(item.image.flyerAspect))
                : CGSize(width: width, height: width / CGFloat(aspect ?? item.image.cardAspect))
            pictures.photos.append(Photo(url: url, box: box, fit: item.whole))
            pictures.height = box.height + 60
        } else {
            let square = item.smallSquare, box = CGSize(width: SmallCardMetric.picture, height: SmallCardMetric.picture)
            pictures.photos += [square.photo].compactMap { $0 }.map { Photo(url: $0, box: box) }
            pictures.logos += [square.logo].compactMap { $0 }
        }
        for picture in [item.hostMark.picture] + item.collabs.map(\.picture) {
            guard let picture else { continue }
            if picture.kind == .logo { pictures.logos.append(picture.url) } else { pictures.faces.append(picture.url) }
        }
        pictures.faces += item.friendsGoing.compactMap(\.photo)
            + item.goingAvatars.prefix(3)
        return pictures
    }
}

extension FeedPictures {
    /// The photos, logos and faces Town's column shows before any scroll on a screen this size, `big` its big Event cards: the
    /// Splash screen waits for them (BP app backlog 138).
    static func firstScreen(_ items: [TownFeedItem], big: Set<String>, size: CGSize) -> FeedPictures {
        var first = FeedPictures()
        var room = size.height
        let square = CGSize(width: SmallCardMetric.picture, height: SmallCardMetric.picture)
        for item in items where room > 0 {
            let rows: [FeedCardItem]? = switch item {
            case .going(let cards), .today(let cards): cards
            case .event(let card) where card.game.map { !$0.big } ?? !big.contains(item.id): [card]
            default: nil
            }
            guard let rows else {
                let card = item.pictures(width: size.width, inset: TownFeedMetric.cardInset)
                first.photos += card.photos
                first.logos += card.logos
                first.faces += card.faces
                room -= card.height
                continue
            }
            for row in rows where room > 0 {
                let host = row.hostMark.picture
                if let game = row.game {
                    first.logos += game.teams.compactMap(\.logo)
                } else {
                    first.photos += [row.smallSquare.photo].compactMap { $0 }.map { Photo(url: $0, box: square) }
                    first.logos += [row.smallSquare.logo, host?.kind == .logo ? host?.url : nil].compactMap { $0 }
                    first.faces += [host?.kind == .logo ? nil : host?.url].compactMap { $0 }
                }
                room -= SmallCardMetric.top + SmallCardMetric.picture
            }
        }
        return first
    }
}

extension TownFeedItem {
    /// The pictures this Town card draws in a column `width` points wide, `inset` in from each side.
    func pictures(width: CGFloat, inset side: CGFloat = TownFeedMetric.contentInset) -> FeedPictures {
        let cardWidth = width - 2 * side
        switch self {
        case .event(let item), .again(let item, _):
            return .of(item, width: cardWidth)
        case .eventOfTheDay(let event):
            // The poster's photo is square (a flyer whole, as on a card).
            return .of(event.item, width: cardWidth, aspect: 1)
        case .news(let news):
            var pictures = FeedPictures()
            // The large card's photo, at the white card's width in 16:9, a flyer in its own shape (BP app news 02); the
            // small card has none.
            if news.large, let url = news.photo {
                let box = CGSize(width: cardWidth, height: cardWidth / NewsCardMetric.photoAspect(news))
                pictures.photos.append(.init(url: url, box: box, fit: news.photoIsFlyer))
                pictures.height = box.height + 160
            }
            if let picture = news.picture, picture.kind == .logo, picture.url != Town.logoURL { pictures.logos.append(picture.url) }
            return pictures
        case .ad(let news, _):
            var pictures = FeedPictures()
            let box = CGSize(width: SmallCardMetric.picture, height: SmallCardMetric.picture)
            pictures.photos = [news.photo].compactMap { $0 }.map { .init(url: $0, box: box) }
            if let picture = news.picture, picture.kind == .logo { pictures.logos = [picture.url] }
            return pictures
        case .post(let post):
            var pictures = FeedPictures()
            // Edge to edge, the column's width: at the card's, the photo was decoded twice (BP app backlog 20).
            let box = CGSize(width: width, height: width / CGFloat(post.photoAspect))
            // The first photo only: the rest wait for a swipe.
            pictures.photos = post.photos.prefix(1).map { .init(url: $0, box: box) }
            pictures.faces = [post.posterPhoto].compactMap { $0 }
            if !post.photos.isEmpty { pictures.height = box.height + 120 }
            return pictures
        case .posting(let posting):
            var pictures = FeedPictures()
            let box = CGSize(width: width, height: width * 5 / 4)
            if let url = posting.image.url { pictures.photos.append(.init(url: url, box: box)) }
            pictures.faces = [posting.authorAvatar].compactMap { $0 }
            pictures.height = box.height + 120
            return pictures
        case .caughtUp, .going, .today:
            return FeedPictures()
        }
    }
}

/// Asks for the pictures of the cards after the one that just came on, down to two screens below it: one
/// with Low Data Mode on (Jesse, 2026-11-17). Each is asked for once; the loaders skip what they already have.
@MainActor
enum FeedReadAhead {
    /// A screen's height over its width on every iPhone this app runs on (19.5:9).
    nonisolated static let screen: CGFloat = 2.17

    /// The most photos one window asks for (Jesse's pick at tab-lag 03's Check-in 1): Search's Around town fills
    /// two screens with about 35, and a tile already on screen waits behind the reads ahead of it.
    nonisolated static let maxPhotos = 12

    /// The cards after `index`, of `count`, whose pictures to ask for: as many as fill `screens` screens of a
    /// `width`-point column, and about `maxPhotos` photos at most, `card` saying how tall each stands and how many
    /// photos it holds. Only those cards are looked at.
    nonisolated static func ahead(count: Int, after index: Int, width: CGFloat, screens: CGFloat,
                                  maxPhotos: Int = maxPhotos,
                                  card: (Int) -> (height: CGFloat, photos: Int)) -> Range<Int> {
        let start = min(max(index + 1, 0), count)
        var end = start, room = screens * screen * width, photos = 0
        while end < count, room > 0, photos < maxPhotos {
            let next = card(end)
            room -= next.height
            photos += next.photos
            end += 1
        }
        return start..<end
    }

    static func read(_ items: [TownFeedItem], after index: Int, width: CGFloat, scale: CGFloat) {
        read(count: items.count, after: index, width: width, scale: scale) {
            items[$0].pictures(width: width, inset: TownFeedMetric.cardInset)
        }
    }

    /// Any list's read ahead: `pictures` says what its row at an index draws, and only the rows in the window are
    /// asked. A list calls it from each row's `onAppear` with the row's index, and with -1 once it is measured, so
    /// its first rows ask too.
    static func read(count: Int, after index: Int, width: CGFloat, scale: CGFloat,
                     pictures: (Int) -> FeedPictures) {
        guard width > 0 else { return }
        var cards: [Int: FeedPictures] = [:]
        let range = ahead(count: count, after: index, width: width, screens: screens) { at in
            let card = pictures(at)
            cards[at] = card
            return (card.height, card.photos.count)
        }
        for card in range.compactMap({ cards[$0] }) { card.readAhead(scale: scale) }
    }

    /// Two screens, one with Low Data Mode on.
    static var screens: CGFloat { network.currentPath.isConstrained ? 1 : 2 }

    private static let network: NWPathMonitor = {
        let monitor = NWPathMonitor()
        monitor.start(queue: DispatchQueue(label: "feed-read-ahead.network"))
        return monitor
    }()
}

