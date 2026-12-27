//
//  GoingSection.swift
//  Block Party — "Going ›" at the Town feed's top, under the Event of the day poster (BP app town-feed 87; Jesse,
//  2026-12-09): your next three Events not over, today's included, soonest first, as small cards with the green
//  Going tag. "Going ›" opens the Going page, all of them (Jesse at Check-in 1). Nothing Going, no section.
//
//  The list is the You tab's (`get_my_going`, kept in the shell's `YouModel`) with this session's taps laid over it
//  (`RealLifeActions`), as You's Calendar reads it, so a Join anywhere shows here at once.
//

import SwiftUI

/// The Going page on the shell's stack, so a card's Event page pushes on top of it.
struct GoingRoute: Hashable {}

struct GoingSection: View {
    /// How many the Town feed shows.
    static let shown = 3

    let events: [FeedCardItem]
    var now = Date()

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            NavigationLink(value: GoingRoute()) {
                GoingTitle()
            }
            .buttonStyle(.press(.dim))
            .accessibilityLabel("Going, see all")
            .accessibilityAddTraits(.isHeader)
            ForEach(events) { item in
                SmallEventCard(item: item, now: now, onShare: { ShareCenter.shared.present(.event(item)) })
            }
        }
    }
}

/// "Going ›", as Luma sets a section's title: Apple's SF Semibold 18 (between text styles, so `appleFont`), the chevron in the weekday's grey.
private struct GoingTitle: View {
    var body: some View {
        HStack(spacing: 6) {
            Text("Going")
                .appleFont(18, weight: .semibold)
                .foregroundStyle(Hue.ink)
            Image(systemName: "chevron.right")
                .font(.sans(17))
                .foregroundStyle(Hue.weekday)
        }
        .frame(minHeight: 44)
        .padding(.horizontal, SmallCardMetric.side)
        .padding(.top, 6)
        .contentShape(Rectangle())
    }
}

/// Every Event you're Going to in the You tab's three weeks, not over, soonest first, as small cards. Its top is
/// Liked's: the back chevron and the title in the middle.
struct GoingPage: View {
    let model: YouModel
    @Environment(RealLifeActions.self) private var actions
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView(showsIndicators: false) {
            TimelineView(.everyMinute) { context in
                let going = GoingSection.all(model: model, actions: actions, now: context.date)
                LazyVStack(alignment: .leading, spacing: TownFeedMetric.cardGap) {
                    if going == nil, model.failed {
                        FeedUnavailableBody(title: "Your Going didn't load") { Task { await model.refresh() } }
                            .padding(.top, 72)
                    } else if going == nil {
                        // The rows' shape while the read is out, as the feed's skeleton, never a spinner.
                        ForEach(0..<3, id: \.self) { _ in
                            SkeletonBlock(cornerRadius: SmallCardMetric.corner)
                                .frame(height: SmallCardMetric.picture)
                                .padding(.horizontal, SmallCardMetric.side)
                                .padding(.top, SmallCardMetric.top - TownFeedMetric.cardGap)
                        }
                        .accessibilityLabel("Loading your Going")
                    } else if going?.isEmpty == true {
                        Text("Nothing Going yet")
                            .font(.sans(15))
                            .foregroundStyle(Hue.inkSecondary)
                            .frame(maxWidth: .infinity)
                            .padding(.top, 72)
                    }
                    ForEach(going ?? []) { item in
                        SmallEventCard(item: item, now: context.date,
                                       onShare: { ShareCenter.shared.present(.event(item)) })
                    }
                }
                .padding(.bottom, 96)
            }
        }
        .safeAreaInset(edge: .top, spacing: 0) { PageBar(title: "Going") { dismiss() } }
        .background(Hue.paper.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .task { if actions.canAct { await model.refresh() } }
    }
}

extension GoingSection {
    /// Your Going not over by `now`, soonest first: the read's and this session's taps, as You's Calendar has them;
    /// nil until the first read lands. No account, none. `kept`: the phone's copy stands in until then (Town's open).
    static func all(model: YouModel, actions: RealLifeActions, now: Date) -> [FeedCardItem]? {
        events(model: model, actions: actions, now: now)?.map(\.item)
    }

    /// The same as the Calendar's days hold them, for the Town feed to take the next few of.
    static func events(model: YouModel, actions: RealLifeActions, now: Date, kept: Bool = false) -> [DailyEvent]? {
        guard actions.canAct else { return [] }
        return (model.going ?? (kept ? model.kept : nil)).map { read in
            YouCalendar.going(read: read, tapped: Array(actions.goingTapped.values),
                              isGoing: { actions.going($0).isGoing }, first: YouCalendar.firstDay(of: now))
                .filter { !$0.isOver(now) }
        }
    }
}
