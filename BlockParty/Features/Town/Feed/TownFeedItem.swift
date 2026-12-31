//
//  TownFeedItem.swift
//  Block Party — what a feed column carries: neighbour postings and town events,
//  one stream, two shapes.
//

import Foundation

/// A neighbour's post: a photo and something they said about it.
struct PostingItem: Identifiable, Hashable {
    let id: String
    let authorName: String
    let authorAvatar: URL?
    let createdAt: Date
    let image: FeedCardImageSource
    let caption: String
    var likeCount: Int
    var commentCount: Int
    var isLiked: Bool
    /// You already follow whoever posted this, so the card offers no Follow.
    var isFollowed = false
}

enum TownFeedItem: Identifiable {
    case posting(PostingItem)
    case event(FeedCardItem)
    /// The Town feed's top: your Event of the day as its poster (BP app event-card 03).
    case eventOfTheDay(DailyEvent)
    /// Town news, below the events (town-feed 35).
    case news(TownNews)
    /// A neighbour's post, among the Events (town-feed 29).
    case post(TownPost)
    /// Your next Events you're Going to, under the poster (town-feed 87).
    case going([FeedCardItem])
    /// Up to 5 of today's Events that bring you something, under Going (town-feed 96).
    case today([FeedCardItem])
    /// Where the ranked Town feed ends (town-feed 23).
    case caughtUp
    /// An Event past the line, in the mix's round that brought it (town-feed 92): from the list above or one not yet in
    /// it, the card the feed already holds.
    case again(FeedCardItem, round: Int)
    /// An ad of a place you don't follow, past the line in the round that brought it (town-feed 108): the small row.
    case ad(TownNews, round: Int)

    var id: String {
        switch self {
        case .posting(let posting):     return "posting:" + posting.id
        case .event(let item):          return "event:" + item.id
        case .eventOfTheDay(let event): return "event-of-the-day:" + event.id
        case .news(let news):           return "news:" + news.id
        case .post(let post):           return "post:" + post.id
        case .going:                    return "going"
        case .today:                    return "today"
        case .caughtUp:                 return "caught-up"
        case .again(let card, let round): return "again:\(round):" + card.id
        case .ad(let news, let round):  return "ad:\(round):" + news.id
        }
    }

    /// The Event's id, for the views the Town feed counts (ticket 20); nil for a posting or news.
    /// Nothing past the line counts a view (town-feed 92): one new to you would come into the list already sunk as seen.
    var eventID: String? {
        switch self {
        case .posting, .news, .post, .going, .today, .caughtUp, .again, .ad: return nil
        case .event(let item): return item.id
        case .eventOfTheDay(let event): return event.id
        }
    }

    /// An Event's card, the mix's included: what the big-or-small rule reads (town-feed 87).
    var eventCard: FeedCardItem? {
        switch self {
        case .event(let item), .again(let item, _): return item
        default: return nil
        }
    }

    /// What a view of it counts against: an Event, a neighbour's post or a news item (town-feed 41).
    var seenID: String? {
        switch self {
        case .again, .ad: return nil
        default: return hideID
        }
    }

    /// The id Not interested and Mute fold it by: the Event's, or the news item's (news-menu). Not
    /// `eventID`, whose ids go to the views table, which takes Events only.
    var hideID: String? {
        switch self {
        case .news(let news), .ad(let news, _): return news.id
        case .post(let post): return post.id
        case .again(let card, _): return card.id
        default: return eventID
        }
    }

    /// The Town feed's column: your Event of the day on top, then your next Events Going (town-feed 87), then Today
    /// (town-feed 96), then the events and news in the feed's order, leaving out the events above, so none shows twice
    /// (Jesse, 2026-10-21).
    static func town(_ entries: [TownFeedEntry], eventOfTheDay: DailyEvent?, going: [FeedCardItem] = [],
                     today: [FeedCardItem] = []) -> [TownFeedItem] {
        let above = Set([eventOfTheDay?.id].compactMap { $0 } + going.map(\.id) + today.map(\.id))
        let below = entries.filter { entry in entry.card.map { !above.contains($0.id) } ?? true }
        return (eventOfTheDay.map { [.eventOfTheDay($0)] } ?? []) + (going.isEmpty ? [] : [.going(going)])
            + (today.isEmpty ? [] : [.today(today)]) + below.map { entry in
            switch entry.item {
            case .event(let card):
                return .event(card)
            case .news(let news):
                return .news(news)
            case .post(let post):
                return .post(post)
            }
        }
    }
}
