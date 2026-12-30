//
//  OwnerModel.swift
//  Block Party — a business account's Place (BP app docs/plans/business-accounts, ticket 03): which Place this account
//  runs or waits on, where a Place page's Claim stands, and the server calls the business setup makes. Only the
//  server decides linked or waiting (`place_claims`, ticket 02); the app asks and shows.
//

import Foundation
import Observation

/// Where a Place's Claim stands for this account (`place_claim_state`).
enum ClaimState: String, Decodable {
    /// You run it.
    case linked
    /// Your Claim on it waits for Jesse's check: the Place stays locked.
    case waiting
    /// Someone else runs it.
    case taken
    /// Nobody does: its page asks "Is this yours?".
    case open
    /// Nobody does, but you're under 13 or gave no birthday (an Owner is 13 or older): its page asks nothing.
    case young
}

/// One Place or Organizer page the match found: a Place by its registry id, as Search draws it; an Organizer's page
/// (business-accounts 08) by its page id, its kind line ("Arts festival") as its address.
struct PlaceMatch: Decodable, Hashable, Identifiable {
    let entryId: String
    let name: String
    let address: String?
    let logoUrl: String?
    /// `logo_url`'s kind, "logo" or "photo": the Place's or page's picture by the one rule (codebase-health-4 01).
    var pictureKind: String? = nil
    /// Its own website domain, where the email code can go; nil when it has none of its own.
    let emailDomain: String?
    /// An Organizer's page (`match_pages`); nil for a Place.
    var page: Bool? = nil
    var id: String { entryId }
    var isPage: Bool { page == true }
    /// Its picture as its Town card's mark shows it; nil, its letter.
    var picture: PlacePicture? {
        logoUrl.flatMap(URL.init(string:)).map { PlacePicture(url: $0, kind: pictureKind == "logo" ? .logo : .photo) }
    }
}

/// The calls a Claim makes (migrations `*_place_claims.sql`, `*_organizers.sql`, `*_place_claim_state.sql`,
/// `*_match_pages.sql`).
struct ClaimAPI {
    let db: Supabase

    /// Up to five open, unclaimed Places for the name typed, best first, then up to five Organizer pages; both read at
    /// once, and a name that starts with what was typed before one that only holds it (`ranked`).
    func match(_ name: String) async throws -> [PlaceMatch] {
        let args: [String: Any] = ["p_town": Town.slug, "p_name": name]
        // Organizer pages are the extra: a failed read of them keeps the Places.
        async let pages = try? Supabase.decode(await db.rpc("match_pages", args), as: [PlaceMatch].self)
        let places: [PlaceMatch] = try Supabase.decode(await db.rpc("match_places", args))
        return Self.ranked(places + (await pages ?? []), typed: name)
    }

    /// Names that start with what was typed first, each group in the order it came: "sal" puts Sal's Bar & Grill over
    /// Heartland Door Sales (BP app backlog 20). Case and accents aside.
    static func ranked(_ matches: [PlaceMatch], typed: String) -> [PlaceMatch] {
        let typed = typed.trimmingCharacters(in: .whitespaces)
        guard !typed.isEmpty else { return matches }
        let starts = { (match: PlaceMatch) in
            match.name.range(of: typed, options: [.anchored, .caseInsensitive, .diacriticInsensitive]) != nil
        }
        return matches.filter(starts) + matches.filter { !starts($0) }
    }

    /// A waiting Claim on the Place or Organizer page (one per account: a new pick replaces the last).
    func claim(_ match: PlaceMatch, typed: String?) async throws {
        var args: [String: Any] = match.isPage ? ["p_page": match.entryId] : ["p_entry": match.entryId]
        if let typed { args["p_typed"] = typed }
        try await db.rpc(match.isPage ? "claim_page" : "claim_place", args)
    }

    /// Sends a six-digit code to `local`@ the Place's own domain; answers the address it went to.
    func sendCode(_ local: String) async throws -> String {
        try Supabase.decode(await db.rpc("send_claim_code", ["p_local": local]))
    }

    /// The right code links at once.
    func check(_ code: String) async throws -> Bool {
        try Supabase.decode(await db.rpc("check_claim_code", ["p_code": code]), as: String.self) == "linked"
    }

    /// Adds a Place or an Organizer's page that isn't in BlockParty yet (business-accounts 05): the ask's id, for the
    /// AI check (`checkAsk`).
    func propose(page: Bool, name: String, address: String, website: String, instagram: String,
                 facebook: String, category: String? = nil, showStreet: Bool = true) async throws -> String {
        try Supabase.decode(await db.rpc("propose_place", [
            "p_town": Town.slug, "p_kind": page ? "page" : "place", "p_name": name, "p_address": address,
            "p_website": website, "p_instagram": instagram, "p_facebook": facebook,
            "p_category": category ?? NSNull(), "p_show_street": showStreet]))
    }

