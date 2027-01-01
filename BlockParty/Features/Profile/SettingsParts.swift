//
//  SettingsParts.swift
//  Block Party — the pieces Settings and its Privacy page are made of, laid out as Luma's Settings (BP app backlog
//  92, `references/settings-luma/`, Jesse 2026-12-20: "yes to all three picks"): white cards on a light grey page,
//  grey group titles, 48 pt rows led by a white symbol in a square of Apple's colours, your picture and name on top,
//  and the logo, version and legal links at the foot. Sizes are the Reference's, measured in its SPEC.md.
//

import SwiftUI

enum SettingsMetric {
    /// The cards' sides on the screen, Luma's 20.
    static let side: CGFloat = 20
    /// A row, and the profile row at the top.
    static let row: CGFloat = 48
    static let meRow: CGFloat = 72
    /// Above and below a title that takes two lines, so it never touches the dividers.
    static let wrapPad: CGFloat = 8
    /// Inside a card: the icon's, the picture's and Edit profile's lead, and the chevron's trail.
    static let lead: CGFloat = 16
    static let trail: CGFloat = 20
    static let icon: CGFloat = 28
    static let glyph: CGFloat = 15
    static let face: CGFloat = 44
    /// From the icon (or picture) to the words.
    static let iconGap: CGFloat = 14
    /// Where a divider starts: under the words, past the icon.
    static let dividerLead: CGFloat = lead + icon + iconGap
    static let cardGap: CGFloat = 24
    /// A group title: 28 pt under the card above (the card gap and this), its card under it.
    static let titleTop: CGFloat = 4
    static let titleBottom: CGFloat = 10
    /// The foot: the logo's height and its room above.
    static let footTop: CGFloat = 44
    static let wordmark: CGFloat = 22
}

/// One white card of rows.
struct SettingsCard<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(spacing: 0) { content() }
            .background(Hue.surface, in: RoundedRectangle(cornerRadius: Radius.settingsCard, style: .continuous))
            .clipShape(RoundedRectangle(cornerRadius: Radius.settingsCard, style: .continuous))
    }
}

/// A group's grey title over its card ("Preferences").
struct SettingsTitle: View {
    let title: String
    init(_ title: String) { self.title = title }

    var body: some View {
        Text(title)
            .font(.sansBold(17))
            .foregroundStyle(Hue.settingsTitle)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.leading, SettingsMetric.lead)
            .padding(.top, SettingsMetric.titleTop)
            .padding(.bottom, SettingsMetric.titleBottom)
            .accessibilityAddTraits(.isHeader)
    }
}

/// The hairline between two rows, from under the words to the card's edge.
struct SettingsDivider: View {
    var lead: CGFloat = SettingsMetric.dividerLead
    @Environment(\.displayScale) private var scale

    var body: some View {
        Rectangle().fill(Hue.hairline).frame(height: 1 / scale).padding(.leading, lead)
    }
}

/// A white SF Symbol in a rounded square of one of Apple's colours.
struct SettingsIcon: View {
    let symbol: String
    let tint: Color
    var ink: Color = Hue.settingsGlyph

    var body: some View {
        Image(systemName: symbol)
            .font(.glyph(SettingsMetric.glyph, weight: .semibold))
            .foregroundStyle(ink)
            .frame(width: SettingsMetric.icon, height: SettingsMetric.icon)
            .background(tint, in: RoundedRectangle(cornerRadius: Radius.settingsIcon, style: .continuous))
            .accessibilityHidden(true)
    }
}

/// A row's icon, title (and a grey line under it), and what ends it.
struct SettingsLabel<Trailing: View>: View {
    let icon: SettingsIcon
    let title: String
    var subtitle: String? = nil
    /// Off where the row's control already says the title to VoiceOver (a switch), so it isn't read twice.
    var speaksTitle = true
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        HStack(spacing: SettingsMetric.iconGap) {
            icon
            VStack(alignment: .leading, spacing: 1) {
                // A long title beside a switch ("Suggest me to people I may know") takes a second line, never "…".
                Text(title)
                    .font(.sansBold(17))
                    .foregroundStyle(Hue.ink)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityHidden(!speaksTitle)
                if let subtitle {
                    Text(subtitle)
                        .font(.sans(13))
                        .foregroundStyle(Hue.inkSecondary)
                        .lineLimit(1)
                }
            }
            .layoutPriority(1)                  // the words take their width before the gap does
            Spacer(minLength: 8)
            trailing()
        }
        .padding(.leading, SettingsMetric.lead)
        .padding(.trailing, SettingsMetric.trail)
        .padding(.vertical, SettingsMetric.wrapPad)
        .frame(minHeight: SettingsMetric.row)
        .contentShape(Rectangle())
    }
}

/// What ends a row: a chevron for a page, Luma's ↗ for one that leaves Settings (a share, an email), or nothing.
enum SettingsAccessory {
    case chevron, out, none

    @ViewBuilder var view: some View {
        switch self {
        case .chevron:
            Image(systemName: "chevron.right")
                .font(.sansSemibold(13))
                .foregroundStyle(Hue.settingsChevron)
        case .out:
            Image(systemName: "arrow.up.right")
                .font(.sansSemibold(13))
                .foregroundStyle(Hue.settingsChevron)
        case .none:
            EmptyView()
        }
    }
}

