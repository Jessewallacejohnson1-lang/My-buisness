//
//  InsightsParts.swift
//  Block Party — the three Insights tabs and one Event's or News story's numbers (BP app business-accounts 11), in
//  Instagram's order and parts, in Block Party's look (business-accounts 25, `references/insights-bp-look/mock.html`).
//

import SwiftUI

private typealias M = InsightsSize

/// Instagram's number cards under the days pill: the picked one has an ink edge and the line below draws it.
struct InsightsNumbers: View {
    let read: Insights
    @Binding var metric: InsightsMetric

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: M.cardGap) {
                    ForEach(InsightsMetric.allCases) { m in
                        Button {
                            guard m != metric else { return }
                            Haptics.selection()
                            metric = m
                        } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                Text(m.rawValue).font(.sans(15)).foregroundStyle(Hue.inkSecondary)
                                Text(m.words(read.now)).font(.sansBold(24)).foregroundStyle(Hue.ink).monospacedDigit()
                            }
                            .padding(.horizontal, 14)
                            .frame(minWidth: M.card.width, minHeight: M.card.height, alignment: .leading)
                            .background(Hue.fill, in: RoundedRectangle(cornerRadius: M.cardCorner))
                            .overlay {
                                if m == metric { RoundedRectangle(cornerRadius: M.cardCorner).strokeBorder(Hue.ink, lineWidth: 2) }
                            }
                            .contentShape(RoundedRectangle(cornerRadius: M.cardCorner))
                        }
                        .buttonStyle(.press(.squish))
                        .accessibilityAddTraits(m == metric ? .isSelected : [])
                    }
                }
                .padding(.horizontal, M.inset)
            }
            .padding(.horizontal, -M.inset)
            .padding(.top, M.inset)
            InsightsChange(change: InsightsWords.change(metric.value(read.now), read.before.map(metric.value)).map(Double.init),
                           read: read)
                .padding(.top, 14)
            InsightsLine(series: metric.series(read), before: metric.before(read),
                         start: InsightsWords.date(read.start), name: "\(metric.rawValue) by day")
                .padding(.top, 14)
                .animation(.smooth(duration: 0.25), value: metric)
        }
    }
}

/// Overview: the cards and the line, then each of Instagram's parts under a grey band.
struct InsightsOverview: View {
    let read: Insights
    let place: SearchItem?
    @Binding var metric: InsightsMetric
    let seeAll: () -> Void

