//
//  PushAsk.swift
//  Block Party — the ask before Apple's (BP app docs/plans/notifications, tickets 01 and 03): a sheet at the first
//  moment an alert would help (Jesse's Q11): the first Attend, the first message sent, the first Add friend. Onboarding
//  asks too, as its last step (notifications 05), so this sheet is for accounts that skipped it (Log in on a new
//  phone, the review team's demo account). It shows the alert you'd get, then "Continue" brings Apple's own ask, which
//  Apple shows only once. Each moment asks at most once, and only while Apple's answer is still to come.
//
//  Mock Jesse said yes to on 2026-12-05 (01's "1. The ask"): https://claude.ai/artifact/3bzHgcmmxnBmq9fwMEP6FS; plain
//  alerts with the app icon at Launch (03's Q1, 2026-12-07).
//

import SwiftUI

@MainActor @Observable
final class PushAsk {
    static let shared = PushAsk()

    /// One of the three moments, with the alert its sheet shows.
    nonisolated enum Moment: Identifiable, Equatable {
        /// Attend on an Event: its name, and its day as the real alert words it ("Thu, Dec 10"), when it has one.
        case going(event: String, day: String? = nil)
        /// A message sent: who it went to, when it's one person.
        case message(to: String?)
        /// Add friend: their name (the line says the first).
        case friend(name: String)

        var id: String { key }

        /// Each moment's own once (Apple's ask itself comes only once whatever the moment).
        var key: String {
            switch self {
            case .going: "going"
            case .message: "message"
            case .friend: "friend"
            }
        }

        /// The sample alert: its top line and its words (01's page; Apple puts the app's name on top of an alert
        /// with no title).
        var alert: (title: String, body: String) {
            switch self {
            case .going(let event, let day): ("BlockParty.", "\(event) moved to \(day.map { "\($0) · " } ?? "")7 PM.")
            case .message(let name?): (name, "New message")
            case .message(nil): ("BlockParty.", "New message")
            case .friend(let name): ("BlockParty.", "\(name) accepted your friend request.")
            }
        }

        /// What turning on gets you.
        var line: String {
            switch self {
            case .going: "Find out right away if it moves or is canceled."
            case .message(let name?): "Find out right away when \(Self.first(name)) writes back."
            case .message(nil): "Find out right away when someone writes back."
            case .friend(let name): "Find out right away when \(Self.first(name)) accepts."
            }
        }

        nonisolated static func first(_ name: String) -> String {
            name.split(separator: " ").first.map(String.init) ?? name
        }
    }

    /// The sheet up now.
    var showing: Moment?

    #if DEBUG
    /// `-push-ask going|message|friend`: that moment's sheet, 2 s after launch, for a screenshot.
    func debugLaunch() async {
        let moment: Moment? = switch LaunchFlags.value(.pushAsk) {
        case "going": .going(event: "Music in Millstream Park", day: "Sun, Dec 20")
        case "message": .message(to: "Marlene Schmitz")
        case "friend": .friend(name: "Marlene Schmitz")
        default: nil
        }
        guard let moment else { return }
        try? await Task.sleep(for: .seconds(2))
        showing = moment
    }
    #endif

    nonisolated static func askedKey(_ moment: Moment) -> String { "bp.push.asked.\(moment.key)" }

    /// Whether `moment` may ask: its first time, and Apple's answer still to come.
    nonisolated static func mayAsk(_ moment: Moment, notAsked: Bool, phone: UserDefaults) -> Bool {
        notAsked && !phone.bool(forKey: askedKey(moment))
    }

    /// One of the three moments came: its sheet, if it may ask.
    func reached(_ moment: Moment, phone: UserDefaults = .standard) {
        // Only an account gets alerts.
        guard AuthStore.shared.hasAccount, showing == nil, !phone.bool(forKey: Self.askedKey(moment)) else { return }
        #if DEBUG
        // Screenshot and test runs never meet it unless asked for.
        if LaunchFlags.has(.uiTests) { return }
        #endif
        Task {
            guard Self.mayAsk(moment, notAsked: await Push.notAsked(), phone: phone) else { return }
            // A beat after the tap, so the Attend's check or the bubble is seen first.
            try? await Task.sleep(for: .milliseconds(700))
            if showing == nil, !Self.covered { showing = moment }
        }
    }

    /// Something over the shell (the map's cover, a sheet): the shell's sheet can't rise over it (as `InAppBrowser`
    /// says), so this moment stays unasked and the next one asks.
    private static var covered: Bool {
        let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
            .first { $0.activationState == .foregroundActive }
        return scene?.keyWindow?.rootViewController?.presentedViewController != nil
    }

    /// The sheet is on screen: this moment has asked.
    func shown(_ moment: Moment, phone: UserDefaults = .standard) {
        phone.set(true, forKey: Self.askedKey(moment))
    }
}

/// 01's sheet: the alert you'd get, "Turn on notifications", its line and one Continue. Apple's design guide for a
/// screen before its question: one button, "Continue" or "Next", and no way out but the question, so no Not now and
/// no swipe down (Jesse's yes, notifications 05, an exception to Taste's sheets that drag to dismiss).
struct PushAskSheet: View {
    let moment: PushAsk.Moment
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            alert
                .padding(.top, 21)                      // the sheet's top to the alert, as it sat under the grabber
            Text("Turn on notifications")
                .font(.sansBold(22))
                .foregroundStyle(Hue.ink)
                .padding(.top, 16)
            Text(moment.line)
                .font(.sans(15))
                .foregroundStyle(Hue.inkSecondary)
                .multilineTextAlignment(.center)
                .padding(.top, 6)
            Button {
                Haptics.light()
                dismiss()
                Task { await Push.ask() }
            } label: {
                Text("Continue")
                    .font(.displaySemi(17))
                    .foregroundStyle(Hue.paper)
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .background(Hue.ink, in: Capsule())
            }
            .buttonStyle(.press(.squish))
            .padding(.top, 18)
        }
        .padding(.horizontal, 22)
        .padding(.bottom, 10)
        .presentationDetents([.height(Self.height)])
        .interactiveDismissDisabled()
        // White, as 01's mock draws it (the system sheet's glass took the page's colour behind it).
        .presentationBackground(Hue.surface)
        .onAppear {
            #if DEBUG
            // A `-push-ask` still leaves the real ask unspent on that phone.
            if LaunchFlags.has(.pushAsk) { return }
            #endif
            PushAsk.shared.shown(moment)
        }
    }

    /// 01's sheet: the alert 62, the title 22 + 16, its line 2 lines of 15 + 6, Continue 50 + 18 (Not now's 44 + 4
    /// left with it, notifications 05).
    static let height: CGFloat = 282

    /// The alert as Apple draws it on the lock screen: the app icon, its top line with "now", its words.
    private var alert: some View {
        HStack(spacing: 10) {
            // The app icon itself, the yellow house, as the real alert shows it (BP app wordmark-joins 02).
            BlockPartyMark(side: 38)
            VStack(alignment: .leading, spacing: 1) {
                HStack(alignment: .firstTextBaseline) {
                    Text(moment.alert.title).font(.sansSemibold(15)).lineLimit(1)
                    Spacer(minLength: 8)
                    Text("now").font(.sans(13)).foregroundStyle(Hue.inkSecondary)
                }
                Text(moment.alert.body).font(.sans(15)).lineLimit(2)
            }
            .foregroundStyle(Hue.ink)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 11)
        .background(Hue.fill, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Sample alert: \(moment.alert.title), \(moment.alert.body)")
    }
}
