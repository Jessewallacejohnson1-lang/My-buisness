//
//  OwnerSwitch.swift
//  Block Party — Switch (BP app docs/plans/business-accounts, ticket 09; Jesse's yes to 07's screen 6, 2026-12-05):
//  you and the Place you run, one row each with a mark on the one you are, as Instagram's switch accounts sheet.
//  Switched to the Place, New post posts as it (its logo and name, Event or News). Opened by a tap on your name on You
//  or in New post.
//

import SwiftUI

struct OwnerSwitchSheet: View {
    let me: ProfileModel
    /// Search's read, for your Place's name and logo.
    let places: [SearchItem]
    @Environment(OwnerModel.self) private var owner
    @Environment(\.dismiss) private var dismiss

    private static let picture: CGFloat = 56
    private static let row: CGFloat = 72

    private var mine: OwnerModel.Mine? { owner.linked }
    private var item: SearchItem? { mine.flatMap { m in m.kind == "page" ? nil : places.first { $0.entryId == m.target } } }
    private var placeName: String { owner.postingAs(places: places)?.name ?? item?.name ?? mine?.name ?? "Your business" }

    var body: some View {
        VStack(spacing: 0) {
            row(me.displayName, on: !owner.asPlace) {
                Avatar(avatarUrl: me.avatarUrl, size: Self.picture)
            } pick: { owner.asPlace = false }
            if mine != nil {
                row(placeName, on: owner.asPlace) {
                    if let item { PlaceMark(item: item, side: Self.picture) }
                    else { Avatar(avatarUrl: mine?.picture, size: Self.picture, blank: .initial(placeName, font: 22)) }
                } pick: { owner.asPlace = true }
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 30)
        .frame(maxHeight: .infinity, alignment: .top)
        .presentationDetents([.height(Self.row * 2 + 30 + 60)])
        .presentationDragIndicator(.visible)
        .presentationBackground(Hue.paper)
    }

    private func row<Face: View>(_ name: String, on: Bool, @ViewBuilder face: () -> Face,
                                 pick: @escaping () -> Void) -> some View {
        Button {
            Haptics.selection()
            pick()
            dismiss()
        } label: {
            HStack(spacing: 14) {
                face().frame(width: Self.picture, height: Self.picture)
                Text(name)
                    .font(.sansSemibold(17))
                    .foregroundStyle(Hue.ink)
                    .lineLimit(1)
                Spacer(minLength: 0)
                // Instagram's mark: a filled ink disc with a tick on the one you are, an empty ring on the other.
                ZStack {
                    if on {
                        Circle().fill(Hue.ink)
                        Image(systemName: "checkmark").font(.glyph(11, weight: .bold)).foregroundStyle(Hue.surface)
                    } else {
                        Circle().strokeBorder(Hue.control, lineWidth: 1.5)
                    }
                }
                .frame(width: 24, height: 24)
            }
            .frame(height: Self.row)
            .contentShape(Rectangle())
        }
        .buttonStyle(.press(.squish))
        .accessibilityElement(children: .combine)
        .accessibilityLabel(name)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// Your name with Switch's arrow, where a tap opens Switch (Facebook's profile name): on You and in New post, only once a
/// Place is yours.
struct SwitchArrow: View {
    var size: CGFloat = 14
    var body: some View {
        Image(systemName: "chevron.down")
            .font(.glyph(size, weight: .bold))
            .foregroundStyle(Hue.ink)
            .accessibilityHidden(true)
    }
}
