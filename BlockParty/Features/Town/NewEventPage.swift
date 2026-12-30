//
//  NewEventPage.swift
//  Block Party — New event, from New post's Event tile (BP app backlog 93, references/new-post-format/03-event.html;
//  Jesse 2026-12-20: "keep ours"): back, "New event" and Public or Friends up top, Add photo, the name and Place, the
//  day and time with End time, About, and Share at the foot, grey until the name and Place are in. Share runs the
//  instant check and waits here for its answer, as town-plus's did.
//

import PhotosUI
import SwiftUI

struct NewEventPage: View {
    @Bindable var model: NewEventModel
    /// Opened on its own (a Group's New event, or one shared again): its back closes, asking first.
    let root: Bool
    /// Swipes from the edge held back while it is the root (`NewPostSheet.tries`).
    let tries: Int
    /// A Group's Event: its pill names the Group, which hosts it, in place of Public or Friends.
    let group: TownGroup?
    /// Your Place's Event is the Town's: no Public or Friends.
    let asPlace: PostingAs?
    let back: () -> Void
    let pickPlace: () -> Void
    /// Shared: the shell's pill says it, and New post closes.
    let shared: (HelloItem.Posted) -> Void

    @State private var photoItem: PhotosPickerItem?
    @State private var discarding = false
    @FocusState private var focus: Field?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private enum Field: Hashable { case name, about }

