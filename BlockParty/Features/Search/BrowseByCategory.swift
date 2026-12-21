//
//  BrowseByCategory.swift
//  Block Party — "Browse by category" on Search's All page, under Popular this weekend (BP app backlog 76): onboarding's
//  Interest circles as chips, Apple's symbol in Luma's colour and the word, two rows that scroll sideways together. A
//  circle shows only while the Event calendar holds an Event not over that fits it. A tap pushes its own page: its
//  Events by day, the Place page's list.
//
//  Reference: Luma Discover's Browse by Category, and the mock Jesse said yes to (2026-12-21: "ink icons same colors as
//  lumas", then "yes add to build list"; https://claude.ai/artifact/HsxpAouL1PPByrHBdYeMXb,
//  BP app `references/search-browse-by-category/`).
//

import SwiftUI

/// Which circles show and what each holds, pure so the tests drive them with fixed dates.
enum BrowseByCategory {
    /// The circles with an Event not over by `now`, in onboarding's order.
    static func shown(_ events: [DailyEvent], now: Date) -> [InterestPick] {
        Interests.circles.filter { pick in events.contains { !$0.isOver(now) && EventCalendar.fits($0, pick) } }
    }

    /// A circle's Events, in the calendar's order; the list drops those over.
    static func events(_ events: [DailyEvent], of pick: InterestPick) -> [DailyEvent] {
        EventCalendar.ordered(events.filter { EventCalendar.fits($0, pick) })
    }

    /// Each circle's symbol and colour, by its label: Luma's seven colours over the twelve (the mock).
    static let looks: [String: (symbol: String, color: Color)] = [
        "Sports": ("trophy", Hue.categoryRed),
        "Campus life": ("graduationcap", Hue.categoryYellow),
        "Families & kids": ("figure.2.and.child.holdinghands", Hue.categoryPink),
        "Faith & church": ("hands.and.sparkles", Hue.categoryTeal),
        "Arts & music": ("music.note", Hue.categoryOlive),
        "Food": ("fork.knife", Hue.categoryAmber),
        "Shopping": ("bag", Hue.categoryPink),
        "Fun & games": ("dice", Hue.categoryYellow),
        "Outdoors": ("tree", Hue.categoryGreen),
        "Health & fitness": ("dumbbell", Hue.categoryRed),
        "City updates": ("building.columns", Hue.categoryTeal),
        "Business & networking": ("briefcase", Hue.categoryAmber),
    ]
}

/// The mock's measures, Luma's chip (BP app `references/search-browse-by-category/SPEC.md`), 1 pt to the CSS pixel.
nonisolated enum BrowseMetric {
    static let chipHeight: CGFloat = 40
    static let chipCorner: CGFloat = 10
    static let chipEdge: CGFloat = 1
    /// Between chips, and between the two rows: Search's 8.
    static let gap: CGFloat = 8
    static let symbol: CGFloat = 20
    static let symbolLead: CGFloat = 13
    static let wordGap: CGFloat = 10
    static let wordTrail: CGFloat = 14
}

/// The title and the two rows; nothing at all while no circle has an Event coming up.
struct BrowseRow: View {
    let events: [DailyEvent]
    let now: Date

    var body: some View {
        let shown = BrowseByCategory.shown(events, now: now)
        if !shown.isEmpty {
            // The first half on top, the rest under (six and six with all twelve), onboarding's order.
            let top = (shown.count + 1) / 2
            ShelfTitle(title: "Browse by category", shelf: nil, chevron: false)
            ScrollView(.horizontal, showsIndicators: false) {
                VStack(alignment: .leading, spacing: BrowseMetric.gap) {
                    HStack(spacing: BrowseMetric.gap) { ForEach(shown.prefix(top)) { BrowseChip(pick: $0) } }
                    HStack(spacing: BrowseMetric.gap) { ForEach(shown.dropFirst(top)) { BrowseChip(pick: $0) } }
                }
            }
            .contentMargins(.horizontal, SearchMetric.side, for: .scrollContent)
            .accessibilityIdentifier("search-browse")
        }
    }
}

private struct BrowseChip: View {
    let pick: InterestPick

    var body: some View {
        let look = BrowseByCategory.looks[pick.label]
        NavigationLink(value: pick) {
            HStack(spacing: BrowseMetric.wordGap) {
                if let look {
                    Image(systemName: look.symbol)
                        .resizable()
                        .scaledToFit()
                        .fontWeight(.medium)
                        .foregroundStyle(look.color)
                        .frame(width: BrowseMetric.symbol, height: BrowseMetric.symbol)
                        .accessibilityHidden(true)
                }
                Text(pick.label)
                    .font(.displaySemi(15))
                    .foregroundStyle(Hue.ink)
                    .lineLimit(1)
            }
            .padding(.leading, BrowseMetric.symbolLead)
            .padding(.trailing, BrowseMetric.wordTrail)
            .frame(minHeight: BrowseMetric.chipHeight)
            .background(RoundedRectangle(cornerRadius: BrowseMetric.chipCorner, style: .continuous).fill(Hue.surface))
            .overlay(RoundedRectangle(cornerRadius: BrowseMetric.chipCorner, style: .continuous)
                .strokeBorder(Hue.hairline, lineWidth: BrowseMetric.chipEdge))
            // The tap reaches 2 pt past the 40 pt chip to Apple's 44; the rows are 8 pt apart, so no two overlap.
            .contentShape(RoundedRectangle(cornerRadius: BrowseMetric.chipCorner, style: .continuous)
                .inset(by: -(PageMetric.tapMin - BrowseMetric.chipHeight) / 2))
        }
        .buttonStyle(.press(.squish))
    }
}

/// A circle's own page, pushed as every page: its name in the bar, then its Events not over by day, the Place page's
/// list (`PlaceEventList`).
struct InterestPage: View {
    let pick: InterestPick
    @Environment(SearchModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack(alignment: .top) {
            Hue.paper.ignoresSafeArea()
            ScrollView {
                TimelineView(.everyMinute) { context in
                    let now = DailyClock.now(context.date)
                    PlaceEventList(rows: PlaceEvents.rows(BrowseByCategory.events(model.calendar.events ?? [], of: pick),
                                                          now: now), now: now)
                        .padding(.horizontal, SearchMetric.side)
                }
                .padding(.top, PageMetric.bar)
                .padding(.bottom, SearchMetric.tabBarClearance)
            }
            PageBar(title: pick.label) { dismiss() }
        }
        .toolbar(.hidden, for: .navigationBar)
    }
}