    /// What the AI check said of an ask.
    enum AskAnswer: Equatable {
        /// Two yeses: its page is live (the Place's entry id or the page's id) and you run it.
        case live(String)
        /// Two noes: why, in words for the owner.
        case declined(String)
        /// A split, no answer, or a street with no map pin: an agent looks.
        case waiting
    }

    /// The AI check on an ask (`moderate-post` `ask`), which makes its page on two yeses (Jesse, 2026-12-07).
    func checkAsk(_ id: String) async -> AskAnswer {
        struct Answer: Decodable { let ok: Bool; let reason: String?; let target: String? }
        guard let data = try? await db.invoke("moderate-post", ["ask": id]),
              let said = try? JSONDecoder().decode(Answer.self, from: data) else { return .waiting }
        if said.ok, let target = said.target { return .live(target) }
        // "Waiting." is the 202's: a split or no pin.
        if !said.ok, let why = said.reason, !why.isEmpty, why != "Waiting." { return .declined(why) }
        return .waiting
    }

    /// Drops your waiting Claim, or lets go of your Place.
    func cancel() async throws { try await db.rpc("unlink_place") }

    /// Where this Place's Claim stands for you, and its own email domain.
    func state(_ entry: String) async throws -> (state: ClaimState, emailDomain: String?) {
        struct Row: Decodable { let state: ClaimState; let emailDomain: String? }
        let rows: [Row] = try Supabase.decode(await db.rpc("place_claim_state", ["p_entry": entry]))
        return (rows.first?.state ?? .open, rows.first?.emailDomain)
    }

    /// Your own Claim that waits or is linked, if any (one at a time); an Organizer page's with its name and picture.
    func mine() async throws -> OwnerModel.Mine? {
        let rows: [OwnerModel.Mine] = try Supabase.decode(await db.rest("place_claims", [
            ("select", "target,state,kind"), ("user_id", "eq.\(try db.userID)"), ("kind", "in.(place,page)"),
            ("state", "in.(waiting,linked)")]))
        guard var mine = rows.first else { return nil }
        if mine.kind == "page" {
            struct Page: Decodable { let name: String }
            let page: [Page] = try Supabase.decode(await db.rest("town_pages", [
                ("select", "name"), ("id", "eq.\(mine.target)")]))
            mine.name = page.first?.name
        }
        // Its card's mark, not Search's logo, which some Places lack (Holistic Flower Farm showed "H"). Extra: a
        // failed read keeps the Claim, and the letter shows.
        mine.mark = try? await Self.mark(db, kind: mine.kind, target: mine.target)
        return mine
    }

    /// A Place's or an Organizer page's picture as its Town card's mark shows it (`place_mark`, `page_mark`): the one
    /// rule (BP app codebase-health-4 01). nil: none, and its letter shows.
    static func mark(_ db: Supabase, kind: String, target: String) async throws -> PlacePicture? {
        let read = kind == "page" ? try await db.rpc("page_mark", ["p_page": target])
                                  : try await db.rpc("place_mark", ["p_entry": target])
        // No picture (null, or a url-less kind): its letter.
        return try? Supabase.decode(read, as: PlacePicture.self)
    }

    /// The name of your Add your business request the AI check left open for an agent (one at a time), if any.
    func asked() async throws -> String? {
        struct Row: Decodable { let name: String }
        let rows: [Row] = try Supabase.decode(await db.rest("place_proposals", [
            ("select", "name"), ("user_id", "eq.\(try db.userID)"), ("state", "eq.open")]))
        return rows.first?.name
    }

    /// Typed as an owner might type it: the part before any @, no spaces.
    static func local(_ typed: String) -> String {
        String(typed.split(separator: "@", maxSplits: 1, omittingEmptySubsequences: false).first ?? "")
            .filter { !$0.isWhitespace }
    }

