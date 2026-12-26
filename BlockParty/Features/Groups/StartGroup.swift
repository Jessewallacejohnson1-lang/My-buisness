//
//  StartGroup.swift
//  Block Party — start a Group (BP app docs/plans/start-a-group, ticket 02; round 2, ticket 12: Apple Music's New
//  Playlist sheet, mock `references/start-a-group-lex/r2/`, Jesse's yes 2026-12-16). Any real account starts one from
//  the Friends tab's Groups to join or the end of You's Groups: one sheet with a photo, the name (the only must), About,
//  Kind, Private and Invited members, the Town's Groups with a like name under the name, each with Join. The one yellow
//  check makes it pending (`start_group`), starts its two checks without waiting, sends the invites, and opens the new
//  Group's page. Group photo, Kind and Invite friends are pages pushed inside the sheet (StartGroupPages.swift).
//

import SwiftUI
import PhotosUI

/// What the sheet holds before Create, and the rules it is held to.
nonisolated struct StartGroupDraft: Equatable {
    var name = ""
    /// Its Kinds, up to two in the order picked (`GroupKind`): the first is `kind`, the second `kind2`.
    var kinds: [String] = []
    var about = ""

    var kind: String? { kinds.first }
    var kind2: String? { kinds.dropFirst().first }

    /// About's most letters, `start_group`'s.
    static let aboutMost = 1000
    /// About as it is sent: no spaces or blank lines at either end, as Edit group's.
    var cleanAbout: String { about.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// The name as it is sent: runs of spaces as one, none at either end (`start_group` does the same).
    var cleanName: String { name.split(whereSeparator: \.isWhitespace).joined(separator: " ") }

    /// 3 to 60 characters with a letter among them: `start_group`'s rule.
    var ready: Bool { (3...60).contains(cleanName.count) && cleanName.contains(where: \.isLetter) }

    /// Words that say nothing about what a Group does: the town's own names among them.
    private static let plain: Set<String> = Set(["club", "clubs", "group", "groups", "the", "and", "for", "saint", "town",
                                                 "society", "team", "circle", "night"])
        .union([Town.everyday, Town.nickname, Town.townPage].flatMap { $0.lowercased().split { !$0.isLetter }.map(String.init) })

    /// Up to 3 live Groups whose name shares a word with this one, the most shared first: "Joetown Knitters" finds
    /// the Spinning and Knitting Bee ("knit" both). A word counts from 4 letters, matched on its first 4.
    static func similar(to name: String, in groups: [TownGroup]) -> [TownGroup] {
        func stems(_ words: String) -> Set<String> {
            Set(words.lowercased().split { !$0.isLetter }.map(String.init)
                .filter { $0.count >= 4 && !plain.contains($0) }.map { String($0.prefix(4)) })
        }
        let typed = stems(name)
        guard !typed.isEmpty else { return [] }
        let live = groups.filter { $0.status == .approved }
        let shared: [Int] = live.map { stems($0.name).intersection(typed).count }
        // The Town's order breaks a tie: a stable sort over the indexes.
        let order: [Int] = live.indices.filter { shared[$0] > 0 }
            .sorted { a, b in shared[a] != shared[b] ? shared[a] > shared[b] : a < b }
        return order.prefix(3).map { live[$0] }
    }
}

/// The row that opens the sheet: a "+" in the Group tile's place, then "Start a group".
struct StartGroupRow: View {
    var tile = FriendsMetric.groupTile
    var corner = FriendsMetric.groupTileRadius
    var font = Font.sansSemibold(17)
    let action: () -> Void
    /// On your color's glass (BP app backlog 133): white words, frosted fills.
    @Environment(\.pageGlass) private var glass

    var body: some View {
        Button {
            Haptics.selection()
            action()
        } label: {
            HStack(spacing: FriendsMetric.avatarGap) {
                Image(systemName: "plus")
                    .font(.glyph(22, weight: .medium))
                    .foregroundStyle(glass.words)
                    .frame(width: tile, height: tile)
                    .background(glass.tile, in: RoundedRectangle(cornerRadius: corner, style: .continuous))
                Text("Start a group")
                    .font(font)
                    .foregroundStyle(glass.words)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.glyph(15, weight: .semibold))
                    .foregroundStyle(glass.greyWords)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.press(.dim))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Start a group")
        .accessibilityAddTraits(.isButton)
    }
}


/// Create's two writes, in order. Only a Group that wasn't made throws: the invites go best effort, since a retry would
/// make a second Group and spend one of the day's 3. Their failure comes back for the log, and the Group page's Invite
/// sends again.
enum StartGroupCreate {
    static func make(_ start: () async throws -> Void, invite: () async throws -> Void) async throws -> (any Error)? {
        try await start()
        do {
            try await invite()
            return nil
        } catch {
            return error
        }
    }
}

/// Start a group: Apple Music's New Playlist sheet (mock 1a, 1b). `started` opens the Group's page once it's down.
struct StartGroupSheet: View {
    /// The Town's Groups, for the like names under the name.
    let groups: [TownGroup]
    let started: (TownGroup) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.displayScale) private var displayScale
    @Environment(RealLifeActions.self) private var actions
    @Environment(GroupsModel.self) private var townGroups
    @Environment(FriendsBook.self) private var book

    @State private var draft = StartGroupDraft()
    @State private var image: UIImage?
    /// The town photo picked (`GroupPhoto.town`), nil for one from Photos.
    @State private var townPhoto: String?
    @State private var pick: PhotosPickerItem?
    @State private var adjusting: UIImage?
    @State private var saving = false
    @State private var failures = 0
    /// The day's 3 already started: said once, under the name.
    @State private var limited: String?
    /// Private (start-a-group 03); fixed on for an account under 18 or with no birthday. nil until that's read.
    @State private var isPrivate = false
    @State private var alwaysPrivate: Bool?
    /// The friends to invite, by id: sent once the Group is made.
    @State private var invited: Set<String> = []
    /// The sheet's own stack: its three pages, a like-named Group's page, and an Event from its Calendar.
    @State private var path = NavigationPath()
    /// Name or About; nil puts the keys down, so a pushed page never brings them back on the way back.
    @FocusState private var typing: Field?
    private enum Field { case name, about }
    /// The name takes the keys once, as the sheet comes up; not again on the way back from a page.
    @State private var opened = false

    /// The pages pushed inside the sheet.
    enum Step: Hashable { case photo, kind, invite }

    /// Mock 1a and 1b, in points (the kit's sizes, from Music's New Playlist and Messages' group details).
    enum Metric {
        static let photo: CGFloat = 180
        static let photoTop: CGFloat = 14
        /// The camera: 64 pt in the middle, 48 pt tucked 6 pt into the edge once a photo is in.
        static let camera: CGFloat = 64
        /// The mock's camera drawing fills 20 of its 24: about 23 pt across in the 64 pt disc, 18 in the 48.
        static let cameraGlyph: CGFloat = 21
        static let cameraTucked: CGFloat = 48
        static let cameraTuckedGlyph: CGFloat = 16
        static let cameraEdge: CGFloat = 6
        static let nameTop: CGFloat = 32
        static let name: CGFloat = 56
        static let townTop: CGFloat = 12
        static let side: CGFloat = 16
        /// Headers and footnotes: 16 pt into the cards.
        static let words: CGFloat = 32
        static let corner: CGFloat = 26
        static let row: CGFloat = 52
        static let cardGap: CGFloat = 20
        static let aboutPad = EdgeInsets(top: 13, leading: 16, bottom: 14, trailing: 16)
        /// About's two lines before it grows.
        static let aboutLines = 2
        static let facesTop: CGFloat = 24
        static let face: CGFloat = 60
        static let faceGap: CGFloat = 20
        static let faceName: CGFloat = 5
        static let remove: CGFloat = 22
        static let removeGlyph: CGFloat = 10
        static let plusGlyph: CGFloat = 26
    }

    var body: some View {
        NavigationStack(path: $path) {
            form
                .navigationDestination(for: Step.self) { step in
                    switch step {
                    case .photo:
                        GroupPhotoPage(image: image, town: townPhoto, pick: $pick) { name, square in
                            withAnimation(reduceMotion ? nil : Motion.smooth) {
                                image = square
                                townPhoto = name
                            }
                            back()
                        }
                    case .kind: GroupKindPage(kinds: $draft.kinds)
                    case .invite: InviteFriendsView(picked: $invited)
                    }
                }
                .navigationDestination(for: TownGroup.self) {
                    GroupPage(group: $0, groupChat: false)
                        .environment(\.hostOpener, HostOpener.inSheet { path.append($0) })
                }
                // Its pages hide the bar, which turns the swipe back off.
                .background { SwipeBack().frame(width: 0, height: 0) }
                // As on the map's own stack: its host, its map and its Going chat open on the shell's, so not from here.
                .navigationDestination(for: FeedCardItem.self) {
                    EventPage(item: $0, goingChat: false)
                        .environment(\.hostOpener, nil)
                        .environment(\.viewOnMap, nil)
                }
        }
        .interactiveDismissDisabled(saving)
        .presentationDragIndicator(.hidden)
        .onChange(of: pick) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self), let ui = UIImage(data: data) {
                    adjusting = await PhotoCrop.shrunk(ui)
                }
                pick = nil
            }
        }
        // Every picture is a circle (taste 2026-12-09): framed as the circle it shows in.
        .photoAdjust($adjusting, shape: .face) { cut in
            withAnimation(reduceMotion ? nil : Motion.smooth) {
                image = cut
                townPhoto = nil
            }
            back()
        }
    }

    private var madePrivate: Bool { isPrivate || alwaysPrivate == true }

    /// Back to the sheet's first page from Group photo.
    private func back() {
        if !path.isEmpty { path.removeLast() }
    }

    private var form: some View {
        ScrollView(showsIndicators: false) {
            let alike = StartGroupDraft.similar(to: draft.name, in: groups)
            VStack(alignment: .leading, spacing: 0) {
                photoButton
                    .frame(maxWidth: .infinity)
                    .padding(.top, Metric.photoTop)
                VStack(alignment: .leading, spacing: 0) {
                    nameField
                    townLine
                    if let limited {
                        footnote(limited)
                    }
                    if !alike.isEmpty {
                        header("Already in \(Town.everyday)").padding(.top, Metric.facesTop)
                        ForEach(alike) { GroupJoinRow(group: $0) }
                    }
                }
                .animation(reduceMotion ? nil : Motion.smooth, value: alike.map(\.id))
                aboutField
                    .padding(.top, Metric.cardGap)
                kindRow
                    .padding(.top, Metric.cardGap)
                privateRow
                    .padding(.top, Metric.cardGap)
                invitedRow
                    .padding(.top, Metric.facesTop)
            }
            .padding(.bottom, Metric.facesTop)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Hue.paper.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button(role: .close) { dismiss() }
                    .disabled(saving)
                    .accessibilityLabel("Close")
            }
            ToolbarItem(placement: .principal) {
                Text("Start a group")
                    .font(.display(18))
                    .foregroundStyle(Hue.ink)
                    .accessibilityAddTraits(.isHeader)
            }
            ToolbarItem(placement: .confirmationAction) {
                if saving {
                    ProgressView()
                } else {
                    Button(role: .confirm) {
                        Task { await create() }
                    } label: {
                        Image(systemName: "checkmark")
                            .font(.glyph(17, weight: .semibold))
                            .foregroundStyle(draft.ready ? Hue.onBrandDisc : Hue.surface)
                    }
                    // A tint on the role alone stays Apple's blue (2026-12-16): the ticket's fallback, as OnboardingNextBar.
                    .buttonStyle(.glassProminent)
                    .buttonBorderShape(.circle)
                    // Music's grey check until it's ready (mock 1a, measured #CDCDCB): disabled glass alone washes out.
                    .tint(draft.ready ? Hue.brandDisc : Hue.control)
                    .disabled(!draft.ready)
                    .accessibilityLabel("Create")
                }
            }
        }
        .onAppear {
            guard !opened else { return }
            opened = true
            #if DEBUG
            // `-start-group <name>`: typed and a photo picked, as nothing types on the simulator.
            if let name = LaunchFlags.value(.startGroup), draft.name.isEmpty {
                draft.name = name
                image = UIImage(named: "interest-fun-games.jpg")
                // `-group-invite`: Invite friends pushed inside the sheet, nothing sent.
                if LaunchFlags.value(.groupInvite) != nil { path.append(Step.invite) }
                // `-group-admin <state>` too: the sample Group's page in this sheet's own stack, once the sheet is up.
                if let sample = TownGroup.sampleForAdmin {
                    actions.read([sample])
                    Task {
                        try? await Task.sleep(for: .seconds(1.5))
                        path.append(sample)
                    }
                }
                return
            }
            #endif
            typing = .name
        }
    }

    /// The 180 pt circle with the yellow camera; a tap opens Group photo.
    private var photoButton: some View {
        Button {
            Haptics.selection()
            typing = nil
            path.append(Step.photo)
        } label: {
            ZStack(alignment: image == nil ? .center : .bottomTrailing) {
                Group {
                    if let image {
                        Image(uiImage: image).resizable().scaledToFill()
                    } else {
                        // Music's empty artwork, measured #F5F5F5 with a faint rim (mock kit .photo-pick .empty).
                        Hue.photoWell.overlay { Circle().strokeBorder(Hue.ink.opacity(0.08), lineWidth: 0.5) }
                    }
                }
                .frame(width: Metric.photo, height: Metric.photo)
                .clipShape(Circle())
                let side = image == nil ? Metric.camera : Metric.cameraTucked
                Image(systemName: "camera.fill")
                    .font(.glyph(image == nil ? Metric.cameraGlyph : Metric.cameraTuckedGlyph, weight: .medium))
                    .foregroundStyle(Hue.onBrandDisc)
                    .frame(width: side, height: side)
                    .background { YellowDiscStyle.lit(Circle()).meetupPillDepth(pressed: false, strength: 0.75) }
                    .padding(image == nil ? 0 : Metric.cameraEdge)
            }
            .frame(width: Metric.photo, height: Metric.photo)
            .contentShape(Circle())
        }
        // A photo that opens something takes the Picture press (taste 2026-12-02); the empty circle squishes.
        .buttonStyle(.press(image == nil ? .squish : .picture(corner: Metric.photo / 2)))
        .accessibilityLabel(image == nil ? "Add a photo" : "Change photo")
    }

    /// The name, centred over a hairline, and the Town under it.
    private var nameField: some View {
        TextField("Group name", text: $draft.name)
            .font(.display(26))
            .foregroundStyle(Hue.ink)
            .multilineTextAlignment(.center)
            .focused($typing, equals: .name)
            .submitLabel(.done)
            .textInputAutocapitalization(.words)
            .frame(height: Metric.name)
            .overlay(alignment: .bottom) {
                Hue.fieldRule.frame(height: 1 / displayScale)
            }
            .padding(.horizontal, Metric.side)
            .padding(.top, Metric.nameTop)
            .onChange(of: draft.name) { _, name in if name.count > 60 { draft.name = String(name.prefix(60)) } }
            // Not the check: it comes back in the spinner's place as the shake is asked for, so none played there
            // (BP app backlog 20). The reason shows under the name.
            .turnBackShake(failures: failures, shakes: !reduceMotion)
    }

    /// The mock's filled pin (its 24 pt drawing in a 14 pt box: 8.75 by 11.4) and the Town, 5 pt apart.
    private var townLine: some View {
        HStack(spacing: 5) {
            PinGlyph()
                .fill(style: FillStyle(eoFill: true))
                .frame(width: 8.75, height: 11.4)
                .accessibilityHidden(true)
            Text(Town.everyday)
        }
        .font(.sans(15))
        .foregroundStyle(Hue.inkSecondary)
        .frame(maxWidth: .infinity)
        .padding(.top, Metric.townTop)
    }

    private var aboutField: some View {
        TextField("About", text: $draft.about, axis: .vertical)
            .focused($typing, equals: .about)
            .font(.sans(17))
            .foregroundStyle(Hue.ink)
            .lineLimit(Metric.aboutLines...)
            .onChange(of: draft.about) { _, about in
                if about.count > StartGroupDraft.aboutMost { draft.about = String(about.prefix(StartGroupDraft.aboutMost)) }
            }
            .padding(Metric.aboutPad)
            .background(Hue.groupedFill, in: RoundedRectangle(cornerRadius: Metric.corner, style: .continuous))
            .padding(.horizontal, Metric.side)
    }

    /// Kind and its picks, in their own card; opens the Kind page.
    private var kindRow: some View {
        Button {
            Haptics.selection()
            typing = nil
            path.append(Step.kind)
        } label: {
            HStack(spacing: 8) {
                Text("Kind")
                    .foregroundStyle(Hue.ink)
                    .layoutPriority(1)
                Spacer(minLength: 8)
                Text(draft.kinds.joined(separator: ", "))
                    .foregroundStyle(Hue.inkSecondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
                Image(systemName: "chevron.right")
                    .font(.glyph(14, weight: .semibold))
                    .foregroundStyle(.tertiary)
            }
            .font(.sans(17))
            .padding(.horizontal, Metric.side)
            .frame(height: Metric.row)
            .background(Hue.groupedFill)
            .contentShape(Rectangle())
        }
        .buttonStyle(.press(.row))
        .clipShape(RoundedRectangle(cornerRadius: Metric.corner, style: .continuous))
        .padding(.horizontal, Metric.side)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Kind")
        .accessibilityValue(draft.kinds.joined(separator: ", "))
        .accessibilityAddTraits(.isButton)
    }

    /// Private in a grey card with Apple's green switch; one footnote under it.
    private var privateRow: some View {
        VStack(alignment: .leading, spacing: 0) {
            Toggle("Private", isOn: Binding { madePrivate } set: { isPrivate = $0 })
                .font(.sans(17))
                .foregroundStyle(Hue.ink)
                .disabled(alwaysPrivate == true)
                .padding(.horizontal, Metric.side)
                .frame(height: Metric.row)
                .background(Hue.groupedFill, in: RoundedRectangle(cornerRadius: Metric.corner, style: .continuous))
                .padding(.horizontal, Metric.side)
            footnote(alwaysPrivate == true ? "Groups started by teens are private." : "Only members see who's in and the chat.")
        }
        .task { alwaysPrivate = await CommunityAPI(.app).groupsAlwaysPrivate() }
    }

    /// Invited members: the picked friends' faces, each with an x, then Invite; it scrolls sideways when wider.
    private var invitedRow: some View {
        let people = book.friends.filter { invited.contains($0.id) }
        return VStack(alignment: .leading, spacing: 0) {
            header(people.isEmpty ? "Invited members" : "Invited members · \(people.count)")
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: Metric.faceGap) {
                    ForEach(people) { person in
                        InvitedFace(person: person, size: Metric.face) {
                            Haptics.selection()
                            _ = withAnimation(reduceMotion ? nil : Motion.smooth) { invited.remove(person.id) }
                        }
                    }
                    Button {
                        Haptics.selection()
                        typing = nil
                        path.append(Step.invite)
                    } label: {
                        VStack(spacing: Metric.faceName) {
                            Image(systemName: "plus")
                                .font(.glyph(Metric.plusGlyph, weight: .light))
                                .foregroundStyle(Hue.ink)
                                .frame(width: Metric.face, height: Metric.face)
                                .background(Hue.groupedFill, in: Circle())
                            Text("Invite").font(.sans(13)).foregroundStyle(Hue.ink)
                        }
                    }
                    .buttonStyle(.press(.squish))
                    .accessibilityLabel("Invite")
                }
                .padding(.horizontal, Metric.words)
                .padding(.top, 4)
            }
        }
    }

    /// Inter Tight 15 in the second ink, 16 pt into the cards: a header over them.
    private func header(_ text: String) -> some View {
        Text(text)
            .font(.displaySemi(15))
            .foregroundStyle(Hue.inkSecondary)
            .padding(.horizontal, Metric.words)
            .padding(.bottom, 8)
            .accessibilityAddTraits(.isHeader)
    }

    /// SF 15 in the second ink under a card.
    private func footnote(_ text: String) -> some View {
        Text(text)
            .font(.sans(15))
            .foregroundStyle(Hue.inkSecondary)
            .padding(.horizontal, Metric.words)
            .padding(.top, 8)
    }

    /// The photo first (its name carries the Group's id), then the Group and its checks without waiting, then the
    /// invites. A failure before the Group is made keeps everything as it was and shakes the name. A new id each try:
    /// a photo sent before a failed start is never sent again over itself.
    private func create() async {
        guard draft.ready, !saving else { return }
        typing = nil
        saving = true
        defer { saving = false }
        let api = CommunityAPI(.app)
        let id = UUID().uuidString.lowercased()
        let draft = draft
        let friends = Array(invited)
        do {
            var photo: URL?
            if let image, let jpeg = ProfileModel.coverJPEG(image) { photo = try await api.uploadGroupPhoto(jpeg, id: id) }
            let inviteFailed = try await StartGroupCreate.make {
                try await api.startGroup(id: id, name: draft.cleanName, kind: draft.kind, kind2: draft.kind2,
                                         about: draft.cleanAbout, photo: photo, isPrivate: madePrivate)
                Task { await api.checkNewGroup(id) }
            } invite: {
                if !friends.isEmpty { try await api.inviteToGroup(id, friends: friends) }
            }
            if let inviteFailed { Log.network("StartGroupSheet: \(id) made, its invites didn't go: \(inviteFailed)") }
            var group = TownGroup(id: id, name: draft.cleanName, kind: draft.kind,
                                  photos: photo.map { [PlacePicture(url: $0, kind: .photo)] } ?? [], memberCount: 1)
            group.kind2 = draft.kind2
            group.about = draft.cleanAbout.isEmpty ? nil : draft.cleanAbout
            group.joined = true
            group.status = .pending
            group.imageUrl = photo
            group.isPrivate = madePrivate
            group.alwaysPrivate = alwaysPrivate == true
            group.requests = 0
            // The switch's read never came: the server made it private whatever was sent, so ask it again.
            if alwaysPrivate == nil, await api.groupsAlwaysPrivate() == true {
                group.isPrivate = true
                group.alwaysPrivate = true
            }
            actions.read([group])
            Haptics.success()
            refresh()
            dismiss()
            started(group)
        } catch {
            Log.network("StartGroupSheet: couldn't start \(id): \(error)")
            Haptics.error()
            failures += 1
            // ponytail: the photo sent before a refused start stays in Storage, one small file a refusal.
            if "\(error)".contains("3 new groups a day") { limited = "You can start 3 groups a day." }
        }
    }

    /// Every list reads the Groups again, with the new one.
    private func refresh() {
        Task { await townGroups.read(fresh: true) }
    }
}
