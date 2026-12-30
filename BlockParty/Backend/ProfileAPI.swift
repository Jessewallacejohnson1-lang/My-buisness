//
//  ProfileAPI.swift
//  Block Party — the community-profile query layer (name · avatar · interests),
//  hand-rolled over PostgREST like CommunityAPI. Writes to `town_profiles`
//  (own-row RLS) and its photos to the public `avatars` bucket. Separate from the
//  wellness app's `profiles` table.
//

import Foundation

struct ProfileAPI {
    let db: Supabase

    /// Through a client already made: the session's one (`AppSession`).
    init(_ db: Supabase) { self.db = db }

    /// The signed-in user's row, or nil if they have none yet. RLS scopes the
    /// select to the caller, so no explicit user_id filter is needed.
    func getMyProfile() async throws -> TownProfile? {
        let rows: [TownProfile] = try Supabase.decode(await db.rest("town_profiles", [
            ("select", "user_id,display_name,avatar_url,interests,onboarded_at,plans_to_friends,plans_to_neighbors,suggest_me,bio,created_at,instagram_url,facebook_url,linkedin_url,birthday,color"),
            ("limit", "1"),
        ]))
        return rows.first
    }

    /// One profile's page extras (`get_profile`), yours or a neighbour's; nil for someone you
    /// may not find. Only a real account may ask.
    func getProfile(_ userId: String) async throws -> ProfileExtras? {
        guard !db.madeUp(userId) else { return nil }
        let rows: [ProfileExtras] = try Supabase.decode(await db.rpc("get_profile", ["p_user": userId]))
        return rows.first
    }

    /// Upload a photo to the public `avatars` bucket at `{userId}/avatar-{ts}.jpg`
    /// (folder-scoped RLS), and answer its public URL. A refused upload, or no answer, throws, so
    /// the caller never saves a profile without the photo someone picked.
    func uploadPhoto(_ data: Data) async throws -> String {
        let uid = try db.userID
        let path = "\(uid)/avatar-\(Int(Date().timeIntervalSince1970 * 1000)).jpg"
        return try await db.upload(bucket: "avatars", path: path, data, type: "image/jpeg").absoluteString
    }

    /// What the two checks said of your waiting name, photo or bio (BP app break-it 33).
    enum Check: Equatable {
        /// Both said yes: it shows now.
        case shown
        /// One said no, in words for you: it is forgotten, and what showed before stays.
        case refused(String)
        /// 10 were checked in the last day: it waits.
        case limit
        /// No answer (no signal, the checks down, a newer save outran this one): it waits.
        case noAnswer
    }

    /// Asks the two checks to read what your last save left waiting (`moderate-post` `profile`): the server holds a
    /// new name, photo or bio back from everyone till both say yes. Showing samples, nothing waits.
    func checkProfile() async -> Check {
        guard db.mode == .live else { return .shown }
        struct Answer: Decodable { let ok: Bool; let reason: String? }
        do {
            let answer = try JSONDecoder().decode(Answer.self, from: await db.invoke("moderate-post", ["profile": true]))
            if answer.ok { return .shown }
            let words = answer.reason?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            // A no without words still says something (as `CommentsAPI.declineWords`).
            return .refused(words.isEmpty ? "That can't be shown as it is." : words)
        } catch let error as SupabaseError where error.status == 429 {
            return .limit
        } catch {
            return .noAnswer
        }
    }

    /// The Interests the server reads in onboarding's event answer (`event-answer`, BP app onboarding 74), which also
    /// keeps the words on your row; none when it can't tell, nil when it gives no answer (no signal, the server down).
    /// Showing samples, nothing goes out.
    func eventInterests(_ answer: String) async -> [String]? {
        guard db.mode == .live else { return [] }
        guard let data = try? await db.invoke("event-answer", ["answer": answer]) else { return nil }
        struct Answer: Decodable { let interests: [String] }
        return (try? JSONDecoder().decode(Answer.self, from: data))?.interests
    }

    /// Whether a name, photo or bio of yours still waits for the two checks (`my_profile_edit_waits`): one that got
    /// no answer, or one saved on another phone or an older build. No answer reads as nothing waiting.
    func editWaits() async -> Bool {
        guard let data = try? await db.rpc("my_profile_edit_waits") else { return false }
        return (try? JSONDecoder().decode(Bool.self, from: data)) ?? false
    }

