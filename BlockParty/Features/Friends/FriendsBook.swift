//
//  FriendsBook.swift
//  Block Party — friend requests and friends (BP app docs/plans/friends, tickets 03 and 04):
//  the Friends tab's sections, the dot on the Friends tab, where you stand with each
//  person, which one button shows on every row and page, the friend menu (Unfriend, Block)
//  and Profile's Blocked list. Someone you block drops out of every list at once.
//
//  The shell holds it, as it holds `RealLifeActions`, so a row and a person's page agree.
//  A tap shows its answer at once with a light tick. The server's reply is the truth: each
//  write answers where the two now stand. A write that fails holds `RealLifeActions.hold`,
//  flips back, and once the flip is done it shakes with the error buzz while a screen with
//  the button is open. The limit and a missing name flip back at once and say why instead,
//  and so does a failed Block, after the hold: nobody should think they're safe when they
//  aren't.
//

import SwiftUI

@MainActor @Observable
final class FriendsBook {
    enum Action { case add, cancel, confirm, delete, unfriend, block, unblock }

    /// Why a tap was refused, said in Apple's alert.
    enum Problem: Identifiable, Equatable {
        /// `friend-limit`: the 41st new request in a day.
        case limit
        /// `friend-name-needed`: a request needs your name.
        case nameNeeded
        /// A Block that didn't go through (offline): their first name.
        case blockFailed(String)

        /// The server's refusals, by the message it raises.
        init?(server message: String) {
            switch message {
            case "friend_limit": self = .limit
            case "friend_name_needed": self = .nameNeeded
            default: return nil
            }
        }

        var id: String { title }

        var title: String {
            switch self {
            case .limit: "You've sent a lot of requests today. Try again tomorrow."
            case .nameNeeded: "Add your name so neighbors know who's asking."
            case .blockFailed(let name): "Couldn't block \(name)"
            }
        }

        var message: String? {
            if case .blockFailed = self { FeedStateCopy.retryMessage } else { nil }
        }
    }

    /// The Friends page as the last read gave it.
    struct Page: Equatable {
        var accepted: [Neighbor] = []
        var requests: [Neighbor] = []
        var friends: [Neighbor] = []
    }

    private(set) var page = Page()
    /// A read has come back. Until then the page shows its loading rows, never "No friends yet".
    private(set) var loaded = false
    /// The last read failed.
    private(set) var failed = false
    /// A request newer than your last visit to Friends.
    private(set) var dot = false
    /// The last read has been `seen`: its accepted lines stay until the next read, and wait for nobody.
    private var pageSeen = false
    /// A `visit` is under way.
    private var visiting = false
    /// Said in an alert, then cleared by it.
    var problem: Problem?
    /// Unfriend or Block picked in someone's ••• menu, asked once in Apple's alert on the app's root (BP app break-it 49).
    var asking: Question?

    /// A question from the friend menu: which, about whom, and the menu that asked (`friendMenuAsks`), whose button the
    /// question opens from; nil asks on the app's root.
    struct Question: Equatable {
        let action: Action
        let person: Neighbor
        var asker: UUID? = nil
    }
    /// Profile's Blocked list as the last read gave it.
    private(set) var blockedRead: [Neighbor] = []
    private(set) var blockedLoaded = false
    private(set) var blockedFailed = false
    /// One more each time a failed tap on that person flips back while a screen with the
    /// button is open; that screen's button shakes. Never goes down.
    private(set) var failures: [String: Int] = [:]
    /// People you may know as the last read gave them (daily-tab 22).
    private(set) var suggestionsRead: [Neighbor] = []
    /// Hidden with the X since that read, so they go at once.
    private var hidden: Set<String> = []
    /// People the last read added to Suggested for you since the read before it, on this phone: they come first with
    /// the blue dot until the next read (BP app friends 26).
    private(set) var fresh: Set<String> = []
    /// Where this phone keeps, per account, everyone it has read into Suggested for you; nil keeps nothing, so nobody is new.
    private let keep: UserDefaults?
    /// The account on the phone now, nil for none (the samples).
    private let account: () -> String?
    /// Where you stand with each person you tapped, over what reads gave, until a read agrees.
    private var chosen: [String: Neighbor.Relation] = [:]
    @ObservationIgnored private var writing: Set<String> = []
    /// The People you may know read on its way, by whether it `marks`; nil for none. The newest one lands (`suggests`).
    @ObservationIgnored private var suggesting: Bool?
    @ObservationIgnored private var suggests = 0
    /// Screens with the button open; a failure only buzzes while one is.
    @ObservationIgnored private var open = 0
    /// A Block or an Unblock the server took, by the person's id: the Town feed drops or takes back their posts and
    /// reads again (`AppSession`).
    @ObservationIgnored var blockChanged: (_ id: String, _ blocked: Bool) -> Void = { _, _ in }

