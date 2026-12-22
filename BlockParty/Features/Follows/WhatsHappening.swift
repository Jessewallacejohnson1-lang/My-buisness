//
//  WhatsHappening.swift
//  Block Party — the Town's own page (Joetown), as Luma's city page (BP app backlog 102; Jesse, 2026-12-21: "make a
//  card that looks exactly like this and then shows like the top events happening in that city"). The Town's photo,
//  sharp at the top, melts through a blurred copy of itself into its own tree green; on it "What's Happening in /
//  St. Joseph", a line, Follow and the map. Under it, the next 7 Town days, each its top 3 Events as small cards.
//
//  Measured off the approved mock (https://claude.ai/artifact/9jti6XNtQKWP4x6Xrqx88m, `references/whats-happening/`),
//  drawn at 1 pt to its CSS pixel. The City's page and every other keep `TownPageView`'s look.
//

import SwiftUI

/// The mock's measures.
enum WhatsHappeningMetric {
    static let hero: CGFloat = 567
    /// The sharp photo's height, and the blurred copy's over it, which shows from 230 pt and is whole at 330.
    static let photo: CGFloat = 355
    static let blurred: CGFloat = 560
    static let blur: CGFloat = 16
    static let blurScale: CGFloat = 1.05
    static let blurFrom: CGFloat = 230
    static let blurTo: CGFloat = 330
    /// The tint over it all: none to 200 pt, 55% at 300, whole from 440.
    static let shadeFrom: CGFloat = 200
    static let shadeMid: CGFloat = 300
    static let shadeTo: CGFloat = 440
    static let shadeMidOpacity: Double = 0.55
    /// The words: 318 pt down, 16 in.
    static let wordsTop: CGFloat = 318
    /// The photo's credit: its foot 10 pt above the words (picked; the mock has none).
    static let creditAbove: CGFloat = 30
    static let side: CGFloat = 16
    static let nameTop: CGFloat = 4
    static let rule: CGFloat = 1
    static let ruleGap: CGFloat = 14
    static let ruleWhite: Double = 0.16
    static let kickerOpacity: Double = 0.85
    static let lineOpacity: Double = 0.8
    /// Follow and the map: 34 pt, 9 apart, 22 under the line.
    static let actionsTop: CGFloat = 22
    static let action: CGFloat = 34
    static let actionGap: CGFloat = 9
    static let followPad: CGFloat = 18
    static let followingWhite: Double = 0.16
    static let mapWhite: Double = 0.14
    static let mapGlyph: CGFloat = 17
    static let bottom: CGFloat = 110
    /// Under Follow when the words grow the hero past 567: the mock's room under it.
    static let wordsBottom: CGFloat = 22
    /// A failed read's or an empty week's words under the hero (the Today page's 72, less the day line's room).
    static let stateTop: CGFloat = 40
}

/// Which Events the page lists. Pure, so the tests drive it with fixed dates.
enum WhatsHappening {
    static let days = 7
    static let perDay = 3

    /// A Town day and its Events.
    struct Day: Identifiable {
        let day: Date
        let events: [DailyEvent]
        var id: Date { day }
    }

    /// The next `days` Town days from `now`'s, each with its top `perDay` Events not over at `now` in the Event
    /// calendar's order for the reader (`EventCalendar.forYou`: by points, then Going), then shown by time, untimed
    /// last. A day with none is left out, so today goes once its Events are over.
    static func pick(_ calendar: [Date: [DailyEvent]], order: CalendarOrder?, now: Date) -> [Day] {
        let cal = EventCalendar.calendar
        let today = cal.startOfDay(for: now)
        return (0..<days).compactMap { ahead in
            guard let day = cal.date(byAdding: .day, value: ahead, to: today) else { return nil }
            let coming = (calendar[day] ?? []).filter { !$0.isOver(now) }
            let top = EventCalendar.forYou(coming, order: order, now: now).prefix(perDay)
            return top.isEmpty ? nil : Day(day: day, events: EventCalendar.ordered(Array(top)))
        }
    }

    /// The day line's words: "Today / Monday", "Tomorrow / Tuesday", else "Wednesday / Dec 23".
    static func title(_ day: Date, now: Date) -> (day: String, after: String) {
        let cal = EventCalendar.calendar
        let ahead = cal.dateComponents([.day], from: cal.startOfDay(for: now), to: day).day ?? 0
        let weekday = Town.format(day, "EEEE")
        switch ahead {
        case 0: return ("Today", weekday)
        case 1: return ("Tomorrow", weekday)
        default: return (weekday, Town.format(day, "MMM d"))
        }
    }
}

