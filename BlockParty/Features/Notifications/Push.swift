//
//  Push.swift
//  Block Party — push alerts reach the phone (BP app docs/plans/notifications, ticket 02). Once the person says yes
//  to Apple's ask, Apple gives this phone a token. It goes to the server as the signed-in account's at each launch
//  and each sign-in (`register_push_token`), with whether this is a development build (Apple's sandbox) or a
//  TestFlight or App Store one; Log out takes it back (`forget_push_token`), and Delete account takes it with the
//  account. The server's `send-push` Edge Function sends. A tap on an alert opens the page its link names (an Event,
//  a person, a Group), its chat, the bell for a comment or an Event or post turned down in Review, or Town for a live
//  post (ticket 03, BP app break-it 51, 55).
//
//  While the app is open, a new message drops Apple's banner, as Instagram's does (taste.md, Alerts), except inside
//  that chat; anything else goes to the iPhone's list and the dots read again (ticket 03's Q3, Jesse's yes: the drop
//  in the hello pill's shape and the bubble come in 1.0.1). The app icon's number is the server's
//  (`my_badge`: unread chats and unseen friend requests), set again after each read that can change it.
//

import UIKit
import UserNotifications

enum Push {
    /// The phone's token, kept so Log out can name it.
    nonisolated static let tokenKey = "bp.push.token"

    /// The tap waiting for the shell to open it (`RootView`).
    static let taps = PushTaps()

    /// Apple's ask (Apple shows it only the first time); a yes asks Apple for the token.
    static func ask() async {
        let yes = (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        if yes { UIApplication.shared.registerForRemoteNotifications() }
    }

    /// Apple's ask hasn't been shown yet.
    static func notAsked() async -> Bool {
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus == .notDetermined
    }

    /// At each launch and each sign-in: with alerts allowed, Apple hands the token over again (`PushDelegate`).
    static func refresh() async {
        switch await UNUserNotificationCenter.current().notificationSettings().authorizationStatus {
        case .authorized, .provisional, .ephemeral: UIApplication.shared.registerForRemoteNotifications()
        default: break
        }
    }

    /// Apple's token for this phone: kept, and sent as the signed-in account's. Signed out, it waits for the next
    /// sign-in's `refresh`.
    static func arrived(_ token: Data, supabase: Supabase? = nil, phone: UserDefaults = .standard,
                        sandbox: Bool = Push.sandbox(provision: Push.provision)) async {
        let supabase = supabase ?? .app
        let hex = hex(token)
        phone.set(hex, forKey: tokenKey)
        guard supabase.auth.userId != nil else { return }
        do {
            try await supabase.rpc("register_push_token", ["p_token": hex, "p_sandbox": sandbox])
        } catch {
            Log.network("Push: token not kept: \(error)")
        }
    }

    /// Log out: this phone stops getting the account's alerts. ponytail: offline, the row stays until the next
    /// sign-in on this phone takes it over (`register_push_token`); a retry queue if that ever matters.
    static func forget(supabase: Supabase, phone: UserDefaults = .standard) async {
        guard let hex = phone.string(forKey: tokenKey), supabase.auth.userId != nil else { return }
        do {
            try await supabase.rpc("forget_push_token", ["p_token": hex])
        } catch {
            Log.network("Push: token not forgotten: \(error)")
        }
    }

    nonisolated static func hex(_ token: Data) -> String { token.map { String(format: "%02x", $0) }.joined() }

    /// The build's own provisioning profile: a development or ad hoc build carries one; Apple strips it from a
    /// TestFlight or App Store build.
    nonisolated static var provision: Data? {
        Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision").flatMap { try? Data(contentsOf: $0) }
    }

    /// Whether Apple gave this build's tokens on its sandbox: only when its profile says `development`.
    nonisolated static func sandbox(provision: Data?) -> Bool {
        guard let provision, let text = String(data: provision, encoding: .isoLatin1) else { return false }
        return text.range(of: #"<key>aps-environment</key>\s*<string>development</string>"#,
                          options: .regularExpression) != nil
    }

    /// What a tap on an alert opens.
    nonisolated enum Tap: Equatable {
        /// An Event's, a person's or a Group's link, as the app opens it from anywhere.
        case link(URL)
        case chat(String)
        /// A comment: the bell, where it is on top and opens its post with the comments up (ticket 03). Your Event
        /// or post turned down in Review: the bell, whose row says it and opens New event or New post filled in (BP
        /// app break-it 51, 55).
        case bell
        /// Your post live after Review: the Town feed, where it shows. Your Event's, live, opens its link (BP app
        /// break-it 03).
        case town
        /// A Claim (business-accounts 04): your Profile, where Jesse's Review and an owner's Place are.
        case you

        /// From the alert's payload (`send-push`): its `chat`, else what its `kind` opens, else its `link`.
        init?(_ payload: [AnyHashable: Any]) {
            let kind = (payload["kind"] as? String).flatMap(PushKind.init(rawValue:))
            if let chat = payload["chat"] as? String, UUID(uuidString: chat) != nil {
                self = .chat(chat.lowercased())
            } else if kind == .comment {
                self = .bell
            } else if kind == .postReview, let link = (payload["link"] as? String).flatMap(URL.init(string:)) {
                self = .link(link)
            } else if kind == .postReview {
                // A post's review carries its `post`, and turned down the thread `post-rejected` too (one sent before
                // break-it 55 has none, and opens Town as it did); an Event's turned down carries neither a post nor a
                // link (`private.alert_post_review`).
                let thread = (payload["aps"] as? [AnyHashable: Any])?["thread-id"] as? String
                self = payload["post"] == nil || thread == "post-rejected" ? .bell : .town
            } else if payload["kind"] as? String == "claim" {
                self = .you
            } else if let link = (payload["link"] as? String).flatMap(URL.init(string:)) {
                self = .link(link)
            } else {
                return nil
            }
        }
    }

    /// An alert came while the app was open: the screens whose dots it may change read again (`AppSession`).
    static let arrived = Notification.Name("bp.push.arrived")

    /// The chat on screen, if any (`ChatBook.open`).
    static var openChatID: () -> String? = { nil }

    /// While the app is open, only a message drops a banner, and not inside its own chat.
    nonisolated static func banner(kind: String?, chat: String?, openChat: String?) -> Bool {
        guard let kind = kind.flatMap(PushKind.init(rawValue:)), kind.isMessage else { return false }
        return chat == nil || chat?.lowercased() != openChat?.lowercased()
    }

    /// The app icon's number, the server's count. ponytail: read again after each read that can lower it and on
    /// coming back; a realtime count if a stale number ever shows.
    static func badge(supabase: Supabase? = nil) async {
        let supabase = supabase ?? .app
        guard supabase.mode == .live, supabase.auth.userId != nil else { return }
        do {
            let count = try Supabase.decode(try await supabase.rpc("my_badge"), as: Int.self)
            try await UNUserNotificationCenter.current().setBadgeCount(max(0, count))
        } catch {
            Log.network("Push: badge not read: \(error)")
        }
    }

    /// Log out or Delete account: the app icon's number goes.
    static func clearBadge() async { try? await UNUserNotificationCenter.current().setBadgeCount(0) }
}

/// The last tap on an alert, until the shell takes it.
@Observable
final class PushTaps {
    var waiting: Push.Tap?

