//
//  AppearancePage.swift
//  Block Party — Settings' Appearance page (BP app settings-appearance 01, mock `references/edit-profile-links/`): your
//  color, onboarding's nine (backlog 133; Edit profile's until then). A tap saves by itself, as Settings' switches do.
//

import SwiftUI

/// Settings' Appearance page, on the shell's stack by value, as Privacy is.
struct AppearanceRoute: Hashable {}

struct AppearancePage: View {
    let model: ProfileModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 0) {
                SettingsTitle("Your color")
                SettingsCard { colors }
                    .turnBackShake(failures: model.colorFailures, shakes: !reduceMotion)
                Text("Neighbors see it on your Profile.")
                    .font(.sans(13))
                    .foregroundStyle(Hue.inkSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.leading, SettingsMetric.lead)
                    .padding(.top, SettingsMetric.titleBottom)
            }
            .padding(.horizontal, SettingsMetric.side)
            .padding(.top, 12)
            .padding(.bottom, 40)
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            PageBar(title: "Appearance", ground: Hue.settingsGround) { dismiss() }
        }
        .background(Hue.settingsGround.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
    }

    /// One row, the picked one ringed in ink; a second tap takes it off.
    private var colors: some View {
        HStack(spacing: 0) {
            ForEach(OnboardingColor.allCases, id: \.self) { option in
                let on = model.color == option
                Button {
                    Haptics.selection()
                    Task { await model.setColor(on ? nil : option) }
                } label: {
                    Circle()
                        .fill(option.hue)
                        .frame(width: ColorRowMetric.circle, height: ColorRowMetric.circle)
                        .overlay {
                            Circle()
                                .strokeBorder(Hue.ink.opacity(on ? 1 : 0), lineWidth: ColorRowMetric.ring)
                                .padding(-(ColorRowMetric.ring + ColorRowMetric.ringGap))
                        }
                        .animation(.easeOut(duration: 0.2), value: on)
                        .frame(maxWidth: .infinity, minHeight: ColorRowMetric.height)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.press(.squish))
                .accessibilityLabel(option.label)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(.horizontal, ColorRowMetric.side)
    }
}

/// The mock's color row: nine 28 pt circles across the card, each ring 2 pt clear of its circle.
private enum ColorRowMetric {
    static let circle: CGFloat = 28
    static let ring: CGFloat = 2
    static let ringGap: CGFloat = 2
    static let side: CGFloat = 4
    static let height: CGFloat = 62
}
