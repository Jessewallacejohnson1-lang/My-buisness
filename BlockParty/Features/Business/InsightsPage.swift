//
//  InsightsPage.swift
//  Block Party — an Owner's Insights tab (Jesse, 2026-12-06: "the bp!tab will be the analitics tab"; BP app
//  business-accounts 11): Insights once its Claim is linked, "Waiting for approval" while Jesse checks it. Instagram's
//  Overview, Content and Audience, in its order and with its parts, in Block Party's own look (Jesse, 2026-12-14:
//  "change the analytics tab to bp taste", business-accounts 25, `references/insights-bp-look/mock.html`): one white
//  page, the title in Font Dubai, Inter Tight tabs and part titles, Apple's font for words and numbers, ink and grey.
//

import Charts
import SwiftUI

/// Instagram's sizes, measured from its Insights frames at 1 px = 1/3 pt (`references/insights/SOURCES.md`), and the
/// approved mock's (`references/insights-bp-look/mock.html`).
enum InsightsSize {
    static let inset: CGFloat = 16
    /// The title's row on the tab: Font Dubai 34.
    static let titleRow: CGFloat = 52
    static let tabHeight: CGFloat = 44
    /// The ink line under the picked tab.
    static let tabLine = CGSize(width: 91, height: 2)
    /// The days pill and the Content chips: capsules, as Instagram's.
    static let pill: CGFloat = 34
    static let chip: CGFloat = 38
    /// The Overview's number cards.
    static let card = CGSize(width: 150, height: 78)
    static let cardCorner: CGFloat = 14
    static let cardGap: CGFloat = 12
    /// The grey band between parts.
    static let band: CGFloat = 8
    static let partGap: CGFloat = 22
    static let rowHeight: CGFloat = 40
    static let chart: CGFloat = 170
    static let bar: CGFloat = 8
    /// Top content's pictures.
    static let tile = CGSize(width: 86, height: 116)
    static let tileCorner: CGFloat = 10
    /// Content's pictures, Instagram's 42 × 56.
    static let thumb = CGSize(width: 42, height: 56)
    static let thumbCorner: CGFloat = 5
    static let contentRow: CGFloat = 76
    /// The item page's four icons share one height, so their numbers line up.
    static let itemIcon: CGFloat = 26
    static let lockCircle: CGFloat = 38
    /// Room under the last part for the tab bar.
    static let foot: CGFloat = 120
}

private typealias M = InsightsSize

/// An Owner's Insights tab.
struct InsightsTab: View {
    /// Search's Places, for the Place's logo where an Event or News has no picture.
    let places: [SearchItem]
    /// Pushed from the strip on your page: a back button and a small title in place of the big one.
    var pushed = false
    @Environment(OwnerModel.self) private var owner
    @State private var showingAbout = false

    var body: some View {
        InsightsFrame(title: "Insights", back: pushed,
                      info: owner.linked == nil ? nil : { showingAbout = true }) {
            if let mine = owner.linked {
                InsightsBody(mine: mine, place: mine.kind == "page" ? nil : places.first { $0.entryId == mine.target })
            } else {
                waiting
            }
        }
        .environment(\.insightsAbout, $showingAbout)
        .sheet(isPresented: $showingAbout) { InsightsAbout() }
    }

    /// The Place or Organizer page waiting, by name.
    private var name: String {
        owner.mine.flatMap { mine in places.first { $0.entryId == mine.target }?.name ?? mine.name } ?? "your business"
    }