    private let read: () async throws -> [(kind: String, neighbor: Neighbor)]
    private let readBlocked: () async throws -> [Neighbor]
    private let readDot: () async throws -> Bool
    private let markSeen: () async throws -> Void
    private let write: (Action, String) async throws -> Neighbor.Relation
    private let readSuggestions: () async throws -> [Neighbor]
    private let writeHide: (String) async throws -> Void
    /// A real account: with none, nothing is asked and taps do nothing.
    let hasAccount: () -> Bool
    private let hold: Duration
    private let flip: Duration

    init(read: @escaping () async throws -> [(kind: String, neighbor: Neighbor)],
         readBlocked: @escaping () async throws -> [Neighbor] = { [] },
         readDot: @escaping () async throws -> Bool,
         markSeen: @escaping () async throws -> Void,
         write: @escaping (Action, String) async throws -> Neighbor.Relation,
         readSuggestions: @escaping () async throws -> [Neighbor] = { [] },
         writeHide: @escaping (String) async throws -> Void = { _ in },
         hasAccount: @escaping () -> Bool,
         keep: UserDefaults? = nil, account: @escaping () -> String? = { nil },
         hold: Duration? = nil, flip: Duration? = nil) {
        self.read = read
        self.readBlocked = readBlocked
        self.readDot = readDot
        self.markSeen = markSeen
        self.write = write
        self.readSuggestions = readSuggestions
        self.writeHide = writeHide
        self.hasAccount = hasAccount
        self.keep = keep
        self.account = account
        // Join's hold and flip unless a test passes shorter ones.
        self.hold = hold ?? RealLifeActions.hold
        self.flip = flip ?? .seconds(RealLifeActions.flip)
    }

    /// Supabase, through `supabase`, the session's one client (`AppSession`), which answers the sample neighbours
    /// under DEBUG `-town-samples` (every tap accepted and going nowhere, `-friends-fail` failing each, `-friends-limit`
    /// Add friend at the daily limit) and fails every read and tap under `-town-offline`. Showing samples needs no
    /// account.
    convenience init(supabase: Supabase, keep: UserDefaults? = nil) {
        let api = CommunityAPI(supabase)
        self.init(read: { try await api.getFriends() },
                  readBlocked: { try await api.getBlocked() },
                  readDot: { try await api.friendsDot() },
                  markSeen: { try await api.markFriendsSeen() },
                  write: { try await api.friendWrite($0, $1) },
                  readSuggestions: { try await api.peopleYouMayKnow() },
                  writeHide: { try await api.hideSuggestion($0) },
                  hasAccount: { supabase.mode != .live || supabase.auth.hasAccount },
                  keep: keep, account: { supabase.auth.userId })
    }

    // MARK: What screens read

    /// Where you stand with this person: your last tap's answer, or what the read said.
    func relation(_ person: Neighbor) -> Neighbor.Relation {
        chosen[person.id] ?? person.relation
    }

    /// Everyone here but the people you blocked: for search results.
    func visible(_ people: [Neighbor]) -> [Neighbor] {
        people.filter { relation($0) != .blocked }
    }

    /// A search's answer less the people you blocked: nobody left is nobody found.
    func visible(_ state: NeighborSearch.State) -> NeighborSearch.State {
        guard case .found(let people) = state else { return state }
        let left = visible(people)
        return left.isEmpty ? .none : .found(left)
    }

    /// "Sam accepted your friend request.", unless you've since blocked Sam.
    var accepted: [Neighbor] { visible(page.accepted) }

