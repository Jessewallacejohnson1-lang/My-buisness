//
//  SearchField.swift
//  Block Party — what Search and its tiles' pages share (BP app backlog 137): the glass field with its Cancel, the
//  header's ground with its soft edge, and the rows the typed words find.
//

import SwiftUI

/// The glass field and the Cancel that slides in beside it while it is in use. Its words and colours are its pill's
/// (`SearchHead`).
struct SearchField: View {
    let head: SearchHead
    @Binding var words: String
    /// In use: Cancel is out.
    let searching: Bool
    var focused: FocusState<Bool>.Binding
    let submit: () -> Void
    let cancel: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack(alignment: .trailing) {
            field
                .padding(.trailing, searching ? SearchMetric.cancelReserve : 0)
            Button(action: cancel) {
                Text("Cancel")
                    .font(.sans(16))
                    .foregroundStyle(Hue.ink)
                    .frame(height: PageMetric.tapMin)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.press(.dim))
            .opacity(searching ? 1 : 0)
            .offset(x: searching ? 0 : SearchMetric.cancelSlide)
            .allowsHitTesting(searching)
            .accessibilityHidden(!searching)
        }
        .padding(.horizontal, SearchMetric.sportsSide)
        .frame(height: SearchMetric.sportsFieldHeight)
        .animation(reduceMotion ? nil : .spring(response: 0.32, dampingFraction: 1), value: searching)
    }

    private var field: some View {
        let shape = Capsule(style: .continuous)
        return HStack(spacing: 0) {
            Image(systemName: "magnifyingglass")
                .font(.glyph(SearchMetric.sportsFieldGlyph, weight: .medium))
                .foregroundStyle(head.faint)
                .frame(width: SearchMetric.fieldIcon, height: SearchMetric.fieldIcon)
                .padding(.leading, SearchMetric.sportsFieldIconLead)
                .padding(.trailing, SearchMetric.sportsFieldIconGap)
                .accessibilityHidden(true)
            TextField(head.prompt, text: $words, prompt: Text(head.prompt).foregroundStyle(head.faint))
                .font(.sans(SearchMetric.sportsFieldGlyph))
                .foregroundStyle(Hue.ink)
                .focused(focused)
                .submitLabel(.search)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .onSubmit(submit)
            if !words.isEmpty {
                Button {
                    words = ""
                    focused.wrappedValue = true
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .symbolRenderingMode(.palette)
                        .foregroundStyle(Hue.surface, Hue.searchClear)
                        .font(.glyph(17))
                        .frame(width: SearchMetric.clearSide, height: SearchMetric.clearSide)
                        .contentShape(Rectangle().inset(by: (SearchMetric.clearSide - PageMetric.tapMin) / 2))
                }
                .buttonStyle(.press(.dim))
                .accessibilityLabel("Clear")
            }
        }
        .frame(height: SearchMetric.sportsFieldHeight)
        // The whole pill takes the tap, not only the text line (Clear keeps its own).
        .contentShape(shape)
        .onTapGesture { focused.wrappedValue = true }
        // Sports' glass on every pill, ink at 7% (Jesse: "all the search bars have the glass effect the sports page
        // do", search-titles Check-in 2).
        .glassEffect(.regular.tint(Hue.ink.opacity(SearchMetric.sportsFieldGlass)), in: shape)
    }
}

/// A Search page's ground, from the top of the screen: Sports' and Schools' dark warm-grey fade (the mock's), the app's
/// white on every other (BP app backlog 44).
struct SearchGround: View {
    let dark: Bool

    var body: some View {
        if dark { SportsFade() } else { Hue.paper }
    }
}

