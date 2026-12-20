//
//  PrivacyPage.swift
//  Block Party — Privacy, pushed from Settings' Privacy row (BP app backlog 92, Jesse 2026-12-20: the three switches,
//  Following, Blocked and Muted move here so Settings stays short, as Luma's). Only a real account sees the row.
//

import SwiftUI

struct PrivacyPage: View {
    /// Your switches, read and written as Settings did (`ProfileModel`).
    let model: ProfileModel
    /// Muted's hosts: a page pushed on the shell's stack reads the stack's environment, so it is handed on.
    @Environment(TownFeed.self) private var townFeed
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 0) {
                SettingsTitle("Who sees you")
                SettingsCard {
                    // Whether friends see your Going on the Events themselves (town-feed 28), on by default.
                    SettingsSwitchRow(icon: SettingsIcon(symbol: "person.2.fill", tint: Hue.settingsBlue),
                                      title: "Show my plans to friends", isOn: model.plansToFriends,
                                      failures: model.plansFailures) { on in Task { await model.setPlansToFriends(on) } }
                    SettingsDivider()
                    // Whether neighbours who aren't friends see you among who's going (inside-cards 36).
                    SettingsSwitchRow(icon: SettingsIcon(symbol: "person.3.fill", tint: Hue.settingsTeal),
                                      title: "Show me to neighbors going", isOn: model.plansToNeighbors,
                                      failures: model.neighborsFailures) { on in Task { await model.setPlansToNeighbors(on) } }
                    SettingsDivider()
                    // Whether you show on others' People you may know (daily-tab 22).
                    SettingsSwitchRow(icon: SettingsIcon(symbol: "person.line.dotted.person.fill", tint: Hue.settingsIndigo),
                                      title: "Suggest me to people I may know", isOn: model.suggestMe,
                                      failures: model.suggestFailures) { on in Task { await model.setSuggestMe(on) } }
                }
                .padding(.bottom, SettingsMetric.cardGap)
                SettingsTitle("People")
                SettingsCard {
                    // On the shell's stack, so its page pushes over this one (codebase-health-3 06).
                    NavigationLink(value: FollowingRoute()) {
                        SettingsLabel(icon: SettingsIcon(symbol: "person.fill.checkmark", tint: Hue.settingsBlue),
                                      title: "Following") { SettingsAccessory.chevron.view }
                    }
                    .buttonStyle(.press(.row))
                    SettingsDivider()
                    SettingsLink(icon: SettingsIcon(symbol: "hand.raised.fill", tint: Hue.settingsGrey), title: "Blocked") {
                        BlockedPage()
                    }
                    SettingsDivider()
                    SettingsLink(icon: SettingsIcon(symbol: "speaker.slash.fill", tint: Hue.settingsGrey), title: "Muted") {
                        MutedPage().environment(townFeed)
                    }
                }
                // Pushed over the tab bar, so it only needs breathing room.
                Color.clear.frame(height: 40)
            }
            .padding(.horizontal, SettingsMetric.side)
            .padding(.top, 12)
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            PageBar(title: "Privacy", ground: Hue.settingsGround) { dismiss() }
        }
        .background(Hue.settingsGround.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
    }
}