    /// The Check-in 1 page's waiting screen (Jesse's yes, 2026-12-07).
    private var waiting: some View {
        VStack(spacing: 0) {
            Image(systemName: "clock")
                .font(.sansMedium(22))
                .foregroundStyle(Hue.ink)
                .frame(width: 64, height: 64)
                .background(Hue.fill, in: Circle())
            Text("Waiting for approval")
                .font(.displaySemi(18))
                .foregroundStyle(Hue.ink)
                .padding(.top, 16)
            Text("Your Insights open once we confirm \(name) is yours.")
                .font(.sans(15))
                .foregroundStyle(Hue.inkSecondary)
                .multilineTextAlignment(.center)
                .padding(.top, 6)
        }
        .padding(.horizontal, 40)
        // A little above the middle, as the mock: the tab bar covers the foot.
        .padding(.bottom, M.foot)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// The white page and its top: on the tab, "Insights" big in Font Dubai with the ⓘ at its right; pushed, the app's top
/// bar (back, the small title, the ⓘ), as Notifications' is.
struct InsightsFrame<Content: View>: View {
    let title: String
    var back = false
    var info: (() -> Void)? = nil
    let content: Content
    @Environment(\.dismiss) private var dismiss

    init(title: String, back: Bool = false, info: (() -> Void)? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.back = back
        self.info = info
        self.content = content()
    }

    var body: some View {
        VStack(spacing: 0) {
            if back {
                // `FriendsTitleBar`'s look, with the ⓘ at its right.
                ZStack {
                    Text(title)
                        .font(.displaySemi(17))
                        .foregroundStyle(Hue.ink)
                        .accessibilityAddTraits(.isHeader)
                    HStack {
                        BackButton { dismiss() }
                        Spacer()
                        infoButton
                    }
                    .padding(.horizontal, PageMetric.backLead)
                }
                .frame(height: PageMetric.bar)
            } else {
                HStack(spacing: 0) {
                    Text(title)
                        .font(.display(34))
                        .foregroundStyle(Hue.ink)
                        .accessibilityAddTraits(.isHeader)
                    Spacer(minLength: 0)
                    infoButton
                }
                .padding(.leading, M.inset)
                .padding(.trailing, PageMetric.backLead)
                .frame(height: M.titleRow)
            }
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .ignoresSafeArea(edges: .bottom)
        }
        .background(Hue.paper.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
    }

    @ViewBuilder private var infoButton: some View {
        if let info {
            Button(action: info) {
                Image(systemName: "info.circle")
                    .font(.glyph(20, weight: .medium))
                    .foregroundStyle(Hue.ink)
                    .frame(width: PageMetric.bar, height: PageMetric.bar)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.press(.squish))
            .accessibilityLabel("About Insights")
        }
    }
}

/// The three tabs, for a linked Place or Organizer page.
private struct InsightsBody: View {
    let mine: OwnerModel.Mine
    let place: SearchItem?
    @Environment(OwnerModel.self) private var owner

    enum Part: String, CaseIterable { case overview = "Overview", content = "Content", audience = "Audience" }

    @State private var part = Part.overview
    @Namespace private var tabLine
    @State private var days = 30
    @State private var metric = InsightsMetric.views
    @State private var sort = InsightsSort.views
    @State private var read: Insights?
    @State private var failed = false

    var body: some View {
        VStack(spacing: 0) {
            tabs
            ScrollViewReader { scroller in
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 0) {
                        top.id("top")
                        if let read {
                            switch part {
                            case .overview:
                                InsightsOverview(read: read, place: place, metric: $metric) { pick(.content, scroller) }
                            case .content: InsightsContent(read: read, place: place, sort: sort)
                            case .audience: InsightsAudience(read: read)
                            }
                        } else if !failed {
                            InsightsSkeleton()
                        } else {
                            Text("No connection. Pull to try again.")
                                .font(.sans(15))
                                .foregroundStyle(Hue.inkSecondary)
                                .frame(maxWidth: .infinity)
                                .padding(.top, 40)
                        }
                    }
                    .padding(.horizontal, M.inset)
                    .padding(.bottom, M.foot)
                }
                .refreshable { await load() }
            }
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

    /// Instagram's three tabs, a third of the width each, an ink line under the picked one.
    private var tabs: some View {
        HStack(spacing: 0) {
            ForEach(Part.allCases, id: \.self) { p in
                Button {
                    guard p != part else { return }
                    Haptics.selection()
                    part = p
                } label: {
                    Text(p.rawValue)
                        .font(.displaySemi(15))
                        .foregroundStyle(p == part ? Hue.ink : Hue.inkSecondary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        // Where the line sits under this tab; the line itself is drawn once, below.
                        .overlay(alignment: .bottom) {
                            Color.clear.frame(width: M.tabLine.width, height: M.tabLine.height)
                                .matchedGeometryEffect(id: p, in: tabLine)
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.press(.dim))
                .accessibilityAddTraits(p == part ? .isSelected : [])
            }
        }
        .frame(height: M.tabHeight)
        // One line that slides solid to the picked tab, as Instagram's; outside the buttons, so a press never dims it.
        .overlay {
            Capsule().fill(Hue.ink)
                .matchedGeometryEffect(id: part, in: tabLine, isSource: false)
                .animation(Motion.snappy, value: part)
        }
        .overlay(alignment: .bottom) { Hue.hairline.frame(height: 1) }
    }

    /// The days pill and its dates, and on Content its chips.
    private var top: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Menu {
                    Picker("Days", selection: $days) {
                        ForEach(InsightsWords.periods, id: \.self) { Text("Last \($0) days").tag($0) }
                    }
                } label: {
                    HStack(spacing: 6) {
                        Text("Last \(days) days").font(.displaySemi(14))
                        Image(systemName: "chevron.down").font(.glyph(11, weight: .semibold))
                    }
                    .foregroundStyle(Hue.ink)
                    .padding(.horizontal, 14)
                    .frame(height: M.pill)
                    .background(Hue.fill, in: Capsule())
                    .frame(minHeight: PageMetric.tapMin)
                    .contentShape(Rectangle())
                }
                .onChange(of: days) { Haptics.selection() }
                Spacer(minLength: 0)
                if let read {
                    Text(InsightsWords.range(read))
                        .font(.sans(15))
                        .foregroundStyle(Hue.inkSecondary)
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
                                    .font(.displaySemi(15))
                                    .foregroundStyle(Hue.ink)
                                    .padding(.horizontal, 16)
                                    .frame(height: M.chip)
                                    .background(s == sort ? Hue.fill : .clear, in: Capsule())
                                    .overlay(Capsule().strokeBorder(s == sort ? Hue.fill : Hue.hairline, lineWidth: 1))
                                    .frame(minHeight: PageMetric.tapMin)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.press(.squish))
                            .accessibilityAddTraits(s == sort ? .isSelected : [])
                        }
                    }
                    .padding(.horizontal, M.inset)
                }
                .padding(.horizontal, -M.inset)
                .padding(.top, 10)
            }
        }
    }
}

