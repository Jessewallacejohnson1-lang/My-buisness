//
//  TodaySection.swift
//  Block Party — "Today / Sunday ›" on the Town feed, under the Going section (BP app town-feed 96; Jesse, 2026-12-20,
//  copying Luma's Home): "Near Joetown" under it, then up to 5 of today's Events that bring this reader something,
//  soonest first, as small cards that say the time alone, a game as the small game card. The line
//  opens the Today page: every Event that starts today.
//  With none today that brings the reader anything, no section.
//

import SwiftUI

/// The Today page on the shell's stack, so a card's Event page pushes on top of it.
struct TodayRoute: Hashable {}

struct TodaySection: View {
    /// How many the Town feed shows (Jesse: "only max if 5 events").
    static let shown = 5
    /// The Town feed's reasons that bring the reader something (Jesse: "dont show an event if it doesnt bring value to
    /// the user"): a friend Going, something they follow, their Interests, or like what they open. "today", "popular"
    /// and the rest say only that it is on.
    static let reasons: Set<String> = ["friend", "follow", "interest", "learned"]

    let events: [FeedCardItem]
    /// The clock its title's weekday goes by: the list's, which holds scrolled down.
    var now = Date()
    /// The clock its rows' time lines go by: live, as the column's small cards (BP app break-it 12).
    var cardNow = Date()
    /// Each row on screen or off, as the column's cards say it (`TownFeed.cardOnScreen`): seen as in the list below.
    var onCardOnScreen: ((String, Bool) -> Void)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            NavigationLink(value: TodayRoute()) {
                DayTitle(day: "Today", after: Self.weekday(now), under: "Near \(Town.townPage)")
            }
            .buttonStyle(.press(.dim))
            .accessibilityLabel("Today, \(Self.weekday(now)), near \(Town.townPage), see all")
            .accessibilityAddTraits(.isHeader)
            ForEach(events) { item in
                TodayRow(item: item, now: cardNow)
                    .onScrollVisibilityChange(threshold: 0.5) { onCardOnScreen?(item.id, $0) }
            }
        }
    }
}

/// One Event under Today, its time alone: a game with both teams' logos and names, never its host's logo (Jesse,
/// 2026-12-29: ROCORI vs St. Croix Prep showed St. John's Prep; BP app watch-every-place 83), any other the small card.
private struct TodayRow: View {
    let item: FeedCardItem
    let now: Date

    var body: some View {
        if let game = item.game {
            SmallGameCard(item: item, game: game, onShare: share, timeOnly: true)
        } else {
            SmallEventCard(item: item, now: now, onShare: share, timeOnly: true)
        }
    }

    private func share() { ShareCenter.shared.present(.event(item)) }
}

/// "Today / Sunday ›" over "Near Joetown", as Luma sets its day line: Going ›'s type, Apple's SF Semibold 18, the
/// weekday, the chevron and the town's line in the weekday's grey. The Town page's day lines too, with no line under
/// ("Tomorrow / Tuesday ›", BP app backlog 102).
struct DayTitle: View {
    let day: String
    let after: String
    var under: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 5) {
                Text(day)
                    .foregroundStyle(Hue.ink)
                Text("/ \(after)")
                    .foregroundStyle(Hue.weekday)
                Image(systemName: "chevron.right")
                    .font(.sans(17))
                    .foregroundStyle(Hue.weekday)
                    .padding(.leading, 1)
            }
            if let under {
                Text(under)
                    .foregroundStyle(Hue.weekday)
            }
        }
        .appleFont(18, weight: .semibold)
        .frame(minHeight: 44)
        .padding(.horizontal, SmallCardMetric.side)
        .padding(.top, 12)
        .contentShape(Rectangle())
    }
}

extension TodaySection {
    /// The Town list's Events that start today and are not over at `now`: real happenings (never a place being open)
    /// that bring this reader something, the feed's reason being about them or the Event calendar's order saying it
    /// Fits them (`fits`, GLOSSARY Fits you: a new Event's reason is "new" even when it shares your Interests), never
    /// one shown above (`leaving`). The first `shown` in the list's order, the reader's own, then soonest first.
    static func events(_ cards: [FeedCardItem], leaving: Set<String>, fits: Set<String> = [], now: Date) -> [FeedCardItem] {
        let today = Town.day(now)
        let picked = cards.filter { card in
            guard card.reasonIsYours || fits.contains(card.id), card.liveKind, !leaving.contains(card.id), let when = card.when else { return false }
            return Town.day(when.start) == today && !card.isOver(at: now)
        }
        .prefix(shown)
        // Swift's sort is stable: two at the same time keep the list's order.
        return picked.sorted { ($0.when?.start ?? .distantFuture) < ($1.when?.start ?? .distantFuture) }
    }

