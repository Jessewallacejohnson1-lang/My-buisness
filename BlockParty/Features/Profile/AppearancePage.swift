//
//  AppearancePage.swift
//  Block Party — Settings' Appearance page (BP app settings-appearance 01 and 02, mock `references/edit-profile-links/`):
//  System, Light or Dark, kept on this phone, and your color, onboarding's nine (backlog 133; Edit profile's until then).
//  A tap saves by itself, as Settings' switches do.
//

import SwiftUI

/// Settings' Appearance page, on the shell's stack by value, as Privacy is.
struct AppearanceRoute: Hashable {}

struct AppearancePage: View {
    let model: ProfileModel
    @ObservedObject private var appearance = AppearanceStore.shared
    @Environment(OwnerModel.self) private var owner
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 0) {
                SettingsCard { modes }
                // Yours, not your Place's: it leaves while you're switched to it.
                if owner.pageAs == nil {
                    SettingsTitle("Your color")
                        .padding(.top, SettingsMetric.cardGap)
                    SettingsCard { colors }
                        .turnBackShake(failures: model.colorFailures, shakes: !reduceMotion)
                    Text("Neighbors see it on your Profile.")
                        .font(.sans(13))
                        .foregroundStyle(Hue.inkSecondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.leading, SettingsMetric.lead)
                        .padding(.top, SettingsMetric.titleBottom)
                }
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

    /// Three small pages, the picked one ringed in ink, as Matter's: the whole app turns on the tap.
    private var modes: some View {
        HStack(alignment: .top, spacing: 0) {
            ForEach(AppearanceChoice.allCases) { option in
                let on = appearance.choice == option
                Button {
                    Haptics.selection()
                    appearance.choice = option
                } label: {
                    VStack(spacing: ModeMetric.wordGap) {
                        ModePicture(option: option)
                            .overlay {
                                RoundedRectangle(cornerRadius: Radius.modePicture + ModeMetric.ring + ModeMetric.ringGap,
                                                 style: .continuous)
                                    .strokeBorder(Hue.ink.opacity(on ? 1 : 0), lineWidth: ModeMetric.ring)
                                    .padding(-(ModeMetric.ring + ModeMetric.ringGap))
                            }
                            .animation(.easeOut(duration: 0.2), value: on)
                        Text(option.label)
                            .font(.sansSemibold(15))
                            .foregroundStyle(Hue.ink)
                    }
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.press(.squish))
                .accessibilityLabel(option.label)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(.horizontal, ModeMetric.side)
        .padding(.top, ModeMetric.top)
        .padding(.bottom, ModeMetric.bottom)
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

/// A small page as it looks in light, in dark, or half of each for System. Its colours are its own, whatever the app wears.
private struct ModePicture: View {
    let option: AppearanceChoice

    private var light: Color { Hue.paper.onLightCanvas }
    private var dark: Color { Hue.paper.onDarkCanvas }

    private var ground: AnyShapeStyle {
        switch option {
        case .light: AnyShapeStyle(light)
        case .dark: AnyShapeStyle(dark)
        case .system: AnyShapeStyle(LinearGradient(stops: [.init(color: light, location: 0.5), .init(color: dark, location: 0.5)],
                                                   startPoint: ModeMetric.slantFrom, endPoint: ModeMetric.slantTo))
        }
    }

    private var bar: Color {
        switch option {
        case .light: Hue.ink.onLightCanvas.opacity(ModeMetric.barInk)
        case .dark: Hue.ink.onDarkCanvas.opacity(ModeMetric.barInk)
        case .system: Hue.control.opacity(ModeMetric.systemBarInk)
        }
    }

    var body: some View {
        VStack(spacing: ModeMetric.barGap) {
            RoundedRectangle(cornerRadius: Radius.modeBlock, style: .continuous).frame(height: ModeMetric.block)
            Capsule().frame(height: ModeMetric.bar)
            Capsule().frame(height: ModeMetric.bar)
            Spacer(minLength: 0)
        }
        .foregroundStyle(bar)
        .padding(.horizontal, ModeMetric.barSide)
        .padding(.top, ModeMetric.barTop)
        .frame(width: ModeMetric.width, height: ModeMetric.height)
        .background(ground, in: RoundedRectangle(cornerRadius: Radius.modePicture, style: .continuous))
        .overlay { RoundedRectangle(cornerRadius: Radius.modePicture, style: .continuous).strokeBorder(.black.opacity(ModeMetric.edgeInk), lineWidth: 1) }
    }
}

/// The mock's three pictures, 88 by 124 pt.
private enum ModeMetric {
    static let width: CGFloat = 88
    static let height: CGFloat = 124
    static let block: CGFloat = 38
    static let bar: CGFloat = 8
    static let barGap: CGFloat = 8
    static let barSide: CGFloat = 12
    static let barTop: CGFloat = 16
    static let barInk: Double = 0.33
    /// The mock's edge, black at 13%: on a light card it outlines the Light picture, on a dark card it vanishes.
    static let edgeInk: Double = 0.13
    static let systemBarInk: Double = 0.62   // the mock's #888 at 60%: #B8B8B8 on the white half
    static let ring: CGFloat = 2.5
    static let ringGap: CGFloat = 2
    static let wordGap: CGFloat = 10
    static let side: CGFloat = 14
    static let top: CGFloat = 22
    static let bottom: CGFloat = 16
    /// System's slant between light and dark, the mock's 115 degrees across the picture.
    static let slantFrom = UnitPoint(x: -0.18, y: 0.275)
    static let slantTo = UnitPoint(x: 1.18, y: 0.725)
}

/// The mock's color row: nine 28 pt circles across the card, each ring 2 pt clear of its circle.
private enum ColorRowMetric {
    static let circle: CGFloat = 28
    static let ring: CGFloat = 2
    static let ringGap: CGFloat = 2
    static let side: CGFloat = 4
    static let height: CGFloat = 62
}
