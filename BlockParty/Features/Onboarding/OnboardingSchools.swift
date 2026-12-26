//
//  OnboardingSchools.swift
//  Block Party — "Follow any schools?", onboarding's step after Follow 3 (BP app onboarding 61): the Town's schools in
//  one grid of Follow 3's circles, each on dark glass, on its night, the Town's own first (`Town.schoolsStep`). A tap on a school with
//  activities raises its pop-up, the school page's top and its activities in Apple's sheet: Follow for the whole
//  school and a star on each activity. One with none (St. John's Prep, a page) follows on the tap. Skip goes on with
//  nothing followed. What's followed here waits on the phone with Follow 3's (`OnboardingStore.follows`).
//

import SwiftUI

extension FollowSuggestions {
    /// The Schools step's tiles in the Town's order under its names, each with its crest rather than its place's photo
    /// or Search logo (onboarding 61 mock v2): CSB's and SJU's places share one logo, their crests don't. A school with
    /// a white-letter logo shows that on the dark glass (`Town.schoolsStepLogos`).
    static func schoolsStep(_ all: [FollowSuggestion]) -> [FollowSuggestion] {
        Town.schoolsStep.compactMap { school in
            guard var tile = all.first(where: { $0.key == school.key }) else { return nil }
            tile.name = school.name
            tile.photo = nil
            if let white = Town.schoolsStepLogos[school.key].flatMap({ Bundle.main.url(forResource: $0, withExtension: "webp") }) {
                tile.logo = SearchLogo(placeId: "white-\(school.key)", row: .init(url: white, hue: 0, chroma: false, lit: true))
            } else if tile.target.type == .team, let crest = tile.picture {
                tile.logo = SearchLogo(placeId: "team-\(tile.target.id)", row: .init(url: crest, hue: 0, chroma: false, lit: true))
            }
            return tile
        }
    }
}

struct OnboardingSchoolsGrid: View {
    /// nil while reading; empty when the read failed.
    let suggestions: [FollowSuggestion]?
    let follows: [FollowTarget]
    /// The suggestions read again.
    var retry: () async -> Void = {}
    /// The question has typed: the crests come in, one after another (BP app onboarding 76).
    @Binding var typed: Bool
    @AccessibilityFocusState.Binding var focused: Bool
    /// Follow or unfollow a school, or star an activity.
    let toggle: (FollowTarget) -> Void

    @State private var opened: FollowSuggestion?
    /// Each school's activity ids and colours by team id, read with the step (Search's read): a school with none
    /// follows on a tap, a starred one keeps its tile's check, and its pop-up opens in its colours. nil while out.
    @State private var activities: [String: [String]]?
    @State private var colors: [String: [UInt32]] = [:]