private struct AboutKey: EnvironmentKey { static let defaultValue: Binding<Bool> = .constant(false) }
extension EnvironmentValues {
    /// The info button's sheet, which a part's title opens too.
    var insightsAbout: Binding<Bool> {
        get { self[AboutKey.self] }
        set { self[AboutKey.self] = newValue }
    }
}

/// What each number counts, in a sheet: the info button's, and every part title's.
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
                    Text(row.0).font(.sansSemibold(15)).foregroundStyle(Hue.ink)
                    Text(row.1).font(.sans(15)).foregroundStyle(Hue.inkSecondary)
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

/// Loading: grey shapes where the cards, the line and the next part land (LoadingGuardTests).
private struct InsightsSkeleton: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: M.cardGap) {
                ForEach(0..<3, id: \.self) { _ in
                    SkeletonBlock(cornerRadius: M.cardCorner, color: Hue.fill).frame(width: M.card.width, height: M.card.height)
                }
            }
            SkeletonBlock(color: Hue.fill).frame(height: M.chart).padding(.top, M.partGap)
            SkeletonLine(height: 16).frame(width: 180).padding(.top, M.partGap * 2)
        }
        .padding(.top, M.inset)
        .shimmering()
        .accessibilityLabel("Loading")
    }
}

/// One of Instagram's parts: a grey band across the page above it (Overview), then its title in Inter Tight, with a
/// number or a link at its right. A tap on the title explains the numbers.
struct InsightsPart<Trailing: View, Content: View>: View {
    let title: String
    var band = true
    let trailing: Trailing
    let content: Content
    @Environment(\.insightsAbout) private var about