extension View {
    /// The page's own ground behind its header, opaque down to its foot and fading over the rows under it (Instagram's
    /// top edge): drawn from the screen's top, so on Sports it is the same slice of the fade.
    func searchHeaderGround(dark: Bool, scrolled: BarTravel) -> some View {
        background(alignment: .top) {
            SearchGround(dark: dark)
                .mask { SoftEdgeMask(scrolled: scrolled) }
                .overlay { SoftEdgeDim(scrolled: scrolled) }
                .padding(.bottom, -SearchMetric.softEdge)
                .ignoresSafeArea(edges: .top)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }
}

/// The header's ground: opaque to the header's foot, then the soft edge, raised by what `scrolled` has yet to come,
/// so at rest it ends at the header's foot and rides down with the page into its place, never a hard line.
private struct SoftEdgeMask: View {
    let scrolled: BarTravel

    var body: some View {
        VStack(spacing: 0) {
            Color.black
            LinearGradient(colors: [.black.opacity(SearchMetric.softEdgeHaze), .clear], startPoint: .top, endPoint: .bottom)
                .frame(height: SearchMetric.softEdge)
        }
        .offset(y: scrolled.points - SearchMetric.softEdge)
    }
}

/// The header's ground as the Picture press dims it over a pressed picture: whole, then fading with its soft edge.
private struct SoftEdgeDim: View {
    let scrolled: BarTravel

    var body: some View {
        VStack(spacing: 0) {
            Color.clear.dimsOverPicture(in: TopBarShape())
            Color.clear.dimsOverPicture(fadingFrom: SearchMetric.softEdgeHaze, to: 0)
                .frame(height: SearchMetric.softEdge)
        }
        .offset(y: scrolled.points - SearchMetric.softEdge)
    }
}

/// What the typed words find under a pill: one list, best first, no section titles (search-helpful 03, Instagram's
/// typed results), or No match and what is near.
struct SearchResults: View {
    let chip: SearchChip
    @Binding var words: String
    /// The keyboard is up: the words are row 1.
    let typing: Bool
    /// The neighbours found, under All only.
    var people: NeighborSearch.State = .idle
    let submit: () -> Void
    @Environment(SearchModel.self) private var model

    var body: some View {
        let matches = model.matches(for: words, in: chip)
        let said = words.trimmingCharacters(in: .whitespacesAndNewlines)
        if matches.isEmpty && !people.hasRows && chip.resultKinds.contains(where: model.isLoading) {
            // The page's own rows are still being read: their shapes, never an empty page.
            ResultRowsSkeleton()
        } else if matches.isEmpty, case .failed = people {
            // Nothing found and the neighbours' read failed: the whole page's Couldn't load, as every tab
            // (BP app codebase-health-5 08).
            PageNote.failed { model.people.search(model.words) }
                .fillsPage()
        } else if matches.isEmpty && !people.hasRows {
            // Nothing here yet: wait for the neighbours' answer and the pill's rows before saying so.
            if people != .loading && !model.findsMoreSoon(in: chip) {
                NoMatch(words: said, chips: model.nearby(in: chip),
                        week: chip == .all || chip == .events ? model.thisWeek : []) { words = $0.lowercased() }
            }
        } else {
            // While typing, the words are row 1: a tap, like the keyboard's Search key, puts the keyboard
            // away on the results (Instagram's words row).
            if typing {
                QueryRow(words: said, glyph: "magnifyingglass", removable: false) { submit() }
            }
            ForEach(matches) { ItemRow(item: $0) }
            PeopleResults(state: people) { model.people.search(model.words) }
        }
    }
}

/// The results' rows while what they come from is read: the avatar and two lines, at the row's size.
private struct ResultRowsSkeleton: View {
    var body: some View {
        VStack(spacing: 0) {
            ForEach(0..<6, id: \.self) { _ in
                HStack(spacing: SearchMetric.rowGap) {
                    SkeletonCircle(diameter: SearchMetric.avatar)
                    VStack(spacing: 8) {
                        SkeletonLine(widthFraction: 0.5)
                        SkeletonLine(widthFraction: 0.3)
                    }
                }
                .frame(height: SearchMetric.row)
            }
        }
        .padding(.horizontal, SearchMetric.side)
        .shimmering()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Loading")
    }
}
