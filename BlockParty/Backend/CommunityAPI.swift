//
//  CommunityAPI.swift
//  Block Party — the community query layer, PostgREST over URLSession.
//
//  Every query mirrors packages/core/src/community.ts: same tables, same filters,
//  same client-side derivation of going_count / member_count / rsvpd / joined /
//  from_joined_club via the N+1 batch pattern. RLS is enforced server-side.
//

import CoreLocation
import Foundation
// Its `CLLocationCoordinate2D: Equatable`, which `EventSpot` and the coordinate's `Hashable` below lean on.
import Turf

/// One thing waiting for the admin's yes (`list_held`, BP app launch-ready 07): a neighbour's Event or post the
/// instant check didn't pass on, or a found Event (ADR-021).
struct PendingPost: Identifiable, Hashable, Decodable {
    let id: String
    let kind: PostKind
    /// When the instant check was asked and gave no answer; nil when it never checked.
    let checkedAt: String?
    let card: ReviewCard
    /// Nil for a found Event, or a neighbour whose account is gone.
    let poster: ReviewPoster?
}

/// Why the admin declined an event in the Review queue (`club_events.review_reason`).
/// The misread share of found events decides when they may publish on their own.
enum DeclineReason: String, CaseIterable, Identifiable {
    case notEvent = "not_event", wrongWhen = "wrong_when", wrongPlace = "wrong_place",
         wrongTitle = "wrong_title", other
    var id: String { rawValue }

    /// Placeholder words; Jesse writes the final ones.
    var label: String {
        switch self {
        case .notEvent: "Not an event"
        case .wrongWhen: "Wrong date or time"
        case .wrongPlace: "Wrong place"
        case .wrongTitle: "Wrong title"
        case .other: "Something else"
        }
    }
}

/// A friend Going as `get_town_feed` and `get_my_going` send them: first name and photo
/// (town-feed 28, you-tab 07).
private struct FriendRow: Decodable {
    let name: String
    let photo: String?
    var feed: FeedFriend { FeedFriend(name: name, photo: photo.flatMap(URL.init(string:))) }
}

/// The app's one Event decoder: an Event card (`private.event_cards`, BP app codebase-health-2), everything
/// one Event shows wherever it appears, as every Event read sends it in its `card` (the Town feed, the Event
/// of the day, Going, Liked and the bell). A new Event field is one key in the card source and one here.
extension UpcomingEvent: Decodable {
    /// A card that doesn't decode is no Event: that row is left out, never the read.
    struct Lenient: Decodable {
        let value: UpcomingEvent?
        init(from decoder: Decoder) { value = try? UpcomingEvent(from: decoder) }
    }

    private enum CardKeys: String, CodingKey {
        case id, title, eventDate, startTime, location, imageUrl, category, clubName, sourceName, endAt, allDay,
             createdAt, goingCount, going, heartCount, hearted, cancelled, placePicture, hostPicture, host, teams, collabs, description, price, ages,
             signupBy, what, sourceUrl, game, friendsGoing, liveKind, recurrence, lat, lng, noPlace, part, friendsOnly, oneActivity
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CardKeys.self)
        func text(_ key: CardKeys) throws -> String? { try c.decodeIfPresent(String.self, forKey: key) }
        self.init(id: try c.decode(String.self, forKey: .id), title: try c.decode(String.self, forKey: .title),
                  eventDate: try c.decode(String.self, forKey: .eventDate), startTime: try text(.startTime),
                  location: try text(.location), goingCount: try c.decode(Int.self, forKey: .goingCount),
                  createdAt: try c.decode(String.self, forKey: .createdAt), imageUrl: try text(.imageUrl),
                  rsvpd: try c.decodeIfPresent(Bool.self, forKey: .going) ?? false, clubName: try text(.clubName),
                  category: EventCategory.from(try text(.category)), endAt: DateHelpers.timestamp(try text(.endAt)),
                  isAllDay: try c.decodeIfPresent(Bool.self, forKey: .allDay) ?? false,
                  sourceName: try text(.sourceName),
                  cancelled: try c.decodeIfPresent(Bool.self, forKey: .cancelled) ?? false,
                  placePicture: try c.decodeIfPresent(PlacePicture.Lenient.self, forKey: .placePicture)?.value,
                  hostPicture: try c.decodeIfPresent(PlacePicture.Lenient.self, forKey: .hostPicture)?.value,
                  description: try text(.description), price: try text(.price), ages: try text(.ages),
                  game: try c.decodeIfPresent(Game.Lenient.self, forKey: .game)?.value, what: try text(.what),
                  sourceURL: try text(.sourceUrl).flatMap(URL.init(string:)),
                  friendsGoing: (try c.decodeIfPresent([FriendRow].self, forKey: .friendsGoing) ?? []).map(\.feed),
                  liveKind: try c.decodeIfPresent(Bool.self, forKey: .liveKind) ?? false,
                  recurrence: try text(.recurrence))
        // A card kept from before it carried the heart (inside-cards 16) says none.
        heartCount = try c.decodeIfPresent(Int.self, forKey: .heartCount) ?? 0
        hearted = try c.decodeIfPresent(Bool.self, forKey: .hearted) ?? false
        // The last day to sign up (watch-every-place 51); a card from before it said so has none.
        signupBy = try text(.signupBy)
        // Its Interest id, as written: the Event calendar's filter (backlog 91).
        interest = try text(.category)
        // The businesses it was made with (town-feed 58); a card from before it said so names none.
        collabs = (try c.decodeIfPresent([EventCollab.Lenient].self, forKey: .collabs) ?? []).compactMap(\.value)
        // Whose page its host's mark opens (codebase-health-3 10). A host that doesn't read is none, never a lost Event.
        host = try? c.decodeIfPresent(FollowRow.self, forKey: .host)
        // The local teams that play (team-pages 15); one that doesn't read is left out, and a card from before has none.
        teams = ((try? c.decodeIfPresent([EventTeam.Lenient].self, forKey: .teams)) ?? []).compactMap(\.value)
        // Friends only (backlog 101); a card from before it said so is the Town's.
        friendsOnly = try c.decodeIfPresent(Bool.self, forKey: .friendsOnly) ?? false
        // One activity of a school followed whole (added-pill 09): the Town feed alone says so.
        oneActivity = try c.decodeIfPresent(Bool.self, forKey: .oneActivity) ?? false
        // A part that doesn't read is no part, never a lost Event (happening-now 04).
        part = try? c.decodeIfPresent(EventPart.self, forKey: .part)
        // Where it is (inside-cards 19): a card from before it said so has no spot, and its Map opens Apple Maps.
        if let lat = try c.decodeIfPresent(Double.self, forKey: .lat), let lng = try c.decodeIfPresent(Double.self, forKey: .lng) {
            spot = .at(CLLocationCoordinate2D(latitude: lat, longitude: lng))
        } else if try c.decodeIfPresent(Bool.self, forKey: .noPlace) == true {
            spot = .noPlace
        }
    }
}

/// A spot's hash, by its latitude and longitude, beside Turf's `==` (Mapbox's geometry library makes the coordinate
/// Equatable): what lets the types holding one compare and hash themselves (`EventSpot`, a card's `spot`).
nonisolated extension CLLocationCoordinate2D: @retroactive Hashable {
    public func hash(into hasher: inout Hasher) {
        hasher.combine(latitude)
        hasher.combine(longitude)
    }
}

/// Where an Event is (its card's `lat`, `lng` and `no_place`, and `CommunityAPI.eventSpots` for the map): its spot
/// on the map, or at no one place (Online, a bare town, several places), which has no Map button (inside-cards 19
/// and 20).
nonisolated enum EventSpot: Hashable {
    case at(CLLocationCoordinate2D)
    case noPlace

    var coordinate: CLLocationCoordinate2D? {
        if case .at(let spot) = self { return spot }
        return nil
    }
}

struct CommunityAPI {
    let db: Supabase

    /// Through a client already made: the session's one (`AppSession`).
    init(_ db: Supabase) { self.db = db }

    /// "Real events only" guard, appended to every event *display* query.
    /// Every legitimate insert stamps `submitted_by` (addEvent / addTrail), and a
    /// found event (ADR-021) records where it was read instead, in `source_name`.
    /// A row with neither was never created by a person in-app nor read from a
    /// source — it's seed / demo / fabricated content — so it can never surface,
    /// even if one lands in the shared DB. The `status=eq.approved` beside this is
    /// what keeps a found event hidden until the admin approves it. Trails
    /// intentionally omit this (curated reference data). A followers-only Event (a JV
    /// game, a banquet: BP app school-activities 03) reaches its followers through the Town feed alone.
    private static let realOnly: Supabase.Query = [("or", "(submitted_by.not.is.null,source_name.not.is.null)"),
                                                   ("followers_only", "is.false")]

    // MARK: - Places (permanent food/business POI markers)

    /// The town's permanent venues, seeded once into Supabase. Read
    /// once by the map — no live Google Places call per map load. RLS opens reads, to
    /// the anon role too, so signed out (sign-in is switched off) they are read with the
    /// app's public key instead of failing into an empty map and an empty Search.
    func getPlaces() async throws -> [POI] {
        try Supabase.decode(await db.rest("places", [("select", "*")], anon: true))
    }

    /// The photos Block Party keeps of each place (`public.place_photos`, live rows readable with
    /// the public key), by registry entry, cover first: Search's cards and business pages draw
    /// them, so showing one costs no lookup (MEMORY.md, 2026-11-01). Logos stay out; Search has its own.
    func getPlacePhotos() async throws -> [String: [PlacePicture]] {
        // ponytail: one read of every town's live photos (183 on 2026-10-17); Supabase answers at
        // most 1,000 rows, so past that read this town's entries' photos, or page through them.
        try Self.placePhotos(from: await db.rest("place_photos", [
            ("select", "entry_id,url,kind,credit,site:source_url"), ("status", "eq.live"), ("kind", "eq.photo"),
            ("order", "position.asc"),
        ], anon: true))
    }

    /// Each place's name over its photo (`public.place_names`), by registry entry (BP app follows 02).
    func getPlaceNames() async throws -> [String: PlaceName] {
        struct Row: Decodable { let entryId: String; let url: String; let kind: String }
        let rows: [Row] = try Supabase.decode(await db.rest("place_names", [("select", "entry_id,url,kind")], anon: true))
        return Dictionary(rows.compactMap { row in
            URL(string: row.url).map { (row.entryId, PlaceName(url: $0, emblem: row.kind == "emblem")) }
        }, uniquingKeysWith: { first, _ in first })
    }

    /// The name over an Event's photo: its place's, or nil.
    func eventPlaceName(_ eventID: String) async throws -> PlaceName? {
        struct Row: Decodable { let url: String; let kind: String }
        let data = try await db.rpc("event_place_name", ["p_event": eventID], anon: true)
        guard let row = try? Supabase.decode(data, as: Row.self), let url = URL(string: row.url) else { return nil }
        return PlaceName(url: url, emblem: row.kind == "emblem")
    }

    /// A row that doesn't decode is that one photo gone, never the rest.
    nonisolated static func placePhotos(from data: Data) throws -> [String: [PlacePicture]] {
        struct Row: Decodable {
            let entry: String?
            let picture: PlacePicture?
            private enum Keys: String, CodingKey { case entryId }
            init(from decoder: Decoder) throws {
                entry = try? decoder.container(keyedBy: Keys.self).decode(String.self, forKey: .entryId)
                picture = try? PlacePicture(from: decoder)
            }
        }
        var photos: [String: [PlacePicture]] = [:]
        for row in try Supabase.decode(data, as: [Row].self) {
            if let entry = row.entry, let picture = row.picture { photos[entry, default: []].append(picture) }
        }
        return photos
    }

    // MARK: - Clubs

    /// Every approved group, in the shelf's order, with its pictures, next get-togethers and
    /// member count (`get_groups`, BP app rsvp-and-groups 05). Signed out, it reads with the
    /// public key and every group says not joined.
    func getGroups() async throws -> [TownGroup] {
        try Supabase.decode(await db.rpc("get_groups", anon: true))
    }

