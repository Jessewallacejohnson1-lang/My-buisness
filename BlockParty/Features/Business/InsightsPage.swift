//
//  InsightsPage.swift
//  Block Party — a business account's Bp! tab (Jesse, 2026-12-06: "the bp!tab will be the analitics tab"; BP app
//  business-accounts 11): Insights once its Claim is linked, "Waiting for approval" while Jesse checks it. Instagram's
//  Overview, Content and Audience, in its order, drawn as Shopify's analytics (Jesse, 2026-12-08: "copy metas
//  information and layout but use shopifys look and colors and sizing"; `references/insights/shopify.html`): a black
//  top with a white title, a grey sheet, white cards, Inter. Sizes are Shopify's, measured at 1 px = 1/3 pt.
//

import Charts
import SwiftUI

/// Shopify's sizes (`references/insights/shopify.html`, its table "Sizes taken from Shopify").
enum InsightsSize {
    static let headTop: CGFloat = 10
    static let headHeight: CGFloat = 40
    static let headGap: CGFloat = 9
    static let sheetCorner: CGFloat = 20
    static let card: CGFloat = 12
    static let inset: CGFloat = 16
    static let pill: CGFloat = 31
    static let pillCorner: CGFloat = 10
    static let tabHeight: CGFloat = 32
    static let tabCorner: CGFloat = 8
    static let breakdownRow: CGFloat = 39
    static let breakdownCorner: CGFloat = 6
    static let thumb: CGFloat = 40
    static let thumbCorner: CGFloat = 8
    static let contentRow: CGFloat = 64
    static let chart: CGFloat = 170
    static let bar: CGFloat = 10
    static let barCorner: CGFloat = 2
    static let ring: CGFloat = 110
    static let ringLine: CGFloat = 14
    /// Room under the last card for the tab bar.
    static let foot: CGFloat = 120
}

private typealias M = InsightsSize

/// The Bp! tab of a business account.
struct InsightsTab: View {
    /// Search's Places, for the Place's logo where an Event or News has no picture.
    let places: [SearchItem]
    /// Pushed from the strip on your page: a back button in place of the big title.
    var pushed = false
    @Environment(OwnerModel.self) private var owner
    @Environment(\.dismiss) private var dismiss
    @State private var showingAbout = false

    var body: some View {
        InsightsFrame(title: "Insights", back: pushed ? { dismiss() } : nil,
                      info: owner.linked == nil ? nil : { showingAbout = true }) {
            if let mine = owner.linked {
                InsightsBody(mine: mine, place: mine.kind == "page" ? nil : places.first { $0.entryId == mine.target })
            } else {
                waiting
            }
        }
        .environment(\.insightsAbout, $showingAbout)
        .sheet(isPresented: $showingAbout) { InsightsAbout() }
        .onAppear { if pushed { AppearanceStore.shared.releaseClock() } }
    }

    /// The Place or Organizer page waiting, by name.
    private var name: String {
        owner.mine.flatMap { mine in places.first { $0.entryId == mine.target }?.name ?? mine.name } ?? "your business"
    }