    var body: some View {
        VStack(spacing: 0) {
            bar
            ScrollView {
                VStack(spacing: NewEventPageMetric.gap) {
                    cover
                    card {
                        nameField
                        rule
                        placeRow
                    }
                    card {
                        startsRow
                        rule
                        endRow
                        rule
                        repeatRow
                        if model.draft.repeats != .never {
                            rule
                            endRepeatRow.transition(.opacity)
                        }
                    }
                    about
                }
                .padding(.horizontal, NewPostMetric.side)
                .padding(.top, NewEventPageMetric.bodyTop)
                .padding(.bottom, NewEventPageMetric.gap)
                .animation(reduceMotion ? nil : Motion.smooth, value: model.draft.ends)
                .animation(reduceMotion ? nil : Motion.smooth, value: model.draft.repeats)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { foot }
        .background(Hue.paper)
        .onChange(of: photoItem) { _, item in Task { await model.load(item) } }
        .confirmationDialog(NewEventPageCopy.discard, isPresented: $discarding, titleVisibility: .visible) {
            Button(NewPostCopy.discardButton, role: .destructive, action: back)
            Button(NewPostCopy.keepEditing, role: .cancel) {}
        } message: { Text(NewEventPageCopy.discardWhy) }
        .onChange(of: tries) { close() }
        // A Group's sheet held on a change asks on a swipe down too, as every edit sheet.
        .background { if root { EditSheetSwipeAsk(ask: close) } }
    }

    /// The X, a swipe down on its sheet and a swipe off its cover: a change asks first, and mid-share nothing.
    private func close() {
        guard !model.sharing else { return }
        if model.edited { discarding = true } else { back() }
    }

    // MARK: Top

    private var bar: some View {
        HStack(spacing: 0) {
            Group {
                if root {
                    RoundGlyphButton(systemName: "xmark", label: "Close", action: close)
                } else {
                    // Bare on a page with a title, in the X's 44 pt (break-it 39).
                    BackButton(action: back)
                        .padding(.leading, PageMetric.backLead - NewEventPageMetric.barSide + (NewPostMetric.tap - NewPostMetric.round) / 2)
                }
            }
            .disabled(model.sharing)
            Spacer(minLength: 8)
            if let group { hostPill(group) } else if asPlace == nil { audience }
        }
        .overlay {
            Text(NewEventCopy.title).font(.composer(NewPostMetric.title)).foregroundStyle(Hue.ink)
                .accessibilityAddTraits(.isHeader)
                // Read first: an overlay is read last.
                .accessibilitySortPriority(1)
        }
        .padding(.horizontal, NewEventPageMetric.barSide - (NewPostMetric.tap - NewPostMetric.round) / 2)
        .padding(.top, NewEventPageMetric.barTop)
    }

    /// Public or Friends, from Apple's menu (Jesse, 2026-12-20: "add the public or private part when you click onto an
    /// event"). Public first.
    private var audience: some View {
        Menu {
            Picker(NewPostCopy.who, selection: $model.draft.friendsOnly) {
                Label(NewPostCopy.everyone, systemImage: "globe.americas").tag(false)
                Label(NewPostCopy.friends, systemImage: "person.2").tag(true)
            }
        } label: {
            chip {
                Image(systemName: model.draft.friendsOnly ? "person.2" : "globe.americas")
                    .font(.glyph(NewEventPageMetric.chipGlyph, weight: .medium))
                Text(model.draft.friendsOnly ? NewPostCopy.friends : NewPostCopy.everyone)
                    .font(.apple(13, weight: .semibold))
                Image(systemName: "chevron.down")
                    .font(.glyph(NewEventPageMetric.chevronDown, weight: .bold))
                    .accessibilityHidden(true)
            }
        }
        .accessibilityLabel(NewPostCopy.who)
        .accessibilityValue(model.draft.friendsOnly ? NewPostCopy.friends : NewPostCopy.everyone)
    }

    /// A Group's Event: its pill names the Group, which hosts it and, when private, is all who see it.
    private func hostPill(_ group: TownGroup) -> some View {
        chip {
            Image(systemName: group.isPrivate ? "lock.fill" : "person.3.fill").font(.glyph(NewEventPageMetric.chipGlyph, weight: .semibold))
            Text(group.name).font(.apple(13, weight: .semibold)).lineLimit(1)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Host, \(group.name)")
    }

    /// 26 pt drawn in Nextdoor's grey, 44 pt to touch.
    private func chip<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        HStack(spacing: 4) { content() }
            .foregroundStyle(Hue.ink)
            .padding(.horizontal, NewEventPageMetric.chipSide)
            .frame(height: NewEventPageMetric.chip)
            .background(Hue.composerBox, in: Capsule())
            .padding(.vertical, (NewPostMetric.tap - NewEventPageMetric.chip) / 2)
            .contentShape(Rectangle())
    }

    // MARK: Photo

    /// Add photo, dashed while empty; the photo fills it once picked, and a tap picks again.
    private var cover: some View {
        // Read here: the picker's label is built off the main actor.
        let photo = model.photo
        return PhotosPicker(selection: $photoItem, matching: .images, photoLibrary: .shared()) {
            Color.clear
                .frame(maxWidth: .infinity)
                .frame(height: NewEventPageMetric.cover)
                .overlay {
                    if let photo {
                        Image(uiImage: photo).resizable().scaledToFill()
                    } else {
                        VStack(spacing: NewEventPageMetric.coverGap) {
                            Image(systemName: "photo.on.rectangle").font(.glyph(NewEventPageMetric.coverGlyph))
                            Text(NewEventPageCopy.addPhoto).font(.apple(17, weight: .semibold))
                        }
                        .foregroundStyle(Hue.ink)
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: NewEventPageMetric.coverCorner, style: .continuous))
                .overlay {
                    if photo == nil {
                        RoundedRectangle(cornerRadius: NewEventPageMetric.coverCorner, style: .continuous)
                            .strokeBorder(Hue.composerDash, style: StrokeStyle(lineWidth: 2, dash: NewEventPageMetric.dash))
                    }
                }
                .contentShape(RoundedRectangle(cornerRadius: NewEventPageMetric.coverCorner, style: .continuous))
        }
        .buttonStyle(.press(.squish))
        .accessibilityLabel(model.photo == nil ? NewEventPageCopy.addPhoto : NewPostCopy.change)
    }

    // MARK: Fields

    private func card<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(spacing: 0) { content() }
            .background(Hue.composerBox)
            // Cut to its corners, so its last row's shade is too.
            .clipShape(RoundedRectangle(cornerRadius: NewEventPageMetric.cardCorner, style: .continuous))
    }

    /// Apple's opaque separator, in from the left as Settings' are.
    private var rule: some View {
        Rectangle().fill(Hue.fieldRule).frame(height: 0.5).padding(.leading, NewEventPageMetric.cell)
    }

    private var nameField: some View {
        TextField(NewPostCopy.eventName, text: $model.draft.name)
            .font(.composer(NewEventPageMetric.name))
            .foregroundStyle(Hue.ink)
            .focused($focus, equals: .name)
            .submitLabel(.next)
            .onSubmit { focus = .about }
            .onChange(of: model.draft.name) { _, name in
                if name.count > NewEventDraft.nameLimit { model.draft.name = String(name.prefix(NewEventDraft.nameLimit)) }
                model.problem = nil
            }
            .padding(.horizontal, NewEventPageMetric.cell)
            .frame(minHeight: NewEventPageMetric.nameRow)
    }

    private var placeRow: some View {
        Button { focus = nil; pickPlace() } label: {
            HStack(spacing: NewEventPageMetric.iconGap) {
                MapPinGlyph(size: NewEventPageMetric.pin).foregroundStyle(Hue.ink).accessibilityHidden(true)
                Text(model.draft.location.isEmpty ? NewEventCopy.place : model.draft.location)
                    .font(.apple(17))
                    .foregroundStyle(Hue.ink)
                    .lineLimit(1)
                Spacer(minLength: 8)
                Image(systemName: "chevron.right")
                    .font(.glyph(NewEventPageMetric.chevron, weight: .semibold))
                    .foregroundStyle(Hue.composerHint)
            }
            .padding(.horizontal, NewEventPageMetric.cell)
            .frame(minHeight: NewEventPageMetric.row)
            .contentShape(Rectangle())
        }
        .buttonStyle(.press(.row))
    }

    /// Apple's day and time pills, today at 7 (`NewEventDraft.defaultWhen`), on the Town's clock as Share sends it.
    private var startsRow: some View {
        HStack(spacing: 8) {
            Text(NewEventPageCopy.starts).font(.apple(17)).foregroundStyle(Hue.ink)
            Spacer(minLength: 0)
            DatePicker(NewEventPageCopy.starts, selection: $model.draft.when, in: Date()...,
                       displayedComponents: [.date, .hourAndMinute])
                .labelsHidden()
        }
        .environment(\.timeZone, Town.timeZone)
        .padding(.horizontal, NewEventPageMetric.cell)
        .frame(minHeight: NewEventPageMetric.row)
    }

    /// End time's switch, Apple's green; on, its time pill beside it.
    private var endRow: some View {
        HStack(spacing: NewEventPageMetric.iconGap) {
            Text(NewEventPageCopy.endTime).font(.apple(17)).foregroundStyle(Hue.ink)
            Spacer(minLength: 0)
            if model.draft.ends {
                DatePicker(NewEventPageCopy.endTime, selection: $model.draft.end, displayedComponents: .hourAndMinute)
                    .labelsHidden()
                    .transition(.opacity)
            }
            Toggle(NewEventPageCopy.endTime, isOn: $model.draft.ends)
                .labelsHidden()
                .tint(nil as Color?)
        }
        .environment(\.timeZone, Town.timeZone)
        .padding(.horizontal, NewEventPageMetric.cell)
        .frame(minHeight: NewEventPageMetric.row)
    }

    /// Repeat (BP app backlog 100), Apple's menu with the mock's grey choice and up-down arrows: Does not repeat at the start.
    private var repeatRow: some View {
        HStack(spacing: 8) {
            Text(NewEventPageCopy.repeats).font(.apple(17)).foregroundStyle(Hue.ink)
                .accessibilityHidden(true)  // The menu and the day pill say it.
            Spacer(minLength: 0)
            Menu {
                Picker(NewEventPageCopy.repeats, selection: $model.draft.repeats) {
                    ForEach(EventRepeat.allCases, id: \.self) { Text($0.words).tag($0) }
                }
            } label: {
                HStack(spacing: NewEventPageMetric.menuGap) {
                    Text(model.draft.repeats.words).font(.apple(17))
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.glyph(NewEventPageMetric.menuGlyph, weight: .semibold))
                        .accessibilityHidden(true)
                }
                .foregroundStyle(Hue.composerValue)
                .frame(minHeight: NewEventPageMetric.row)
                .contentShape(Rectangle())
            }
            .accessibilityLabel(NewEventPageCopy.repeats)
            .accessibilityValue(model.draft.repeats.words)
        }
        .padding(.horizontal, NewEventPageMetric.cell)
        .frame(minHeight: NewEventPageMetric.row)
    }