    /// The Events found for a group (its own page, or its name at its place), its next three as cards
    /// (`get_group_events`, BP app rsvp-and-groups 10): the Group page lays them among its meetings.
    func groupEvents(_ groupID: String) async throws -> [FeedCardItem] {
        try Self.myGoingRows(from: await db.rpc("get_group_events", ["p_group": groupID], anon: true)).map { FeedCardItem($0) }
    }

    /// The Group page's Calendar (`get_group_calendar`, start-a-group 05): its get-togethers 4 months ahead, whether
    /// you may add an Event, its rule for Edit when you meet, and the Events its Admin may take off.
    func groupCalendar(_ groupID: String) async throws -> GroupCalendar.Read {
        try GroupCalendar.Read.from(await db.rpc("get_group_calendar", ["p_group": groupID], anon: true))
    }

    /// The Admin takes one of the Group's own Events off (`take_off_group_event`, SPEC decision 8): it leaves the
    /// Calendar and the Town feed, as a take-out does.
    func takeOffGroupEvent(_ eventID: String) async throws {
        _ = try await db.rpc("take_off_group_event", ["p_event": eventID])
    }

    /// Add when you meet (`set_group_meets`, the Admin's): the when line it wrote, nil with no days. The server sends a
    /// new Place to the two checks (`moderate-post` `group`, start-a-group 08) with a 409: then the days, time and Place
    /// are saved together, or nothing is and the reason comes back.
    func setGroupMeets(_ groupID: String, _ draft: GroupMeetsDraft) async throws -> GroupMeetsDraft.Answer {
        do {
            let data = try await db.rpc("set_group_meets", [
                "p_club": groupID, "p_days": draft.sentDays, "p_weeks": draft.weeks ?? NSNull(),
                "p_time": draft.clock, "p_where": draft.sentPlace ?? NSNull(),
            ])
            return .saved(try JSONSerialization.jsonObject(with: data, options: .fragmentsAllowed) as? String)
        } catch let error as SupabaseError where error.status == 409 {
            return try GroupMeetsDraft.Answer.from(await db.invoke("moderate-post", ["group": groupID, "meets": [
                "days": draft.sentDays, "weeks": draft.weeks ?? NSNull(), "time": draft.clock,
                "place": draft.sentPlace ?? NSNull(),
            ] as [String: Any]]))
        }
    }

    /// A new Group (`start_group`, BP app start-a-group 02): pending, with you in it, until its checks say yes.
    /// `id` is made here so its photo, sent first by `uploadGroupPhoto`, can carry it. Its About and second Kind since
    /// start-a-group 11.
    func startGroup(id: String, name: String, kind: String?, kind2: String? = nil, about: String = "", photo: URL?,
                    isPrivate: Bool = false) async throws {
        _ = try await db.rpc("start_group", ["p_id": id, "p_name": name, "p_kind": kind ?? NSNull(),
                                             "p_kind2": kind2 ?? NSNull(), "p_about": about.isEmpty ? NSNull() : about,
                                             "p_photo": photo?.absoluteString ?? NSNull(), "p_private": isPrivate])
    }

    /// New group's Private switch is fixed on (`groups_always_private`, start-a-group 03): under 18, or no birthday.
    /// nil when it couldn't be read.
    func groupsAlwaysPrivate() async -> Bool? {
        guard let data = try? await db.rpc("groups_always_private") else { return nil }
        return try? JSONSerialization.jsonObject(with: data, options: .fragmentsAllowed) as? Bool
    }

    /// Ask to join a private Group, or take the ask back (`ask_to_join`).
    func askToJoin(_ id: String, on: Bool) async throws {
        _ = try await db.rpc("ask_to_join", ["p_club": id, "p_on": on])
    }

    /// The asks waiting on a Group you run, oldest first (`get_join_requests`).
    func joinRequests(_ id: String) async throws -> [Neighbor] {
        try Supabase.decode(await db.rpc("get_join_requests", ["p_club": id]))
    }

    /// Your yes puts them in; your no is kept (`answer_join`).
    func answerJoin(_ id: String, user: String, yes: Bool) async throws {
        _ = try await db.rpc("answer_join", ["p_club": id, "p_user": user, "p_yes": yes])
    }

    /// A new Group's photo: `group-<id>.jpg` in your own folder of `event-images`, the one name `start_group` takes.
    func uploadGroupPhoto(_ jpeg: Data, id: String) async throws -> URL {
        let uid = try db.userID.lowercased()
        return try await db.upload(bucket: "event-images", path: "\(uid)/group-\(id).jpg", jpeg, type: "image/jpeg")
    }

    /// The two checks on your new Group (`moderate-post` `group`), sent without waiting on them: the answer
    /// lands on the Group's status, read with the Groups.
    func checkNewGroup(_ id: String) async {
        _ = try? await db.invoke("moderate-post", ["group": id])
    }

    /// Edit group (`edit_group`, start-a-group 04): Private, Who can add events and the picked members land at once.
    /// True when a new name, kind, About or photo waits on the check (`checkGroupEdit`).
    /// `editors` nil keeps the picks as they were (the members weren't read). `checks` false when none of the checked
    /// ones was touched: no name is sent, so one still being checked goes on (start-a-group 09).
    func editGroup(_ id: String, _ draft: EditGroupDraft, checks: Bool, editors: Set<String>?, photo: URL?) async throws -> Bool {
        let data = try await db.rpc("edit_group", [
            "p_club": id, "p_name": checks ? draft.cleanName : NSNull(), "p_kind": draft.kind ?? NSNull(), "p_about": draft.about,
            "p_photo": photo?.absoluteString ?? NSNull(), "p_private": draft.isPrivate,
            "p_events_by": draft.eventsBy.rawValue, "p_editors": editors.map { Array($0) } ?? NSNull(),
            "p_kind2": draft.kind2 ?? NSNull(),
        ])
        return (try? JSONSerialization.jsonObject(with: data, options: .fragmentsAllowed) as? Bool) ?? false
    }

    /// The two checks on an edit (`moderate-post` `group`): nil when both said yes and it's live, else why not.
    func checkGroupEdit(_ id: String) async -> String? {
        struct Answer: Decodable { let ok: Bool; let reason: String? }
        guard let data = try? await db.invoke("moderate-post", ["group": id]),
              let said = try? JSONDecoder().decode(Answer.self, from: data) else { return "" }
        return said.ok ? nil : (said.reason ?? "")
    }

    /// An edit's new photo: `group-<id>-<n>.jpg`, a new name each time, so the live one never changes before the check.
    func uploadGroupEditPhoto(_ jpeg: Data, id: String) async throws -> URL {
        let uid = try db.userID.lowercased()
        let n = UUID().uuidString.prefix(8).lowercased()
        return try await db.upload(bucket: "event-images", path: "\(uid)/group-\(id)-\(n).jpg", jpeg, type: "image/jpeg")
    }

    /// An Owner's photo or logo for their Place, in their own avatars folder, where `edit_place` takes it from
    /// (business-accounts 17).
    func uploadPlaceFile(_ data: Data, entry: String, type: String) async throws -> URL {
        let uid = try db.userID.lowercased()
        let n = UUID().uuidString.prefix(8).lowercased()
        #if DEBUG
        // Showing samples nothing is sent: the file stays on the phone, so the page still draws it.
        if db.mode != .live {
            let file = FileManager.default.temporaryDirectory.appending(path: "place-\(n).\(type)")
            try data.write(to: file)
            return file
        }
        #endif
        return try await db.upload(bucket: "avatars", path: "\(uid)/place-\(entry)-\(n).\(type)", data,
                                   type: type == "png" ? "image/png" : "image/jpeg")
    }

    /// Saves what the Owner changed on their Place's page, live at once (`edit_place`, business-accounts 17).
    func editPlace(_ entry: String, _ changes: [String: Any]) async throws {
        try await db.rpc("edit_place", ["p_entry": entry, "p_changes": changes])
    }

    /// The phone the Edit page starts with; only the Place's Owner gets one.
    func placePhone(_ entry: String) async -> String? {
        try? Supabase.decode(await db.rpc("place_phone", ["p_entry": entry]), as: String?.self) ?? nil
    }

    /// A Group's members but you, longest in first, and whether you picked each to add Events (`get_group_members`).
    func groupMembers(_ id: String) async throws -> [(person: Neighbor, editor: Bool)] {
        struct Row: Decodable { let editor: Bool? }
        let data = try await db.rpc("get_group_members", ["p_club": id])
        let people: [Neighbor] = try Supabase.decode(data)
        let rows: [Row] = try Supabase.decode(data)
        return zip(people, rows).map { ($0, $1.editor ?? false) }
    }

    /// Makes a member the Admin (`hand_over_group`); you stay a member.
    func handOverGroup(_ id: String, to user: String) async throws {
        try await dropWaitingPhoto(id, after: db.rpc("hand_over_group", ["p_club": id, "p_user": user]))
    }

    /// Closes a Group you run (`close_group`): it leaves every list.
    func closeGroup(_ id: String) async throws {
        try await dropWaitingPhoto(id, after: db.rpc("close_group", ["p_club": id]))
    }

    /// True in `answer`: an edit's photo still waited on the check, which takes it down. Nothing waits on that.
    private func dropWaitingPhoto(_ id: String, after answer: Data) {
        guard (try? JSONSerialization.jsonObject(with: answer, options: .fragmentsAllowed) as? Bool) == true else { return }
        Task { _ = await checkGroupEdit(id) }
    }

    /// Invites friends to a Group you're in (`invite_to_group`): it shows first in their Groups to join.
    func inviteToGroup(_ id: String, friends: [String]) async throws {
        _ = try await db.rpc("invite_to_group", ["p_club": id, "p_users": friends])
    }

    /// The faces on a Group page (`get_group_faces`): its members with you left out (the page shows "You"), the
    /// invited to its Admin, and who the Admin is; nil to anyone not inside the Group.
    func groupFaces(_ id: String) async throws -> GroupFaces? {
        var faces = try Supabase.decode(await db.rpc("get_group_faces", ["p_club": id]), as: GroupFaces?.self)
        let me = (try? db.userID)?.lowercased()
        faces?.members.removeAll { $0.userId.lowercased() == me }
        return faces
    }

    /// A member's Add on one get-together, or taking it back (`set_group_add`): who added it shows on the Next card.
    func setGroupAdd(_ id: String, _ meeting: TownGroup.Meeting, on: Bool) async throws {
        _ = try await db.rpc("set_group_add", ["p_club": id, "p_day": meeting.day, "p_time": meeting.time ?? NSNull(),
                                               "p_on": on])
    }

    // MARK: - Events (the map)

    /// Where each of these Events really is (`club_events.lat,lng`, set by the morning job
    /// from the source registry), by id, or that it happens at no one place (`no_place`: Online,
    /// a bare town, several places; inside-cards 19 and 20). One with neither is left out. Signed
    /// out, it reads with the public key, as the Town feed does.
    func eventSpots(_ ids: [String]) async throws -> [String: EventSpot] {
        guard !ids.isEmpty else { return [:] }
        #if DEBUG
        // `-town-spots`: the sample Events' spots, no read (its line in LaunchFlags.swift).
        if LaunchFlags.has(.townSpots) { return TownFixtures.spots.filter { ids.contains($0.key) } }
        #endif
        struct Row: Decodable { let id: String; let lat: Double?; let lng: Double?; let noPlace: Bool? }
        let rows: [Row] = try Supabase.decode(await db.rest("club_events", [
            ("select", "id,lat,lng,no_place"), ("or", "(lat.not.is.null,no_place.is.true)"),
            ("id", "in.(\(ids.joined(separator: ",")))"),
        ], anon: true))
        return Dictionary(rows.compactMap { r -> (String, EventSpot)? in
            if let lat = r.lat, let lng = r.lng { return (r.id, .at(CLLocationCoordinate2D(latitude: lat, longitude: lng))) }
            return r.noPlace == true ? (r.id, .noPlace) : nil
        }, uniquingKeysWith: { a, _ in a })
    }

