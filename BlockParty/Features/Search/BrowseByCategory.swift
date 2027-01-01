//
//  BrowseByCategory.swift
//  Block Party — the Events page's category bars (BP app backlog 76, 109 and 168): onboarding's Interest circles, each
//  Apple's symbol in Luma's colour and its word, in two rows that scroll sideways together. A circle shows only while
//  the Event calendar holds an Event not over that fits it, the busiest first, and none that a tile on Search already
//  opens (backlog 109). A tap turns its bar ink and changes the page's list to its Events; a second tap goes back.
//
//  Reference: Luma Discover's Browse by Category, and the mocks Jesse said yes to (2026-12-21: "ink icons same colors as
//  lumas", BP app `references/search-browse-by-category/`; 2026-12-31, `references/events-page-scroll/`).
//

import SwiftUI

/// Which circles show, pure so the tests drive them with fixed dates.
enum BrowseByCategory {
    /// Circles a tile on Search already opens (backlog 109, Jesse 2026-12-22: "not being repeated at the top"): the
    /// Sports tile, and the Schools tile for Campus life.
    static let onTiles: Set<String> = ["Sports", "Campus life"]

    /// How far ahead the order counts: the next 60 days, the window of the counts Jesse said yes to (backlog 109).
    static let busyDays: TimeInterval = 60 * 24 * 60 * 60

    /// The circles with an Event not over by `now`, the tiles' aside: the reader's own Interests (`picked`) first
    /// (Jesse, 2026-12-22: "make the persons intrests at the top"), then the most different Events in the next 60 days
    /// first (a repeat counts once, by title), so the order follows the seasons; a tie keeps onboarding's order.
    static func shown(_ events: [DailyEvent], now: Date, picked: [String] = []) -> [InterestPick] {
        let coming = events.filter { !$0.isOver(now) }
        let soon = coming.filter { $0.starts < now.addingTimeInterval(busyDays) }
        let picks = Interests.circles.filter { pick in
            !onTiles.contains(pick.label) && coming.contains { EventCalendar.fits($0, pick) }
        }
        let counts: [Int] = picks.map { pick in
            Set(soon.filter { EventCalendar.fits($0, pick) }.map { $0.item.title.lowercased() }).count
        }
        let mine: [Bool] = picks.map { $0.isOn(in: picked) }
        // Swift's sort is stable, so a tie keeps onboarding's order.
        return picks.indices.sorted { mine[$0] != mine[$1] ? mine[$0] : counts[$0] > counts[$1] }.map { picks[$0] }
    }

    /// Each circle's symbol and colour, by its label: Luma's seven colours over the ten that show (the mock).
    static let looks: [String: (symbol: String, color: Color)] = [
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

/// The two rows: the first half on top, the rest under, busiest first.
struct BrowseRows: View {
    let picks: [InterestPick]
    let picked: InterestPick?
    let tap: (InterestPick) -> Void

    var body: some View {
        let top = Self.top(picks.count)
        ScrollView(.horizontal, showsIndicators: false) {
            VStack(alignment: .leading, spacing: BrowseMetric.gap) {
                row(picks.prefix(top))
                row(picks.dropFirst(top))
            }
        }
        .contentMargins(.horizontal, SearchMetric.side, for: .scrollContent)
        .accessibilityIdentifier("events-categories")
    }

    /// How many of the bars are in the top row.
    static func top(_ count: Int) -> Int { (count + 1) / 2 }

    private func row(_ picks: ArraySlice<InterestPick>) -> some View {
        HStack(spacing: BrowseMetric.gap) {
            ForEach(picks) { pick in BrowseChip(pick: pick, on: pick == picked) { tap(pick) } }
        }
    }
}

private struct BrowseChip: View {
    let pick: InterestPick
    let on: Bool
    let tap: () -> Void

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: BrowseMetric.chipCorner, style: .continuous)
        Button(action: tap) {
            HStack(spacing: BrowseMetric.wordGap) {
                if let look = BrowseByCategory.looks[pick.label] {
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
                    .foregroundStyle(on ? Hue.paper : Hue.ink)
                    .lineLimit(1)
            }
            .padding(.leading, BrowseMetric.symbolLead)
            .padding(.trailing, BrowseMetric.wordTrail)
            .frame(minHeight: BrowseMetric.chipHeight)
            .background(shape.fill(on ? Hue.ink : Hue.surface))
            .overlay(shape.strokeBorder(on ? Hue.ink : Hue.hairline, lineWidth: BrowseMetric.chipEdge))
            // The tap reaches 2 pt past the 40 pt chip to Apple's 44; the rows are 8 pt apart, so no two overlap.
            .contentShape(shape.inset(by: -(PageMetric.tapMin - BrowseMetric.chipHeight) / 2))
        }
        .buttonStyle(.press(.squish))
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}