    private var now: Insights.Totals { read.now }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            InsightsNumbers(read: read, metric: $metric)
            InsightsPart(title: "Views by content type") {
                InsightsRow(label: "People reached", value: "\(now.people)")
                Hue.hairline.frame(height: 1).padding(.bottom, 6)
                let all = Double(max(now.views, 1))
                InsightsBar(label: "Events", share: Double(now.eventViews) / all, words: "\(now.eventViews)")
                InsightsBar(label: "News", share: Double(now.newsViews) / all, words: "\(now.newsViews)",
                            tint: Hue.inkSecondary)
            }
            InsightsPart(title: "Top content by views") {
                Button("See all", action: seeAll)
                    .font(.sans(15))
                    .foregroundStyle(Hue.inkSecondary)
                    .buttonStyle(.press(.dim))
                    .frame(minHeight: PageMetric.tapMin)
            } content: {
                let top = read.items.filter { $0.views > 0 }.prefix(4)
                if top.isEmpty {
                    Text("Nothing seen in these days yet.")
                        .font(.sans(15)).foregroundStyle(Hue.inkSecondary).padding(.top, 6)
                }
                // Scrolls, as the cards do: four tiles are wider than a 393 pt phone's column.
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(Array(top)) { item in
                            NavigationLink(value: InsightsItemRoute(item: item)) { tile(item) }
                                .buttonStyle(.press(item.image != nil ? .picture(corner: M.tileCorner) : .squish))
                                .accessibilityLabel("\(item.title), \(item.views) views")
                        }
                    }
                    .padding(.horizontal, M.inset)
                }
                .scrollClipDisabled()
                .padding(.horizontal, -M.inset)
                .padding(.top, 6)
            }
            InsightsPart(title: "Interactions") {
                Text("\(now.interactions)").font(.displaySemi(17)).foregroundStyle(Hue.ink).monospacedDigit()
            } content: {
                InsightsRow(label: "Hearts", value: "\(now.hearts)", symbol: "heart")
                InsightsRow(label: "Comments", value: "\(now.comments)", symbol: "bubble.right")
                InsightsRow(label: "Shares", value: "\(now.shares)", symbol: "paperplane")
                InsightsRow(label: "Going", value: "\(now.going)", symbol: "calendar.badge.checkmark")
                InsightsRow(label: "People who interacted", value: "\(now.engaged)")
            }
            InsightsPart(title: "Page activity") {
                Text("\(now.pageVisits + now.linkTaps + now.directions)")
                    .font(.displaySemi(17)).foregroundStyle(Hue.ink).monospacedDigit()
            } content: {
                InsightsRow(label: "Page visits", value: "\(now.pageVisits)")
                InsightsRow(label: "Link taps", value: "\(now.linkTaps)")
                InsightsRow(label: "Directions", value: "\(now.directions)")
            }
        }
    }

    /// Instagram's top content picture: its views on it, under an eye.
    private func tile(_ item: Insights.Item) -> some View {
        InsightsThumb(image: item.image, place: place, size: M.tile, corner: M.tileCorner)
            .overlay(alignment: .bottomLeading) {
                HStack(spacing: 3) {
                    Image(systemName: "eye")
                    Text("\(item.views)").monospacedDigit()
                }
                .font(.sansSemibold(13))
                // Ink on the logo's white tile; white with a shade on a photo.
                .foregroundStyle(item.image == nil ? Hue.ink : .white)
                .shadow(color: .black.opacity(item.image == nil ? 0 : 0.6), radius: 3, y: 1)
                .padding(6)
            }
    }
}

/// Content: every Event and News seen or acted on, Instagram's rows, in the chip's order.
struct InsightsContent: View {
    let read: Insights
    let place: SearchItem?
    let sort: InsightsSort

    var body: some View {
        let rows = sort.sorted(read.items)
        VStack(spacing: 0) {
            if rows.isEmpty {
                Text("Nothing seen in these days yet.")
                    .font(.sans(15)).foregroundStyle(Hue.inkSecondary).padding(.top, 24)
            }
            LazyVStack(spacing: 0) {
                ForEach(rows) { item in
                    NavigationLink(value: InsightsItemRoute(item: item)) { row(item) }
                        // A row keeps its size and only its picture grows (taste.md 2026-12-02).
                        .buttonStyle(.press(item.image != nil ? .picture(corner: 0) : .row))
                }
            }
            .padding(.top, 6)
        }
        .sensoryFeedback(.selection, trigger: sort)
    }

    private func row(_ item: Insights.Item) -> some View {
        HStack(spacing: 12) {
            InsightsThumb(image: item.image, place: place)
            VStack(alignment: .leading, spacing: 1) {
                Text(item.title).font(.sansSemibold(15)).foregroundStyle(Hue.ink).lineLimit(1)
                Text("\(InsightsWords.day(item.day)) · \(item.isEvent ? "Event" : "News")")
                    .font(.sans(14)).foregroundStyle(Hue.inkSecondary)
                HStack(spacing: 12) {
                    count("heart", item.hearts)
                    count("bubble.right", item.comments)
                    count("paperplane", item.shares)
                    if item.isEvent { count("calendar.badge.checkmark", item.going) }
                }
                .font(.sans(14))
                .foregroundStyle(Hue.ink)
                .fixedSize()
                .padding(.top, 3)
            }
            // The words take the row's room before the spacer, so a title runs to the number.
            .layoutPriority(1)
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 0) {
                Text("\(column(item))").font(.sansBold(20)).foregroundStyle(Hue.ink).monospacedDigit()
                Text(sort == .latest ? InsightsSort.views.rawValue : sort.rawValue)
                    .font(.sans(14)).foregroundStyle(Hue.inkSecondary)
            }
        }
        .frame(minHeight: M.contentRow)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(item.title), \(InsightsWords.day(item.day)), \(item.views) views, \(item.hearts) hearts, "
                            + "\(item.comments) comments, \(item.shares) shares" + (item.isEvent ? ", \(item.going) going" : ""))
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
        HStack(spacing: 3) { Image(systemName: symbol); Text("\(n)").monospacedDigit() }
    }
}