    /// The Check-in 1 page's waiting screen (Jesse's yes, 2026-12-07), on Shopify's sheet.
    private var waiting: some View {
        VStack(spacing: 0) {
            Image(systemName: "clock")
                .font(.inter(22, .medium))
                .foregroundStyle(Hue.insightsInk)
                .frame(width: 64, height: 64)
                .background(Hue.insightsCard, in: Circle())
            Text("Waiting for approval")
                .font(.inter(18, .semibold))
                .foregroundStyle(Hue.insightsInk)
                .padding(.top, 16)
            Text("Your Insights open once we confirm \(name) is yours.")
                .font(.inter(15))
                .foregroundStyle(Hue.insightsQuiet)
                .multilineTextAlignment(.center)
                .padding(.top, 6)
        }
        .padding(.horizontal, 40)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// Shopify's frame: the black top with its white title (and a back button on a pushed page), the grey sheet under it.
struct InsightsFrame<Content: View>: View {
    let title: String
    var back: (() -> Void)? = nil
    var info: (() -> Void)? = nil
    @ViewBuilder let content: Content

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 4) {
                if let back {
                    Button(action: back) {
                        HStack(spacing: 4) {
                            Image(systemName: "chevron.left").font(.inter(17, .semibold))
                            Text(title).font(.inter(17, .semibold))
                        }
                        .frame(height: M.headHeight)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.press(.dim))
                    .accessibilityLabel("Back")
                } else {
                    Text(title)
                        .font(.inter(22, .bold))
                        .tracking(-0.3)
                        .accessibilityAddTraits(.isHeader)
                }
                Spacer(minLength: 0)
                if let info {
                    Button(action: info) {
                        Image(systemName: "info.circle")
                            .font(.inter(20, .medium))
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.press(.squish))
                    .accessibilityLabel("About Insights")
                }
            }
            .foregroundStyle(Hue.insightsCard)
            .padding(.leading, M.inset)
            .padding(.trailing, 12)
            .frame(height: M.headHeight)
            .padding(.top, M.headTop)
            .padding(.bottom, M.headGap)

            content
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .background(Hue.insightsSheet)
                .clipShape(UnevenRoundedRectangle(topLeadingRadius: M.sheetCorner, topTrailingRadius: M.sheetCorner))
                .ignoresSafeArea(edges: .bottom)
                // Shopify's sheet is light: its menu and charts too.
                .environment(\.colorScheme, .light)
        }
        .background(Hue.insightsTop.ignoresSafeArea())
        // The clock goes white on the black top, as Shopify's does and a school's page's (TeamPage): the tab lets
        // every hold on a black clock go while it shows; Town and Daily take theirs back when they show again.
        .environment(\.colorScheme, .dark)
        .toolbar(.hidden, for: .navigationBar)
        .onScreen { AppearanceStore.shared.releaseClock() }
    }
}

/// The three tabs, for a linked Place or Organizer page.
private struct InsightsBody: View {
    let mine: OwnerModel.Mine
    let place: SearchItem?
    @Environment(OwnerModel.self) private var owner

    enum Part: String, CaseIterable { case overview = "Overview", content = "Content", audience = "Audience" }

    @State private var part = Part.overview
    @State private var days = 30
    @State private var metric = InsightsMetric.views
    @State private var sort = InsightsSort.views
    @State private var read: Insights?
    @State private var failed = false

    var body: some View {
        ScrollViewReader { scroller in
            ScrollView(showsIndicators: false) {
                VStack(spacing: 0) {
                    top.id("top")
                    if let read {
                        switch part {
                        case .overview: InsightsOverview(read: read, place: place, metric: $metric) { pick(.content, scroller) }
                        case .content: InsightsContent(read: read, place: place, sort: sort)
                        case .audience: InsightsAudience(read: read)
                        }
                    } else if !failed {
                        InsightsSkeleton()
                    } else {
                        Text("No connection. Pull to try again.")
                            .font(.inter(15))
                            .foregroundStyle(Hue.insightsQuiet)
                            .padding(.top, 40)
                    }
                }
                .padding(.bottom, M.foot)
            }
            .refreshable { await load() }
        }
        // No cache: each visit and each days pick reads again, as Daily does.
        .visitTask(id: days) { await load() }
    }

    private func pick(_ to: Part, _ scroller: ScrollViewProxy) {
        Haptics.selection()
        part = to
        scroller.scrollTo("top", anchor: .top)
    }

    private func load() async {
        do {
            read = try await InsightsAPI(db: owner.api.db).read(mine, days: days)
            failed = false
        } catch is CancellationError {
        } catch {
            // Its Claim dropped: the read says so, and the tab goes back to Daily with the account's state.
            if InsightsAPI.refused(error) { await owner.refresh() } else if read == nil { failed = true }
        }
    }