    /// The Town feed, in its order: what's in it, when each event leaves, and a series
    /// once with how it repeats, all worked out by `get_town_feed`, the one function
    /// iOS and Android both call. Signed out, it reads with the public key, as
    /// `getPlaces` does. It asks for town news too (town-feed 35); an app that doesn't
    /// gets the events alone. `top`: the top five's roll (`TownTop.args`, town-feed 73).
    func getTownFeed(top: [String: Any] = [:]) async throws -> [TownFeedLine] {
        var args = top.merging(["p_news": true]) { _, news in news }
        // Signed out, the roll's file answers (launch-ready 35): it was built not to lead with the roll before it.
        if !db.auth.isSignedIn { args["p_last_top"] = nil }
        let data = try await db.rpc("get_town_feed", args, anon: true)
        return try await Self.unpackTownFeed(data, keep: db.mode == .live)
    }

    /// The feed's rows, unpacked and kept on disk off the main thread: on it, they froze the
    /// launch's ball for 70 ms as they landed (Jesse's phone, 2026-11-07, BP app
    /// references/launch-glitch). Samples are never kept (`keep`), so a live launch never opens on them.
    @concurrent
    private nonisolated static func unpackTownFeed(_ data: Data, keep: Bool) async throws -> [TownFeedLine] {
        let lines = try townFeedLines(from: data)
        if keep { TownFeedCache.save(data) }
        return lines
    }

    /// Past the ranked feed, for the mix (town-feed 92): every Event of the next 30 days not yet at its show-from
    /// day, in the feed's own rows, under the same rules. With them, the ads of places you don't follow
    /// (town-feed 108): `p_news` asks for those here, and an app that doesn't gets none. Never kept on disk.
    func getTownFeedLater() async throws -> [TownFeedLine] {
        let data = try await db.rpc("get_town_feed", ["p_news": true, "p_later": true], anon: true)
        return try Self.townFeedLines(from: data)
    }

    /// One round of the mix (town-feed 92), as kinds and ids in `get_town_more`'s order. `shown`: the Events the
    /// phone holds, the list's in its order then the later ones with their ads, the only ones a round can be; `last`: the last Events
    /// the column showed, kept out of the round's first 20. Live, ids that aren't the database's are left out, as a
    /// list of them would be refused; the samples' answer takes their own.
    func getTownMore(round: Int, shown: [String], last: [String]) async throws -> [TownMoreRow] {
        let ids = { (ids: [String]) in self.db.mode == .live ? ids.filter { UUID(uuidString: $0) != nil } : ids }
        let data = try await db.rpc("get_town_more", ["p_round": round, "p_shown": ids(shown), "p_last": ids(last)],
                                    anon: true)
        return try JSONDecoder().decode([TownMoreRow].self, from: data)
    }

    /// Your Event of the day: today's standouts for you, one for each part of the day, worked
    /// out by `get_event_of_the_day` (BP app daily-tab 14) from the morning's picks, in the
    /// Town feed's own rows. Signed out, it reads with the public key, as the feed does.
    /// Given a moment (Daily's week, daily-tab 16), it reads that moment's Town day instead:
    /// with no morning picks written ahead, the Town's top pick there. Only today's go on disk.
    func getEventOfTheDay(at moment: Date? = nil) async throws -> [TownFeedRow] {
        let args = moment.map { ["p_now": DateHelpers.timestampString($0)] } ?? [:]
        let data = try await db.rpc("get_event_of_the_day", args, anon: true)
        let rows = try Self.townFeedRows(from: data)
        if moment == nil && db.mode == .live { TownFeedCache.save(data, .eventOfTheDay) }
        return rows
    }

