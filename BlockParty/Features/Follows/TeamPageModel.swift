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
    /// The rows the first read sends with their card, and the cards each later read brings (school-feed 06): Sartell's
    /// 436 cards in one read took 1.7 s at the database and 1 MB.
    static let firstCards = 20
    static let moreCards = 30
    /// The row a card-less row coming on screen last asked from, and the page's order then; one read at a time.
    private var wanted: (id: String, order: [String])?
    private var filling = false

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
        async let events = try? api.schoolFeed(id, cards: Self.firstCards)
        if let read = await page {
            profile = read
            actions.read(activities: read.activities)
        }
        if var read = await events {
            // A refresh keeps the cards already read further down until they are read again.
            if let old = feed { read.fill(old.events) }
            feed = read
        }
        failed = profile == nil || feed == nil
        await follow
    }

    /// A row without its card came on screen: reads the cards of the next `moreCards` rows without one, from it on in
    /// `order` (the ids the page shows, a picked chip's alone). A row asked while a read runs waits for it; a failed
    /// read leaves the rows as they are for their next coming on screen.
    func fill(from id: String, order: [String]) async {
        wanted = (id, order)
        guard !filling, let team = team.id else { return }
        filling = true
        defer { filling = false }
        while let want = wanted, let feed {
            wanted = nil
            let held = Set(feed.events.map(\.id))
            let ids = Array(want.order.drop { $0 != want.id }.filter { !held.contains($0) }.prefix(Self.moreCards))
            guard !ids.isEmpty, let cards = try? await api.schoolCards(team, ids: ids) else { return }
            self.feed?.fill(cards, asked: Set(ids))
        }
    }
}