/// Joetown's page: the hero, then the days.
struct WhatsHappeningPage: View {
    let model: TownPageModel
    @Environment(EventCalendarModel.self) private var calendar
    @Environment(RealLifeActions.self) private var actions
    @Environment(Opener.self) private var opener: Opener?
    @Environment(\.feedViews) private var taps
    @Environment(\.dismiss) private var dismiss
    /// Scrolled past the hero: the top turns paper, so the list never runs under the clock.
    @State private var pastHero = false

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                WhatsHappeningHero(page: model.page)
                TimelineView(.everyMinute) { context in
                    let now = context.date
                    let days = calendar.days.map { WhatsHappening.pick($0, order: calendar.order, now: now) }
                    LazyVStack(alignment: .leading, spacing: TownFeedMetric.cardGap) {
                        if days == nil, calendar.failed {
                            FeedUnavailableBody(title: "This week's Events didn't load") { Task { await calendar.load() } }
                                .padding(.horizontal, SmallCardMetric.side)
                                .padding(.top, WhatsHappeningMetric.stateTop)
                        } else if days == nil {
                            // The rows' shape while the calendar reads, as the Today page's, never a spinner.
                            ForEach(0..<3, id: \.self) { _ in
                                SkeletonBlock(cornerRadius: SmallCardMetric.corner)
                                    .frame(height: SmallCardMetric.picture)
                                    .padding(.horizontal, SmallCardMetric.side)
                                    .padding(.top, SmallCardMetric.top)
                            }
                            .accessibilityLabel("Loading this week's Events")
                        } else if days?.isEmpty == true {
                            Text("Nothing on this week")
                                .font(.sans(15))
                                .foregroundStyle(Hue.inkSecondary)
                                .frame(maxWidth: .infinity)
                                .padding(.top, WhatsHappeningMetric.stateTop)
                        }
                        ForEach(days ?? []) { day in
                            let title = WhatsHappening.title(day.day, now: now)
                            Button { opener?.open(.calendar(day.day)) } label: {
                                DayTitle(day: title.day, after: title.after)
                            }
                            .buttonStyle(.press(.dim))
                            .accessibilityLabel("\(title.day), \(title.after), see all")
                            .accessibilityAddTraits(.isHeader)
                            ForEach(day.events) { event in
                                SmallEventCard(item: event.item, now: now,
                                               onShare: { ShareCenter.shared.present(.event(event.item)) }, timeOnly: true,
                                               anyDay: true)
                            }
                        }
                    }
                }
                .padding(.bottom, WhatsHappeningMetric.bottom)
            }
        }
        .refreshable {
            await model.load(actions)
            await calendar.load()
        }
        .onScrollGeometryChange(for: Bool.self) { geo in
            geo.contentOffset.y + geo.contentInsets.top > WhatsHappeningMetric.hero - 80
        } action: { _, past in
            pastHero = past
        }
        // The photo runs up under the status bar.
        .ignoresSafeArea(edges: .top)
        .background(Hue.paper.ignoresSafeArea())
        .overlay(alignment: .top) { top }
        .toolbar(.hidden, for: .navigationBar)
        .task {
            await model.load(actions)
            // Each open counts for its Insights (business-accounts 10); the server keeps one a day.
            if let page = model.page { taps?.insight(page.id, .page, .open) }
        }
        .task { await calendar.load(fresh: EventCalendarModel.fresh) }
    }

    /// Back at the left, the ••• at the right (Share, the City's page), the Event page's glass circles.
    private var top: some View {
        HStack(spacing: 0) {
            EventGlassButton(glyph: "arrow.left", label: "Back") { dismiss() }
            Spacer(minLength: 0)
            Menu {
                // Words alone, as the mock's menu.
                Button("Share") { ShareCenter.shared.present(.appInvite()) }
                Button(Town.cityPage) { opener?.open(.townPage(.city)) }
            } label: {
                EventGlassButton.circle("ellipsis")
            }
            .menuStyle(.button)
            .buttonStyle(.press(.squish))
            .accessibilityLabel("More")
        }
        .padding(.horizontal, EventLook.backInset - (MeetupPillStyle.minTarget - EventLook.glass) / 2)
        .padding(.top, EventLook.glassTop - (MeetupPillStyle.minTarget - EventLook.glass) / 2)
        .padding(.bottom, 4)
        .background { Hue.paper.ignoresSafeArea(edges: .top).opacity(pastHero ? 1 : 0) }
        .animation(Motion.smooth, value: pastHero)
    }
}

/// The photo melting into its green, and the words, Follow and the map on it.
private struct WhatsHappeningHero: View {
    let page: TownPageInfo?

    private typealias M = WhatsHappeningMetric

    private var url: URL? { Bundle.main.url(forResource: Town.townPagePhoto.name, withExtension: "jpg") }