    /// A server refusal as one plain line on the screen it happened on.
    static func words(_ error: Error) -> String {
        let text = (error as? SupabaseError)?.message ?? ""
        switch true {
        case text.contains("claim_owner_age"): return "You need to be 13 or older to run a page."
        case text.contains("claim_taken"): return "This business already has an owner."
        case text.contains("claim_turned_down"): return "We couldn't confirm this one. Write to blockparty.mn.app@gmail.com"
        case text.contains("claim_one_place"): return "You already run a business page."
        case text.contains("claim_no_place"): return "We can't find this business right now."
        case text.contains("claim_bad_email"): return "Check the email and try again."
        case text.contains("claim_code_expired"), text.contains("claim_no_code"): return "That code ran out. Send a new one."
        case text.contains("claim_code_limit"): return "Too many codes. We'll check it instead."
        case text.contains("proposal_exists"): return "It's already in BlockParty."
        case text.contains("proposal_limit"): return "Too many tries today. Try again tomorrow."
        case text.contains("claim_proposal_open"): return "Your request is still waiting."
        case text.contains("proposal_open"): return "You already asked us to add one."
        case text.contains("proposal_claim_waiting"): return "You already have a request waiting."
        case text.contains("proposal_needs_address"): return "Add its street address."
        case text.contains("proposal_bad_name"): return "Check the name and try again."
        default: return "No connection. Try again."
        }
    }
}

/// The account's Place, for the tab bar, You and the Place page: one read at the launch, on an account change and
/// after the business setup. A business account is one with a Claim waiting or linked (picked, Jesse's yes
/// 2026-12-06: Create takes Friends' place in its tab bar).
@Observable
final class OwnerModel {
    struct Mine: Decodable, Equatable {
        let target: String
        let state: ClaimState
        /// "place" or "page" (an Organizer's, business-accounts 08).
        var kind = "place"
        /// An Organizer page's name (a Place's name comes from Search).
        var name: String? = nil
        /// Its picture as its Town card's mark shows it (`place_mark`, `page_mark`; BP app codebase-health-4 01).
        var mark: PlacePicture? = nil

        /// Its picture wherever it shows as yours (You, Switch, New post, Insights, a post on its way); nil, its letter.
        var face: PlacePicture? { mark }

        /// Its page: an Organizer's, or the Place's as Search opens it.
        func open(_ opener: Opener) {
            if kind == "page" { opener.open(.townPage(.page(id: target, name: name ?? ""))) } else { opener.openPlace(entry: target) }
        }
    }

    /// Where the business setup opens.
    enum Setup: Identifiable, Equatable {
        /// From sign-up: a business or an organization, then its name (BP app business-accounts 27).
        case kind
        /// From the app's Add your business: find your business by name.
        case find
        /// From a Place page's "Is this yours?": that Place, at Confirm it's yours.
        case place(PlaceMatch)
        var id: String {
            switch self {
            case .kind: "kind"
            case .find: "find"
            case .place(let p): p.entryId
            }
        }
    }

    private(set) var mine: Mine?
    /// With no Claim, the name of your Add your business request still open: You shows it waiting (business-accounts
    /// 19). It makes no business account: nothing runs yet, so the tab bar stays a neighbour's.
    private(set) var asked: String?
    /// The setup's cover is up.
    var setup: Setup?
    /// Post on your Place's page, or Create in the tab bar: New post opens.
    var composing = false
    var business: Bool { mine != nil }
    /// The account's Claim has been asked for once, answered or not: until then an Owner's Insights tab, opened where
    /// you left off, waits for it rather than falling back to Town.
    private(set) var read = false
    /// The Place or Organizer page you run, once linked: a waiting one is locked, so it never posts.
    var linked: Mine? { mine?.state == .linked ? mine : nil }

    /// Switched to your Place (BP app business-accounts 09, Facebook's Switch to Page): New post posts as it. Kept on
    /// the phone, by the Place's id, until you switch back; it counts only while that Place is yours, so another account
    /// signing in here never posts as it.
    var asPlace: Bool {
        get { linked.map { $0.target == switchedTo } ?? false }
        set { switchedTo = newValue ? linked?.target : nil }
    }
    private var switchedTo = UserDefaults.standard.string(forKey: OwnerModel.asPlaceKey) {
        didSet { UserDefaults.standard.set(switchedTo, forKey: Self.asPlaceKey) }
    }
    static let asPlaceKey = "owner.switchedTo"

    /// The Place or Organizer page you run, once linked, with its name (a Place's from Search's read) and picture,
    /// switched to it or not: Switch's row and Insights. nil while waiting, or with none.
    var yours: PostingAs? {
        guard let mine = linked else { return nil }
        if mine.kind == "page" { return PostingAs(kind: .page, id: mine.target, name: mine.name ?? "", mark: mark) }
        return PostingAs(kind: .place, id: mine.target, name: yourItem?.name ?? mine.name ?? "", mark: mark)
    }

    /// Your Place's Search item once linked, for its page and its letter; nil for an Organizer's page, or before Search
    /// has read it.
    var yourItem: SearchItem? {
        guard let mine = linked, mine.kind != "page" else { return nil }
        return places.first { $0.entryId == mine.target }
    }