    /// Shopify's white block under the black top: the tabs, the days pill and its dates, and on Content its chips.
    private var top: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 4) {
                ForEach(Part.allCases, id: \.self) { p in
                    Button {
                        guard p != part else { return }
                        Haptics.selection()
                        part = p
                    } label: {
                        Text(p.rawValue)
                            .font(.inter(15, p == part ? .semibold : .medium))
                            .foregroundStyle(p == part ? Hue.insightsInk : Hue.insightsQuiet)
                            .padding(.horizontal, 12)
                            .frame(height: M.tabHeight)
                            .background(p == part ? Hue.insightsFill : .clear, in: RoundedRectangle(cornerRadius: M.tabCorner))
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.press(.squish))
                    .accessibilityAddTraits(p == part ? .isSelected : [])
                }
            }
            HStack(spacing: 8) {
                Menu {
                    Picker("Days", selection: $days) {
                        ForEach(InsightsWords.periods, id: \.self) { Text("Last \($0) days").tag($0) }
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "calendar").font(.inter(13, .medium))
                        Text("Last \(days) days").font(.inter(15, .medium))
                        Image(systemName: "chevron.down").font(.inter(11, .semibold))
                    }
                    .foregroundStyle(Hue.insightsInk)
                    .padding(.horizontal, 10)
                    .frame(height: M.pill)
                    .background(Hue.insightsFill, in: RoundedRectangle(cornerRadius: M.pillCorner))
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .onChange(of: days) { Haptics.selection() }
                if let read {
                    Text(InsightsWords.range(read))
                        .font(.inter(13))
                        .foregroundStyle(Hue.insightsFaint)
                }
            }
            .padding(.top, 6)
            if part == .content {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(InsightsSort.allCases) { s in
                            Button {
                                guard s != sort else { return }
                                Haptics.selection()
                                sort = s
                            } label: {
                                Text(s.rawValue)
                                    .font(.inter(15, .medium))
                                    .foregroundStyle(s == sort ? Hue.insightsCard : Hue.insightsQuiet)
                                    .padding(.horizontal, 12)
                                    .frame(height: M.pill)
                                    .background(s == sort ? Hue.insightsInk : Hue.insightsFill,
                                                in: RoundedRectangle(cornerRadius: M.pillCorner))
                                    .frame(minHeight: 44)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.press(.squish))
                            .accessibilityAddTraits(s == sort ? .isSelected : [])
                        }
                    }
                    .padding(.horizontal, M.inset)
                }
                .padding(.horizontal, -M.inset)
                .padding(.top, 8)
            }
            if part == .overview, let read {
                InsightsNumbers(read: read, metric: $metric)
            }
        }
        .padding(.horizontal, M.inset)
        .padding(.top, M.inset - 6)
        .padding(.bottom, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Hue.insightsCard,
                    in: UnevenRoundedRectangle(bottomLeadingRadius: M.card, bottomTrailingRadius: M.card))
    }
}

private struct AboutKey: EnvironmentKey { static let defaultValue: Binding<Bool> = .constant(false) }
extension EnvironmentValues {
    /// The info button's sheet, which a card title's tap opens too.
    var insightsAbout: Binding<Bool> {
        get { self[AboutKey.self] }
        set { self[AboutKey.self] = newValue }
    }
}

/// What each number counts, in a sheet: the info button's, and every dotted title's.
private struct InsightsAbout: View {
    @Environment(\.dismiss) private var dismiss
    private let rows: [(String, String)] = InsightsMetric.allCases.map { ($0.rawValue, $0.explained) } + [
        ("Views by content type", "Your views split between Events and News."),
        ("Top content", "Your Events and News seen most in the period."),
        ("Link taps", "Taps on your website, Facebook, Instagram or phone."),
        ("Directions", "Taps on Directions on your page."),
        ("Opens", "How many times your Event or News page was opened."),
        ("Audience", "Ages, gender and active times show once 100 people follow you, so nobody can be picked out."),
        ("—", "No earlier period to compare with yet. Insights began counting on Dec 6, 2026."),
    ]

    var body: some View {
        NavigationStack {
            List(rows, id: \.0) { row in
                VStack(alignment: .leading, spacing: 4) {
                    Text(row.0).font(.inter(15, .semibold)).foregroundStyle(Hue.insightsInk)
                    Text(row.1).font(.inter(15)).foregroundStyle(Hue.insightsQuiet)
                }
                .padding(.vertical, 4)
            }
            .listStyle(.plain)
            .navigationTitle("About Insights")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
    }
}

// MARK: - The parts every tab shares

/// A Shopify report card: white, 12 pt corners, 16 inside, 16 below the last.
/// Loading: grey shapes where the numbers, the line and the next card land (LoadingGuardTests).
private struct InsightsSkeleton: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 24) {
                ForEach(0..<3, id: \.self) { _ in
                    VStack(alignment: .leading, spacing: 6) {
                        SkeletonLine(height: 12).frame(width: 64)
                        SkeletonLine(height: 18).frame(width: 36)
                    }
                }
            }
            SkeletonBlock(color: Hue.insightsFill).frame(height: 150).padding(.top, M.inset)
            SkeletonBlock(cornerRadius: M.card, color: Hue.insightsCard).frame(height: 160).padding(.top, M.inset * 2)
        }
        .padding(.horizontal, M.inset)
        .padding(.top, M.inset)
        .shimmering()
        .accessibilityLabel("Loading")
    }
}

