//
//  YourBusinessRow.swift
//  Block Party — your Place on your own profile (Jesse, 2026-12-06, business-accounts 03: "the ower would see it on
//  there personal profile"; mock D and E): a white row under your counts, as Instagram's professional strip sits under
//  the bio. Its logo, its name, then "Waiting for approval" while Jesse checks, or Post once it's yours. A tap on the
//  row opens the Place's page. An Add your business request left open for an agent takes the same row, waiting, with
//  its letter and no page to open yet (business-accounts 19).
//

import SwiftUI

struct YourBusinessRow: View {
    /// Your Claim; nil for a request (`asked`).
    let mine: OwnerModel.Mine?
    /// The name of your open Add your business request, when you have no Claim.
    var asked: String? = nil
    @Environment(SearchModel.self) private var search
    @Environment(OwnerModel.self) private var owner
    @Environment(Opener.self) private var opener
    /// On your color's glass (BP app backlog 133): white words, frosted fills.
    @Environment(\.pageGlass) private var glass

    private var item: SearchItem? { mine.flatMap { m in m.kind == "page" ? nil : search.items.first { $0.entryId == m.target } } }
    /// Empty until Search has read it.
    private var known: String { item?.name ?? mine?.name ?? asked ?? "" }
    private var name: String { known.isEmpty ? "Your business" : known }

    var body: some View {
        HStack(spacing: 12) {
            if let mine {
                Button {
                    Haptics.selection()
                    if mine.kind == "page" {
                        opener.open(.townPage(.page(id: mine.target, name: mine.name ?? "")))
                    } else {
                        opener.openPlace(entry: mine.target)
                    }
                } label: { label }
                .buttonStyle(.press(.squish))
                .accessibilityHint("Opens its page")
            } else {
                // A request has no page yet: nothing to open.
                label
            }

            if mine?.state == .linked {
                Button { owner.post() } label: {
                    pill { Image(systemName: "plus"); Text("Post") }
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.press(.squish))
                .accessibilityLabel("Post")
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(glass == nil ? Hue.surface : Hue.glassInk.opacity(GlassMetric.card),
                    in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
        .padding(.top, 18)
    }

    private var label: some View {
        HStack(spacing: 12) {
            // Its Town card's mark, not Search's logo, which some Places lack (business-accounts 15); a request's letter.
            HostMarkDisc(picture: mine?.face, name: known, size: Self.logo, ringColor: glass?.gap ?? Hue.paper)
            VStack(alignment: .leading, spacing: 1) {
                Text(name)
                    .font(.sansSemibold(16))
                    .foregroundStyle(glass.words)
                // While Jesse checks, the clock and the words under the name: a pill beside it cut the name.
                if mine?.state == .linked {
                    Text("Your business")
                        .font(.sans(14))
                        .foregroundStyle(glass.greyWords)
                } else {
                    HStack(spacing: 4) { Image(systemName: "clock"); Text("Waiting for approval") }
                        .font(.sans(14))
                        .foregroundStyle(glass.greyWords)
                }
            }
            .lineLimit(1)
            Spacer(minLength: 0)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    /// The row's pill, a size under the page's (mock D and E), so the name keeps its line.
    private func pill(@ViewBuilder _ content: () -> some View) -> some View {
        HStack(spacing: 5) { content() }
            .font(.sansSemibold(14))
            .foregroundStyle(glass == nil ? Hue.surface : Hue.ink)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, 12)
            .frame(minHeight: 32)
            .background(glass.words, in: Capsule())
    }

    /// The logo's disc, Instagram's strip height less its padding.
    static let logo: CGFloat = 48
}
