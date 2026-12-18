//
//  TeamPageModel.swift
//  Block Party — what a school's page (`TeamPage`) reads: `team_page`, the school with its activities, and beside it
//  `school_feed`, its Events as Town cards (BP app school-feed 02). Every read goes through the injected client, the
//  app's one (`Supabase.app`) unless a test hands it a fake (the run's review).
//

import SwiftUI

@MainActor @Observable
final class TeamPageModel {
    let team: Game.Team
    let api: CommunityAPI
    /// The school and its activities; nil until read.
    private(set) var profile: TeamProfile?
    /// The page couldn't be read and there is none to show: the page says so once.
    private(set) var failed = false
    /// The school's Events, nil while they load.
    private(set) var feed: SchoolFeed?

    init(team: Game.Team, supabase: Supabase? = nil) {
        self.team = team
        api = CommunityAPI(supabase ?? .app)
    }

    /// Reads the page and its feed side by side, and whether you follow the school (`follow_card`, BP app added-pill
    /// 08): a follow made where this page never saw it shows Following. A failed read keeps what the page showed.
    func load(_ actions: RealLifeActions) async {
        guard let id = team.id else { return }
        // Awaited below: a child task not awaited is cancelled when load returns, and the follow read with it.
        async let follow: Void = actions.refreshFollow(FollowTarget(type: .team, id: id))
        async let page = try? api.teamPage(id)
        async let events = try? api.schoolFeed(id)
        if let read = await page {
            profile = read
            actions.read(activities: read.activities)
        }
        if let read = await events { feed = read }
        failed = profile == nil || feed == nil
        await follow
    }
}