struct InsightsCard<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content
    @Environment(\.insightsAbout) private var about

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Shopify's dotted title: a tap explains the numbers.
            Button { about.wrappedValue = true } label: {
                Text(title)
                    .font(.inter(15, .semibold))
                    .foregroundStyle(Hue.insightsInk)
                    .padding(.bottom, 5)
                    .overlay(alignment: .bottom) {
                        Line().stroke(Hue.insightsDots, style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [0.1, 4]))
                            .frame(height: 2)
                    }
            }
            .buttonStyle(.press(.dim))
            .accessibilityHint("Explains the numbers")
            content
        }
        .padding(M.inset)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Hue.insightsCard, in: RoundedRectangle(cornerRadius: M.card))
        .padding(.top, M.inset)
    }

    private struct Line: Shape {
        func path(in rect: CGRect) -> Path {
            Path { $0.move(to: CGPoint(x: rect.minX + 1, y: rect.midY)); $0.addLine(to: CGPoint(x: rect.maxX, y: rect.midY)) }
        }
    }
}

/// A big number and its change: Shopify's grey "—" until there is a period before, then a green ↗ or a grey ↘.
struct InsightsValue: View {
    let words: String
    var change: Int? = nil
    var big = true

    var body: some View {
        HStack(spacing: 8) {
            Text(words).font(.inter(big ? 17 : 15, big ? .bold : .semibold)).foregroundStyle(Hue.insightsInk)
            if let change {
                Text("\(change >= 0 ? "↗" : "↘") \(abs(change))%")
                    .font(.inter(13, .semibold))
                    .foregroundStyle(change >= 0 ? Hue.insightsRise : Hue.insightsQuiet)
            } else {
                Text("—").font(.inter(15, .medium)).foregroundStyle(Hue.insightsFaint)
                    .accessibilityLabel("No change to compare yet")
            }
        }
        .padding(.top, 8)
        .monospacedDigit()
    }
}

/// Shopify's breakdown rows: names in link blue, every other row shaded.
struct InsightsBreakdown: View {
    let rows: [(String, String)]

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.offset) { i, row in
                HStack {
                    Text(row.0).foregroundStyle(Hue.insightsLink)
                    Spacer()
                    Text(row.1).font(.inter(15, .semibold)).foregroundStyle(Hue.insightsInk).monospacedDigit()
                }
                .font(.inter(15, .medium))
                .padding(.horizontal, 6)
                .frame(height: M.breakdownRow)
                .background(i % 2 == 1 ? Hue.insightsShade : .clear, in: RoundedRectangle(cornerRadius: M.breakdownCorner))
                .accessibilityElement(children: .combine)
            }
        }
        .padding(.top, 10)
    }
}

/// One labelled bar: Shopify's cyan, or purple for the second kind.
struct InsightsBar: View {
    let label: String
    let value: Double
    let of: Double
    let words: String
    var tint = Hue.insightsCyan

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(.inter(13)).foregroundStyle(Hue.insightsQuiet)
            GeometryReader { proxy in
                HStack(spacing: 8) {
                    RoundedRectangle(cornerRadius: M.barCorner)
                        .fill(value > 0 ? tint : Hue.insightsHair)
                        .frame(width: max(2, (proxy.size.width - 44) * (of > 0 ? value / of : 0)), height: M.bar)
                    Text(words).font(.inter(13)).foregroundStyle(value > 0 ? Hue.insightsInk : Hue.insightsFaint)
                        .monospacedDigit()
                }
            }
            .frame(height: 16)
        }
        .padding(.top, 10)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(label), \(words)")
    }
}