    init(title: String, band: Bool = true, @ViewBuilder trailing: () -> Trailing, @ViewBuilder content: () -> Content) {
        self.title = title
        self.band = band
        self.trailing = trailing()
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if band {
                Hue.fill.frame(height: M.band).padding(.horizontal, -M.inset).padding(.vertical, M.partGap)
            }
            HStack(spacing: 8) {
                Button { about.wrappedValue = true } label: {
                    Text(title).font(.displaySemi(17)).foregroundStyle(Hue.ink)
                }
                .buttonStyle(.press(.dim))
                .accessibilityAddTraits(.isHeader)
                .accessibilityHint("Explains the numbers")
                Spacer(minLength: 0)
                trailing
            }
            .padding(.top, band ? 0 : M.partGap)
            .padding(.bottom, 6)
            content
        }
    }
}

extension InsightsPart where Trailing == EmptyView {
    init(title: String, band: Bool = true, @ViewBuilder content: () -> Content) {
        self.init(title: title, band: band, trailing: { EmptyView() }, content: content)
    }
}

/// A name and its number, Instagram's list line.
struct InsightsRow: View {
    let label: String
    let value: String
    var symbol: String? = nil

    var body: some View {
        HStack(spacing: 10) {
            if let symbol { Image(systemName: symbol).font(.sans(16)).frame(width: 22) }
            Text(label)
            Spacer(minLength: 8)
            Text(value).font(.sansSemibold(16)).monospacedDigit()
        }
        .font(.sans(16))
        .foregroundStyle(Hue.ink)
        .frame(minHeight: M.rowHeight)
        .accessibilityElement(children: .combine)
    }
}

/// The change on the period before: "—" until there is one, then Apple's green ↗ or a grey ↘; "vs" its dates.
struct InsightsChange: View {
    /// In percent; nil shows "—".
    let change: Double?
    let read: Insights
    /// Followers' "9.2%" (business-accounts 26); the cards keep the whole percent.
    var tenths = false

    var body: some View {
        HStack(spacing: 5) {
            if let change {
                Text("\(change >= 0 ? "↗" : "↘") \(tenths ? InsightsWords.percent(change) : "\(Int(abs(change).rounded()))%")")
                    .foregroundStyle(change >= 0 ? Hue.now : Hue.inkSecondary)
            } else {
                Text("—").font(.sansSemibold(16)).foregroundStyle(Hue.ink)
                    .accessibilityLabel("No change to compare yet")
            }
            Text("vs \(InsightsWords.before(read))").foregroundStyle(Hue.inkSecondary)
        }
        .font(.sans(15))
        .monospacedDigit()
    }
}

/// One labelled bar, its number at the right above it: ink, or grey for the second kind.
struct InsightsBar: View {
    let label: String
    /// 0 to 1 of the track.
    let share: Double
    let words: String
    var tint = Hue.ink

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(label)
                Spacer(minLength: 8)
                Text(words).font(.sansSemibold(16)).monospacedDigit()
                    .foregroundStyle(words == "—" ? Hue.inkSecondary : Hue.ink)
            }
            .font(.sans(16))
            .foregroundStyle(Hue.ink)
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(Hue.fill)
                    Capsule().fill(tint).frame(width: proxy.size.width * min(1, max(0, share)))
                }
            }
            .frame(height: M.bar)
        }
        .padding(.vertical, 6)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(label), \(words)")
    }
}

/// An Event's or News story's picture, else the mark of the Place or page you run (`OwnerModel.mark`, the one rule;
/// codebase-health-4 01): its logo on white, its photo, else its letter.
struct InsightsThumb: View {
    let image: String?
    /// The Place's Search item, for its letter; nil for an Organizer's page.
    let place: SearchItem?
    var size = M.thumb
    var corner = M.thumbCorner
    @Environment(OwnerModel.self) private var owner