    /// Requests still waiting on you, newest first.
    var requests: [Neighbor] {
        page.requests.filter { relation($0) == .received }
    }

    /// Your friends A to Z, a request you just confirmed among them.
    var friends: [Neighbor] {
        (page.friends + page.requests)
            .filter { relation($0) == .friends }
            .sorted { $0.displayName.localizedStandardCompare($1.displayName) == .orderedAscending }
    }

    /// Requests confirmed since the last read: the Friends tab leads Your friends with them, so
    /// a Confirm is seen landing (five-tabs 02).
    var justConfirmed: Set<String> {
        Set(page.requests.filter { relation($0) == .friends }.map(\.id))
    }

    /// People you may know: less anyone you hid, and anyone who became more than a stranger
    /// since the read, but a request you just sent stays, so its Cancel is right there. The new ones first, each part in
    /// the server's order.
    var suggested: [Neighbor] {
        let left = suggestionsRead.filter { !hidden.contains($0.id) && [.stranger, .sent].contains(relation($0)) }
        return left.filter { isNew($0) } + left.filter { !isNew($0) }
    }

    /// New to Suggested for you since your last visit: the blue dot before their name (friends 26).
    func isNew(_ person: Neighbor) -> Bool { fresh.contains(person.id) }

    /// Where `keep` holds this account's people, read or not.
    static func shownKey(_ account: String?) -> String { ["bp.suggested.shown", account].compactMap(\.self).joined(separator: ".") }

    /// Profile's Blocked list: the people you blocked, less any you just unblocked.
    var blocked: [Neighbor] {
        blockedRead.filter { relation($0) == .blocked }
    }

    /// The friend menu's rows: Unfriend and Block for a friend, Block for anyone else.
    static func menuChoices(for relation: Neighbor.Relation) -> [Action] {
        relation == .friends ? [.unfriend, .block] : [.block]
    }

    // MARK: What screens tell it

    /// Daily opened (or came back): read People you may know again. A failed read keeps the
    /// last one; an Anonymous account has none.
    /// One read at a time: a second read landing after the first would find everyone kept and clear the dots.
    /// `marks` false (Search, BP app backlog 148): the new ones stay new until the Friends tab has shown them. The Friends
    /// tab's read goes ahead of one of those, which leaving Search calls off.
    func refreshSuggestions(marks: Bool = true) async {
        guard hasAccount() else { suggestionsRead = []; return }
        guard suggesting == nil || (marks && suggesting == false) else { return }
        suggesting = marks
        suggests += 1
        let mine = suggests
        defer { if mine == suggests { suggesting = nil } }
        // Whose read this is, before the wait: an account switched meanwhile keeps none of it.
        let key = Self.shownKey(account())
        guard let people = try? await readSuggestions(), mine == suggests else { return }
        let read = Set(people.map(\.id))
        settle(read: read)
        if let keep {
            // New: read now and never before on this phone. The first read ever marks nobody.
            let before = keep.stringArray(forKey: key).map(Set.init)
            fresh = before.map { read.subtracting($0) } ?? []
            if marks { keep.set((before ?? []).union(read).sorted(), forKey: key) }
        }
        // The server lists strangers only, so someone you just asked keeps their card, and its
        // Cancel, until the app closes.
        let asked = suggestionsRead.filter { !read.contains($0.id) && relation($0) == .sent }
        withAnimation(.easeInOut(duration: RealLifeActions.flip)) { suggestionsRead = asked + people }
    }

    /// The X: they go at once, with a light tick, and never come back. A hide that fails brings
    /// them back where they were with the error buzz, while a screen with the card is open.
    func hide(_ person: Neighbor) {
        Haptics.light()
        withAnimation(Motion.smooth) { _ = hidden.insert(person.id) }
        Task {
            do {
                try await writeHide(person.id)
            } catch {
                try? await Task.sleep(for: hold)
                withAnimation(Motion.smooth) { _ = hidden.remove(person.id) }
                guard open > 0 else { return }
                Haptics.error()
                // `friend-fail-vo`'s kind of line.
                AccessibilityNotification.Announcement("Couldn't remove \(person.firstName)").post()
            }
        }
    }

