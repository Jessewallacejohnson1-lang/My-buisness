//
//  InsightsParts.swift
//  Block Party — the three Insights tabs and one Event's or News story's numbers (BP app business-accounts 11), in
//  Instagram's order and Shopify's look (`references/insights/shopify.html`).
//

import SwiftUI

private typealias M = InsightsSize

/// Shopify's row of numbers under the days pill: the picked one is dark and the line below draws it.
struct InsightsNumbers: View {
    let read: Insights
    @Binding var metric: InsightsMetric

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: 28) {
                    ForEach(InsightsMetric.allCases) { m in
                        Button {
                            guard m != metric else { return }
                            Haptics.selection()
                            metric = m
                        } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(m.rawValue).font(.inter(14, .semibold))
                                Text(m.words(read.now)).font(.inter(17, .bold)).monospacedDigit()
                            }
                            .foregroundStyle(m == metric ? Hue.insightsInk : Hue.insightsFaint)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.press(.squish))
                        .accessibilityAddTraits(m == metric ? .isSelected : [])
                    }
                }
                .padding(.horizontal, M.inset)
            }
            .padding(.horizontal, -M.inset)
            .padding(.top, M.inset)
            InsightsLine(series: metric.series(read), before: metric.before(read),
                         start: InsightsWords.date(read.start), name: "\(metric.rawValue) by day")
                .padding(.top, 10)
                .animation(.smooth(duration: 0.25), value: metric)
            HStack(spacing: 16) {
                legend(InsightsWords.range(read), opacity: 1)
                legend("Period before", opacity: 0.45)
            }
            .padding(.top, 4)
        }
    }

    private func legend(_ words: String, opacity: Double) -> some View {
        HStack(spacing: 6) {
            Circle().fill(Hue.insightsCyan.opacity(opacity)).frame(width: 8, height: 8)
            Text(words).font(.inter(13)).foregroundStyle(Hue.insightsQuiet)
        }
    }
}

/// Overview: under the numbers, a card for each of Instagram's parts.
struct InsightsOverview: View {
    let read: Insights
    let place: SearchItem?
    @Binding var metric: InsightsMetric
    let seeAll: () -> Void

    private var now: Insights.Totals { read.now }
    private var before: Insights.Totals? { read.before }

    var body: some View {
        VStack(spacing: 0) {
            InsightsCard(title: "Views by content type") {
                InsightsValue(words: "\(now.views)", change: InsightsWords.change(now.views, before?.views))
                let most = Double(max(now.eventViews, now.newsViews, 1))
                InsightsBar(label: "Events", value: Double(now.eventViews), of: most, words: "\(now.eventViews)")
                InsightsBar(label: "News", value: Double(now.newsViews), of: most, words: "\(now.newsViews)",
                            tint: Hue.insightsPurple)
            }
            InsightsCard(title: "Top content by views") {
                let top = read.items.filter { $0.views > 0 }.prefix(4)
                if top.isEmpty {
                    Text("Nothing seen in these days yet.")
                        .font(.inter(15)).foregroundStyle(Hue.insightsQuiet).padding(.top, 12)
                }
                ForEach(Array(top)) { item in
                        NavigationLink(value: InsightsItemRoute(item: item)) {
                            HStack(spacing: 12) {
                                InsightsThumb(image: item.image, place: place)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.title).font(.inter(15, .medium)).foregroundStyle(Hue.insightsInk)
                                        .lineLimit(1)
                                    Text("\(InsightsWords.day(item.day)) · \(item.isEvent ? "Event" : "News")")
                                        .font(.inter(13)).foregroundStyle(Hue.insightsQuiet)
                                }
                                Spacer(minLength: 8)
                                Text("\(item.views)").font(.inter(15, .semibold)).foregroundStyle(Hue.insightsInk)
                                    .monospacedDigit()
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.press(.row))
                        .padding(.top, 12)
                }
                Button(action: seeAll) {
                    Text("See all")
                        .font(.inter(15, .medium))
                        .foregroundStyle(Hue.insightsInk)
                        .frame(maxWidth: .infinity)
                        .frame(height: M.pill)
                        .background(Hue.insightsFill, in: RoundedRectangle(cornerRadius: M.pillCorner))
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.press(.squish))
                .padding(.top, 14)
            }
            InsightsCard(title: "Interactions") {
                InsightsValue(words: "\(now.interactions)",
                              change: InsightsWords.change(now.interactions, before?.interactions))
                InsightsBreakdown(rows: [("Hearts", "\(now.hearts)"), ("Comments", "\(now.comments)"),
                                         ("Shares", "\(now.shares)"), ("Going", "\(now.going)"),
                                         ("People who interacted", "\(now.engaged)")])
            }
            InsightsCard(title: "Page activity") {
                let total = now.pageVisits + now.linkTaps + now.directions
                InsightsValue(words: "\(total)", change: InsightsWords.change(total, before.map {
                    $0.pageVisits + $0.linkTaps + $0.directions }))
                InsightsBreakdown(rows: [("Page visits", "\(now.pageVisits)"), ("Link taps", "\(now.linkTaps)"),
                                         ("Directions", "\(now.directions)")])
            }
        }
    }
}