    var body: some View {
        let side = min(size.width, size.height) * 0.8
        Group {
            if let url = image.flatMap(URL.init(string:)) {
                FeedCardURLPhoto(url: url, loadingFill: Hue.fill)
                    .pictureGrows()
            } else if let mark = owner.mark, mark.kind == .photo {
                FeedCardURLPhoto(url: mark.url, loadingFill: Hue.fill)
            } else if let mark = owner.mark {
                LogoDisc(logo: mark.url, initial: name.initial, logoSide: side, letter: .sansSemibold((side * 0.42).rounded()),
                         fits: true, disc: false)
                    .frame(width: side, height: side)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Hue.paper)
            } else if !name.isEmpty {
                LetterDisc(initial: name.initial, side: side)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Hue.paper)
            } else {
                Hue.fill
            }
        }
        .frame(width: size.width, height: size.height)
        .clipShape(RoundedRectangle(cornerRadius: corner))
        .overlay { if image == nil { RoundedRectangle(cornerRadius: corner).strokeBorder(Hue.hairline, lineWidth: 1) } }
        .accessibilityHidden(true)
    }

    private var name: String { place?.name ?? owner.linked?.name ?? "" }
}

/// The line by day in ink, with the period before dotted grey under it, or flat when there is none.
struct InsightsLine: View {
    let series: [Int]
    let before: [Int]?
    let start: Date?
    var height = M.chart
    var axes = true
    /// Only the grid: a part still waiting for 100 followers, its three lines marked "—".
    var empty = false
    /// The scale from the line's own lowest to its highest, not from 0: a running total of followers.
    var tight = false
    /// What it draws, for VoiceOver.
    var name = "By day"

    private var top: Int {
        let most = max(series.max() ?? 0, before?.max() ?? 0)
        return most <= 2 ? 2 : Int((Double(most) / 4).rounded(.up)) * 4
    }

    /// The three lines: 0, half and the top; tight, the line's lowest less one, the middle and its highest plus one.
    private var grid: [Double] {
        let lo = tight ? Double((series.min() ?? 0) - 1) : 0, hi = tight ? Double((series.max() ?? 0) + 1) : Double(top)
        return [lo, (lo + hi) / 2, hi]
    }

    var body: some View {
        Chart {
            ForEach(Array((tight || empty ? [] : before ?? []).enumerated()), id: \.offset) { i, v in
                LineMark(x: .value("Day", i), y: .value("Before", v), series: .value("Line", "before"))
                    .foregroundStyle(Hue.inkSecondary.opacity(0.6))
                    .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round, dash: [2, 4]))
            }
            ForEach(Array((empty ? [] : series).enumerated()), id: \.offset) { i, v in
                LineMark(x: .value("Day", i), y: .value("Now", v), series: .value("Line", "now"))
                    .foregroundStyle(Hue.ink)
                    .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
            }
        }
        .chartYScale(domain: grid[0]...grid[2])
        .chartXScale(domain: 0...max(1, series.count - 1))
        .chartYAxis {
            // Instagram's three lines: 0, half and the top; "—" on each while the part waits.
            AxisMarks(position: .leading, values: grid) { value in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 1)).foregroundStyle(Hue.hairline)
                if axes || empty, let v = value.as(Double.self) {
                    AxisValueLabel { Text(empty ? "—" : v.formatted(.number.precision(.fractionLength(0...1))))
                        .font(.sans(13)).foregroundStyle(Hue.inkSecondary) }
                }
            }
        }
        .chartXAxis {
            if axes {
                // The first day, the middle one and the last, each kept inside the chart.
                let last = series.count - 1
                AxisMarks(values: [0, last / 2, last]) { value in
                    if let i = value.as(Int.self) {
                        AxisValueLabel(anchor: i == 0 ? .topLeading : i == last ? .topTrailing : .top) {
                            Text(label(i)).font(.sans(13)).foregroundStyle(Hue.inkSecondary)
                        }
                    }
                }
            }
        }
        .frame(height: height)
        .accessibilityLabel(name)
        .accessibilityValue(empty ? "Shows at 100 followers" : "\(series.reduce(0, +)) in all, most in a day \(series.max() ?? 0)")
    }

    private func label(_ i: Int) -> String {
        // A day is 24 hours on from the period's first: noon, so a clock change never moves it.
        guard let start else { return "" }
        return InsightsWords.day(start.addingTimeInterval(Double(i) * 86_400 + 43_200))
    }
}
