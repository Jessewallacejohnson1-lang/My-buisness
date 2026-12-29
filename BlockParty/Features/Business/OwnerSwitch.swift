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
    /// Search's read, for your Place's name.
    let places: [SearchItem]
    @Environment(OwnerModel.self) private var owner
    @Environment(\.dismiss) private var dismiss

    private static let picture: CGFloat = 56
    private static let row: CGFloat = 72

    private var mine: OwnerModel.Mine? { owner.linked }
    private var item: SearchItem? { mine.flatMap { m in m.kind == "page" ? nil : places.first { $0.entryId == m.target } } }
    /// Empty until Search has read it.
    private var placeName: String { owner.postingAs(places: places)?.name ?? item?.name ?? mine?.name ?? "" }

    var body: some View {
        VStack(spacing: 0) {
            row(me.displayName, on: !owner.asPlace) {
                Avatar(avatarUrl: me.avatarUrl, size: Self.picture)
            } pick: { owner.asPlace = false }
            if mine != nil {
                row(placeName.isEmpty ? "Your business" : placeName, on: owner.asPlace) {
                    HostMarkDisc(picture: owner.mark, name: placeName, size: Self.picture, ringColor: Hue.paper)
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

extension EnvironmentValues {
    /// The page is the You tab, switched to your Place (business-accounts 14): no Back, Messages at the top, and a tap on
    /// its name opens Switch. A page pushed from it reads the shell's stack, so it never has this.
    @Entry var ownerYou = false
}

/// The You tab while you're switched to your Place (BP app business-accounts 14, Jesse's yes to 07's screen 6): the
/// Place's page as Search opens it, or your Organizer page, with Post; your own Profile otherwise.
struct OwnerYou<Profile: View>: View {
    let me: ProfileModel
    @ViewBuilder let profile: Profile
    @Environment(OwnerModel.self) private var owner
    @Environment(SearchModel.self) private var search

    var body: some View {
        @Bindable var bound = owner
        let shows = owner.youShows(places: search.items, placesLoaded: search.placesLoaded)
        Group {
            switch shows {
            case .profile: profile
            case .loading:
                PlacePageSkeleton()
                    .overlay(alignment: .top) { LoadingTop() }
                    .toolbar(.hidden, for: .navigationBar)
            case .place(let item): BusinessPage(item: item)
            case .page(let id, let name): TownPageView(shown: .page(id: id, name: name))
            }
        }
        .environment(\.ownerYou, shows != .profile)
        // Switching swaps the page under the sheet as it goes, as Instagram's switch accounts does (picked).
        .animation(Motion.smooth, value: shows.key)
        .sheet(isPresented: $bound.switching) { OwnerSwitchSheet(me: me, places: search.items) }
    }
}

/// Back and ☰ where the page has them, while it loads: with no signal Search's places never come, and Settings and Log
/// out must still open (business-accounts 31).
private struct LoadingTop: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        HStack(spacing: 0) {
            TopBack { dismiss() }
            Spacer(minLength: 0)
            SettingsButton()
        }
        .padding(.horizontal, PageMetric.backLead)
    }
}

/// A Place or Organizer page's name: on You, switched to it, with Switch's arrow, opening Switch as your name on your
/// Profile does (business-accounts 14); anywhere else the name alone.
struct SwitchName: View {
    let name: String
    @Environment(\.ownerYou) private var ownerYou
    @Environment(OwnerModel.self) private var owner

    var body: some View {
        if ownerYou {
            Button {
                Haptics.selection()
                owner.switching = true
            } label: {
                HStack(spacing: 6) {
                    text
                    SwitchArrow()
                }
                .frame(minHeight: PageMetric.tapMin)
                .contentShape(Rectangle())
            }
            .buttonStyle(.press(.squish))
            .accessibilityHint("Switch accounts")
        } else {
            text
        }
    }

    private var text: some View {
        Text(name)
            .font(.displaySemi(26))
            .tracking(ProfileMetric.nameTracking)
            .foregroundStyle(Hue.ink)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }
}

/// Your Place's page while your Claim or Search's places are still read: its cover, logo disc, name and kind line as
/// shapes, so the page comes in where they stand (the app's loading rule, `Skeleton.swift`).
private struct PlacePageSkeleton: View {
    var body: some View {
        GeometryReader { geo in
            let cover = BusinessPage.edge(width: geo.size.width, top: 0, cover: true)
            VStack(alignment: .leading, spacing: 0) {
                SkeletonBlock(cornerRadius: 0).frame(height: cover)
                SkeletonCircle(diameter: BusinessPage.logoDisc)
                    .overlay(Circle().stroke(Hue.paper, lineWidth: 4))
                    .padding(.top, -BusinessPage.logoDisc / 2)
                    .padding(.leading, ProfileMetric.pictureSide)
                VStack(alignment: .leading, spacing: 12) {
                    SkeletonLine(widthFraction: 0.6, height: 26)
                    SkeletonLine(widthFraction: 0.35, height: 14)
                }
                .padding(.horizontal, ProfileMetric.pictureSide)
                .padding(.top, ProfileMetric.nameUnder)
            }
            .shimmering()
        }
        .ignoresSafeArea(edges: .top)
        .background(Hue.paper.ignoresSafeArea())
        .accessibilityHidden(true)
    }
}
