//
//  NotificationSettingsPage.swift
//  Block Party — Settings > Notifications (BP app docs/plans/notifications, ticket 03): one page, one switch for each
//  kind of alert, all on (01's Q7: no Pause all or Sleep mode, the iPhone's Focus does both). While the iPhone's own
//  answer for BlockParty is no, a row on top says so and opens the iPhone's Settings; before it was ever asked, the
//  same row brings Apple's ask. Settings' other switches, row for row (`ProfileView.switchRow`), with no icons, as
//  01's page draws them.
//
//  Mock Jesse said yes to on 2026-12-07: https://claude.ai/artifact/VKacG9nefMu5GNZ8i94rPe
//

import SwiftUI
import UserNotifications

struct NotificationSettingsPage: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var switches = PushSwitches()

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                if switches.system == .denied || switches.system == .notDetermined {
                    AlertsOffRow(asked: switches.system == .denied) { await switches.readSystem() }
                        .padding(.top, 6)
                }
                if switches.failed { SectionFailedLine(side: 6) { await switches.load() }.padding(.top, 12) }
                ForEach(PushKind.groups, id: \.title) { group in
                    Text(group.title)
                        .font(.sans(13))
                        .foregroundStyle(Hue.inkSecondary)
                        .padding(.leading, 16)
                        .padding(.top, 18)
                        .padding(.bottom, 6)
                        .accessibilityAddTraits(.isHeader)
                    GlassGroup {
                        ForEach(Array(group.kinds.enumerated()), id: \.element) { index, kind in
                            if index > 0 { Rectangle().fill(Hue.hairline).frame(height: 1) }
                            row(kind)
                        }
                    }
                }
                // Pushed over the tab bar, so it only needs breathing room.
                Color.clear.frame(height: 40)
            }
            .padding(.horizontal, 18)
            .padding(.top, 6)
        }
        // A read that failed is tried again by pulling down.
        .refreshable { await switches.load() }
        .safeAreaInset(edge: .top, spacing: 0) { PageBar(title: "Notifications") { dismiss() } }
        .background(Hue.paper.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .task { await switches.load() }
        // Back from the iPhone's Settings: the top row goes once they're on.
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await switches.readSystem() } }
        }
    }

    /// The kind's switch: on until the server says off, greyed until it has said.
    private func row(_ kind: PushKind) -> some View {
        HStack(spacing: 10) {
            Text(kind.title)
                .font(.sansMedium(16))
                .foregroundStyle(Hue.ink)
                .accessibilityHidden(true)
            Spacer(minLength: 8)
            Toggle(kind.title, isOn: Binding(
                get: { switches.isOn(kind) ?? (kind != .friendGoing) },  // shows how each starts while it loads
                set: { on in Task { await switches.set(kind, on: on) } }))
                .labelsHidden()
                .disabled(switches.isOn(kind) == nil)
                .turnBackShake(failures: switches.failures[kind] ?? 0, shakes: !reduceMotion)
        }
        .padding(.leading, 2)
        .frame(minHeight: 52)                   // the rows' height, Settings' before backlog 92
    }
}

/// Instagram's row to the iPhone's Settings while alerts are off (01's page); never asked yet, Apple's own ask. On top of
/// Settings > Notifications, and of the bell's page after a Don't Allow (notifications 06).
struct AlertsOffRow: View {
    /// Apple has asked and was told no: the row opens the iPhone's Settings.
    let asked: Bool
    /// After Apple's own ask, to read its answer again.
    var answered: () async -> Void = {}

    /// The bell's page shows it only after a Don't Allow: never asked yet, onboarding asks (notifications 06).
    static func onBell(_ system: UNAuthorizationStatus?) -> Bool { system == .denied }

    var body: some View {
        Button {
            Haptics.selection()
            Task {
                if asked {
                    if let url = URL(string: UIApplication.openSettingsURLString) { await UIApplication.shared.open(url) }
                } else {
                    await Push.ask()
                    await answered()
                }
            }
        } label: {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "bell")
                    .font(.sansSemibold(17))
                    .foregroundStyle(Hue.ink)
                    .padding(.top, 1)
                VStack(alignment: .leading, spacing: 1) {
                    Text("Notifications are off for BlockParty.")
                        .foregroundStyle(Hue.ink)
                    Text(asked ? "Turn on in iPhone Settings" : "Turn on")
                        .font(.sansSemibold(14))
                        .foregroundStyle(Hue.link)
                }
                .font(.sans(14))
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassPanel()
            .contentShape(Rectangle())
        }
        .buttonStyle(.press(.squish))
    }
}
