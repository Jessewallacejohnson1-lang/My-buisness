//
//  LatestNews.swift
//  Block Party — a Newsroom's latest News on its own page (BP app area-news 11): a newspaper's, a radio station's or a
//  public office's page lists what it told the Town in the last 30 days, newest first, five and then See all. A row is
//  the headline, its short line and "2d", with the News's photo at the right; a tap opens the story, as its Town card
//  does. No section when it has none.
//
//  Reference: the approved mock, version B (https://claude.ai/artifact/2Eq2vcsW3eH7NhG1aypXuK, Jesse, 2026-12-29),
//  from Apple News's newspaper page and Yahoo Finance's rows.
//

import SwiftUI

/// Whose News: a Place's by its registry entry, or the name its News carry, for the City, whose page is no Place's.
nonisolated enum NewsFrom: Hashable, Sendable {
    case place(String)
    case source(String)
}

/// The list's rules, pure so the tests drive them with fixed dates.
nonisolated enum LatestNews {
    static let days = 30
    /// The rows before "See all".
    static let shown = 5

    /// The words that keep a story to adults on the server (`private.adults_only`). This read can't tell who is under
    /// 18, so a story that says them shows on no Newsroom's page; the Town feed still shows it to adults.
    private static func adultsOnly(_ words: String) -> Bool {
        let said = words.lowercased()
        return said.contains(/(?<!\$)\b(18|21) ?\+/) || said.contains(/(?<!\$)\b(18|21) (and|&) (over|older|up)\b/)
            || said.contains(/\bmust be (18|21)\b/)
    }

    private struct Row: Decodable {
        struct Photo: Decodable { let url: String; let width: Double?; let height: Double?; let whole: Bool? }
        let id: String
        let title: String
        let blurb: String?
        let sourceName: String?
        let sourceUrl: String?
        let town: String?
        let createdAt: String
        let postedAt: String?
        let publishedAt: String
        let startsAt: String?
        let endsOn: String?
        let placePhotos: [Photo]?
    }

    /// The rows as News, newest first: none without a story to open, none whose last day is over (offices closed on
    /// Christmas), and a title told again (a closing for each day) once, at its newest.
    static func stories(from data: Data, now: Date) throws -> [TownNews] {
        let rows: [Row] = try Supabase.decode(data)
        var titles: Set<String> = []
        return rows.compactMap { story($0, now: now) }
            .sorted { ($0.published ?? .distantPast, $0.id) > ($1.published ?? .distantPast, $1.id) }
            .filter { titles.insert($0.headline.lowercased()).inserted }
    }

    private static func story(_ row: Row, now: Date) -> TownNews? {
        guard let post = row.sourceUrl.flatMap(URL.init(string:)), post.host() != nil,
              let published = DateHelpers.timestamp(row.publishedAt), let created = DateHelpers.timestamp(row.createdAt)
        else { return nil }
        // When the Town card says it went up, by the card's own rule (`private.news_cards`).
        let heldBack = published > created.addingTimeInterval(3600)
        let shows = heldBack ? published : min(DateHelpers.timestamp(row.postedAt) ?? published, published)
        // Its last day. A start on the day it was published is a story's own date, not an end: the Town feed drops that
        // story the next day, and its Newsroom's page keeps it its 30 days, as the approved mock does.
        let calendar = Town.gregorian
        let starts = DateHelpers.timestamp(row.startsAt).map { calendar.startOfDay(for: $0) }
        let last = DateHelpers.townDay(row.endsOn)
            ?? starts.flatMap { $0 > calendar.startOfDay(for: published) ? $0 : nil }
        if let last, last < calendar.startOfDay(for: now) { return nil }
        let words = row.blurb?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if adultsOnly("\(row.title) \(words)") { return nil }
        let photos = row.placePhotos ?? []
        let first = photos.first
        let aspect = first.flatMap { photo in
            photo.width.flatMap { width in photo.height.flatMap { $0 > 0 ? width / $0 : nil } }
        }
        return TownNews(id: row.id, place: row.sourceName ?? "", words: words.isEmpty ? row.title : words, post: post,
                        leavesAt: .distantFuture, published: shows, title: row.title,
                        photo: first.flatMap { URL(string: $0.url) }, photoAspect: aspect,
                        photoIsFlyer: first?.whole ?? false, newsroom: true, town: row.town)
    }

    /// "2d", and "Sartell · 2d" for Area news: the Town card's line without "News", which the section's title says.
    static func when(_ news: TownNews, now: Date = .now) -> String? {
        let line = [news.town, news.published.map { DateHelpers.ago($0, now: now) }].compactMap { $0 }
        return line.isEmpty ? nil : line.joined(separator: " · ")
    }
}

/// Sizes from the approved mock, 1 pt to the CSS pixel; the section's title, hairline and See all are Events' own
/// (`PlaceEventsMetric`).
enum LatestNewsMetric {
    static let rowPad: CGFloat = 14
    static let photo: CGFloat = 80
    static let photoGap: CGFloat = 12
    static let lineTop: CGFloat = 3
    static let whenTop: CGFloat = 5
}

struct LatestNewsSection: View {
    let from: NewsFrom
    /// Above it.
    let top: CGFloat
    /// The City's page sets every section's title at 17 with no hairline ("Coming up", "Boards").
    var onTownPage = false

    @Environment(EventCalendarModel.self) private var model: EventCalendarModel?
    @Environment(TownFeed.self) private var feed: TownFeed?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var all = false

    var body: some View {
        let news = model?.latestNews[from] ?? []
        VStack(alignment: .leading, spacing: 0) {
            if !news.isEmpty {
                VStack(alignment: .leading, spacing: 0) {
                    if !onTownPage { Hue.hairline.frame(height: PlaceEventsMetric.hairline) }
                    Text("Latest news")
                        .font(onTownPage ? .displaySemi(17) : .display(20))
                        .foregroundStyle(Hue.ink)
                        .accessibilityAddTraits(.isHeader)
                        .frame(height: onTownPage ? nil : PlaceEventsMetric.headerHeight)
                        .padding(.top, onTownPage ? 0 : PlaceEventsMetric.headerTop)
                    list(news)
                }
                .padding(.top, top)
                // Its read can land after the page opens: it fades in, as Events do.
                .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .animation(reduceMotion ? nil : Motion.smooth, value: news)
        .task(id: from) { await model?.loadNews(from) }
    }

    @ViewBuilder private func list(_ news: [TownNews]) -> some View {
        let more = news.count > LatestNews.shown
        let rows = all ? news : Array(news.prefix(LatestNews.shown))
        ForEach(rows) { story in
            // The Town feed's own copy while it holds it: its hearts and comments, for the News page a tap opens.
            let held = feed?.news(story.id.lowercased())
            TownNewsCard(news: held ?? story, inset: 0, pageRow: true, opensPost: held == nil)
                .countsSeen(story.id, .news)
            // Between rows, and over See all; Events' own hairline follows the last.
            if more || story.id != rows.last?.id {
                Hue.hairline.frame(height: PlaceEventsMetric.hairline)
            }
        }
        if more { SeeAllButton(all: $all) }
    }
}