    var body: some View {
        GeometryReader { geo in
            let side = FollowCircleMetric.side(geo.size.width)
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    heading
                    tiles(side)
                        .padding(.top, FollowCircleMetric.gridGap)
                }
                .padding(.horizontal, FollowCircleMetric.margin)
                .padding(.bottom, 230)
            }
            .padding(.top, FollowGridMetric.scrollTop)
        }
        .ignoresSafeArea(.container)
        // A read that failed (no signal) is tried again as a sheet closes, so the checks and one-tap follows come back.
        .sheet(item: $opened, onDismiss: { if activities == nil { Task { await read() } } }) { school in
            SchoolPickSheet(school: school, colors: colors[school.key] ?? [], follows: follows, toggle: toggle)
        }
        .task { await read() }
    }

    private func read() async {
        guard let read = try? await CommunityAPI(.app).schoolsAndActivities() else { return }
        activities = Dictionary(grouping: read.activities, by: \.teamId).mapValues { $0.map(\.id) }
        colors = Dictionary(read.schools.map { ($0.id, ($0.colors ?? []).compactMap(Game.Team.rgb(hex:))) },
                            uniquingKeysWith: { a, _ in a })
    }

    /// Follow 3's question, typed as on every sign-up page (BP app onboarding 76).
    private var heading: some View {
        TypedWords(script: TypedScript.timed(TypedScript.question(OnboardingStep.schools.question), lead: TypedScript.lead),
                   spoken: OnboardingStep.schools.question, typed: $typed, focused: $focused)
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            .padding(.top, FollowCircleMetric.titleTop)
            .frame(maxWidth: .infinity, alignment: .topLeading)
    }

    @ViewBuilder private func tiles(_ side: CGFloat) -> some View {
        let shown = suggestions.map { FollowSuggestions.schoolsStep($0) } ?? []
        if !shown.isEmpty {
            LazyVGrid(columns: FollowCircleMetric.columns(side), alignment: .leading, spacing: FollowCircleMetric.rowGap) {
                ForEach(Array(shown.enumerated()), id: \.element.id) { index, school in
                    FollowCircle(suggestion: school, on: on(school), side: side, opens: opens(school), dark: true) { tap(school) }
                        .typedEntrance(typed, index: index)
                }
            }
        } else if suggestions != nil {
            SectionFailedLine(side: 0, ink: Hue.nameOnDark, lineInk: Hue.deepOffWords, buttonFont: .apple(15, weight: .semibold)) { await retry() }
                .padding(.top, 4)
                .typedRest(typed)
        } else {
            LazyVGrid(columns: FollowCircleMetric.columns(side), alignment: .leading, spacing: FollowCircleMetric.rowGap) {
                ForEach(0..<9, id: \.self) { index in FollowCircleSkeleton(side: side).typedEntrance(typed, index: index) }
            }
        }
    }

    /// A school opens its pop-up; one with no activities, or a page, follows at once. While the activities are
    /// still out a school opens, and its pop-up reads them.
    private func tap(_ school: FollowSuggestion) {
        if opens(school) { opened = school } else { toggle(school.target) }
    }

    private func opens(_ school: FollowSuggestion) -> Bool {
        school.target.type == .team && !(activities.map { $0[school.key, default: []].isEmpty } ?? false)
    }

    /// Followed, or one of its activities starred.
    private func on(_ school: FollowSuggestion) -> Bool {
        follows.contains(school.target)
            || (activities?[school.key] ?? []).contains { follows.contains(FollowTarget(type: .activity, id: $0)) }
    }
}

/// A school's pop-up on the Schools step: its page's top under Close and Follow, Search, and its activities, each
/// row a star (the school page's, `TeamPage`), in Apple's sheet over the step. No events (Jesse, 2026-12-07).
private struct SchoolPickSheet: View {
    let school: FollowSuggestion
    let colors: [UInt32]
    let follows: [FollowTarget]
    let toggle: (FollowTarget) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var profile: TeamProfile?
    @State private var failed = false
    @State private var query = ""
    @State private var fold = SchoolFoldBox()

    var body: some View {
        let colors = TeamPage.colors(profile?.colors?.compactMap(Game.Team.rgb(hex:)) ?? self.colors)
        ScrollView(showsIndicators: false) {
            VStack(spacing: 0) {
                SchoolTop(fold: fold, logo: profile?.logo.flatMap(URL.init(string:)) ?? school.picture,
                          initial: String(school.name.prefix(1)), name: school.name)
                SchoolSearchField(query: $query)
                list(colors)
            }
            .animation(reduceMotion ? nil : Motion.smooth, value: profile == nil)
            .padding(.horizontal, SchoolMetric.side)
            // Under the bar, which sits 14 pt down the sheet (the mock's crest 73 pt down).
            .padding(.top, SchoolMetric.bar + 14)
            .padding(.bottom, 40)
            .background(alignment: .top) { TeamPage.fade(colors) }
        }
        // The top folds into the bar as the list scrolls, as on the school's page: no row runs under Close.
        .onScrollGeometryChange(for: CGFloat.self) { geometry in
            SchoolFold.progress(geometry.contentOffset.y + geometry.contentInsets.top)
        } action: { _, progress in
            fold.progress = progress
        }
        .scrollDismissesKeyboard(.interactively)
        .background(colors.deep.ignoresSafeArea())
        .overlay(alignment: .top) { bar(colors) }
        .environment(\.colorScheme, .dark)
        .presentationDragIndicator(.visible)
        .task { await load() }
    }