    /// A today row's when line without its day, as Luma's rows say it: "Today · 1 PM" says "1 PM", "Tonight · 7 PM ·
    /// 21+" says "7 PM · 21+". A countdown, Now, or a line with no time keeps its words.
    /// `anyDay`: under a dated day line (the Town page's "Sunday / Dec 27", BP app backlog 102), "Tomorrow · 5 PM" and
    /// "Sun, Dec 27 · 10 AM" say "5 PM" and "10 AM" too, and a day with no time says "All day", as the approved mock does.
    static func timeAlone(_ line: FeedWhenLine, anyDay: Bool = false) -> FeedWhenLine {
        let parts = line.text.components(separatedBy: " · ")
        let dated = anyDay && (parts[0] == "Tomorrow" || parts[0].wholeMatch(of: /(Mon|Tue|Wed|Thu|Fri|Sat|Sun), [A-Z][a-z]{2} \d{1,2}/) != nil)
        if dated, parts.count == 1 { return FeedWhenLine(text: "All day", spoken: "All day") }
        guard parts.count > 1, ["Today", "Tonight"].contains(parts[0]) || dated else { return line }
        var spoken = line.spoken
        for day in ["Today at ", "Tonight at ", "Today, ", "Tonight, "] where spoken.hasPrefix(day) {
            spoken = String(spoken.dropFirst(day.count))
        }
        if dated, let at = spoken.range(of: " at ") { spoken = String(spoken[at.upperBound...]) }
        return FeedWhenLine(text: parts.dropFirst().joined(separator: " · "), spoken: spoken)
    }

    /// "Sunday", in the Town's time.
    static func weekday(_ now: Date) -> String { Town.format(now, "EEEE") }
}

/// Every Event that starts today, from the Event calendar the app already holds, soonest first, as small cards that say
/// the time alone; one that is over leaves. Its top is the Going page's: the back chevron and "Today" in the middle.
struct TodayPage: View {
    let calendar: EventCalendarModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView(showsIndicators: false) {
            TimelineView(.everyMinute) { context in
                let events = Self.events(calendar.days, now: context.date)
                LazyVStack(alignment: .leading, spacing: TownFeedMetric.cardGap) {
                    if events == nil, calendar.failed {
                        PageNote.failed { await calendar.load() }
                            .fillsPage()
                    } else if events == nil {
                        // The rows' shape while the read is out, as the feed's skeleton, never a spinner.
                        ForEach(0..<3, id: \.self) { _ in
                            SkeletonBlock(cornerRadius: SmallCardMetric.corner)
                                .frame(height: SmallCardMetric.picture)
                                .padding(.horizontal, SmallCardMetric.side)
                                .padding(.top, SmallCardMetric.top - TownFeedMetric.cardGap)
                        }
                        .accessibilityLabel("Loading today's Events")
                    } else if events?.isEmpty == true {
                        Text("Nothing else today")
                            .font(.sans(15))
                            .foregroundStyle(Hue.inkSecondary)
                            .frame(maxWidth: .infinity)
                            .padding(.top, 72)
                    }
                    ForEach(events ?? []) { event in
                        TodayRow(item: event.item, now: context.date)
                    }
                }
                .padding(.bottom, 96)
            }
        }
        .safeAreaInset(edge: .top, spacing: 0) { PageBar(title: "Today") { dismiss() } }
        .background(Hue.paper.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .task { await calendar.load(fresh: EventCalendarModel.fresh) }
    }

    /// The calendar's Events that start on `now`'s day and are not over at `now`, in the calendar's order (soonest
    /// first, untimed after); nil until the first read lands.
    static func events(_ days: [Date: [DailyEvent]]?, now: Date) -> [DailyEvent]? {
        days.map { days in
            (days[EventCalendar.calendar.startOfDay(for: now)] ?? []).filter { !$0.isOver(now) }
        }
    }
}