/// An Event's or News story's picture, else the Place's logo, 40 pt with 8 pt corners.
struct InsightsThumb: View {
    let image: String?
    /// The Place's Search item, for its logo; nil for an Organizer's page.
    let place: SearchItem?
    var side = M.thumb
    var corner = M.thumbCorner

    var body: some View {
        Group {
            if let url = image.flatMap(URL.init(string:)) {
                FeedCardURLPhoto(url: url, loadingFill: Hue.insightsFill)
            } else if let place {
                PlaceMark(item: place, side: side * 0.78)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Hue.insightsCard)
            } else {
                Hue.insightsFill
            }
        }
        .frame(width: side, height: side)
        .clipShape(RoundedRectangle(cornerRadius: corner))
        .overlay(RoundedRectangle(cornerRadius: corner).strokeBorder(Hue.insightsHair, lineWidth: 1))
        .accessibilityHidden(true)
    }
}

/// The line by day with the period before dotted under it (Shopify's Home chart), or flat when there is none.
struct InsightsLine: View {
    let series: [Int]
    let before: [Int]?
    let start: Date?
    var height = M.chart
    var axes = true
    /// Only the grid and the dotted line: a part still waiting for 100 followers.
    var empty = false
    /// The scale from the line's own lowest to its highest, not from 0: a running total of followers.
    var tight = false
    /// What it draws, for VoiceOver.
    var name = "By day"

    private var top: Int {
        let most = max(series.max() ?? 0, before?.max() ?? 0)
        return most <= 2 ? 2 : Int((Double(most) / 5).rounded(.up)) * 5
    }

    /// The three lines: 0, half and the top; tight, the line's lowest less one, the middle and its highest plus one.
    private var grid: [Double] {
        let lo = tight ? Double((series.min() ?? 0) - 1) : 0, hi = tight ? Double((series.max() ?? 0) + 1) : Double(top)
        return [lo, (lo + hi) / 2, hi]
    }

    var body: some View {
        Chart {
            ForEach(Array((tight ? [] : before ?? series.map { _ in 0 }).enumerated()), id: \.offset) { i, v in
                LineMark(x: .value("Day", i), y: .value("Before", v), series: .value("Line", "before"))
                    .foregroundStyle(Hue.insightsCyan.opacity(0.55))
                    .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round, dash: [2, 4]))
            }
            ForEach(Array((empty ? [] : series).enumerated()), id: \.offset) { i, v in
                LineMark(x: .value("Day", i), y: .value("Now", v), series: .value("Line", "now"))
                    .foregroundStyle(Hue.insightsCyan)
                    .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
            }
        }
        .chartYScale(domain: grid[0]...grid[2])
        .chartXScale(domain: 0...max(1, series.count - 1))
        .chartYAxis {
            // Shopify's three lines: 0, half and the top ("7.5" when the top is 15).
            AxisMarks(position: .leading, values: grid) { value in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 1)).foregroundStyle(Hue.insightsHair)
                if axes, let v = value.as(Double.self) {
                    AxisValueLabel { Text(v.formatted(.number.precision(.fractionLength(0...1))))
                        .font(.inter(12)).foregroundStyle(Hue.insightsQuiet) }
                }
            }
        }
        .chartXAxis {
            if axes {
                // The first day, the middle one and the last, each kept inside the chart as Shopify's are.
                let last = series.count - 1
                AxisMarks(values: [0, last / 2, last]) { value in
                    if let i = value.as(Int.self) {
                        AxisValueLabel(anchor: i == 0 ? .topLeading : i == last ? .topTrailing : .top) {
                            Text(label(i)).font(.inter(12)).foregroundStyle(Hue.insightsQuiet)
                        }
                    }
                }
            }
        }
        .frame(height: height)
        .accessibilityLabel(name)
        .accessibilityValue("\(series.reduce(0, +)) in all, most in a day \(series.max() ?? 0)")
    }

    private func label(_ i: Int) -> String {
        // A day is 24 hours on from the period's first: noon, so a clock change never moves it.
        guard let start else { return "" }
        return InsightsWords.day(start.addingTimeInterval(Double(i) * 86_400 + 43_200))
    }
}