    private func load() async {
        guard let read = try? await CommunityAPI(.app).teamPage(school.target.id) else { return failed = true }
        failed = false
        profile = read
    }

    /// Close and the whole school's Follow, in the school's tinted glass, as its page's Back and Follow; the bar
    /// fills in behind them, its name with it, as the top folds away.
    private func bar(_ colors: TeamPage.SchoolColors) -> some View {
        let following = follows.contains(school.target)
        return ZStack {
            SchoolBarTitle(fold: fold, title: school.name)
            HStack {
                Button { dismiss() } label: {
                    Image(systemName: "xmark")
                        .font(.glyph(17, weight: .semibold))
                        .foregroundStyle(Hue.nameOnDark)
                        .frame(width: SchoolMetric.bar, height: SchoolMetric.bar)
                        .glassEffect(.regular.tint(colors.glass).interactive(), in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Close")
                Spacer()
                Button {
                    Haptics.light()
                    toggle(school.target)
                } label: {
                    SchoolFollowLabel(following: following, tint: colors.glass)
                }
                .buttonStyle(.plain)
                .animation(.easeInOut(duration: reduceMotion ? 0.15 : RealLifeActions.flip), value: following)
                .accessibilityLabel("\(following ? "Following" : "Follow"), \(school.name)")
                .accessibilityAddTraits(following ? .isSelected : [])
            }
            .padding(.horizontal, SchoolMetric.barSide)
        }
        .frame(height: SchoolMetric.bar)
        .padding(.top, 14)
        .background { SchoolBarGround(fold: fold, color: colors.deep) }
    }

    @ViewBuilder private func list(_ colors: TeamPage.SchoolColors) -> some View {
        if let profile {
            let shown = query.isEmpty ? profile.activities
                : profile.activities.filter { $0.name.localizedCaseInsensitiveContains(query) }
            VStack(spacing: 0) {
                if shown.isEmpty {
                    Text(profile.activities.isEmpty ? "No activities yet" : "No activity by that name")
                        .font(.sans(15))
                        .foregroundStyle(Hue.nameOnDark.opacity(0.55))
                        .padding(.vertical, 16)
                } else {
                    Text("Activities")
                        .font(.displaySemi(15))
                        .foregroundStyle(Hue.nameOnDark.opacity(0.7))
                        .padding(.top, 10)
                        .padding(.bottom, 4)
                        .accessibilityAddTraits(.isHeader)
                }
                ForEach(Array(shown.enumerated()), id: \.element.id) { index, activity in
                    row(activity, first: index == 0, star: colors.star)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, SchoolMetric.cardPad)
            .schoolCard()
            .padding(.top, SchoolMetric.gap)
            .transition(.opacity)
        } else if failed {
            SectionFailedLine(side: SchoolMetric.rowPad, ink: Hue.nameOnDark, lineInk: Hue.nameOnDark.opacity(0.6),
                              buttonFont: .apple(15, weight: .semibold)) { await load() }
                .padding(.top, SchoolMetric.gap)
        } else {
            SchoolRowsSkeleton(icon: false)
                .transition(.opacity)
        }
    }

    /// The mock's row: the school page's star and the activity's name, 16 apart, the whole row the star. One tap
    /// follows the activity or lets it go.
    private func row(_ activity: TeamProfile.Activity, first: Bool, star: Color) -> some View {
        let on = follows.contains(FollowTarget(type: .activity, id: activity.id))
        return Button {
            Haptics.light()
            toggle(FollowTarget(type: .activity, id: activity.id))
        } label: {
            HStack(spacing: 16) {
                ActivityStarDisc(following: on, fill: star)
                Text(activity.name)
                    .font(.sans(17))
                    .foregroundStyle(Hue.nameOnDark)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(minHeight: SchoolMetric.rowHeight)
            .padding(.horizontal, SchoolMetric.rowPad)
            .contentShape(Rectangle())
        }
        .buttonStyle(.press(.squish))
        .overlay(alignment: .top) {
            if !first { SchoolRule() }
        }
        .accessibilityLabel("Follow \(activity.name)")
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}