    /// Each News's post's own words, by id (BP app town-feed 65): `board_items.post_words`, which the public key reads
    /// on a published News, and its place's `places.id`, so the page's logo opens the place's page. A News with no
    /// words of its own isn't in the answer. A website story comes with Block Party's summary of it (news 07).
    func getNewsWords(_ ids: [String]) async throws -> [String: NewsCaption] {
        struct Row: Decodable { let id: String; let postWords: String?; let summary: String?; let placeEntryId: String? }
        struct Place: Decodable { let id: String; let entryId: String }
        let ids = ids.filter { UUID(uuidString: $0) != nil }
        guard !ids.isEmpty else { return [:] }
        let rows: [Row] = try Supabase.decode(await db.rest("board_items", [
            ("select", "id,post_words,summary,place_entry_id"), ("id", "in.(\(ids.joined(separator: ",")))"),
        ], anon: true))
        let entries = Set(rows.compactMap(\.placeEntryId)).sorted()
        let places: [Place] = entries.isEmpty ? [] : try Supabase.decode(await db.rest("places", [
            ("select", "id,entry_id"), ("entry_id", "in.(\(entries.map { "\"\($0)\"" }.joined(separator: ",")))"),
        ], anon: true))
        // A News with no words of its own comes with "" and its place's id, so its card's logo still opens the place.
        return Dictionary(rows.compactMap { row in
            let place = places.first { $0.entryId == row.placeEntryId }?.id
            guard row.postWords != nil || row.summary != nil || place != nil else { return nil }
            return (row.id, NewsCaption(text: row.postWords ?? "", placeID: place, summary: row.summary))
        }, uniquingKeysWith: { first, _ in first })
    }

    /// `get_town_feed`'s Events, without its news.
    static func townFeedRows(from data: Data) throws -> [TownFeedRow] {
        try townFeedLines(from: data).compactMap { line -> TownFeedRow? in
            if case .event(let row) = line { return row }
            return nil
        }
    }

    /// `get_town_feed`'s rows as Events, news and posts, in its order. A row whose `leaves_at`
    /// doesn't parse is dropped: it would have no moment to leave; so is news with no
    /// post to open, and an Event whose card doesn't decode.
    nonisolated static func townFeedLines(from data: Data) throws -> [TownFeedLine] {
        try Supabase.decode(data, as: [FeedRow].self).compactMap(\.line)
    }

    /// One of `get_town_feed`'s rows, and a story as Liked sends it. An Event row is its card plus the feed's own;
    /// news and posts carry their own columns.
    nonisolated struct FeedRow: Decodable {
        let id: String
        /// News and posts only, as the place, words, photo and dates below: an Event's are its card's.
        let title: String?
        let location: String?
        let imageUrl: String?
        let sourceName: String?
        let createdAt: String?
        let leavesAt: String
        let reason: String?
        let reasonName: String?
        let heartCount: Int?
        let hearted: Bool?
        let placePicture: PlacePicture.Lenient?
        let description: String?
        /// Optional, so a feed kept on disk before rsvp-and-groups 07 still decodes.
        let clubId: String?
        let inClub: Bool?
        /// "news" for town news, "post" for a neighbour's post, else an Event (town-feed 35), and the post
        /// news came from.
        let kind: String?
        let sourceUrl: String?
        /// A post's neighbour, the friends they tagged and its photo's shape (town-feed 29); a News's photo's
        /// shape alone (town-feed 53).
        let poster: LenientPoster?
        /// The Event card (BP app codebase-health-2); nil on news and posts.
        let card: UpcomingEvent.Lenient?
        /// A live warning's area and end (BP app friends 35); its kind stays "news", so an app from before draws it as News.
        let warning: Warning?

        struct Warning: Decodable { let area: String?; let endsAt: String? }

        /// Who posted a post, or nil when it doesn't decode: that post is left out, never the feed.
        struct LenientPoster: Decodable {
            struct Poster: Decodable {
                struct Tag: Decodable { let id: String; let name: String }
                let id: String
                let name: String
                let photo: String?
                let tagged: [Tag]?
                let friendsOnly: Bool?
                /// Posted as a Place or an Organizer's page (business-accounts 09): its page, and whether you run it.
                let host: FollowRow?
                let runs: Bool?
            }
            let value: Poster?
            /// The photo's shape, a post's or a News's (whose poster names no neighbour, so `value` is nil; town-feed 53).
            let aspect: Double?
            /// The `@` names in a post's words (town-feed 60), read on their own so a bad one never hides the post.
            let atNames: [AtName]
            /// A post's photos after the first (town-feed 46).
            let morePhotos: [URL]
            /// A News's photo is its post's own graphic, and every picture of its post when it has several (town-feed 77).
            let flyer: Bool
            let photos: [URL]
            /// A post's or a News's shown comments (backlog 38, BP app news 03).
            let comments: Int
            /// A Big News at your third look: draw it small (BP app news 02).
            let small: Bool
            /// A News from a Newsroom (BP app post-card 02): it keeps the News card.
            let newsroom: Bool
            /// An Area news's town or area ("Sartell", "Stearns County"; BP app area-news 04); nil for the Town's own.
            let town: String?
            /// A post's poll (BP app backlog 95); nil when it is none or doesn't decode.
            let poll: TownPoll?
            private enum Keys: String, CodingKey { case aspect, atNames, morePhotos, flyer, photos, comments, small, newsroom, town, poll }
            init(from decoder: Decoder) {
                value = try? Poster(from: decoder)
                let keys = try? decoder.container(keyedBy: Keys.self)
                aspect = keys.flatMap { try? $0.decodeIfPresent(Double.self, forKey: .aspect) }
                atNames = (keys.flatMap { try? $0.decodeIfPresent([AtName.Lenient].self, forKey: .atNames) } ?? []).compactMap(\.value)
                morePhotos = (keys.flatMap { try? $0.decodeIfPresent([String].self, forKey: .morePhotos) } ?? [])
                    .compactMap(URL.init(string:))
                flyer = keys.flatMap { try? $0.decodeIfPresent(Bool.self, forKey: .flyer) } ?? false
                photos = (keys.flatMap { try? $0.decodeIfPresent([String].self, forKey: .photos) } ?? [])
                    .compactMap(URL.init(string:))
                comments = keys.flatMap { try? $0.decodeIfPresent(Int.self, forKey: .comments) } ?? 0
                small = keys.flatMap { try? $0.decodeIfPresent(Bool.self, forKey: .small) } ?? false
                newsroom = keys.flatMap { try? $0.decodeIfPresent(Bool.self, forKey: .newsroom) } ?? false
                town = keys.flatMap { try? $0.decodeIfPresent(String.self, forKey: .town) }
                poll = keys.flatMap { try? $0.decodeIfPresent(TownPoll.self, forKey: .poll) }
            }
        }

        /// The row as an Event, a story or a post: nil for one with no moment to leave, a story with no post to open,
        /// a post with no poster, and an Event whose card doesn't decode.
        var line: TownFeedLine? {
            guard let leavesAt = DateHelpers.timestamp(leavesAt) else { return nil }
            if kind == "post" {
                guard let poster = poster?.value, !poster.name.isEmpty, let words = title,
                      let posted = DateHelpers.timestamp(createdAt) else { return nil }
                return .post(TownPost(id: id, poster: .init(id: poster.id, name: poster.name),
                                      posterPhoto: poster.photo.flatMap(URL.init(string:)), words: words,
                                      photo: imageUrl.flatMap(URL.init(string:)), aspect: self.poster?.aspect,
                                      morePhotos: self.poster?.morePhotos ?? [], place: location,
                                      tagged: (poster.tagged ?? []).map { .init(id: $0.id, name: $0.name) },
                                      atNames: self.poster?.atNames ?? [],
                                      friendsOnly: poster.friendsOnly ?? false,
                                      posted: posted, leavesAt: leavesAt, heartCount: heartCount ?? 0,
                                      hearted: hearted ?? false, comments: self.poster?.comments ?? 0,
                                      followed: reason == "follow", host: poster.host, runs: poster.runs ?? false,
                                      poll: self.poster?.poll))
            }
            if kind == "news" {
                guard let post = sourceUrl.flatMap(URL.init(string:)), let title else { return nil }
                let words = description?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                return .news(TownNews(id: id, place: sourceName ?? "",
                                      words: words.isEmpty ? title : words, post: post,
                                      picture: placePicture?.value ?? Town.picture(source: sourceName), leavesAt: leavesAt,
                                      published: DateHelpers.timestamp(createdAt), title: title,
                                      interest: reason == "interest" ? reasonName : nil,
                                      learned: reason == "learned" ? reasonName : nil,
                                      hearted: hearted ?? false, heartCount: heartCount ?? 0,
                                      photo: imageUrl.flatMap(URL.init(string:)), photoAspect: poster?.aspect,
                                      photoIsFlyer: poster?.flyer ?? false, photos: poster?.photos ?? [],
                                      small: poster?.small ?? false, comments: poster?.comments ?? 0,
                                      newsroom: poster?.newsroom ?? false, town: poster?.town,
                                      warning: warning.map { TownWarning(area: $0.area ?? "",
                                                                         ends: DateHelpers.timestamp($0.endsAt)) }))
            }
            guard let event = card?.value else { return nil }
            return .event(TownFeedRow(event: event, leavesAt: leavesAt,
                                      reason: reason, reasonName: reasonName,
                                      heartCount: heartCount ?? 0, hearted: hearted ?? false,
                                      groupID: clubId, inGroup: inClub ?? false))
        }
    }

    /// A row that only says you are there: Going, an Event's heart, a story's heart (inside-cards 22), a Group's member.
    enum Presence {
        case going, heart, newsHeart, member

        var table: String {
            switch self {
            case .going: "event_rsvps"
            case .heart: "event_likes"
            case .newsHeart: "news_likes"
            case .member: "club_members"
            }
        }

        var key: String {
            switch self {
            case .going, .heart: "event_id"
            case .newsHeart: "item_id"
            case .member: "club_id"
            }
        }
    }

    /// Sets your presence row on `id`, or deletes only yours. Signed out it throws 401 and sends nothing.
    func setPresence(_ presence: Presence, _ id: String, _ on: Bool) async throws {
        let uid = try db.userID
        guard on else {
            try await db.rest(presence.table, method: "DELETE", [(presence.key, "eq.\(id)"), ("user_id", "eq.\(uid)")])
            return
        }
        // ignore-duplicates: these tables have no UPDATE policy, so merge-duplicates (ON CONFLICT DO UPDATE) fails RLS
        // on a second tap, which the feed's buttons hit whenever their optimistic state drifts.
        try await db.rest(presence.table, method: "POST", [("on_conflict", "\(presence.key),user_id")],
                          body: [presence.key: id, "user_id": uid],
                          prefer: "resolution=ignore-duplicates,return=minimal")
    }

    /// The Town feed's views and opens (ticket 20) and the taps on cards and pages (feed-learns 02), and which
    /// News went by (town-feed 41). Who and when are set by the database; nobody reads them back.
    func recordFeedActions(_ batch: [FeedAction]) async throws {
        guard !Self.isSimulator || Self.proofSends else { return }
        let split = Self.feedRows(batch)
        if !split.cards.isEmpty { try await db.rest("feed_actions", method: "POST", body: split.cards, prefer: "return=minimal") }
        if !split.seen.isEmpty { _ = try await db.rpc("see_news", ["p_items": split.seen]) }
        // Last, so a refused News tap can't cost the views before it.
        if !split.news.isEmpty { try await db.rest("news_actions", method: "POST", body: split.news, prefer: "return=minimal") }
        if !split.insights.isEmpty {
            try await db.rest("insight_actions", method: "POST", body: split.insights, prefer: "return=minimal")
        }
    }

    /// A batch split by where each goes: News seen (`see_news`), News opens and taps (`news_actions`), what Insights
    /// counts (`insight_actions`, business-accounts 10), and the rest (`feed_actions`: Events and posts). Ids that
    /// aren't real (samples) are skipped.
    static func feedRows(_ batch: [FeedAction]) -> (seen: [String], news: [[String: String]], cards: [[String: String]],
                                                    insights: [[String: String]]) {
        let real = batch.filter { UUID(uuidString: $0.itemID) != nil }
        let feed = real.filter { $0.insight == nil }
        let row = { (action: FeedAction) in ["item_id": action.itemID, "action": action.kind.rawValue] }
        return (feed.filter { $0.kind == .news }.map(\.itemID),
                feed.filter { $0.kind != .news && $0.onNews }.map(row),
                feed.filter { $0.kind != .news && !$0.onNews }.map(row),
                real.compactMap { action in
                    action.insight.map { ["target_type": $0.rawValue, "target_id": action.itemID, "action": action.kind.rawValue] }
                })
    }

    /// A simulator's views, opens and shares stay off the server: each simulator is its own quiet
    /// test account, and on 2026-10-26 they were 17 of the day's 18 opens in Jesse's weekly numbers.
    private static var isSimulator: Bool {
        #if targetEnvironment(simulator)
        true
        #else
        false
        #endif
    }

    /// `-send-feed-actions` (DEBUG): this simulator's views, opens and taps go up after all, for a proof with a
    /// throwaway account (feed-learns 02).
    private static var proofSends: Bool { LaunchFlags.has(.sendFeedActions) }

    /// Today's first open of the app, for the weekly numbers' reach (town-feed 26). The database
    /// keeps one row per person per Town day, so calling it on every return is harmless.
    func recordOpen() async throws {
        guard !Self.isSimulator else { return }
        try await db.rpc("record_open")
    }

    /// When this run last sent a Not interested, Mute, report or Unmute: the Event calendar's pill reads again after
    /// one, however recent its last read (`EventCalendarModel.load`, BP app launch-ready 32).
    static var lastFeedChoice = Date.distantPast

    /// Not interested, Mute and their undoing (town-feed 21), straight away. A Mute answers with
    /// the host it muted, which Unmute names. Ids that aren't Events (samples) send nothing.
    func feedChoice(_ choice: FeedChoice) async throws -> String? {
        Self.lastFeedChoice = .now
        switch choice {
        case .notInterested(let id), .undoNotInterested(let id):
            guard UUID(uuidString: id) != nil else { return nil }
            try await db.rpc("set_not_interested", ["p_item": id, "p_on": choice == .notInterested(id)])
            return nil
        case .interested(let id):
            guard UUID(uuidString: id) != nil else { return nil }
            try await db.rpc("set_interested", ["p_item": id])
            return nil
        case .mute(let id):
            guard UUID(uuidString: id) != nil else { return nil }
            let data = try await db.rpc("mute_host", ["p_item": id])
            return try JSONSerialization.jsonObject(with: data, options: .fragmentsAllowed) as? String
        case .report(let id, let reason, let note):
            guard UUID(uuidString: id) != nil else { return nil }
            var args: [String: Any] = ["p_event": id, "p_reason": reason.rawValue]
            let note = note.flatMap(ReportNote.clean)
            if let note { args["p_note"] = note }
            let data = try await db.rpc("report_event", args)
            // A neighbour's posting goes back through the AI check (town-feed 22), moderate-post asked to
            // read it again. The function claims it once and lets go if the model doesn't answer, so a
            // lost call is retried by the next report; the reporter never waits.
            if (try? JSONSerialization.jsonObject(with: data, options: .fragmentsAllowed) as? Bool) == true {
                Task { try? await db.invoke("moderate-post", ["recheck": id]) }
            }
            // A note goes through the same check before the admin sees it (backlog 26); one the check never reads
            // never shows, so a lost call only loses the note.
            if note != nil { Task { try? await db.invoke("moderate-post", ["note": id]) } }
            return nil
        case .unmute(let host):
            try await db.rest("feed_mutes", method: "DELETE", [("host", "eq.\(host)")])
            return nil
        }
    }

    /// The hosts you muted, newest first: Profile's Muted list (town-feed 21).
    func mutedHosts() async throws -> [MutedHost] {
        try Supabase.decode(await db.rest("feed_mutes", [("select", "host,name"), ("order", "at.desc")]))
    }

    /// New event's rows, every date of a repeating one (backlog 100) in one insert, so a series saves whole or not at all.
    /// Rows that all carry the phone's own ids, told they're already there, are a retry that landed: sent.
    func addEvents(_ inputs: [NewEventInput], clubId: String? = nil, status: ClubStatus = .pending,
                   asPlace: PostingAs? = nil) async throws {
        let uid = try db.userID
        let rows: [[String: Any]] = inputs.map { input in
            var b: [String: Any] = [
                "title": input.title, "event_date": input.eventDate, "start_time": input.startTime,
                "location": input.location, "submitted_by": uid, "status": status.rawValue,
                "club_id": clubId ?? NSNull(), "category": input.category,
            ]
            if let v = input.id { b["id"] = v }
            if let v = input.description { b["description"] = v }
            if let v = input.imageUrl { b["image_url"] = v }
            if let v = input.forGender { b["for_gender"] = v }
            if let v = input.ages { b["ages"] = v }
            if !input.morePlaces.isEmpty { b["more_places"] = input.morePlaces }
            if let v = input.endAt { b["end_at"] = v }
            if input.friendsOnly { b["friends_only"] = true }
            if let v = input.series { b["series_id"] = v }
            if let asPlace { b[asPlace.column] = asPlace.id }
            return b
        }
        do {
            try await db.rest("club_events", method: "POST", body: rows, prefer: "return=minimal")
        } catch let error as SupabaseError where error.alreadyThere && inputs.allSatisfy({ $0.id != nil }) {}
    }

    /// A repeating Event whose first date the check turned down (backlog 100): its other dates, still waiting, go, and
    /// their photos with them. A row or file left behind waits in Review as any unchecked Event does.
    func dropSeries(_ series: String, photoIds: [String]) async {
        do {
            try await db.rest("club_events", method: "DELETE", [("series_id", "eq.\(series)"), ("status", "eq.pending")],
                              prefer: "return=minimal")
        } catch { Log.network("CommunityAPI: series \(series)'s other dates left waiting: \(error)") }
        guard !photoIds.isEmpty, let uid = try? db.userID.lowercased() else { return }
        try? await db.removeFiles(bucket: "event-images", paths: photoIds.map { "\(uid)/\(Self.photoName(id: $0, n: 1))" })
    }

    /// An Event's places after the first (BP app town-feed 54), for its page; none when it has one or the read fails.
    /// The poster's own token when there is one, so their Event reads before it's approved.
    func morePlaces(event id: String) async -> [String] {
        guard !db.madeUp(id) else { return [] }
        struct Row: Decodable { let morePlaces: [String]? }
        let rows: [Row]? = try? Supabase.decode(await db.rest("club_events", [
            ("select", "more_places"), ("id", "eq.\(id)"),
        ], anon: true))
        return rows?.first?.morePlaces ?? []
    }

    /// A basketball game's player lines (BP app game-card 35), for its page; nil when it has none or the read fails.
    func playerStats(event id: String) async -> [Game.Box]? {
        guard !db.madeUp(id) else { return nil }
        struct Row: Decodable { let playerStats: [Game.Box]? }
        let rows: [Row]? = try? Supabase.decode(await db.rest("club_events", [
            ("select", "player_stats"), ("id", "eq.\(id)"),
        ], anon: true))
        return Game.Box.pair(rows?.first?.playerStats)
    }

    /// A long Event's parts for its page's Schedule (BP app happening-now 06), finished by the server
    /// (`get_event_parts`): by start, each with its end and whether it is live. None when the read fails.
    func parts(event id: String) async -> [EventPart] {
        guard !db.madeUp(id) else { return [] }
        return (try? Self.parts(from: await db.rpc("get_event_parts", ["p_event": id], anon: true))) ?? []
    }

    static func parts(from data: Data) throws -> [EventPart] {
        try Supabase.decode(data)
    }

    /// A new Event's photo, in your own folder of `event-images` (BP app town-plus): where it can
    /// be read. A post's photo `n` after the first is `<id>-<n>.jpg` (town-feed 46), the name claim_submit accepts.
    /// One already there is a retry that landed: its address all the same.
    func uploadEventPhoto(_ jpeg: Data, id: String, n: Int = 1) async throws -> URL {
        let path = "\(try db.userID.lowercased())/\(Self.photoName(id: id, n: n))"
        try await Self.once { _ = try await self.db.upload(bucket: "event-images", path: path, jpeg, type: "image/jpeg") }
        return Supabase.publicURL(bucket: "event-images", path: path)
    }

    /// The first date's photo copied, in Storage, to another date of a repeating Event (backlog 100), so each date
    /// keeps its own: a date turned down or taken down takes only its own photo with it.
    /// A copy already there is a retry that landed: its address all the same.
    func copyEventPhoto(from first: String, to id: String) async throws -> URL {
        let uid = try db.userID.lowercased()
        let path = "\(uid)/\(Self.photoName(id: id, n: 1))"
        try await Self.once { _ = try await self.db.copy(bucket: "event-images", from: "\(uid)/\(Self.photoName(id: first, n: 1))", to: path) }
        return Supabase.publicURL(bucket: "event-images", path: path)
    }

    /// A send that may already have landed: an answer lost on the way back leaves the row or the file saved, and the
    /// retry is told it already exists (`alreadyThere`, every 409 included). That counts as sent.
    private static func once(_ send: () async throws -> Void) async throws {
        do { try await send() } catch let error as SupabaseError where error.alreadyThere {}
    }

    /// Photo `n` of post `id`: the first `<id>.jpg`, as one photo always was; the rest `<id>-2.jpg` to `-10.jpg`.
    nonisolated static func photoName(id: String, n: Int) -> String { n == 1 ? "\(id).jpg" : "\(id)-\(n).jpg" }

    /// A neighbour's post (BP app town-feed 29), pending until the instant check (`checkNewEvent`) says
    /// yes: its words, maybe a photo and its shape, a Place, who can see it and the friends tagged.
    func addPost(_ post: NewPostInput) async throws {
        let uid = try db.userID
        var b: [String: Any] = [
            "id": post.id, "kind": PostKind.post.rawValue, "title": post.words, "submitted_by": uid,
            "status": ClubStatus.pending.rawValue, "location": post.place ?? NSNull(),
            "image_url": post.imageURL ?? NSNull(), "image_aspect": post.aspect ?? NSNull(),
            "more_photos": post.morePhotos.isEmpty ? NSNull() : post.morePhotos,
            "friends_only": post.friendsOnly, "tagged": post.tagged.isEmpty ? NSNull() : post.tagged,
            "at_names": post.atNames.isEmpty ? NSNull() : post.atNames.map { ["kind": $0.kind.rawValue, "id": $0.id, "name": $0.name] },
            "event_date": NSNull(), "start_time": NSNull(),
        ]
        if let asPlace = post.asPlace { b[asPlace.column] = asPlace.id }
        try await Self.once { _ = try await self.db.rest("club_events", method: "POST", body: b, prefer: "return=minimal") }
    }

    /// A post's poll (BP app backlog 95): its choices and length, put in while the post waits for its check (the
    /// database's rule). One already there, a retry that landed, is sent.
    func addPoll(post id: String, choices: [String], days: Int) async throws {
        try await Self.once {
            _ = try await self.db.rest("polls", method: "POST", body: ["post_id": id, "choices": choices, "days": days], prefer: "return=minimal")
        }
    }

    /// Your vote, then the poll as it is now; a poll that has just ended answers with its final results.
    func votePoll(post id: String, choice: Int) async throws -> TownPoll {
        try Supabase.decode(await db.rpc("vote_poll", ["p_post": id, "p_choice": choice]))
    }

    /// Your own post goes, its photos with it (town-feed 29, 46), in one Storage call. The row first: a photo left
    /// behind is only a file, a row left without its photo would be a broken card, and a photo a post still shows
    /// can't be deleted (the several_photos rule). Once the row is gone the post is, whatever the photos' answer.
    func deletePost(_ id: String, photos: Int) async throws {
        try await db.rest("club_events", method: "DELETE", [("id", "eq.\(id)")], prefer: "return=minimal")
        guard photos > 0, let uid = try? db.userID.lowercased() else { return }
        // A photo whose delete fails stays in Storage until the Photo clear-out takes it.
        do { try await db.removeFiles(bucket: "event-images", paths: (1...photos).map { "\(uid)/\(Self.photoName(id: id, n: $0))" }) } catch {
            Log.network("CommunityAPI: post \(id)'s photos left in Storage: \(error)")
        }
    }

    /// Posts and Events the instant check takes from one account in any 24 hours (`claim_submit`, BP app feed-learns 17).
    nonisolated static let dayLimit = 10

    /// `claim_submit`'s count, read as your own rows the check took since `now` less a day, with each one's series (`counted`);
    /// posting as your Place, the Place's (business-accounts 09: its 10 are its own, apart from yours).
    nonisolated static func checkedQuery(uid: String, now: Date, asPlace: PostingAs? = nil) -> Supabase.Query {
        let whose: Supabase.Query = asPlace.map { [($0.column, "eq.\($0.id)")] }
            ?? [("submitted_by", "eq.\(uid)"), ("as_place", "is.null"), ("as_page", "is.null")]
        return [("select", "id,series_id")] + whose
            + [("checked_at", "gt.\(now.addingTimeInterval(-86_400).ISO8601Format())"), ("limit", "\(Supabase.pageMax)")]
    }

    /// The day's count as claim_submit keeps it: a repeating Event's dates once (backlog 100).
    nonisolated static func counted(_ rows: [(id: String, series: String?)]) -> Int {
        Set(rows.map { $0.series ?? $0.id }).count
    }

    /// Whether you've used the day's 10, so New post can say so before anything goes up (Jesse, 2026-12-02). False when
    /// it can't tell within 3 s: the post goes as before, and the database still holds the limit.
    func usedDay(now: Date = Date(), asPlace: PostingAs? = nil) async -> Bool {
        struct Row: Decodable { let id: String; let seriesId: String? }
        guard let uid = try? db.userID else { return false }
        let query = Self.checkedQuery(uid: uid, now: now, asPlace: asPlace)
        return await withTaskGroup(of: Bool?.self) { group in
            group.addTask {
                let rows: [Row]? = try? Supabase.decode(await db.rest("club_events", query))
                return rows.map { Self.counted($0.map { ($0.id, $0.seriesId) }) >= Self.dayLimit }
            }
            group.addTask {
                try? await Task.sleep(for: .seconds(3))
                return nil
            }
            let first = await group.next() ?? nil
            group.cancelAll()
            if first == nil { Log.network("CommunityAPI: the day's posts not counted (the read failed or took over 3 s); Post goes as before") }
            return first ?? false
        }
    }

    /// Your own posts already up, oldest first, as `read events` lets you read your own rows: the pill's firsts and
    /// milestones after Post (BP app backlog 72), all but `post`, the one just sent. nil when the read fails, so no first is guessed.
    func myPosts(leaving post: String) async -> [PostLines.Own]? {
        struct Row: Decodable { let createdAt: String; let imageUrl: String?; let asPlace: String?; let asPage: String? }
        guard let uid = try? db.userID else { return nil }
        let query: Supabase.Query = [("select", "created_at,image_url,as_place,as_page"), ("submitted_by", "eq.\(uid)"),
                                     ("kind", "eq.post"), ("status", "eq.approved"), ("id", "neq.\(post)"),
                                     ("order", "created_at.asc"),
                                     ("limit", "200")]
        guard let rows: [Row] = try? Supabase.decode(await db.rest("club_events", query)) else { return nil }
        return rows.compactMap { row in
            DateHelpers.timestamp(row.createdAt).map {
                PostLines.Own(created: $0, photo: row.imageUrl?.isEmpty == false, place: row.asPlace ?? row.asPage)
            }
        }
    }

    /// The instant check on your own pending Event (`moderate-post` `submit`, BP app town-plus): live,
    /// or no with the reason. Anything else, the day's 10 used or no answer, leaves it waiting
    /// for Review.
    func checkNewEvent(_ id: String) async -> NewEventCheck { await checkNewPost(id).check }

    /// The same check on your everyday post, with the post's kind when it named one (BP app backlog 74): the pill's line.
    func checkNewPost(_ id: String) async -> (check: NewEventCheck, kind: String?) {
        struct Answer: Decodable { let ok: Bool; let reason: String?; let kind: String? }
        guard let data = try? await db.invoke("moderate-post", ["submit": id]),
              let answer = try? JSONDecoder().decode(Answer.self, from: data) else { return (.waiting, nil) }
        return (Self.check(ok: answer.ok, reason: answer.reason), answer.kind)
    }

    /// An edit of your own live post (`moderate-post` `edit`, BP app town-feed 44): its words, Place and `@` names, put up
    /// only once the check says yes. A lost answer may have followed a yes, so before "no answer" the post is read again:
    /// one already wearing the edit is saved, and Try again doesn't pay for a second check.
    func editPost(_ edit: PostEditInput) async -> PostEditAnswer {
        struct Answer: Decodable { let ok: Bool; let reason: String? }
        let body: [String: Any] = [
            "edit": edit.id, "words": edit.words, "place": edit.place ?? "",
            "names": edit.atNames.map { ["kind": $0.kind.rawValue, "id": $0.id, "name": $0.name] },
        ]
        let answer: PostEditAnswer
        do {
            let data = try await db.invoke("moderate-post", body)
            let said = try? JSONDecoder().decode(Answer.self, from: data)
            answer = PostEditAnswer.from(status: 200, ok: said?.ok, reason: said?.reason)
        } catch let error as SupabaseError {
            answer = PostEditAnswer.from(status: error.status ?? 0, ok: nil, reason: nil)
        } catch {
            answer = .noAnswer
        }
        guard answer == .noAnswer else { return answer }
        struct Row: Decodable { let title: String?; let location: String? }
        let rows: [Row]? = try? Supabase.decode(await db.rest("club_events", [("select", "title,location"), ("id", "eq.\(edit.id)")]))
        guard let row = rows?.first, row.title == edit.words, row.location == edit.place else { return .noAnswer }
        return .saved
    }

    /// A no without words still says something the poster can act on.
    nonisolated static func check(ok: Bool, reason: String?) -> NewEventCheck {
        if ok { return .live }
        let words = reason?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return .declined(words.isEmpty ? "This can't be shared as it is. Try saying what happens and when." : words)
    }

    /// Each upcoming Event's interests (its tags once tagged, else its one category), for the
    /// interest chips' "Popular in St. Joseph" (BP app onboarding 20), and whose it is, for the
    /// places Follow 3 suggests (onboarding 22).
    func upcomingTags() async throws -> [UpcomingTags] {
        struct Row: Decodable {
            let interests: [String]?; let category: String?; let interestsTaggedAt: String?
            let placeEntryId: String?; let teamIds: [String]?; let activityTeam: String?; let sourceName: String?
        }
        // Before the account exists (step 7 comes before phone sign-in lands), the public key reads.
        // ponytail: Supabase answers at most 1,000 rows (games are most of them); page through if counts matter.
        let rows: [Row] = try Supabase.decode(await db.rest("club_events", [
            ("select", "interests,category,interests_tagged_at,place_entry_id,team_ids,activity_team,source_name"),
            ("status", "eq.approved"), ("kind", "eq.event"), ("cancelled_at", "is.null"),
            ("event_date", "gte.\(Town.day(Date()))"),
        ] + Self.realOnly, anon: true))
        return rows.map {
            UpcomingTags(interests: $0.interestsTaggedAt == nil ? [$0.category].compactMap { $0 } : $0.interests ?? [],
                         place: $0.placeEntryId, teams: ($0.teamIds ?? []) + [$0.activityTeam].compactMap { $0 },
                         source: $0.sourceName)
        }
    }

    /// The Town's own schools (`teams.local`) and pages (`town_pages`), which Follow 3 suggests
    /// beside its Places (onboarding 22). Read with the public key, as there may be no account yet.
    func followableSchoolsAndPages() async throws -> (schools: [LocalSchool], pages: [TownPageRow]) {
        // Schools only: a town team is no school (BP app school-search 12).
        async let schools = db.rest("teams", [("select", "id,uuid,name,school_name,logo_url"), ("local", "eq.true"),
                                              ("town", "is.null")], anon: true)
        async let pages = db.rest("town_pages", [("select", "id,slug,name,kind,source_name,picture,picture_kind,follow_spot,part_of"),
                                                 ("town", "eq.\(Town.slug)")], anon: true)
        return (try Supabase.decode(await schools), try Supabase.decode(await pages))
    }

    /// Which Places and sources have an Event or News in the app, coming or past (`follow_items`, BP app onboarding 79):
    /// Follow places gives a circle only to those. Read with the public key. Two empty lists is a failed read, as the
    /// Town always has some: the caller then leaves nobody out for it.
    func followItems() async throws -> FollowItems {
        let items: FollowItems = try Supabase.decode(await db.rpc("follow_items", anon: true))
        guard !items.entries.isEmpty || !items.sources.isEmpty else { throw URLError(.badServerResponse) }
        return items
    }

    /// The Town's own schools and town teams with their names, crests and colours, and every activity they list in each
    /// school's order: Search's Schools row, the sports' teams and what typing finds there (school-search 01, 12). Read
    /// with the public key.
    /// `page`: the rows asked for at a time, Supabase's most (1,000) unless a test asks for fewer.
    func schoolsAndActivities(page: Int = Supabase.pageMax) async throws -> (schools: [LocalSchool], activities: [SchoolActivity]) {
        async let schools = db.rest("teams", [("select", "id,uuid,name,short_name,school_name,logo_url,nickname,aliases,colors,town"),
                                              ("local", "eq.true")], anon: true)
        // 489 activities on 2026-11-11, read a page at a time so the 1,001st isn't lost.
        async let activities: [SchoolActivity] = db.restAll("team_activities", [("select", "id,team_id,name"),
                                                                                ("order", "sort,id")], page: page, anon: true)
        return (try Supabase.decode(await schools), try await activities)
    }

    /// Each activity's next event from today, of the given teams (`activities_next`, school-search 06): the day under a
    /// typed activity or a town team's sport. Only the activities with one. Read with the public key.
    func activitiesNext(teams: [String]) async throws -> [ActivityNext] {
        // Every local team's next days are the same for everyone: the town's file when there (BP app launch-ready 32).
        // It holds teams `teams` leaves out; their rows match no activity Search shows.
        if let file = await db.townFile("activities-next.json"), let all = try? Supabase.decode(file, as: [ActivityNext].self) {
            return all
        }
        return try Supabase.decode(await db.rpc("activities_next", ["p_teams": teams], anon: true))
    }

    /// The activities you follow, by id, in the order you starred them: your own `town_follows` rows, which no one
    /// else can read. The stars on Search's typed activities (school-search 01), and the Friends tab's starred programs
    /// (friends 18). No account throws.
    func followedActivities() async throws -> [String] {
        struct Row: Decodable { let targetId: String }
        let rows: [Row] = try Supabase.decode(await db.rest("town_follows", [("select", "target_id"),
                                                                             ("target_type", "eq.activity"),
                                                                             ("order", "created_at,id")]))
        return rows.map(\.targetId)
    }

    // MARK: - Neighbours (BP app docs/plans/friends)

    /// One neighbour by id, as search answers them: `get_neighbor`. nil for nobody you can find.
    func getNeighbor(_ userId: String) async throws -> Neighbor? {
        let rows: [Neighbor] = try Supabase.decode(await db.rpc("get_neighbor", ["p_user": userId]))
        return rows.first
    }

    /// Report a person from their sheet (BP app launch-ready 38): their name, photo and bio as they stand go to the
    /// Review queue, never who reported.
    func reportPerson(_ userId: String, reason: ReportReason) async throws {
        try await db.rpc("report_person", ["p_user": userId, "p_reason": reason.rawValue])
    }

    /// The Review queue's Reported people: one row a person with open reports, oldest first. Admins only.
    func reportedPeople() async throws -> [ReportedPerson] {
        try Supabase.decode(await db.rpc("get_person_reports"))
    }

    /// Keep (the reports go) or Remove (their photo and bio cleared, their name Neighbor, then the reports go).
    func settlePersonReport(_ userId: String, remove: Bool) async throws {
        try await db.rpc("settle_person_report", ["p_person": userId, "p_remove": remove])
    }

    /// Neighbours whose name, or a later word of it, starts with `words`: `search_neighbors`,
    /// which answers a real account only and never returns Anonymous or nameless accounts.
    func searchNeighbors(_ words: String) async throws -> [Neighbor] {
        try Supabase.decode(await db.rpc("search_neighbors", ["p_words": words]))
    }

    /// The Friends page (`get_friends`): accepted lines, requests newest first, friends A to
    /// Z, each as `kind` and the neighbour (ticket 03).
    func getFriends() async throws -> [(kind: String, neighbor: Neighbor)] {
        struct Kind: Decodable { let kind: String }
        let data = try await db.rpc("get_friends")
        let kinds: [Kind] = try Supabase.decode(data)
        let people: [Neighbor] = try Supabase.decode(data)
        return zip(kinds, people).map { ($0.kind, $1) }
    }

    /// The people you blocked, newest first: Profile's Blocked list (ticket 04).
    func getBlocked() async throws -> [Neighbor] {
        try Supabase.decode(await db.rpc("get_blocked"))
    }

    /// Which of your contacts are on Block Party (`match_contacts`, friends 06): the scrambled
    /// emails and phone numbers go, each neighbour comes back with the code that found them.
    func matchContacts(emails: [String], phones: [String]) async throws -> [(code: String, neighbor: Neighbor)] {
        struct Code: Decodable { let code: String }
        let data = try await db.rpc("match_contacts", ["p_emails": emails, "p_phones": phones])
        let codes: [Code] = try Supabase.decode(data)
        let people: [Neighbor] = try Supabase.decode(data)
        let found = zip(codes, people).map { (code: $0.code, neighbor: $1) }
        // Kept for the faces row, which spends no check of its own while today's is kept (friends 22).
        if let account = try? db.userID { ContactsKept.keep(found, account: account) }
        return found
    }

    /// Your Facebook friends already here, A to Z, as a search row reads them (friends 14).
    func facebookFriends() async throws -> [Neighbor] {
        try Supabase.decode(await db.rpc("get_facebook_friends"))
    }

    /// Disconnect Facebook: your Facebook friends list goes at once (friends 14).
    func forgetFacebookFriends() async throws {
        try await db.rpc("forget_facebook_friends")
    }

    /// People you may know, strongest first, at most 20 (daily-tab 22).
    func peopleYouMayKnow() async throws -> [Neighbor] {
        try Supabase.decode(await db.rpc("get_people_you_may_know"))
    }

    /// The X on a suggestion: that person never comes back on your list.
    func hideSuggestion(_ userID: String) async throws {
        try await db.rpc("hide_suggestion", ["p_user": userID])
    }

    /// A request newer than your last visit to Friends: the dot on the Friends tab.
    func friendsDot() async throws -> Bool {
        let data = try await db.rpc("friends_dot")
        return try JSONSerialization.jsonObject(with: data, options: .fragmentsAllowed) as? Bool ?? false
    }

    /// The Friends page has drawn what it read: the dot clears and accepted lines go.
    func markFriendsSeen() async throws {
        try await db.rpc("mark_friends_seen")
    }

    /// Add friend, Cancel, Confirm, Delete, Unfriend, Block or Unblock with one person; answers
    /// where you two now stand.
    func friendWrite(_ action: FriendsBook.Action, _ userID: String) async throws -> Neighbor.Relation {
        let (function, key) = switch action {
        case .add: ("send_friend_request", "p_to")
        case .cancel: ("cancel_friend_request", "p_to")
        case .confirm: ("confirm_friend_request", "p_from")
        case .delete: ("delete_friend_request", "p_from")
        case .unfriend: ("unfriend", "p_user")
        case .block: ("block_neighbor", "p_user")
        case .unblock: ("unblock_neighbor", "p_user")
        }
        let data = try await db.rpc(function, [key: userID])
        let raw = try JSONSerialization.jsonObject(with: data, options: .fragmentsAllowed) as? String
        guard let relation = raw.flatMap(Neighbor.Relation.init(rawValue:)) else {
            throw SupabaseError(message: "Unexpected answer", status: nil)
        }
        return relation
    }

    // MARK: - Follows (BP app docs/plans/follows, ticket 02)

    /// Follow or unfollow a Place or person: `follow_target` and `unfollow_target`, for a real
    /// account only. Following twice, or unfollowing twice, is fine.
    func followWrite(_ target: FollowTarget, _ on: Bool) async throws {
        try await db.rpc(on ? "follow_target" : "unfollow_target", ["p_type": target.type.rawValue, "p_id": target.id])
    }

    /// What a page shows of it: the count, your friends who follow it, and whether you do.
    /// Signed out too: then the count alone.
    func followCard(_ target: FollowTarget) async throws -> FollowCard {
        let rows: [FollowCard] = try Supabase.decode(await db.rpc("follow_card", ["p_type": target.type.rawValue,
                                                                                  "p_id": target.id], anon: true))
        guard let card = rows.first else { throw SupabaseError(message: "Unexpected answer", status: nil) }
        return card
    }

    /// A local team's page: who it is and its next games (hello-drop 03). nil for a team that
    /// isn't local.
    func teamPage(_ id: String) async throws -> TeamProfile? {
        let data = try await db.rpc("team_page", ["p_team": id], anon: true)
        return try? Supabase.decode(data)
    }

    /// A school's Events as Town cards, each with its activity (`school_feed`, BP app school-feed 02). Read by anyone,
    /// as you when signed in, so each card knows your Going and heart. Every row comes, the first `cards` with their
    /// card and the rest with only their id, activity and day, filled by `schoolCards` (school-feed 06); no `cards`, all
    /// of them. A row that doesn't decode is left out, and a card that doesn't when every row came with one: one bad
    /// row never costs the page.
    func schoolFeed(_ id: String, cards: Int? = nil) async throws -> SchoolFeed? {
        struct Row: Decodable {
            let card: SchoolFeed.Card?
            private enum Keys: String, CodingKey { case id, activity, eventDate }
            init(from decoder: Decoder) throws {
                let c = try? decoder.container(keyedBy: Keys.self)
                guard let id = try? c?.decode(String.self, forKey: .id),
                      let day = try? c?.decode(String.self, forKey: .eventDate) else { card = nil; return }
                card = SchoolFeed.Card(id: id, activity: try? c?.decodeIfPresent(String.self, forKey: .activity), day: day,
                                       event: try? UpcomingEvent(from: decoder))
            }
        }
        struct Read: Decodable { let coming: [Row]; let past: [Row] }
        var args: [String: Any] = ["p_team": id]
        if let cards { args["p_cards"] = cards }
        let read: Read? = try Supabase.decode(await db.rpc("school_feed", args, anon: true))
        func rows(_ rows: [Row], from first: Int) -> [SchoolFeed.Card] {
            rows.enumerated().compactMap { i, row in
                // Within the first `cards`, a row without its card is one that didn't decode.
                row.card?.event != nil || first + i >= (cards ?? .max) ? row.card : nil
            }
        }
        return read.map { SchoolFeed(coming: rows($0.coming, from: 0), past: rows($0.past, from: $0.coming.count)) }
    }

    /// The cards of a school's Events by id, for the rows `schoolFeed` sent without one (school-feed 06). A card that
    /// doesn't decode is left out.
    func schoolCards(_ team: String, ids: [String]) async throws -> [UpcomingEvent] {
        struct Card: Decodable {
            let event: UpcomingEvent?
            init(from decoder: Decoder) throws { event = try? UpcomingEvent(from: decoder) }
        }
        struct Read: Decodable { let cards: [Card] }
        let read: Read = try Supabase.decode(await db.rpc("school_feed", ["p_team": team, "p_ids": ids], anon: true))
        return read.cards.compactMap(\.event)
    }

    /// The Town's own page or its City's (follows 04), or another by its id (a campus calendar's,
    /// follows 08): who it is, its coming Events and, for the City, its boards. nil when there is no
    /// such page.
    func townPage(_ kind: TownPageKind) async throws -> TownPageInfo? {
        let data = switch kind {
        case .town, .city:
            try await db.rpc("town_page", ["p_town": Town.slug, "p_slug": kind == .town ? "town" : "city"], anon: true)
        case .page(let id, _):
            try await db.rpc("town_page_by_id", ["p_id": id], anon: true)
        }
        return try? Supabase.decode(data)
    }

    /// Search's Town and City tiles (`SearchModel.show(town:city:)`): a name, a kind, a picture and the City's boards, the
    /// same for everyone, so the town's file when there (BP app launch-ready 32), signed in too; else `townPage`. The
    /// page itself reads `townPage`: its Events and follows are the reader's.
    func searchPage(_ kind: TownPageKind) async throws -> TownPageInfo? {
        if case .page = kind { return try await townPage(kind) }
        if let file = await db.townFile(kind == .town ? "town-page.json" : "city-page.json"),
           let page = try? Supabase.decode(file, as: TownPageInfo.self) {
            return page
        }
        return try await townPage(kind)
    }

    /// One board's coming meetings, soonest first: its row on the City's page.
    func boardMeetings(_ id: String) async throws -> [TownPageInfo.Event] {
        try Supabase.decode(await db.rpc("board_meetings", ["p_board": id], anon: true))
    }

    /// Finals your followed teams played, read since `since`, newest first: the hello pill's
    /// "Johnnies beat Gustavus 33–23".
    func myTeamFinals(since: Date) async throws -> [TeamFinal] {
        try Supabase.decode(await db.rpc("my_team_finals", ["p_since": DateHelpers.timestampString(since)]))
    }

    /// The people following you, newest first: your Profile's followers list (BP app backlog 34).
    func myFollowers() async throws -> [Neighbor] {
        try Supabase.decode(await db.rpc("my_followers"))
    }

    /// Everyone and everything you follow, A to Z: Profile's Following list.
    func myFollows() async throws -> [FollowRow] {
        try Supabase.decode(await db.rpc("my_follows"))
    }

    /// Who's Going to an Event, as far as you may see (`get_event_going`, inside-cards 36): friends first, four at most until
    /// you're Going too.
    func eventGoing(_ eventID: String) async throws -> [Neighbor] {
        guard !db.madeUp(eventID) else { return [] }
        return try Supabase.decode(await db.rpc("get_event_going", ["p_event": eventID]))
    }

    // MARK: - My Going (the You tab)

    /// The neighbour's Going from `from` to `to`, Town days as "yyyy-MM-dd", both ends
    /// included, past days too: `get_my_going`, the one function iOS and Android call
    /// (BP app docs/plans/you-tab). Ordered by day; the You page orders a day by start.
    /// `keep`: the You tab's own three weeks, left on the phone for Town's next open.
    func getMyGoing(from: String, to: String, keep: Bool = false) async throws -> [UpcomingEvent] {
        let data = try await db.rpc("get_my_going", ["p_from": from, "p_to": to])
        let rows = try Self.myGoingRows(from: data)
        if keep && db.mode == .live { TownFeedCache.save(data, .going) }
        return rows
    }

    /// Your own just-posted Event's card (`get_event_card`, BP app inside-cards 29), for the bell's "Your event is
    /// live" door: nil for any failure, and the door keeps the card New post made. A sample bell's made-up id
    /// ("sample-swap") makes no read, as in `statusIDs`: the server takes only a uuid (BP app backlog 105).
    func eventCard(id: String) async -> FeedCardItem? {
        guard UUID(uuidString: id) != nil, let data = try? await db.rpc("get_event_card", ["p_event": id]) else { return nil }
        return (try? Self.myGoingRows(from: data))?.first.map { FeedCardItem($0) }
    }

    /// Review's answer for your own Events, by id (BP app break-it 03): "pending", "approved" or "rejected"; one you
    /// deleted is missing. nil for any failure, or with no one signed in on the live project, so nothing is taken
    /// for deleted that the read just couldn't see.
    func eventStatuses(_ ids: [String]) async -> [String: String]? {
        struct Row: Decodable { let id: String; let status: String }
        guard db.mode == .live, (try? db.userID) != nil, let only = Self.statusIDs(ids),
              let data = try? await db.rest("club_events", [("select", "id,status"), ("id", only)]),
              let rows = try? Supabase.decode(data, as: [Row].self) else { return nil }
        return Dictionary(rows.map { ($0.id.lowercased(), $0.status) }, uniquingKeysWith: { a, _ in a })
    }

    /// `eventStatuses`' id filter, nil when any id is not a real Event's (BP app backlog 98): a sample bell's made-up
    /// ids ("e1", "sample-quiz") made the server refuse the whole read. No read is the same answer, a failed one.
    static func statusIDs(_ ids: [String]) -> String? {
        guard !ids.isEmpty, ids.allSatisfy({ UUID(uuidString: $0) != nil }) else { return nil }
        return "in.(\(ids.joined(separator: ",")))"
    }

    /// The Events the neighbour hearted from `from` on, a Town day as "yyyy-MM-dd", and any
    /// from before it still running: `get_my_likes`, You's Liked list (BP app inside-cards 16).
    /// Each card says it's hearted and whether they're Going. Then the stories they hearted that the
    /// Town feed still keeps, newest first (inside-cards 22).
    func getMyLikes(from: String) async throws -> (events: [UpcomingEvent], news: [TownNews]) {
        try Self.myLikesRows(from: await db.rpc("get_my_likes", ["p_from": from]))
    }

    /// The Town's Community stories, newest first: `get_community_stories` (BP app friends 23). Each row is the News
    /// row `get_my_likes` sends for a story, so it reads the same way. Open to everyone, signed in or not.
    func getCommunityStories() async throws -> [TownNews] {
        try Self.myLikesRows(from: await db.rpc("get_community_stories", anon: true)).news
    }

    /// The neighbours' posts picked as Community stories (friends 24), by id: each one's "In Community" line, and the
    /// Community tab reads each with `post(_:)`, by its rules on who sees what.
    func communityPostIDs() async throws -> Set<String> {
        struct Row: Decodable { let postId: String }
        let rows: [Row] = try Supabase.decode(await db.rest("community_stories", [("select", "post_id"),
                                                                                ("post_id", "not.is.null")], anon: true))
        return Set(rows.map(\.postId))
    }

    /// Take out of Community: the poster deletes their post's story row (the database lets only them, friends 24).
    func takeOutOfCommunity(_ postID: String) async throws {
        try await db.rest("community_stories", method: "DELETE", [("post_id", "eq.\(postID)")], prefer: "return=minimal")
    }

    /// `get_my_likes`' rows, read once: an Event's is its card, a story's is the Town feed's News row in `news`
    /// (inside-cards 22), read as the feed reads it. A row that doesn't decode is left out, never the read.
    static func myLikesRows(from data: Data) throws -> (events: [UpcomingEvent], news: [TownNews]) {
        struct Story: Decodable {
            let value: TownNews?
            init(from decoder: Decoder) {
                if case .news(let news)? = (try? FeedRow(from: decoder))?.line { value = news } else { value = nil }
            }
        }
        struct Row: Decodable { let card: UpcomingEvent.Lenient?; let news: Story? }
        let rows = try Supabase.decode(data, as: [Row].self)
        return (rows.compactMap { $0.card?.value }, rows.compactMap { $0.news?.value })
    }

    /// The caller's canceled and moved Events still to come, newest change first: `get_my_changes`,
    /// what the bell's Notifications page lists (BP app docs/plans/school-activities, ticket 04).
    /// The posts that name you with `@` or tag you, from the last 7 days (BP app town-feed 60), as the bell lists them.
    func getMyMentions() async throws -> [NamedNotice] {
        try Self.namedRows(from: await db.rpc("get_my_mentions"))
    }

    /// The bell's post rows: mentions and tags, then comments (backlog 38), whose read failing never hides the mentions.
    func getMyPostNotices() async throws -> [NamedNotice] {
        async let comments = try? getMyCommentNotices()
        return try await getMyMentions() + (await comments ?? [])
    }

    /// Every post whose words carry `#tag`, or with a shown comment that does (BP app break-it 53), newest first, at any
    /// age (BP app town-feed 63): `get_tag_posts`, a post as the Town feed sends it and with its rules on who sees what.
    func tagPosts(_ tag: String) async throws -> [TownPost] {
        try Self.townFeedLines(from: await db.rpc("get_tag_posts", ["p_tag": tag])).compactMap {
            if case .post(let post) = $0 { post } else { nil }
        }
    }

    /// A person's own posts, newest first, for their Profile (BP app backlog 71): `get_person_posts`, a post as the Town
    /// feed sends it and with its rules on who sees what; posts made as a Place or a page stay off. Nil: yours.
    func personPosts(_ id: String? = nil) async throws -> [TownPost] {
        let id = try id ?? db.userID
        guard !db.madeUp(id) else { return [] }
        return try Self.townFeedLines(from: await db.rpc("get_person_posts", ["p_user": id])).compactMap {
            if case .post(let post) = $0 { post } else { nil }
        }
    }

    /// One post by its id (`get_post`, BP app backlog 20), as the Town feed sends it, by its rules on who sees what; nil
    /// when it can't be read or isn't shown to you.
    func post(_ id: String) async -> TownPost? {
        guard let data = try? await db.rpc("get_post", ["p_id": id]),
              let lines = try? Self.townFeedLines(from: data) else { return nil }
        return lines.lazy.compactMap { if case .post(let post) = $0 { post } else { nil } }.first
    }

    /// `get_my_mentions`' rows: each a post as the Town feed sends it, and how it names you. One that doesn't read
    /// as a post is left out, never the bell.
    nonisolated static func namedRows(from data: Data) throws -> [NamedNotice] {
        struct Row: Decodable {
            let row: FeedRow
            let how: String?
            private enum Keys: String, CodingKey { case how }
            init(from decoder: Decoder) throws {
                row = try FeedRow(from: decoder)
                how = try decoder.container(keyedBy: Keys.self).decodeIfPresent(String.self, forKey: .how)
            }
        }
        return try Supabase.decode(data, as: [Row].self).compactMap { row in
            guard case .post(let post)? = row.row.line else { return nil }
            return NamedNotice(post: post, how: row.how == "tagged" ? .tagged : .mentioned)
        }
    }

    func getMyChanges() async throws -> [Notice] {
        try Self.changeRows(from: await db.rpc("get_my_changes"))
    }

    /// `get_my_changes`' rows: each an Event card with what changed, where it moved from and what you follow
    /// that it is of. A row whose card doesn't decode is left out, never the bell.
    static func changeRows(from data: Data) throws -> [Notice] {
        struct Row: Decodable {
            let card: UpcomingEvent.Lenient?
            let changedAt: String
            let movedFrom: Notice.Was?
            let followed: String?
            let followedLogo: String?
        }
        return try Supabase.decode(data, as: [Row].self).compactMap { row in
            guard let event = row.card?.value, let changedAt = DateHelpers.timestamp(row.changedAt) else { return nil }
            return Notice(event: event, changedAt: changedAt, movedFrom: row.movedFrom, followed: row.followed,
                          followedLogo: row.followedLogo.flatMap(URL.init(string:)))
        }
    }

    /// The Events found at a place from `day` on, by id (`club_events.place_entry_id`, BP app place-pages 05): which
    /// of the Event calendar's its page shows. The public key reads them, as the calendar does.
    func getPlaceEventIDs(_ entry: String, from day: String) async throws -> Set<String> {
        struct Row: Decodable { let id: String }
        let rows: [Row] = try Supabase.decode(await db.rest("club_events", [
            // A show that opened before `day` and is still on counts too (BP app data-audit 10). An end late on the
            // day before slips in as well; the calendar's own rule (`get_town_calendar`) and the list's "over" leave it out.
            ("select", "id"), ("place_entry_id", "eq.\(entry)"), ("or", "(event_date.gte.\(day),end_at.gte.\(day))"),
        ], anon: true))
        return Set(rows.map(\.id))
    }

    /// A Newsroom's News of the last 30 days, newest first, for its page (BP app area-news 11): a Place's by its registry
    /// entry, the City's by the name its News carry. The public key reads both tables: published News, live photos.
    func getLatestNews(_ from: NewsFrom, now: Date = .now) async throws -> [TownNews] {
        let whose = switch from {
        case .place(let entry): ("place_entry_id", "eq.\(entry)")
        case .source(let name): ("source_name", "eq.\(name)")
        }
        let since = now.addingTimeInterval(-Double(LatestNews.days) * 86_400)
        let data = try await db.rest("board_items", [
            ("select", "id,title,blurb,source_name,source_url,town,created_at,posted_at,published_at,starts_at,ends_on,"
                + "place_photos(url,width,height,whole)"),
            whose, ("newsroom", "is.true"), ("status", "eq.published"),
            ("published_at", "gt.\(DateHelpers.timestampString(since))"),
            // One held back to go up later (a closing) isn't out yet.
            ("published_at", "lte.\(DateHelpers.timestampString(now))"),
            ("place_photos.kind", "eq.news"), ("place_photos.status", "eq.live"), ("place_photos.order", "position.asc,id.asc"),
        ], anon: true)
        return try LatestNews.stories(from: data, now: now)
    }

    /// The reader's order for the Event calendar's next 14 Town days (BP app feed-learns 24): each public Event's care
    /// points from the Town feed's recipe and whether it fits them, by id (`get_calendar_order`). Signed out, the
    /// public key's: importance and in town only.
    func getCalendarOrder() async throws -> CalendarOrder {
        Self.calendarOrder(try Supabase.decode(await db.rpc("get_calendar_order", anon: true)))
    }

    nonisolated struct OrderRow: Decodable { let id: String; let points: Double; let fits: Bool }

    static func calendarOrder(_ rows: [OrderRow]) -> CalendarOrder {
        CalendarOrder(ranks: Dictionary(rows.map { ($0.id, CalendarOrder.Rank(points: $0.points, fits: $0.fits)) },
                                        uniquingKeysWith: { first, _ in first }))
    }

    /// Search's Event calendar (BP app five-tabs 10): a year of the Town's public Events from the 1st of this month,
    /// every date of a series, as Event cards: `get_town_calendar`. Signed out, it reads with the public key, as the
    /// Town feed does. Decoded off the main thread: it is about four times the feed's cards. One request answers at
    /// most `page` rows, so a full page reads on (BP app data-audit 08): past 1,000 the latest dates went missing with
    /// no word. Its order (day, title, id) never changes.
    func getTownCalendar(page: Int = Supabase.pageMax) async throws -> [UpcomingEvent] {
        try await townCalendar(withOrder: false, page: page).events
    }

    /// Whether the calendar comes as the town's file and the reader's parts (signed in), so its read can carry the
    /// reader's order (`townCalendar(withOrder:)`).
    var calendarInParts: Bool { db.files && db.auth.isSignedIn }

    /// `getTownCalendar`, and asked `withOrder` while it comes in parts, the reader's order from the same read: one read
    /// to the database, not two (BP app launch-ready 32). `order` nil: read it alone (`getCalendarOrder`).
    func townCalendar(withOrder: Bool, page: Int = Supabase.pageMax) async throws -> (events: [UpcomingEvent], order: CalendarOrder?) {
        if let merged = await mergedCalendar(withOrder: withOrder) { return merged }
        var events: [UpcomingEvent] = [], rows = 0, seen = Set<String>()
        while true {
            let next = try await Self.calendarRows(await db.rest("rpc/get_town_calendar", method: "POST",
                                                                 [("limit", "\(page)"), ("offset", "\(rows)")],
                                                                 body: [String: Any](), anon: true))
            // An Event added between two pages moves the rest along one: its neighbour comes again, once is enough.
            events += next.events.filter { seen.insert($0.id).inserted }
            rows += next.rows
            if next.rows < page { return (events, nil) }
        }
    }

    /// Signed in, the calendar from the town's file and this reader's own parts (`get_town_calendar_mine`, BP app
    /// launch-ready 32): card for card what `get_town_calendar` answers them, read as about 30 KB in place of 1.5 MB.
    /// nil reads the whole calendar: no file, a copy too old, or a file a build behind (it lacks one of the ids).
    private func mergedCalendar(withOrder: Bool) async -> (events: [UpcomingEvent], order: CalendarOrder?)? {
        guard calendarInParts, let file = await db.townFile("calendar.json"),
              let parts = try? await db.rpc("get_town_calendar_mine", withOrder ? ["p_order": true] : [:]),
              let rows = Self.mergedCalendarRows(file: file, parts: parts),
              let events = try? await Self.calendarRows(rows).events else { return nil }
        struct Ordered: Decodable { let order: [OrderRow]? }
        let order = withOrder ? (try? Supabase.decode(parts, as: Ordered.self))?.order.map(Self.calendarOrder) : nil
        return (events, order)
    }

    /// The calendar's rows (`{"card": …}`, as `get_town_calendar` sends them) from the file's cards and a reader's
    /// parts: each id in order, its whole card when the parts carry it, else the file's card with the reader's own bits
    /// (Going, hearts, both counts, friends Going) laid over it. nil when the file lacks an id or either doesn't read.
    nonisolated static func mergedCalendarRows(file: Data, parts: Data) -> Data? {
        guard let filed = try? JSONSerialization.jsonObject(with: file) as? [[String: Any]],
              let parts = try? JSONSerialization.jsonObject(with: parts) as? [String: Any],
              let ids = parts["ids"] as? [String] else { return nil }
        let cards = parts["cards"] as? [String: [String: Any]] ?? [:]
        let own = parts["on"] as? [String: [String: Any]] ?? [:]
        var byID: [String: [String: Any]] = [:]
        for row in filed {
            if let card = row["card"] as? [String: Any], let id = card["id"] as? String { byID[id] = card }
        }
        var rows: [[String: Any]] = []
        rows.reserveCapacity(ids.count)
        for id in ids {
            if let card = cards[id] { rows.append(["card": card]); continue }
            guard var card = byID[id] else { return nil }
            card.merge(own[id] ?? [:]) { _, mine in mine }
            rows.append(["card": card])
        }
        return try? JSONSerialization.data(withJSONObject: rows)
    }

    /// Today's games for Search's Sports page (BP app game-card 45): every public game of the Town's today, school games
    /// the Event calendar leaves out too, each with its level (1 college, 2 high school, 3 middle school), by level, then
    /// a followed team's first, then by start (`get_day_games`).
    func getDayGames() async throws -> [(event: UpcomingEvent, level: Int)] {
        try Self.dayGameRows(await db.rpc("get_day_games", anon: true))
    }

    nonisolated static func dayGameRows(_ data: Data) throws -> [(event: UpcomingEvent, level: Int)] {
        struct Row: Decodable { let card: UpcomingEvent.Lenient?; let level: Int? }
        return try Supabase.decode(data, as: [Row].self).compactMap { row in row.card?.value.map { ($0, row.level ?? 1) } }
    }

    /// A sport's own feed (`sport_feed`, BP app school-search 15), by the sport's words (`LocalSports.Sport.words`): its
    /// coming games, each with that day's JV and squad games of its two teams (school-search 17), and its finals with their
    /// levels, its other Events with whether they are to watch, and its News, each as the Town feed sends it. Read by anyone, as you when signed in.
    func sportFeed(_ words: [String]) async throws -> SportFeed {
        try Self.sportFeedRows(await db.rpc("sport_feed", ["p_words": words], anon: true))
    }

    /// `sport_feed`'s answer: a row that doesn't decode is left out, never the read.
    static func sportFeedRows(_ data: Data) throws -> SportFeed {
        struct Lower: Decodable { let card: UpcomingEvent.Lenient?; let level: String? }
        struct Game: Decodable { let card: UpcomingEvent.Lenient?; let level: Int?; let levels: [Lower]? }
        struct Other: Decodable { let card: UpcomingEvent.Lenient?; let watch: Bool? }
        struct Story: Decodable {
            let value: TownNews?
            init(from decoder: Decoder) {
                if case .news(let news)? = (try? FeedRow(from: decoder))?.line { value = news } else { value = nil }
            }
        }
        struct Read: Decodable { let games: [Game]; let scores: [Game]; let events: [Other]; let news: [Story] }
        let read = try Supabase.decode(data, as: Read.self)
        let lower = { (rows: [Lower]?) in
            (rows ?? []).compactMap { row in
                row.card?.value.flatMap { event in row.level.map { SportLevel(name: $0, item: FeedCardItem(event)) } }
            }
        }
        let games = { (rows: [Game]) in
            rows.compactMap { row in row.card?.value.map { SportCard($0, level: row.level ?? 1, levels: lower(row.levels)) } }
        }
        return SportFeed(games: games(read.games), scores: games(read.scores),
                         events: read.events.compactMap { row in row.card?.value.map { SportCard($0, watch: row.watch ?? false) } },
                         news: read.news.compactMap(\.value))
    }

    /// A page's Event cards, and how many rows it had: a card that doesn't decode is left out, never the read.
    @concurrent
    private nonisolated static func calendarRows(_ data: Data) async throws -> (events: [UpcomingEvent], rows: Int) {
        struct Row: Decodable { let card: UpcomingEvent.Lenient? }
        let rows = try Supabase.decode(data, as: [Row].self)
        return (rows.compactMap { $0.card?.value }, rows.count)
    }

    /// `get_my_going`'s rows as events, each one the neighbour is Going to, and `get_my_likes`', whose
    /// card says whether they are. Each row is its Event card alone; one that doesn't decode is left
    /// out, never the read.
    nonisolated static func myGoingRows(from data: Data) throws -> [UpcomingEvent] {
        struct Row: Decodable { let card: UpcomingEvent.Lenient? }
        return try Supabase.decode(data, as: [Row].self).compactMap { $0.card?.value }
    }

    // MARK: - Trails

    func addTrail(_ input: NewTrailInput, status: ClubStatus = .approved) async throws {
        let uid = try db.userID
        let b: [String: Any] = [
            "kind": "trail", "title": input.title, "location": input.location,
            "length": input.length ?? NSNull(), "difficulty": input.difficulty ?? NSNull(),
            "description": input.description ?? NSNull(), "image_url": input.imageUrl ?? NSNull(),
            "event_date": NSNull(), "start_time": NSNull(),
            "submitted_by": uid, "status": status.rawValue, "club_id": NSNull(),
        ]
        try await db.rest("club_events", method: "POST", body: b, prefer: "return=minimal")
    }

    // MARK: - Moderation (admin)

    /// What waits for the admin's yes, with its card, poster and whether the check was asked (`list_held`,
    /// BP app launch-ready 07). Admin only; anyone else gets none.
    func getPendingPosts() async throws -> [PendingPost] {
        try Supabase.decode(await db.rpc("list_held"))
    }

    /// Every waiting Group with its starter, newest first (`list_held_groups`, BP app break-it 56). Admin only;
    /// anyone else gets none.
    func getPendingClubs() async throws -> [ClubRow] {
        try Supabase.decode(await db.rpc("list_held_groups"))
    }

    /// Reported Events still up, newest report first (town-feed 22). Admin only; anyone else gets none.
    func reportedEvents() async throws -> [ReportedEvent] {
        try Supabase.decode(await db.rpc("list_reports"))
    }

    /// Keep a reported Event (its reports go) or take it down for everyone.
    func resolveReports(_ id: String, takeDown: Bool) async throws {
        try await db.rpc("resolve_reports", ["p_event": id, "p_take_down": takeDown])
    }

    func approvePost(_ id: String) async throws { try await patchStatus("club_events", id: id, status: .approved) }
    /// Decline with what was wrong. Approving never clears the reason (see the migration).
    func declinePost(_ id: String, reason: DeclineReason) async throws {
        try await db.rest("club_events", method: "PATCH", [("id", "eq.\(id)")],
                          body: ["status": ClubStatus.rejected.rawValue, "review_reason": reason.rawValue],
                          prefer: "return=minimal")
    }
    func setClubStatus(_ id: String, status: ClubStatus) async throws { try await patchStatus("clubs", id: id, status: status) }

    private func patchStatus(_ table: String, id: String, status: ClubStatus) async throws {
        try await db.rest(table, method: "PATCH", [("id", "eq.\(id)")], body: ["status": status.rawValue],
                          prefer: "return=minimal")
    }
}