    /// End repeat: Apple's day pill, from the first date to 3 months after it, set to 3 months after at the start.
    private var endRepeatRow: some View {
        HStack(spacing: 8) {
            Text(NewEventPageCopy.endRepeat).font(.apple(17)).foregroundStyle(Hue.ink)
                .accessibilityHidden(true)  // The menu and the day pill say it.
            Spacer(minLength: 0)
            DatePicker(NewEventPageCopy.endRepeat,
                       selection: Binding(get: { model.draft.repeatUntil }, set: { model.draft.repeatEnd = $0 }),
                       in: model.draft.when...model.draft.lastRepeatDay, displayedComponents: .date)
                .labelsHidden()
        }
        .environment(\.timeZone, Town.timeZone)
        .padding(.horizontal, NewEventPageMetric.cell)
        .frame(minHeight: NewEventPageMetric.row)
    }

    private var about: some View {
        TextField(NewPostCopy.about, text: $model.draft.about, axis: .vertical)
            .font(.apple(17))
            .foregroundStyle(Hue.ink)
            .focused($focus, equals: .about)
            .onChange(of: model.draft.about) { _, words in
                if words.count > NewPostDraft.wordsLimit { model.draft.about = String(words.prefix(NewPostDraft.wordsLimit)) }
            }
            .padding(.horizontal, NewEventPageMetric.cell)
            .padding(.vertical, NewEventPageMetric.aboutTop)
            .frame(maxWidth: .infinity, minHeight: NewEventPageMetric.about, alignment: .topLeading)
            .background(Hue.composerBox, in: RoundedRectangle(cornerRadius: NewEventPageMetric.cardCorner, style: .continuous))
            .contentShape(Rectangle())
            .onTapGesture { focus = .about }
    }