/// Content: every Event and News seen or acted on, as Shopify's table rows, in the chip's order.
struct InsightsContent: View {
    let read: Insights
    let place: SearchItem?
    let sort: InsightsSort

    var body: some View {
        let rows = sort.sorted(read.items)
        VStack(spacing: 0) {
            HStack {
                Text("Event or News")
                Spacer()
                Text(sort == .latest || sort == .views ? "Views" : sort.rawValue)
            }
            .font(.inter(13, .medium))
            .foregroundStyle(Hue.insightsQuiet)
            .padding(.horizontal, M.inset)
            .padding(.top, M.inset)
            .padding(.bottom, 6)
            if rows.isEmpty {
                Text("Nothing seen in these days yet.")
                    .font(.inter(15)).foregroundStyle(Hue.insightsQuiet).padding(.top, 24)
            }
            LazyVStack(spacing: 0) {
                ForEach(rows) { item in
                    NavigationLink(value: InsightsItemRoute(item: item)) { row(item) }
                        .buttonStyle(.press(.row))
                }
            }
            .background(Hue.insightsCard)
            .clipShape(RoundedRectangle(cornerRadius: M.card))
        }
        .sensoryFeedback(.selection, trigger: sort)
    }

    private func row(_ item: Insights.Item) -> some View {
        HStack(spacing: 12) {
            InsightsThumb(image: item.image, place: place)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.title).font(.inter(15, .semibold)).foregroundStyle(Hue.insightsInk).lineLimit(1)
                HStack(spacing: 10) {
                    Text(InsightsWords.day(item.day))
                    count("heart", item.hearts)
                    count("bubble.right", item.comments)
                    if item.isEvent { count("calendar.badge.checkmark", item.going) }
                }
                .font(.inter(13))
                .foregroundStyle(Hue.insightsQuiet)
            }
            Spacer(minLength: 8)
            Text("\(column(item))")
                .font(.inter(15, .semibold)).foregroundStyle(Hue.insightsInk).monospacedDigit()
                .frame(minWidth: 44, alignment: .trailing)
        }
        .padding(.horizontal, M.inset)
        .frame(minHeight: M.contentRow)
        .overlay(alignment: .bottom) { Hue.insightsHair.frame(height: 1) }
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(item.title), \(InsightsWords.day(item.day)), \(item.views) views, \(item.hearts) hearts, "
                            + "\(item.comments) comments" + (item.isEvent ? ", \(item.going) going" : ""))
    }

    private func column(_ item: Insights.Item) -> Int {
        switch sort {
        case .latest, .views: item.views
        case .hearts: item.hearts
        case .going: item.going
        case .comments: item.comments
        }
    }

    private func count(_ symbol: String, _ n: Int) -> some View {
        HStack(spacing: 3) { Image(systemName: symbol).font(.inter(11, .medium)); Text("\(n)").monospacedDigit() }
    }
}

/// Audience: Instagram's parts, each a "—" until 100 people follow (Jesse's yes, Launch grill Q23).
struct InsightsAudience: View {
    let read: Insights