    func take() -> Push.Tap? {
        defer { waiting = nil }
        return waiting
    }
}

/// Apple's calls about push: the token, and a tap on an alert, even one that launched the app.
final class PushDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        return true
    }

    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        Task { await Push.arrived(deviceToken) }
    }

    func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
        Log.network("Push: Apple gave no token: \(error)")
    }

    /// While the app is open (ticket 03): a message's banner unless its chat is on screen; every alert goes to the
    /// iPhone's list, the icon's number takes the server's, and the dots read again.
    /// Both answers go back to Apple on the main thread: the `nonisolated async` versions handed Apple's completion
    /// back from a background thread, and UIKit stopped the app on it (a tap on an alert crashed TestFlight 1.0,
    /// 2026-12-07, BP app backlog 58).
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                            withCompletionHandler done: @escaping @Sendable (UNNotificationPresentationOptions) -> Void) {
        let info = notification.request.content.userInfo
        let kind = info["kind"] as? String, chat = info["chat"] as? String
        DispatchQueue.main.async {
            NotificationCenter.default.post(name: Push.arrived, object: nil)
            let banner = Push.banner(kind: kind, chat: chat, openChat: Push.openChatID())
            done(banner ? [.banner, .sound, .list, .badge] : [.list, .badge])
        }
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                            withCompletionHandler done: @escaping @Sendable () -> Void) {
        let tap = Push.Tap(response.notification.request.content.userInfo)
        DispatchQueue.main.async {
            Push.taps.waiting = tap
            done()
        }
    }
}