    /// The Friends page opened (or came back): read it again.
    func refresh() async {
        guard hasAccount() else { reset(); return }
        do {
            let rows = try await read()
            var next = Page()
            for row in rows {
                switch row.kind {
                case "accepted": next.accepted.append(row.neighbor)
                case "request": next.requests.append(row.neighbor)
                default: next.friends.append(row.neighbor)
                }
            }
            settle(read: Set(rows.map(\.neighbor.id)))
            withAnimation(.easeInOut(duration: RealLifeActions.flip)) { page = next }
            loaded = true
            failed = false
            pageSeen = false
        } catch {
            // Called off (the tab was left) says nothing about the page.
            if !Task.isCancelled { failed = true }
        }
    }

    /// Profile's Blocked list opened (or came back): read it again.
    func refreshBlocked() async {
        guard hasAccount() else { return }
        do {
            let people = try await readBlocked()
            settle(read: Set(people.map(\.id)))
            withAnimation(.easeInOut(duration: RealLifeActions.flip)) { blockedRead = people }
            blockedLoaded = true
            blockedFailed = false
        } catch {
            blockedFailed = true
        }
    }

    /// The page has drawn what it read: the dot clears here and on the server, and the
    /// accepted lines count as seen (they go on the next read).
    func seen() async {
        guard loaded, !failed, hasAccount() else { return }
        dot = false
        pageSeen = true
        // Shown here, so the hello pill never says them after (hello-drop 06).
        HelloInbox.shared.tellAccepted(Set(page.accepted.map(\.id)))
        // Seen, the app icon's number takes the server's again (notifications 03).
        if (try? await markSeen()) != nil { await Push.badge() }
    }

    /// Something new that only the Friends page shows (BP app break-it 19): an accepted line, which the server
    /// sends until it is seen, or the dot's friend request. A Group invite lights the dot too; it shows on Groups.
    var waiting: Bool { loaded && !failed && !pageSeen && (!accepted.isEmpty || dot && !requests.isEmpty) }

    /// A visit to the Friends tab: read it again, with the dot (a launch straight onto the tab reads the page
    /// before the launch's dot is in). The Friends page has then drawn what was read: `seen`. Another of the
    /// tab's pages showed none of what waits there, so it stays unseen and the dot stays on (break-it 19).
    /// `showsFriends` is asked once the read is in: the page may have come up meanwhile. One visit at a time:
    /// a second one's `seen` could land before the first one's read, which would then come back without its lines.
    func visit(showsFriends: () -> Bool) async {
        guard !visiting else { return }
        visiting = true
        defer { visiting = false }
        await refresh()
        await refreshDot(readsPage: false)
        // The tab was left meanwhile: a read called off says nothing about what waits.
        guard !Task.isCancelled else { return }
        if showsFriends() || !waiting { await seen() }
    }

    /// The dot, read on launch, on coming back to the app and on each visit to Town. Coming on, it reads the page
    /// first, so the tap it asks for opens the Friends tab on what the dot is for (`waiting`, break-it 19).
    func refreshDot(readsPage: Bool = true) async {
        guard hasAccount() else { dot = false; return }
        guard let fresh = try? await readDot() else { return }
        if readsPage, fresh, !dot { await refresh() }
        withAnimation(.snappy) { dot = fresh }
    }

    /// Another account: nothing of the last one stays.
    func reset() {
        page = Page()
        chosen = [:]
        loaded = false
        failed = false
        dot = false
        pageSeen = false
        asking = nil
        blockedRead = []
        blockedLoaded = false
        blockedFailed = false
        suggestionsRead = []
        hidden = []
        fresh = []
    }

    func screenOpened() { open += 1 }
    func screenClosed() { open = max(0, open - 1) }

    /// A neighbour's code opened with no account: the request goes by itself once they have one
    /// (Jesse, 2026-11-06), and only to someone they don't stand anywhere with yet: logging in can
    /// bring an account that's already their friend, or that blocked them.
    func requestFromCode(_ person: Neighbor) {
        if relation(person) == .stranger { act(.add, person, ask: false) }
    }

