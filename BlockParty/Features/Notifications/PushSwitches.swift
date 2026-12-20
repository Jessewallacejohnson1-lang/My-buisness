//
//  PushSwitches.swift
//  Block Party — Settings > Notifications' switches (BP app docs/plans/notifications, tickets 03 and 04): one per
//  kind of alert, all on until turned off but Friends going, which starts off (the server answers it as off until
//  turned on). The server keeps the kinds turned off
//  (`town_profiles.push_off`, read by `get_push_off`, written by `set_push_off`), and `send-push` skips anyone who
//  turned a kind off, so a switch holds on every phone the account is signed in on.
//
//  Mock Jesse said yes to on 2026-12-07: https://claude.ai/artifact/VKacG9nefMu5GNZ8i94rPe (01's rows, the Launch
//  build's 8).
//

import SwiftUI
import UserNotifications

/// A kind of alert, as the server names it in each alert (`kind`) and in `push_off`.
nonisolated enum PushKind: String, CaseIterable, Sendable {
    case message
    case goingChat = "going_chat"
    case groupChat = "group_chat"
    case friendRequest = "friend_request"
    case friendAccepted = "friend_accepted"
    case eventChanged = "event_changed"
    case eventToday = "event_today"
    case gameFinal = "game_final"
    case friendGoing = "friend_going"
    case comment
    case postReview = "post_review"
    case groupInvite = "group_invite"
    case groupEvent = "group_event"
    case groupYes = "group_yes"

    /// The switch's words (01's page).
    var title: String {
        switch self {
        case .message: "Messages"
        case .goingChat: "Going chats"
        case .groupChat: "Group chats"
        case .friendRequest: "Friend requests"
        case .friendAccepted: "Accepted friend requests"
        case .eventChanged: "Canceled or moved"
        case .comment: "Comments"
        // Posts and Events Jesse checked (BP app break-it 03).
        case .postReview: "Review"
        case .eventToday: "The morning of"
        case .gameFinal: "Final scores"
        case .friendGoing: "Friends going to Events you liked"
        case .groupInvite: "Group invites"
        case .groupEvent: "New events"
        case .groupYes: "Accepted join requests"
        }
    }

    /// The page's groups, in its order.
    static let groups: [(title: String, kinds: [PushKind])] = [
        ("Messages", [.message, .goingChat, .groupChat]),
        ("Friends", [.friendRequest, .friendAccepted]),
        ("Events", [.eventChanged, .eventToday, .gameFinal, .friendGoing]),
        ("Posts", [.comment, .postReview]),
        ("Groups", [.groupInvite, .groupEvent, .groupYes]),
    ]

    /// A chat's message, of any of the three chats.
    var isMessage: Bool { self == .message || self == .goingChat || self == .groupChat }
}

@MainActor @Observable
final class PushSwitches {
    /// The kinds turned off; nil until the server answers.
    private(set) var off: Set<PushKind>?
    /// The read failed: the switches stay greyed until a pull reads again.
    private(set) var failed = false
    /// Writes that failed and flipped a switch back, each of which shakes it.
    private(set) var failures: [PushKind: Int] = [:]
    /// The iPhone's own answer for BlockParty's alerts: the top row shows while they're off.
    private(set) var system: UNAuthorizationStatus?

    private let supabase: Supabase
    /// What the server holds after the last write that went through.
    private var saved: Set<PushKind> = []
    private var writing = false

    init(supabase: Supabase? = nil) { self.supabase = supabase ?? .app }

    func isOn(_ kind: PushKind) -> Bool? { off.map { !$0.contains(kind) } }

    /// The iPhone's answer and the server's switches.
    func load() async {
        system = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
        guard supabase.mode == .live else { off = [.friendGoing]; saved = [.friendGoing]; return }
        do {
            let kinds = Self.kinds(try Supabase.decode(try await supabase.rpc("get_push_off"), as: [String].self))
            if !writing { off = kinds; saved = kinds }
            failed = false
        } catch {
            Log.network("Push: switches not read: \(error)")
            if off == nil { failed = true }
        }
    }

    /// Back from the iPhone's Settings: its answer again.
    func readSystem() async {
        system = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
    }

    /// The switch answers at once. One write at a time: taps made while one is out are sent as the latest value when
    /// it returns, so the server ends where the switches do. A refused write flips its switch back, then shakes it,
    /// as Settings' other switches do (`ProfileModel.flip`).
    func set(_ kind: PushKind, on: Bool) async {
        guard var shown = off, shown.contains(kind) == on else { return }
        if on { shown.remove(kind) } else { shown.insert(kind) }
        off = shown
        guard !writing else { return }
        writing = true
        defer { writing = false }
        while let want = off, want != saved {
            let changed = want.symmetricDifference(saved).first!
            do {
                try await write(changed, off: want.contains(changed))
                if want.contains(changed) { saved.insert(changed) } else { saved.remove(changed) }
            } catch {
                guard off?.contains(changed) == want.contains(changed) else { continue }
                withAnimation(.easeInOut(duration: RealLifeActions.flip)) {
                    if saved.contains(changed) { off?.insert(changed) } else { off?.remove(changed) }
                }
                try? await Task.sleep(for: .seconds(RealLifeActions.flip))
                failures[changed, default: 0] += 1
                Haptics.error()
                // The shake and the buzz are silent to VoiceOver; this says it.
                AccessibilityNotification.Announcement("Couldn't change that. Try again.").post()
                return
            }
        }
    }

    private func write(_ kind: PushKind, off: Bool) async throws {
        guard supabase.mode == .live else { return try supabase.stillOffline() }
        try await supabase.rpc("set_push_off", ["p_kind": kind.rawValue, "p_off": off])
    }

    /// The server's list, kinds this build doesn't know left out.
    nonisolated static func kinds(_ names: [String]) -> Set<PushKind> { Set(names.compactMap(PushKind.init(rawValue:))) }
}