    /// Upsert the caller's profile. `onboarded` stamps `onboarded_at` so a
    /// reinstall/new device can skip onboarding. Idempotent (PK = user_id).
    /// Each field travels only when given, so one never read is never cleared (break-it 02); ""
    /// clears a name or a bio. An anonymous account may not set a bio, so its Edit profile leaves
    /// it out. A cover never travels (profile-left 01): the one stored stays as it is. `color`, Appearance's (BP app
    /// backlog 133): left out it stays, `.some(nil)` clears it. `links` holds only the ones that changed, nil to take one off.
    func upsert(displayName: String?, avatarUrl: String?,
                interests: [String]?, onboarded: Bool,
                bio: String? = nil, color: OnboardingColor?? = nil,
                links: [ProfileSite: URL?] = [:]) async throws {
        let uid = try db.userID

        let now = DateHelpers.timestampString(Date())

        var b: [String: Any] = ["user_id": uid, "updated_at": now]
        if let interests { b["interests"] = interests }
        if let displayName { b["display_name"] = displayName.isEmpty ? NSNull() : displayName }
        if let avatarUrl { b["avatar_url"] = avatarUrl }
        if onboarded { b["onboarded_at"] = now }
        if let bio { b["bio"] = bio.isEmpty ? NSNull() : bio }
        if let color { b["color"] = color?.rawValue ?? NSNull() }
        for (site, link) in links { b[site.column] = link?.absoluteString ?? NSNull() }

        try await db.rest("town_profiles", method: "POST", [("on_conflict", "user_id")], body: b,
                          prefer: "resolution=merge-duplicates,return=minimal")
    }

    /// Stamp `onboarded_at` on the caller's row, making it if there is none yet (the quiet
    /// anonymous account has none). Only these columns travel, so a name or photo already there
    /// is left alone (BP app onboarding 16).
    func markOnboarded(birthday: Date? = nil, gender: String? = nil, color: String? = nil,
                       interests: [String] = []) async throws {
        let uid = try db.userID
        var row: [String: Any] = ["user_id": uid, "onboarded_at": DateHelpers.timestampString(Date())]
        // Onboarding's birthday (ticket 19), private to this account, and its picks (20): the two
        // answers the Town feed sorts by, in the same write, so its first read has them (24).
        if let birthday { row["birthday"] = OnboardingAge.day.format(birthday) }
        // Its gender pick (31), private the same way; none sends nothing, so it never clears one.
        if let gender { row["gender"] = gender }
        // "Pick a color"'s pick (onboarding 73), by name, the same way.
        if let color { row["color"] = color }
        if !interests.isEmpty { row["interests"] = interests }
        try await db.rest("town_profiles", method: "POST", [("on_conflict", "user_id")], body: row,
                          prefer: "resolution=merge-duplicates,return=minimal")
    }

    /// A birthday for an account with none, when the Going chat asks (BP app five-tabs 06). It sets once.
    func setBirthday(_ day: Date) async throws {
        let row: [String: Any] = ["user_id": try db.userID, "birthday": OnboardingAge.day.format(day)]
        try await db.rest("town_profiles", method: "POST", [("on_conflict", "user_id")], body: row,
                          prefer: "resolution=merge-duplicates,return=minimal")
    }

    /// Onboarding's name, bio, photo and interests (BP app onboarding 18, 20, 35) on the caller's row,
    /// making it if there is none yet, with the first and last name nobody sees but Search finds people by (BP app
    /// launch-ready 25). Only the answers given travel, so the onboarded stamp and anything left blank are left alone.
    func setNameAndPhoto(displayName: String?, avatarUrl: String?, bio: String? = nil,
                         interests: [String] = [], first: String? = nil, last: String? = nil) async throws {
        var b: [String: Any] = ["user_id": try db.userID]
        if let displayName { b["display_name"] = displayName }
        if let first { b["first_name"] = first }
        if let last { b["last_name"] = last }
        if let avatarUrl { b["avatar_url"] = avatarUrl }
        if let bio { b["bio"] = bio }
        if !interests.isEmpty { b["interests"] = interests }
        try await db.rest("town_profiles", method: "POST", [("on_conflict", "user_id")], body: b,
                          prefer: "resolution=merge-duplicates,return=minimal")
    }

    /// Your LinkedIn profile link (BP app friends 10), already in `LinkedIn.profileLink`'s shape, or nil to take it
    /// off. Only that column travels; the row is made if there is none yet, as the birthday's.
    func setLinkedIn(_ link: URL?) async throws {
        let row: [String: Any] = ["user_id": try db.userID, "linkedin_url": link?.absoluteString ?? NSNull()]
        try await db.rest("town_profiles", method: "POST", [("on_conflict", "user_id")], body: row,
                          prefer: "resolution=merge-duplicates,return=minimal")
    }

    /// How many Business & networking Events you're Going to or went to, called-off ones aside: two offer your
    /// LinkedIn as the pick does (BP app onboarding-fixes 08). RLS keeps the read to your own Going.
    func networkingGoing() async throws -> Int {
        struct Row: Decodable { let eventId: String }
        let rows: [Row] = try Supabase.decode(await db.rest("event_rsvps", [
            ("select", "event_id,club_events!inner(id)"),
            ("user_id", "eq.\(try db.userID)"),
            ("club_events.interests", "cs.{\(LinkedIn.interest)}"),
            ("club_events.cancelled_at", "is.null"),
        ]))
        return rows.count
    }

    /// One of Profile's switches, "plans_to_friends" (town-feed 28), "plans_to_neighbors" (inside-cards 36) or "suggest_me" (daily-tab
    /// 22): only that column of the caller's own row, so a tap never touches their name or photo.
    func setSwitch(_ column: String, _ on: Bool) async throws {
        let uid = try db.userID
        try await db.rest("town_profiles", method: "PATCH", [("user_id", "eq.\(uid)")], body: [column: on],
                          prefer: "return=minimal")
    }
}
