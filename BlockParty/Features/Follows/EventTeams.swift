//
//  EventTeams.swift
//  Block Party — the local teams that play in an Event, a row each under its Host (BP app docs/plans/team-pages, ticket
//  15; Jesse, 2026-12-31: "if they are local teams that we have in the app, we put their account links kind of near the
//  host", then "Yes to both" to the mock, `references/game-team-rows/`). A row opens the team's own page; its star, or a
//  college's Follow, follows that team alone. The rows come on the Event's card (`private.event_teams`), so they are
//  there when the page opens.
//

import SwiftUI

/// One local team that plays, as the Event's card carries it: its activity, and its school as `team_season` says it.
nonisolated struct EventTeam: Decodable, Hashable, Identifiable {
    /// The activity's (`team_activities.id`), what a star follows.
    let id: String
    let name: String
    /// A town or junior team's town (the Norsemen); nil for a school's.
    let town: String?
    let team: TeamSeason.School

    /// One that doesn't decode is left out, never the card.
    struct Lenient: Decodable {
        let value: EventTeam?
        init(from decoder: Decoder) { value = try? EventTeam(from: decoder) }
    }
}

@MainActor extension EventTeam {
    /// The rows a page shows, in the card's order: none on a Group's Event, whose page is the Group's, and no town team
    /// that is already the Host.
    static func rows(_ item: FeedCardItem) -> [EventTeam] {
        guard item.groupID == nil else { return [] }
        return item.teams.filter { $0.town == nil || item.host?.target != $0.target }
    }

    /// A school's sport is followed alone; a town team is its one sport, so the team itself.
    var target: FollowTarget {
        town != nil ? FollowTarget(type: .team, id: team.id ?? "") : FollowTarget(type: .activity, id: id)
    }

    /// Follow for a college and a town team, a star for a high school's or younger, as on their own pages.
    var follows: Bool { town != nil || TeamSeasonPage.colleges.contains(team.slug ?? "") }

    /// "ROCORI Boys Swim": the school's short name and the game's sport without its level ("Boys Swim · JV"); a meet
    /// has no sport of its own, so there the team page's title. A town team by its own name.
    func title(sport: String?) -> String {
        if town != nil { return team.name }
        guard let sport = sport?.components(separatedBy: " · ").first, !sport.isEmpty else {
            return TeamSeasonWords.title(short: team.short, activity: name)
        }
        return "\(team.short) \(sport)"
    }

    /// Its school for a page, and the page its row opens: a town team's own, else the sport's page in its school.
    var school: Game.Team {
        var school = Game.Team(season: team)
        school.oneSport = town != nil
        return school
    }
    var route: TeamSeasonRoute {
        TeamSeasonRoute(activity: TeamProfile.Activity(id: id, name: name, note: nil, kind: "sport", following: false,
                                                       next: nil, meets: nil), team: school)
    }
}

/// A local team's row under the Host, in the look of the page it's on: 52 pt tall, its logo in line with the Host's, its
/// name with the Host's name, a hairline over it from the name to the end. The row shades under the finger; the star
/// keeps its own tap.
struct EventTeamLine: View {
    enum Look { case card, plain, sun }

    let team: EventTeam
    let sport: String?
    let look: Look
    /// The first thing under the Host's head or in the card: no Host over it.
    var first = false

    @Environment(RealLifeActions.self) private var actions
    @Environment(\.hostOpener) private var opener
    /// The last open, so a quick second tap doesn't push the page twice.
    @State private var openedAt = Date.distantPast
    @State private var pressed = false

    static let logo: CGFloat = 36

    var body: some View {
        let title = team.title(sport: sport)
        HStack(spacing: gap) {
            Group {
                LogoDisc(logo: team.school.logo, initial: team.school.initial, logoSide: Self.logo - 2 * HostMarkDisc.ring,
                         letter: .sansSemibold(15), fits: true)
                    .frame(width: Self.logo, height: Self.logo)
                    .frame(width: column)
                    .accessibilityHidden(true)
                Text(title)
                    .font(.sans(16))
                    .foregroundStyle(Hue.nameOnDark)
                    .lineLimit(2)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    // VoiceOver presses the name; the button behind is for fingers.
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction { open() }
            }
            .allowsHitTesting(false)
            follow(title)
        }
        .padding(.horizontal, side)
        .padding(.vertical, 4)
        .frame(minHeight: SchoolMetric.rowHeight)
        .overlay(alignment: .top) { line }
        .background {
            Button(action: open) { Color.clear.contentShape(Rectangle()) }
                .buttonStyle(PressReport(down: $pressed))
                .accessibilityHidden(true)
        }
        .press(look == .card ? .softRow(white: true, corner: 0, reach: .zero) : .softRow(white: true, reach: Self.plainReach),
               down: pressed)
        .task(id: team.target) { await actions.refreshFollow(team.target) }
    }

    /// Past the words at the sides alone, so one row's shade never crosses the next's.
    private static let plainReach = CGSize(width: Press.rowReach.width, height: 0)

    @ViewBuilder private func follow(_ title: String) -> some View {
        if !team.follows {
            // White once starred for every school: a team's own second colour can be near black (ROCORI's) on this grey.
            ActivityStar(target: team.target, name: title, look: .disc(Hue.nameOnDark), diameter: SchoolFeedMetric.star)
        } else if look == .card {
            FollowButton(target: team.target, name: title, size: .row)
        } else {
            FollowButton(target: team.target, name: title, size: .row, minWidth: EventLook.followWidth,
                         ghost: look == .sun ? nil : Hue.nameOnDark, corner: look == .sun ? EventLook.lumaFollowCorner : nil)
        }
    }

    /// From the name to the end; over the plain row that leads its section, the whole width, as a Host's. None over the
    /// first row of a card or of Luma's section, whose head has its own.
    @ViewBuilder private var line: some View {
        if !first || look == .plain {
            Hue.nameOnDark.opacity(EventLook.hairline)
                .frame(height: look == .plain ? 1 : SchoolMetric.hairline)
                .padding(.leading, first ? 0 : side + column + gap)
                .padding(.trailing, side)
        }
    }

    private var side: CGFloat { look == .card ? EventHostRow.inset : 0 }
    /// The Host's picture's width, so the logos share a middle.
    private var column: CGFloat {
        switch look {
        case .card: EventHostRow.picture
        case .plain: EventLook.hostLogo
        case .sun: EventLook.lumaHostFace
        }
    }
    private var gap: CGFloat {
        switch look {
        case .card: EventHostRow.gap
        case .plain: EventLook.hostGap
        case .sun: EventLook.lumaHostGap
        }
    }

    private func open() {
        guard Date().timeIntervalSince(openedAt) > HostOpener.again else { return }
        openedAt = Date()
        if team.town != nil { opener?.push(team.school) } else { opener?.push(team.route) }
    }
}