/// Audience: Instagram's parts, each a "—" until 100 people follow (Jesse's yes, Launch grill Q23).
struct InsightsAudience: View {
    let read: Insights

    var body: some View {
        let audience = read.audience
        VStack(alignment: .leading, spacing: 0) {
            Text("Followers")
                .font(.display(22))
                .foregroundStyle(Hue.ink)
                .accessibilityAddTraits(.isHeader)
                .padding(.top, M.partGap)
            Text("\(read.followers)")
                .font(.sansBold(34)).foregroundStyle(Hue.ink).monospacedDigit()
                .padding(.top, 6)
            if audience != nil {
                InsightsChange(change: InsightsWords.followerChange(read.followers, net: read.now.netFollowers),
                               read: read, tenths: true)
            } else {
                Text("\(InsightsWords.signed(read.now.netFollowers)) in the last \(read.days) days")
                    .font(.sans(15)).foregroundStyle(Hue.inkSecondary)
                HStack(spacing: 12) {
                    Image(systemName: "lock")
                        .font(.sans(15))
                        .frame(width: M.lockCircle, height: M.lockCircle)
                        .background(Hue.paper, in: Circle())
                    Text("Shows at 100 followers. You have \(read.followers).").font(.sans(15))
                    Spacer(minLength: 0)
                }
                .foregroundStyle(Hue.ink)
                .padding(.vertical, 12)
                .padding(.horizontal, 14)
                .background(Hue.fill, in: RoundedRectangle(cornerRadius: M.cardCorner))
                .padding(.top, 14)
            }
            InsightsPart(title: "Follower growth over time", band: false) {
                if let audience {
                    InsightsLine(series: InsightsWords.growth(audience, followers: read.followers), before: nil,
                                 start: InsightsWords.date(read.start), height: 110, axes: false, tight: true,
                                 name: "Follower growth over time")
                        .padding(.top, 6)
                    HStack(spacing: 18) {
                        Text("Follows \(Text("\(audience.follows)").fontWeight(.semibold))")
                        Text("Unfollows \(Text("\(audience.unfollows)").fontWeight(.semibold))")
                    }
                    .font(.sans(15)).foregroundStyle(Hue.ink).monospacedDigit()
                    .padding(.top, 10)
                } else {
                    InsightsLine(series: Array(repeating: 0, count: read.byDay.count), before: nil, start: nil,
                                 height: 110, axes: false, empty: true, name: "Follower growth over time")
                        .padding(.top, 6)
                }
            }
            InsightsPart(title: "Gender", band: false) {
                InsightsBar(label: "Women", share: (audience?.women ?? 0) / 100, words: percent(audience?.women))
                InsightsBar(label: "Men", share: (audience?.men ?? 0) / 100, words: percent(audience?.men))
            }
            InsightsPart(title: "Age range", band: false) {
                ForEach(Array(InsightsWords.ages.enumerated()), id: \.offset) { i, age in
                    let share = audience?.ages[safe: i]
                    InsightsBar(label: age, share: (share ?? 0) / 100, words: percent(share))
                }
            }
            InsightsPart(title: "Follower active times", band: false) {
                if let audience, let busiest = InsightsWords.busiest(audience.activeTimes, days: audience.activeDays) {
                    let most = Double(max(audience.activeTimes.max() ?? 1, 1))
                    HStack(alignment: .bottom, spacing: 6) {
                        ForEach(Array(audience.activeTimes.enumerated()), id: \.offset) { _, n in
                            UnevenRoundedRectangle(topLeadingRadius: 4, topTrailingRadius: 4)
                                .fill(Hue.ink)
                                .frame(height: max(2, 100 * Double(n) / most))
                        }
                    }
                    .frame(height: 100, alignment: .bottom)
                    .padding(.top, 6)
                    .accessibilityHidden(true)
                    // Each label under the bar its hour starts: 12 AM, 6 AM, 12 PM and 6 PM are bars 1, 3, 5 and 7.
                    HStack(spacing: 6) {
                        ForEach(0..<8, id: \.self) { i in
                            Text(i % 2 == 0 ? ["12 AM", "6 AM", "12 PM", "6 PM"][i / 2] : "")
                                .fixedSize()
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    .font(.sans(13)).foregroundStyle(Hue.inkSecondary).padding(.top, 4)
                    .accessibilityHidden(true)
                    Text("Most active: \(busiest)").font(.sans(15)).foregroundStyle(Hue.inkSecondary).padding(.top, 6)
                } else {
                    Text("—").font(.sans(15)).foregroundStyle(Hue.inkSecondary)
                        .accessibilityLabel("Shows at 100 followers")
                }
            }
        }
    }

    private func percent(_ share: Double?) -> String { share.map { "\(Int($0))%" } ?? "—" }
}

private extension Array {
    subscript(safe i: Int) -> Element? { indices.contains(i) ? self[i] : nil }
}

/// One Event's or News story's numbers, all time: from a row in Content or Top content (07's Event insights, plus
/// Opens).
struct InsightsItemPage: View {
    let item: Insights.Item
    @Environment(OwnerModel.self) private var owner
    @Environment(SearchModel.self) private var search

    /// Your Place's Search item, for its logo where the item has no picture.
    private var place: SearchItem? {
        owner.linked.flatMap { mine in mine.kind == "page" ? nil : search.items.first { $0.entryId == mine.target } }
    }

    var body: some View {
        InsightsFrame(title: item.isEvent ? "Event insights" : "News insights", back: true) {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 14) {
                        InsightsThumb(image: item.image, place: place, size: CGSize(width: 72, height: 90), corner: M.tileCorner)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.title).font(.sansSemibold(17)).foregroundStyle(Hue.ink)
                            Text(InsightsWords.when(item)).font(.sans(15)).foregroundStyle(Hue.inkSecondary)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.top, 10)
                    HStack(spacing: 0) {
                        icon("heart", item.hearts, "hearts")
                        icon("bubble.right", item.comments, "comments")
                        icon("paperplane", item.shares, "shares")
                        if item.isEvent { icon("calendar.badge.checkmark", item.going, "going") }
                    }
                    .padding(.top, M.partGap)
                    Hue.hairline.frame(height: 1).padding(.top, 18).padding(.bottom, 12)
                    Text("Overview").font(.displaySemi(17)).foregroundStyle(Hue.ink)
                        .accessibilityAddTraits(.isHeader)
                        .padding(.bottom, 6)
                    InsightsRow(label: "Views", value: "\(item.viewsAll)")
                    InsightsRow(label: "People reached", value: "\(item.peopleAll)")
                    InsightsRow(label: "Interactions", value: "\(item.hearts + item.comments + item.shares + item.going)")
                    InsightsRow(label: "Opens", value: "\(item.opens)")
                    Text("All time").font(.sans(14)).foregroundStyle(Hue.inkSecondary).padding(.top, 10)
                }
                .padding(.horizontal, M.inset)
                .padding(.bottom, 40)
            }
        }
    }

    private func icon(_ symbol: String, _ n: Int, _ words: String) -> some View {
        VStack(spacing: 4) {
            Image(systemName: symbol).font(.sans(20)).frame(height: M.itemIcon)
            Text("\(n)").font(.sans(16)).monospacedDigit()
        }
        .foregroundStyle(Hue.ink)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(n) \(words)")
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
