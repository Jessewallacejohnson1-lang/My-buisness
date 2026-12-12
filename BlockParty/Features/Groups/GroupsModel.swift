//
//  GroupsModel.swift
//  Block Party — the Town's Groups, once (BP app codebase-health-3 08). One model held by the session: every screen
//  that shows a Group (You, Friends, Search, a chat, the hello pill, the Group page) reads it, so a join, an Admin's
//  edit or close, or an ask shows everywhere at once. Being in a Group stays `RealLifeActions`' (its member write);
//  this tells it each read.
//

import Foundation

@MainActor @Observable
final class GroupsModel {
    /// The Town's Groups, each saying whether you're in it (`get_groups`), nil until the first read lands. An Admin's
    /// change is laid over it at once.
    private(set) var all: [TownGroup]?
    /// The private Groups you asked to join. A tap flips at once and turns back, with a shake, when the server says no.
    private(set) var asked: Set<String> = []
    private(set) var askFailures: [String: Int] = [:]
    /// An Admin's change to a Group the list doesn't hold (not read yet, or a DEBUG sample), kept until a read has it.
    private var kept: [String: TownGroup] = [:]
    /// Each Group's card colour and Pinned as last read or saved (start-a-group 10), so a page opens in its colour.
    private(set) var looks: [String: GroupLook] = [:]

    /// Told each fresh read, so `RealLifeActions` knows who's in what (the session sets it).
    @ObservationIgnored var onRead: (([TownGroup]) -> Void)?
    /// Told each time the list changes (a read, an edit, a close), so Search's shelf is built once per change.
    @ObservationIgnored var onChange: (([TownGroup]) -> Void)?

    @ObservationIgnored private let api: CommunityAPI
    /// The read out now, which a second ask joins rather than sending its own, and `taps` when it went.
    @ObservationIgnored private var reading: (turn: Int, taps: Int, task: Task<[TownGroup], Error>)?
    /// Moves on with every account change and every write, so a read sent before it never lands.
    @ObservationIgnored private var turn = 0
    /// How many asks were tapped: a read begun before the last one says nothing of them.
    @ObservationIgnored private var taps = 0
    /// Moves on with every account change, so a write the last account sent never turns anything back.
    @ObservationIgnored private var account = 0

    /// Every read and write through `supabase`, the session's one client. Under DEBUG `-town-offline` each fails;
    /// `-town-samples` reads the Town's real Groups, as Search always has, and its writes go nowhere.
    init(supabase: Supabase) {
        api = CommunityAPI(supabase)
    }

    func group(_ id: String) -> TownGroup? { all?.first { $0.id == id } ?? kept[id] }

    // MARK: Reads

    /// The Groups. Asks made together share one request; `fresh` (after a write whose read must start after it)
    /// sends a new one, and the one out then never lands. Returns the list, nil when the read failed or something
    /// overtook it; a failed read keeps the last list.
    @discardableResult
    func read(fresh: Bool = false) async -> [TownGroup]? {
        if fresh { turn += 1 }
        let sent = turn
        let task: Task<[TownGroup], Error>, asks: Int
        if let out = reading, out.turn == sent {
            (task, asks) = (out.task, out.taps)
        } else {
            let api = api
            (task, asks) = (Task { try await api.getGroups() }, taps)
            reading = (sent, asks, task)
        }
        let result = await task.result
        // Two callers sharing a read land it once: the first back lands it, the rest just get the list.
        let first = reading?.task == task
        if first { reading = nil }
        guard sent == turn, case .success(let list) = result else { return nil }
        guard first else { return list }
        if all != list {
            all = list
            onChange?(list)
        }
        kept = kept.filter { id, _ in !list.contains { $0.id == id } }
        if asks == taps { asked = Set(list.filter(\.asked).map(\.id)) }
        onRead?(list)
        return list
    }

    /// A new account sees none of the last one's Groups or asks, and a read the last one sent never lands.
    func accountChanged() {
        turn += 1
        account += 1
        reading = nil
        all = nil
        kept = [:]
        asked = []
        askFailures = [:]
        looks = [:]
    }

    // MARK: Writes

    /// An Admin's change (Edit group, When you meet, handed over): on every screen at once, then read again.
    func saved(_ group: TownGroup) {
        show(group)
        Task { await read(fresh: true) }
    }

    /// A change to lay over the list with no read (Leave clears who invited you; the member write reads after it).
    func show(_ group: TownGroup) {
        if let at = all?.firstIndex(where: { $0.id == group.id }) {
            all?[at] = group
            if let all { onChange?(all) }
        } else {
            kept[group.id] = group
        }
    }

    /// Closed by its Admin: out of every list at once, then read again.
    func closed(_ id: String) {
        kept[id] = nil
        if let at = all?.firstIndex(where: { $0.id == id }) {
            all?.remove(at: at)
            if let all { onChange?(all) }
        }
        Task { await read(fresh: true) }
    }

    func isAsked(_ group: TownGroup) -> Bool { asked.contains(group.id) }

    /// Ask to join a private Group, or take the ask back.
    func toggleAsk(_ group: TownGroup) async {
        let on = !asked.contains(group.id), at = account
        taps += 1
        if on { asked.insert(group.id) } else { asked.remove(group.id) }
        Haptics.selection()
        do {
            try await api.askToJoin(group.id, on: on)
        } catch {
            Log.network("GroupsModel: ask \(on) for \(group.id) failed: \(error)")
            guard at == account else { return }
            if on { asked.remove(group.id) } else { asked.insert(group.id) }
            askFailures[group.id, default: 0] += 1
        }
    }

    /// The Admin's yes or no to one ask; the member count and the Requests count come from the read after it.
    func answer(_ id: String, user: String, yes: Bool) async throws {
        try await api.answerJoin(id, user: user, yes: yes)
        Task { await read(fresh: true) }
    }

    // MARK: One Group's page

    /// The Admin's asks waiting on a Group.
    func requests(_ id: String) async throws -> [Neighbor] { try await api.joinRequests(id) }

    /// A Group page's Calendar, its two reads at once: the Events found for it (`get_group_events`) and its
    /// get-togethers, rule and what its Admin may take off (`get_group_calendar`). Each nil when it failed.
    func calendar(_ id: String) async -> (events: [FeedCardItem]?, calendar: GroupCalendar.Read?) {
        async let found = api.groupEvents(id)
        async let read = api.groupCalendar(id)
        return (try? await found, try? await read)
    }

    /// A Group's look, read again. A failed read keeps the last one.
    func readLook(_ id: String) async {
        guard let read = try? await api.groupLook(id) as GroupLook?? else { return }
        looks[id] = read ?? GroupLook()
    }

    /// The Admin's card colour and Pinned: on the page at once once the server has it.
    func saveLook(_ id: String, _ look: GroupLook) async throws {
        #if DEBUG
        if id == "sample-group" { looks[id] = look; return }
        #endif
        try await api.setGroupLook(id, look)
        looks[id] = look
    }

    /// The faces on a Group page's cards, nil when the read failed or you're not inside the Group.
    func faces(_ id: String, next: TownGroup.Meeting?) async -> GroupFaces? {
        (try? await api.groupFaces(id, next: next)) ?? nil
    }

    #if DEBUG
    /// A sample Group's look, with no read.
    func showLook(_ id: String, _ look: GroupLook) { looks[id] = look }
    #endif

    /// The Admin takes one of the Group's own Events off its Calendar.
    func takeOff(_ eventID: String) async throws { try await api.takeOffGroupEvent(eventID) }
}