    // MARK: Share

    /// Why it couldn't go, in red over Share; Share grey until the name and Place are in, then ink with white words.
    private var foot: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let problem = model.problem {
                Text(problem)
                    .font(.apple(15))
                    .foregroundStyle(Hue.declined)
                    .fixedSize(horizontal: false, vertical: true)
                    .transition(.opacity)
            }
            Button(action: share) {
                ZStack {
                    Text(NewEventPageCopy.share).opacity(model.sharing ? 0 : 1)
                    if model.sharing { ProgressView().tint(Hue.paper) }
                }
                .font(.displaySemi(17))
                .foregroundStyle(model.draft.ready ? Hue.paper : Hue.composerHint)
                .frame(maxWidth: .infinity)
                .frame(height: NewEventPageMetric.share)
                .background(model.draft.ready ? Hue.ink : Hue.composerBox, in: Capsule())
                .contentShape(Capsule())
            }
            .buttonStyle(.press(.squish))
            .turnBackShake(failures: model.failures, shakes: !reduceMotion)
            .disabled(!model.draft.ready || model.sharing)
            .accessibilityLabel(model.sharing ? "Sharing" : NewEventPageCopy.share)
        }
        .padding(.horizontal, NewPostMetric.side)
        .padding(.top, 8)
        // Clear of the keyboard while it's up; on the home bar's edge, as the mock, while it's down.
        .padding(.bottom, focus == nil ? 0 : 8)
        .animation(.easeOut(duration: 0.18), value: model.problem)
        .background(Hue.paper)
    }

    private func share() {
        focus = nil
        Task {
            guard let check = await model.share(api: CommunityAPI(.app)) else { return }
            switch check {
            case .declined: return
            case .live, .waiting: shared(model.posted(live: check == .live))
            }
        }
    }
}

enum NewEventPageCopy {
    static let addPhoto = "Add photo"
    static let starts = "Starts"
    static let endTime = "End time"
    static let repeats = "Repeat"
    static let endRepeat = "End repeat"
    static let share = "Share"
    static let discard = "Discard event?"
    static let discardWhy = "If you leave now, you'll lose this event."
}

/// The mock's measurements (BP app references/new-post-format/03-event.html), at 1 CSS px = 1 pt.
private nonisolated enum NewEventPageMetric {
    static let barTop: CGFloat = 4
    static let barSide: CGFloat = 16
    static let bodyTop: CGFloat = 10
    static let gap: CGFloat = 16
    static let chip: CGFloat = 26
    static let chipSide: CGFloat = 9
    static let chipGlyph: CGFloat = 12
    static let chevronDown: CGFloat = 9
    static let cover: CGFloat = 135
    static let coverCorner: CGFloat = 16
    static let coverGap: CGFloat = 10
    static let coverGlyph: CGFloat = 26
    static let dash: [CGFloat] = [6, 5]
    static let cardCorner: CGFloat = 12
    static let cell: CGFloat = 16
    static let row: CGFloat = 50
    static let nameRow: CGFloat = 52
    static let name: CGFloat = 22
    static let iconGap: CGFloat = 10
    static let pin: CGFloat = 20
    static let chevron: CGFloat = 14
    static let about: CGFloat = 100
    static let aboutTop: CGFloat = 14
    static let share: CGFloat = 50
    /// Repeat's choice and its arrows: the mock's 5 px gap and 10 x 16 px arrows.
    static let menuGap: CGFloat = 5
    static let menuGlyph: CGFloat = 14
}