/// A row that does something when tapped; it darkens under the finger. With no action it only shows (Account).
struct SettingsRow: View {
    let icon: SettingsIcon
    let title: String
    var subtitle: String? = nil
    /// What it's set to, in grey before the chevron.
    var value: String? = nil
    var accessory: SettingsAccessory = .chevron
    var action: (() -> Void)? = nil

    var body: some View {
        if let action {
            Button { Haptics.light(); action() } label: { label }
                .buttonStyle(.press(.row))
        } else {
            label
        }
    }

    private var label: some View {
        SettingsLabel(icon: icon, title: title, subtitle: subtitle) {
            if let value { SettingsValue(value) }
            accessory.view
        }
    }
}

/// What a row is set to, in grey before its chevron.
struct SettingsValue: View {
    let value: String
    init(_ value: String) { self.value = value }

    var body: some View {
        Text(value)
            .font(.sans(17))
            .monospacedDigit()
            .foregroundStyle(Hue.inkSecondary)
            .accessibilityHidden(true)      // the row's own value says it
    }
}

/// A row that pushes a page.
struct SettingsLink<Destination: View>: View {
    let icon: SettingsIcon
    let title: String
    @ViewBuilder var destination: () -> Destination

    var body: some View {
        NavigationLink { destination() } label: {
            SettingsLabel(icon: icon, title: title) { SettingsAccessory.chevron.view }
        }
        .buttonStyle(.press(.row))
    }
}

/// A row with Apple's switch, which waits for its answer: greyed while `isOn` is nil, shaken back on a refusal.
struct SettingsSwitchRow: View {
    let icon: SettingsIcon
    let title: String
    let isOn: Bool?
    let failures: Int
    let set: (Bool) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        SettingsLabel(icon: icon, title: title, speaksTitle: false) {
            Toggle(title, isOn: Binding(get: { isOn ?? true }, set: set))
                .labelsHidden()
                .fixedSize()                    // only the switch's own width, so the title keeps the rest
                .disabled(isOn == nil)
                .turnBackShake(failures: failures, shakes: !reduceMotion)
        }
    }
}

/// Your picture and name, a tap back to your Profile, then Edit profile, Luma's top card. Switched to your Place, its
/// logo and name, a tap back to its page, alone: Edit is on the page (business-accounts 31).
struct SettingsMeCard: View {
    let name: String
    let avatarUrl: String?
    var place: PostingAs? = nil
    let open: () -> Void
    let edit: () -> Void

    var body: some View {
        SettingsCard {
            Button { Haptics.light(); open() } label: {
                HStack(spacing: SettingsMetric.iconGap) {
                    if let place {
                        HostMarkDisc(picture: place.mark, name: place.name, size: SettingsMetric.face, ringColor: Hue.hairline)
                    } else {
                        Avatar(avatarUrl: avatarUrl, size: SettingsMetric.face)
                    }
                    VStack(alignment: .leading, spacing: 1) {
                        Text(title)
                            .font(.sansBold(20))
                            .foregroundStyle(Hue.ink)
                            .lineLimit(1)
                        Text(view)
                            .font(.sansSemibold(15))
                            .foregroundStyle(Hue.settingsTitle)
                    }
                    Spacer(minLength: 8)
                    SettingsAccessory.chevron.view
                }
                .padding(.leading, SettingsMetric.lead)
                .padding(.trailing, SettingsMetric.trail)
                .frame(minHeight: SettingsMetric.meRow)
                .contentShape(Rectangle())
            }
            .buttonStyle(.press(.row))
            .accessibilityLabel("\(title), \(view)")
            if place == nil { editRow }
        }
    }

    private var title: String { place?.name ?? name }
    private var view: String { place == nil ? "View profile" : "View page" }

    @ViewBuilder private var editRow: some View {
        SettingsDivider(lead: SettingsMetric.lead)
        Button { Haptics.light(); edit() } label: {
            HStack {
                Text("Edit profile")
                    .font(.sansBold(17))
                    .foregroundStyle(Hue.ink)
                Spacer(minLength: 8)
                SettingsAccessory.chevron.view
            }
            .padding(.leading, SettingsMetric.lead)
            .padding(.trailing, SettingsMetric.trail)
            .frame(minHeight: SettingsMetric.row)
            .contentShape(Rectangle())
        }
        .buttonStyle(.press(.row))
    }
}

/// The foot: the logo in grey, the version, then Terms · Privacy Policy · Photo credits (the policy's full name, apart from the Privacy row), each opening in the in-app browser.
struct SettingsFoot: View {
    var body: some View {
        VStack(spacing: 6) {
            BlockPartyWordmark(height: SettingsMetric.wordmark)
                .foregroundStyle(Hue.settingsTitle)
                .padding(.bottom, 6)
            Text(AboutBlockPartySheet.versionLine)
                .font(.sansSemibold(15))
                .monospacedDigit()
            HStack(spacing: 6) {
                link("Terms", Legal.terms)
                Text("·")
                link("Privacy Policy", Legal.privacy)
                Text("·")
                link("Photo credits", Legal.credits)
            }
        }
        .font(.sansSemibold(15))
        .foregroundStyle(Hue.settingsTitle)
        .frame(maxWidth: .infinity)
        .padding(.top, SettingsMetric.footTop)
    }

    private func link(_ title: String, _ url: URL) -> some View {
        Button(title) { InAppBrowser.open(url) }
            .buttonStyle(.press(.dim))
            .frame(minHeight: 44)
    }
}