    /// One tap on Add friend, Cancel, Confirm or Delete, or a confirmed Unfriend, Block or
    /// Unblock. A tap on someone whose last tap is still being sent does nothing: the button
    /// already shows where it's going.
    /// `ask`: false for the request a code sends by itself, at sign-up, so the alert ask never comes on the first open.
    func act(_ action: Action, _ person: Neighbor, ask: Bool = true) {
        guard !writing.contains(person.id) else {
            // A Block never goes quietly unsent.
            if action == .block { Haptics.error(); problem = .blockFailed(person.firstName) }
            return
        }
        let before = relation(person)
        let shown = Self.answer(to: action)
        Haptics.light()
        withAnimation(.easeInOut(duration: RealLifeActions.flip)) { chosen[person.id] = shown }
        writing.insert(person.id)
        let asker = account()
        Task {
            do {
                let answer = try await write(action, person.id)
                writing.remove(person.id)
                // The first Add friend that sends a request: the ask before Apple's (notifications 03).
                if ask, answer == .sent { PushAsk.shared.reached(.friend(name: person.displayName)) }
                // Blocked: off the hello pill and the bell at once, as off every list (hello-drop 06).
                if answer == .blocked { HelloInbox.shared.forget(person.id) }
                // Only for the account that asked: the next one's feed keeps them.
                if action == .block || action == .unblock, account() == asker { blockChanged(person.id, answer == .blocked) }
                withAnimation(.easeInOut(duration: RealLifeActions.flip)) { chosen[person.id] = answer }
                // Into the kept contacts answer, so a later open of Contacts doesn't offer Add again (break-it 22).
                if let keep, let account = account() { ContactsKept.note([person.id: answer], account: account, keep: keep) }
            } catch {
                await turnBack(person, to: before, after: action, error: error)
            }
        }
    }

    private func turnBack(_ person: Neighbor, to before: Neighbor.Relation, after action: Action, error: Error) async {
        let id = person.id
        let refused = (error as? SupabaseError).flatMap { Problem(server: $0.message) }
        if refused == nil { try? await Task.sleep(for: hold) }
        writing.remove(id)
        withAnimation(.easeInOut(duration: RealLifeActions.flip)) { chosen[id] = before }
        if let refused {
            problem = refused
            return
        }
        if action == .block {
            Haptics.error()
            problem = .blockFailed(person.firstName)
            return
        }
        try? await Task.sleep(for: flip)
        guard open > 0 else { return }
        failures[id, default: 0] += 1
        Haptics.error()
        // `friend-fail-vo`
        let said = switch action {
        case .add: "Couldn't send request"
        case .cancel: "Couldn't cancel request"
        case .confirm: "Couldn't confirm"
        case .delete: "Couldn't delete request"
        case .unfriend: "Couldn't unfriend"
        case .block: "Couldn't block"
        case .unblock: "Couldn't unblock"
        }
        AccessibilityNotification.Announcement(said).post()
    }

    /// A read is the truth for everyone it returned whose tap is done. Taps on people it
    /// doesn't return (a request you sent, someone you only found) stay, and so does a
    /// block: a read that left before it landed must not bring them back.
    private func settle(read ids: Set<String>) {
        chosen = chosen.filter { !ids.contains($0.key) || writing.contains($0.key) || $0.value == .blocked }
    }

    // MARK: Samples

    /// What the server answers each tap with when it works.
    static func answer(to action: Action) -> Neighbor.Relation {
        switch action {
        case .add: .sent
        case .confirm: .friends
        case .block: .blocked
        case .cancel, .delete, .unfriend, .unblock: .stranger
        }
    }

    #if DEBUG
    /// `-town-samples`: the sample neighbours as the Friends page reads them (`SampleAnswers`).
    static func samplePage() -> [(kind: String, neighbor: Neighbor)] {
        let byName = Dictionary(uniqueKeysWithValues: Neighbor.samples.map { ($0.displayName, $0) })
        let accepted = ["Marlene Ostendorf"].compactMap { byName[$0] }.map { (kind: "accepted", neighbor: $0) }
        let requests = ["Sarah Lindgren", "Junie Okonkwo"].compactMap { byName[$0] }.map { (kind: "request", neighbor: $0) }
        let friends = Neighbor.samples.filter { $0.relation == .friends }
            .sorted { $0.displayName < $1.displayName }.map { (kind: "friend", neighbor: $0) }
        return accepted + requests + friends
    }
    #endif
}
