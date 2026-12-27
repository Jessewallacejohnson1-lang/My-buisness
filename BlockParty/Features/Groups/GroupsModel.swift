//
//  GroupsModel.swift
//  Block Party — the Town's Groups, once (BP app codebase-health-3 08). One model held by the session: every screen
//  that shows a Group (You, Friends, Search, a chat, the hello pill, the Group page) reads it, so a join, an Admin's
//  edit or close, or an ask shows everywhere at once. Being in a Group stays `RealLifeActions`' (its member write);
//  this tells it each read, and asks it who's in what to split the list into your Groups and Groups to join, once
//  for Friends, your Profile, You and Send to (BP app codebase-health-5 05).
//

import Foundation

@MainActor @Observable
final class GroupsModel {
    /// The Town's Groups, each saying whether you're in it (`get_groups`), nil until the first read lands. An Admin's
    /// change is laid over it at once.
    private(set) var all: [TownGroup]?
    /// The last read failed; a list already read stays (break-it 20).
    private(set) var failed = false
    /// The private Groups you asked to join. A tap flips at once and turns back, with a shake, when the server says no.
    private(set) var asked: Set<String> = []
    private(set) var askFailures: [String: Int] = [:]
    /// An Admin's change to a Group the list doesn't hold (not read yet, or a DEBUG sample), kept until a read has it.
    private var kept: [String: TownGroup] = [:]

    /// Groups just joined from a Join row, still under Groups to join showing Joined until `joinedHold` is up.
    private var holding: Set<String> = []
    /// Whether you're in a Group, this session's joins and leaves laid over the read (`RealLifeActions.member`; the
    /// session sets it). The read's own word until then.
    @ObservationIgnored var isMember: (TownGroup) -> Bool = { $0.joined }
    /// A Group just joined holds its Joined this long before it moves up into yours: Attend's hold (BP app taste
    /// buttons-and-pills 2026-10-19).
    @ObservationIgnored private let joinedHold: Duration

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
    init(supabase: Supabase, joinedHold: Duration = .milliseconds(750)) {
        api = CommunityAPI(supabase)
        self.joinedHold = joinedHold
    }

    func group(_ id: String) -> TownGroup? { all?.first { $0.id == id } ?? kept[id] }

    // MARK: Yours, and the rest to join

    /// The Groups you're in, in the read's order (Search's).
    var yours: [TownGroup] { (all ?? []).filter(isMember) }

    /// Your Groups, and Groups to join in their order; one just joined stays with the rest while it shows Joined.
    func split(now: Date) -> (mine: [TownGroup], open: [TownGroup]) {
        Self.split(all ?? [], member: { isMember($0) && !holding.contains($0.id) }, now: now)
    }

    /// Every Group in Groups to join's order, yours among them (See all, each row with Join or Joined).
    func everyGroup(now: Date) -> [TownGroup] { Self.split(all ?? [], member: { _ in false }, now: now).open }

    /// Yours stay in the read's order; the rest go invited first, then soonest get-together.
    static func split(_ all: [TownGroup], member: (TownGroup) -> Bool, now: Date) -> (mine: [TownGroup], open: [TownGroup]) {
        // "2026-11-03 18:00"; "~" sorts after every digit, so a group with no get-together still
        // to come (or no time) comes after those that have one; ties keep Search's order.
        func next(_ group: TownGroup) -> String {
            Self.next(group, now: now).map { $0.day + " " + ($0.time ?? "~") } ?? "~"
        }
        // Each group's next get-together worked out once, not on every comparison of the sort.
        let keyed: [(at: Int, next: String, group: TownGroup)] =
            all.filter { !member($0) }.enumerated().map { (at: $0.offset, next: next($0.element), group: $0.element) }
        // A Group you were invited to comes first (start-a-group 02).
        let open = keyed.sorted { a, b in
            let (ai, bi) = (a.group.invitedBy != nil, b.group.invitedBy != nil)
            return ai != bi ? ai : a.next != b.next ? a.next < b.next : a.at < b.at
        }.map(\.group)
        return (all.filter(member), open)
    }

    /// A Group's next get-together still to come: a timed one before it starts, an untimed one through
    /// its day. `get_groups` can still list one from earlier today.
    static func next(_ group: TownGroup, now: Date) -> TownGroup.Meeting? {
        group.meetings.first { YouCalendar.stillToCome($0, now: now) }
    }

    /// A Join row's Join took: Joined shows on its row, then the Group moves up into yours.
    func joined(_ group: TownGroup) {
        holding.insert(group.id)
        Task {
            try? await Task.sleep(for: joinedHold)
            holding.remove(group.id)
        }
    }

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
        guard sent == turn, case .success(let list) = result else {
            // The read is shared and never cancelled with a caller, so its failure is the network's, whichever caller
            // comes back first: the first back being one whose page left kept the Groups tab grey for good (BP app
            // codebase-health-5 08).
            if sent == turn, case .failure(let error) = result, !(error is CancellationError) { failed = true }
            return nil
        }
        guard first else { return list }
        failed = false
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
        failed = false
        kept = [:]
        asked = []
        askFailures = [:]
        holding = []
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

    /// The faces on a Group page, you left out; nil when the read failed or you're not inside the Group.
    func faces(_ id: String) async -> GroupFaces? {
        (try? await api.groupFaces(id)) ?? nil
    }

    /// The Admin takes one of the Group's own Events off its Calendar.
    func takeOff(_ eventID: String) async throws { try await api.takeOffGroupEvent(eventID) }
}