    var body: some View {
        let audience = read.audience
        VStack(spacing: 0) {
            InsightsCard(title: "Followers") {
                InsightsValue(words: "\(read.followers)",
                              change: audience == nil ? nil : InsightsWords.change(
                                read.now.netFollowers, read.before?.netFollowers))
                Text("\(InsightsWords.signed(read.now.netFollowers)) in the last \(read.days) days")
                    .font(.inter(13)).foregroundStyle(Hue.insightsQuiet).padding(.top, 2)
                if let audience {
                    // At 100 followers the growth line and the follows sit here, as the approved page drew them.
                    InsightsLine(series: InsightsWords.growth(audience, followers: read.followers), before: nil,
                                 start: InsightsWords.date(read.start), height: 90, axes: false, tight: true,
                                 name: "Follower growth over time")
                        .padding(.top, 10)
                    InsightsBreakdown(rows: [("Follows", "\(audience.follows)"), ("Unfollows", "\(audience.unfollows)")])
                } else {
                    HStack(spacing: 10) {
                        Image(systemName: "lock").font(.inter(15, .medium))
                        Text("The parts below show at 100 followers. You have \(read.followers).")
                    }
                    .font(.inter(13))
                    .foregroundStyle(Hue.insightsQuiet)
                    .padding(.vertical, 10)
                    .padding(.horizontal, 12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Hue.insightsFill, in: RoundedRectangle(cornerRadius: M.pillCorner))
                    .padding(.top, 12)
                }
            }
            if audience == nil {
                InsightsCard(title: "Follower growth over time") {
                    InsightsValue(words: "", big: false)
                    InsightsLine(series: Array(repeating: 0, count: read.byDay.count), before: nil, start: nil,
                                 height: 90, axes: false, empty: true)
                }
            }
            InsightsCard(title: "Gender") {
                HStack(spacing: 22) {
                    ring(women: audience?.women, men: audience?.men)
                    VStack(alignment: .leading, spacing: 4) {
                        key("Women", audience?.women, Hue.insightsCyan)
                        key("Men", audience?.men, Hue.insightsPurple)
                    }
                    .font(.inter(13))
                }
                .padding(.top, 12)
            }
            InsightsCard(title: "Age range") {
                ForEach(Array(InsightsWords.ages.enumerated()), id: \.offset) { i, age in
                    let share = audience?.ages[safe: i]
                    InsightsBar(label: age, value: share ?? 0, of: max(audience?.ages.max() ?? 1, 1),
                                words: share.map { "\(Int($0))%" } ?? "—")
                }
            }
            InsightsCard(title: "Follower active times") {
                if let audience, let busiest = InsightsWords.busiest(audience.activeTimes, days: audience.activeDays) {
                    Text(busiest).font(.inter(15, .semibold)).foregroundStyle(Hue.insightsInk).padding(.top, 8)
                    let most = Double(audience.activeTimes.max() ?? 1)
                    HStack(alignment: .bottom, spacing: 6) {
                        ForEach(Array(audience.activeTimes.enumerated()), id: \.offset) { _, n in
                            UnevenRoundedRectangle(topLeadingRadius: 3, topTrailingRadius: 3)
                                .fill(Hue.insightsCyan)
                                .frame(height: max(2, 90 * Double(n) / most))
                        }
                    }
                    .frame(height: 90, alignment: .bottom)
                    .padding(.top, 10)
                    // Each label under the bar its hour starts: 12 AM, 6 AM, 12 PM and 6 PM are bars 1, 3, 5 and 7.
                    HStack(spacing: 6) {
                        ForEach(0..<8, id: \.self) { i in
                            Text(i % 2 == 0 ? ["12 AM", "6 AM", "12 PM", "6 PM"][i / 2] : "")
                                .fixedSize()
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    .font(.inter(12)).foregroundStyle(Hue.insightsQuiet).padding(.top, 4)
                } else {
                    InsightsValue(words: "", big: false)
                }
            }
        }
    }

    private func ring(women: Double?, men: Double?) -> some View {
        ZStack {
            ZStack {
                Circle().stroke(Hue.insightsHair, lineWidth: M.ringLine)
                if let women, let men {
                    Circle().trim(from: 0, to: max(0, women / 100 - 0.005))
                        .stroke(Hue.insightsCyan, lineWidth: M.ringLine)
                    Circle().trim(from: women / 100, to: max(women / 100, (women + men) / 100 - 0.005))
                        .stroke(Hue.insightsPurple, lineWidth: M.ringLine)
                }
            }
            // From twelve o'clock, as Shopify's ring starts.
            .rotationEffect(.degrees(-90))
            Text(women == nil ? "—" : "\(read.followers)")
                .font(.inter(17, .bold))
                .foregroundStyle(women == nil ? Hue.insightsFaint : Hue.insightsInk)
        }
        .frame(width: M.ring - M.ringLine, height: M.ring - M.ringLine)
        .padding(M.ringLine / 2)
        .accessibilityHidden(true)
    }

    private func key(_ words: String, _ share: Double?, _ tint: Color) -> some View {
        HStack(spacing: 6) {
            if share != nil { RoundedRectangle(cornerRadius: 2).fill(tint).frame(width: 9, height: 9) }
            Text("\(words) \(share.map { "\(Int($0))%" } ?? "—")")
                .foregroundStyle(share == nil ? Hue.insightsQuiet : Hue.insightsInk)
        }
    }
}

private extension Array {
    subscript(safe i: Int) -> Element? { indices.contains(i) ? self[i] : nil }
}

/// One Event's or News story's numbers, all time: from a row in Content or Top content (07's Event insights, plus
/// Opens).
struct InsightsItemPage: View {
    let item: Insights.Item
    @Environment(\.dismiss) private var dismiss
    @Environment(OwnerModel.self) private var owner
    @Environment(SearchModel.self) private var search

    /// Your Place's Search item, for its logo where the item has no picture.
    private var place: SearchItem? {
        owner.linked.flatMap { mine in mine.kind == "page" ? nil : search.items.first { $0.entryId == mine.target } }
    }

    var body: some View {
        InsightsFrame(title: item.isEvent ? "Event insights" : "News insights", back: { dismiss() }) {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 0) {
                    HStack(spacing: 14) {
                        InsightsThumb(image: item.image, place: place, side: 64, corner: 10)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.title).font(.inter(17, .semibold)).foregroundStyle(Hue.insightsInk)
                            Text("\(InsightsWords.when(item)) · All time")
                                .font(.inter(13)).foregroundStyle(Hue.insightsQuiet)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(M.inset)
                    .background(Hue.insightsCard,
                                in: UnevenRoundedRectangle(bottomLeadingRadius: M.card, bottomTrailingRadius: M.card))
                    InsightsCard(title: "Views") { InsightsValue(words: "\(item.viewsAll)") }
                    InsightsCard(title: "People reached") { InsightsValue(words: "\(item.peopleAll)") }
                    InsightsCard(title: "Interactions") {
                        InsightsValue(words: "\(item.hearts + item.comments + item.shares + item.going)")
                        InsightsBreakdown(rows: [("Hearts", "\(item.hearts)"), ("Comments", "\(item.comments)"),
                                                 ("Shares", "\(item.shares)")]
                                          + (item.isEvent ? [("Going", "\(item.going)")] : []))
                    }
                    InsightsCard(title: "Opens") { InsightsValue(words: "\(item.opens)") }
                }
                .padding(.bottom, 40)
            }
        }
        .onAppear { AppearanceStore.shared.releaseClock() }
    }
}

/// The strip under the name on your own Place or Organizer page (07's screen 6, Check-in 1's page): Insights and the
/// people reached in the last 30 days; a tap opens Insights.
struct InsightsStrip: View {
    let mine: OwnerModel.Mine
    @Environment(OwnerModel.self) private var owner
    @State private var people: Int?

    var body: some View {
        NavigationLink(value: InsightsRoute()) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("Insights").font(.sansSemibold(15)).foregroundStyle(Hue.ink)
                    Text(people.map { "\($0) \($0 == 1 ? "person" : "people") reached in the last 30 days" } ?? " ")
                        .font(.sans(14))
                        .foregroundStyle(Hue.inkSecondary)
                        .contentTransition(.numericText())
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.sansSemibold(14)).foregroundStyle(Hue.inkSecondary)
            }
            .padding(.vertical, 11)
            .padding(.horizontal, 14)
            .background(Hue.fill, in: RoundedRectangle(cornerRadius: Radius.tile))
            .contentShape(Rectangle())
        }
        .buttonStyle(.press(.squish))
        .accessibilityHint("Opens your Insights")
        .task {
            let reach = try? await InsightsAPI(db: owner.api.db).reach(mine)
            withAnimation(Motion.smooth) { people = reach }
        }
    }
}