    /// Who the account acts as (codebase-health-4 05): your Place or page while switched to it, else nil (you). New
    /// post posts as it.
    var actingAs: PostingAs? { asPlace ? yours : nil }

    /// Your Claim's Place or page by name, waiting or linked; nil with none, or a Place Search hasn't read.
    var claimName: String? {
        mine.flatMap { mine in (mine.kind == "page" ? nil : places.first { $0.entryId == mine.target }?.name) ?? mine.name }
    }

    /// Your Claim when it is on this Place (`entry`), waiting or linked: its page's Post or Waiting at once.
    func claim(place entry: String?) -> Mine? {
        mine.flatMap { $0.kind == "place" && $0.target == entry ? $0 : nil }
    }

    /// The Organizer page you run, when it is this one: its Post and Insights.
    func runs(page id: String) -> Mine? {
        linked.flatMap { $0.kind == "page" && $0.target == id ? $0 : nil }
    }

    /// Switch opens from your name once a Place or page is yours (New post, You).
    var canSwitch: Bool { linked != nil }

    /// The tabs the shell's bar shows for this account (five-tabs 17): an Owner's has Insights in Friends' place.
    var bar: [Tab] { Tab.bar(business: business) }

    /// What the You tab shows (business-accounts 14, 07's screen 6): switched to your Place, its page as Search opens it;
    /// your Organizer page, that page; else your own Profile. Switched on this phone but your Claim not read yet (a cold
    /// start), or a Place Search hasn't read yet, is `.loading`, so you never see yourself first and then the Place;
    /// your Profile once both are read and it isn't yours, or Search has no page for it.
    enum YouShows: Equatable {
        case profile
        case loading
        case place(SearchItem)
        case page(id: String, name: String)

        /// Which page it is, for the swap's fade: a Place read again (its photos, its count) is the same page.
        var key: String {
            switch self {
            case .profile: "profile"
            case .loading: "loading"
            case .place(let item): "place:\(item.id)"
            case .page(let id, _): "page:\(id)"
            }
        }
    }

    var youShows: YouShows {
        if !read, switchedTo != nil { return .loading }
        guard let acting = actingAs else { return .profile }
        if acting.kind == .page { return .page(id: acting.id, name: acting.name) }
        if let item = yourItem, item.opens { return .place(item) }
        return placesLoaded ? .profile : .loading
    }

    /// Your Place while You shows its page: the round button's and Settings' top card's face and name; nil, you.
    var pageAs: PostingAs? { youShows == .profile ? nil : actingAs }

    /// Switch is up from your Place's name on the You tab (business-accounts 14).
    var switching = false

    /// The picture of the Place or Organizer page you run (`Mine.face`).
    var mark: PlacePicture? { linked?.face }

    /// Post on your Place's page or its row on You: New post, as the Place.
    func post() {
        asPlace = true
        composing = true
    }

    let api: ClaimAPI
    /// Search's read, for your Place's name and page (the session's).
    private let search: SearchModel
    private var places: [SearchItem] { search.items }
    private var placesLoaded: Bool { search.placesLoaded }

    init(supabase: Supabase, search: SearchModel) {
        api = ClaimAPI(db: supabase)
        self.search = search
    }

    func refresh() async {
        // A Claim turned down or cancelled reads as none; no signal keeps what was there.
        do { mine = try await api.mine() } catch { read = true; return }
        read = true
        // A Claim fills the row, so a request is read only without one; linked or turned down, it reads as none.
        do { asked = mine == nil ? try await api.asked() : nil } catch {}
    }

    func accountChanged() {
        mine = nil
        asked = nil
        read = false
    }

    /// Cancel request on the waiting pill, or Settings' Remove business (BP app business-accounts 33): the page stays and
    /// the next owner can claim it. You're yourself again, and claiming the same Place later doesn't open switched to it.
    func cancel() async throws {
        try await api.cancel()
        switchedTo = nil
        mine = nil
    }

    /// A sign-up that said yes to the business pop-up asks for the setup once the app is up
    /// (`OnboardingStore.takeSetup`).
    func openSetupIfAsked(_ defaults: UserDefaults = .standard) {
        #if DEBUG
        if LaunchFlags.has(.businessSetup), !Self.flagUsed {
            Self.flagUsed = true
            let value = LaunchFlags.value(.businessSetup)
            setup = value == "kind" ? .kind : value.flatMap { SampleClaim.place($0) }.map { .place($0) } ?? .find
            return
        }
        #endif
        guard OnboardingStore.takeSetup(defaults) else { return }
        setup = .kind
    }

    #if DEBUG
    /// `-business-setup` opens it once a launch.
    private static var flagUsed = false
    #endif
}