    var body: some View {
        ZStack(alignment: .topLeading) {
            Hue.townPageTint
            if let url {
                // The sharp photo, then its blurred copy over it, showing from 230 pt: the photo melts.
                FeedCardURLPhoto(url: url, loadingFill: Hue.townPageTint)
                    .frame(height: M.photo)
                    .clipped()
                    // Its credit, as the page had it before (taste/town.md 2026-10-19), at the right just above the words.
                    .overlay(alignment: .topTrailing) {
                        PhotoCredit(names: [Town.townPagePhoto.credit])
                            .padding(.trailing, M.side - PhotoCredit.edgeInset)
                            .padding(.top, M.wordsTop - M.creditAbove)
                    }
                FeedCardURLPhoto(url: url, loadingFill: Hue.townPageTint)
                    .frame(height: M.blurred)
                    .clipped()
                    .scaleEffect(M.blurScale)
                    .blur(radius: M.blur)
                    .mask {
                        LinearGradient(stops: [.init(color: .clear, location: M.blurFrom / M.blurred),
                                               .init(color: .black, location: M.blurTo / M.blurred)],
                                       startPoint: .top, endPoint: .bottom)
                    }
            }
            LinearGradient(stops: [.init(color: Hue.townPageTint.opacity(0), location: M.shadeFrom / M.hero),
                                   .init(color: Hue.townPageTint.opacity(M.shadeMidOpacity), location: M.shadeMid / M.hero),
                                   .init(color: Hue.townPageTint, location: M.shadeTo / M.hero)],
                           startPoint: .top, endPoint: .bottom)
                .frame(height: M.hero)
            words
                .padding(.top, M.wordsTop)
                .padding(.bottom, M.wordsBottom)
                .padding(.horizontal, M.side)
        }
        .frame(maxWidth: .infinity)
        // The mock's 567 pt; a narrow phone or larger text grows it, never cutting Follow off.
        .frame(minHeight: M.hero, alignment: .top)
        .clipped()
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("What's Happening in")
                .appleFont(20, weight: .bold)
                .tracking(-0.3)
                .foregroundStyle(Hue.townPageWords.opacity(M.kickerOpacity))
            Text(Town.everyday)
                .font(.display(42))
                .foregroundStyle(Hue.nameOnDark)
                .padding(.top, M.nameTop)
                .accessibilityAddTraits(.isHeader)
            Rectangle()
                .fill(Hue.nameOnDark.opacity(M.ruleWhite))
                .frame(height: M.rule)
                .padding(.vertical, M.ruleGap)
            Text(Town.townPageLine)
                .font(.sansBold(17))
                .tracking(-0.3)
                .foregroundStyle(Hue.townPageWords.opacity(M.lineOpacity))
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: M.actionGap) {
                if let page { TownFollow(target: page.target, name: page.name).transition(.opacity) }
                TownMapButton()
            }
            .padding(.top, M.actionsTop)
            .animation(Motion.smooth, value: page)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Follow on the hero: the tint's lifted green, "Following" at 16% white once followed (the mock's). It follows as
/// every Follow does (`FollowButton`), a refused one turning back with its shake.
private struct TownFollow: View {
    let target: FollowTarget
    let name: String
    @Environment(RealLifeActions.self) private var actions
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var tappedAt = 0

    private typealias M = WhatsHappeningMetric

    var body: some View {
        let following = actions.follow(target).isFollowing
        let failures = actions.followFailureCount(target)
        Button {
            tappedAt = actions.followFailureCount(target)
            actions.toggleFollow(target)
        } label: {
            Text(following ? "Following" : "Follow")
                .font(.displaySemi(17))
                .foregroundStyle(Hue.nameOnDark)
                .lineLimit(1)
                .padding(.horizontal, M.followPad)
                .frame(height: M.action)
                .background(following ? Hue.nameOnDark.opacity(M.followingWhite) : Hue.townPageFollow, in: Capsule())
                .contentShape(Rectangle().inset(by: (M.action - PageMetric.tapMin) / 2))
        }
        .buttonStyle(.press(.squish))
        .turnBackShake(failures: failures, shakes: !reduceMotion && tappedAt != failures)
        .animation(.easeInOut(duration: reduceMotion ? 0.15 : RealLifeActions.flip), value: following)
        .accessibilityLabel("\(following ? "Following" : "Follow"), \(name)")
        .accessibilityAddTraits(following ? .isSelected : [])
        .onAppear { actions.followOpened(target) }
        .onDisappear { actions.followClosed(target) }
        .task(id: target) { await actions.refreshFollow(target) }
    }
}

/// The round map button: the Town's map, full screen.
private struct TownMapButton: View {
    @Environment(Opener.self) private var opener: Opener?

    private typealias M = WhatsHappeningMetric

    var body: some View {
        Button { opener?.open(.townMap) } label: {
            Image(systemName: "map")
                .font(.glyph(M.mapGlyph, weight: .semibold))
                .foregroundStyle(Hue.nameOnDark)
                .frame(width: M.action, height: M.action)
                .background(Hue.nameOnDark.opacity(M.mapWhite), in: Circle())
                .frame(width: PageMetric.tapMin, height: PageMetric.tapMin)
                .padding(-(PageMetric.tapMin - M.action) / 2)
                .contentShape(Circle().inset(by: (M.action - PageMetric.tapMin) / 2))
        }
        .buttonStyle(.press(.squish))
        .accessibilityLabel("Map")
    }
}
