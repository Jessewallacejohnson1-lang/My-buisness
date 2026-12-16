//
//  EditGroup.swift
//  Block Party — Edit group (BP app docs/plans/start-a-group, ticket 04; Figma frame 8, beside GroupMe's group
//  settings). The Admin opens it from the ••• on the Group page: Apple's sheet with Cancel, Edit group and Save over a
//  grouped form: photo and name, Kind, About, Private; Who can add events (Only me, Members I pick, All members); the
//  Admin row, which hands the Group to a member; and Close group. A new name, kind, About or photo goes through the
//  same two checks as a new Group before anyone sees it (`edit_group`, then moderate-post's `group` mode).
//  Since start-a-group 10 (Figma frame 5) it opens on the cover with Change cover, then the Card colour (six) and
//  Pinned, one message for the members (`set_group_look`), which land at once.
//

import SwiftUI
import PhotosUI

/// What the sheet holds, and the rules Save is held to.
nonisolated struct EditGroupDraft: Equatable {
    /// Who adds Events to the Group's Calendar (`clubs.events_by`).
    enum EventsBy: String, CaseIterable {
        case admin, picked, members

        var title: String {
            switch self {
            case .admin: "Only me"
            case .picked: "Members I pick"
            case .members: "All members"
            }
        }
    }

    var name: String
    /// Its Kinds, up to two in the order picked (`GroupKind`): the first is `kind`, the second `kind2`.
    var kinds: [String]
    var kind: String? { kinds.first }
    var kind2: String? { kinds.dropFirst().first }
    var about: String
    var isPrivate: Bool
    var eventsBy: EventsBy
    /// The members picked to add Events, by id.
    var editors: Set<String>
    /// A new photo was picked.
    var newPhoto = false
    /// The cards' colour and Pinned (start-a-group 10).
    var colour: GroupCardColour
    var pinned: String

    init(_ group: TownGroup, editors: Set<String>, look: GroupLook = GroupLook()) {
        colour = look.colour ?? .cream
        pinned = look.pinned ?? ""
        name = group.name
        kinds = [group.kind, group.kind2].compactMap { $0 }
        about = group.about ?? ""
        isPrivate = group.isPrivate
        eventsBy = group.eventsBy.flatMap(EventsBy.init(rawValue:)) ?? .admin
        self.editors = editors
    }

    /// The name as it is sent, and `start_group`'s rule for it (`edit_group` keeps the same).
    var cleanName: String { StartGroupDraft(name: name).cleanName }
    var ready: Bool { StartGroupDraft(name: name).ready }
    var cleanAbout: String { about.trimmingCharacters(in: .whitespacesAndNewlines) }
    var cleanPinned: String { pinned.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// As `set_group_look` saves it: a blank Pinned is none.
    var look: GroupLook { GroupLook(colour: colour, pinned: cleanPinned.isEmpty ? nil : cleanPinned) }

    /// The colour or Pinned changed: they land at once, with no check (only members see Pinned).
    func lookChanged(from start: EditGroupDraft) -> Bool { look != start.look }

    /// Anything `edit_group` saves changed.
    func groupChanged(from start: EditGroupDraft) -> Bool {
        needsCheck(from: start) || isPrivate != start.isPrivate || eventsBy != start.eventsBy || editors != start.editors
    }

    /// A change everyone would see: it waits on the two checks before it shows.
    func needsCheck(from start: EditGroupDraft) -> Bool {
        newPhoto || cleanName != start.cleanName || kinds != start.kinds || cleanAbout != start.cleanAbout
    }

    /// Save: something changed, and the name is one the server takes.
    func canSave(from start: EditGroupDraft) -> Bool {
        ready && (groupChanged(from: start) || lookChanged(from: start))
    }

    /// "Junie, Dale", "Junie, Dale and 2 more": the first names of the members picked; nil for none.
    static func pickedLine(_ names: [String]) -> String? {
        guard !names.isEmpty else { return nil }
        let first = names.prefix(2).map { $0.split(separator: " ").first.map(String.init) ?? $0 }.joined(separator: ", ")
        return names.count > 2 ? "\(first) and \(names.count - 2) more" : first
    }
}

#if DEBUG
extension TownGroup {
    /// `-group-admin <state>`'s sample: yours to run, or a member's (`member`; `private` and `waiting` are a private
    /// Group's and one still waiting on its checks).
    static var sampleForAdmin: TownGroup? {
        guard let state = LaunchFlags.value(.groupAdmin) else { return nil }
        var group = TownGroup(id: "sample-group", name: "Joetown Sewing Circle", kind: "Crafts",
                              photos: Bundle.main.url(forResource: "millstream-arts-festival", withExtension: "jpg")
                                  .map { [PlacePicture(url: $0, kind: .photo)] } ?? [], memberCount: 7)
        group.about = "We sew, mend and quilt together. Bring what you're working on."
        group.joined = true
        group.isPrivate = state == "private"
        if state == "waiting" { group.status = .pending }
        group.requests = ["member", "private", "waiting"].contains(state) ? nil : 0
        return group
    }
}
#endif

/// The member rows (start-a-group's frame 5): a 48 pt face, 17 pt name, 66 pt apart.
enum InviteMetric {
    static let face: CGFloat = 48
    static let row: CGFloat = 66
}

/// One member as the Admin's lists show them.
struct GroupMember: Identifiable, Hashable {
    let person: Neighbor
    var id: String { person.id }
}

struct EditGroupSheet: View {
    let group: TownGroup
    /// The cards' colour and Pinned as the page has them.
    var look = GroupLook()
    /// The Group as saved: the page shows it at once.
    let saved: (TownGroup) -> Void
    /// Handed to a member: you're no longer its Admin.
    let handedOver: () -> Void
    /// Closed: the page goes too.
    let closed: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(GroupsModel.self) private var groups

    @State private var start: EditGroupDraft
    @State private var draft: EditGroupDraft
    /// The members but you, longest in first; nil until read.
    @State private var members: [GroupMember]?
    @State private var image: UIImage?
    @State private var pick: PhotosPickerItem?
    @State private var adjusting: UIImage?
    @State private var saving = false
    @State private var failures = 0
    /// Why the checks held the edit back, under the name.
    @State private var held: String?
    @State private var closing = false
    @State private var path = NavigationPath()

    init(group: TownGroup, look: GroupLook = GroupLook(), saved: @escaping (TownGroup) -> Void,
         handedOver: @escaping () -> Void, closed: @escaping () -> Void) {
        self.group = group
        self.look = look
        self.saved = saved
        self.handedOver = handedOver
        self.closed = closed
        let draft = EditGroupDraft(group, editors: [], look: look)
        _start = State(initialValue: draft)
        _draft = State(initialValue: draft)
    }

    enum Metric {
        /// Mock frame 8: the picked members' faces, 26 pt, 8 pt over each other, under Members I pick, 28 pt further in.
        static let face: CGFloat = 26
        static let faceOverlap: CGFloat = 8
        static let subIndent: CGFloat = 28
        /// Frame 5: the cover 150 pt tall with 20 pt corners, Change cover a 32 pt pill 12 pt over its foot; the
        /// swatches 44 pt, 12 pt apart, the picked one ringed 3 pt in ink.
        static let cover: CGFloat = 150
        static let coverCorner: CGFloat = 20
        static let change: CGFloat = 32
        static let changeSide: CGFloat = 14
        static let changeBottom: CGFloat = 12
        static let swatch: CGFloat = 44
        static let swatchGap: CGFloat = 12
        static let swatchRing: CGFloat = 3
        static let pinnedMost = 280
    }

    /// Fixed on by who started the Group, never by who runs it now (`group_held`).
    private var alwaysPrivate: Bool { group.alwaysPrivate }

    private enum Route: Hashable { case about, kind, pick, admin }

    var body: some View {
        NavigationStack(path: $path) {
            form
                .navigationTitle("Edit group")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { dismiss() }.disabled(saving)
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        if saving {
                            ProgressView()
                        } else {
                            Button("Save") { Task { await save() } }
                                .fontWeight(.semibold)
                                .disabled(!draft.canSave(from: start))
                        }
                    }
                }
                .navigationDestination(for: Route.self) { route in
                    switch route {
                    case .about: AboutEditor(about: $draft.about)
                    case .kind: GroupKindPage(kinds: $draft.kinds, own: ownKinds)
                    case .pick: PickMembersPage(members: members ?? [], picked: $draft.editors)
                    case .admin: HandOverPage(group: group, members: members) { handOver() }
                    }
                }
                // The Kind page hides the bar, which turns the swipe back off.
                .background { SwipeBack().frame(width: 0, height: 0) }
        }
        .interactiveDismissDisabled(saving || draft != start)
        .task { await load() }
        .onChange(of: pick) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self), let ui = UIImage(data: data) {
                    adjusting = await PhotoCrop.shrunk(ui)
                }
                pick = nil
            }
        }
        .photoAdjust($adjusting, shape: .wide(GroupPage.Metric.heroAspect)) { cut in
            image = cut
            draft.newPhoto = true
        }
    }

    private var form: some View {
        Form {
            Section {
                PhotosPicker(selection: $pick, matching: .images, photoLibrary: .shared()) { cover }
                    .buttonStyle(.press(.squish))
                    .accessibilityLabel("Change cover")
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            }

            Section("Card colour") {
                swatches
            }

            Section("Pinned") {
                TextField("A message for the members", text: $draft.pinned, axis: .vertical)
                    .lineLimit(1...4)
                    .onChange(of: draft.pinned) { _, text in
                        if text.count > Metric.pinnedMost { draft.pinned = String(text.prefix(Metric.pinnedMost)) }
                    }
            }

            Section {
                HStack(spacing: 12) {
                    TextField("Group name", text: $draft.name)
                        .textInputAutocapitalization(.words)
                        .onChange(of: draft.name) { _, name in
                            held = nil
                            if name.count > 60 { draft.name = String(name.prefix(60)) }
                        }
                        // Not Save: it comes back in the spinner's place as the shake is asked for, so none played
                        // there (BP app backlog 20). The reason shows under the name.
                        .turnBackShake(failures: failures, shakes: !reduceMotion)
                }
                NavigationLink(value: Route.kind) {
                    LabeledContent("Kind", value: draft.kinds.isEmpty ? "None" : draft.kinds.joined(separator: ", "))
                }
                NavigationLink(value: Route.about) {
                    LabeledContent("About") {
                        Text(draft.cleanAbout.isEmpty ? "Add" : draft.cleanAbout).lineLimit(1)
                    }
                }
                Toggle(isOn: Binding { draft.isPrivate || alwaysPrivate } set: { draft.isPrivate = $0 }) {
                    Label("Private", systemImage: "lock")
                }
                .disabled(alwaysPrivate)
            } footer: {
                if let held {
                    Text(held.isEmpty ? "Couldn't check that. Try again." : held).foregroundStyle(Hue.ink)
                } else if alwaysPrivate {
                    Text("Groups started by teens are private.")
                }
            }

            Section("Who can add events") {
                ForEach(EditGroupDraft.EventsBy.allCases, id: \.self) { option in
                    Button {
                        Haptics.selection()
                        draft.eventsBy = option
                    } label: {
                        HStack {
                            Text(option.title).foregroundStyle(Hue.ink)
                            Spacer()
                            if draft.eventsBy == option {
                                Image(systemName: "checkmark").fontWeight(.semibold).foregroundStyle(Hue.ink)
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .accessibilityAddTraits(draft.eventsBy == option ? .isSelected : [])
                    if option == .picked, draft.eventsBy == .picked { pickedRow }
                }
            }

            Section {
                NavigationLink(value: Route.admin) {
                    LabeledContent("Admin", value: "You")
                }
            }

            Section {
                Button(role: .destructive) { closing = true } label: {
                    Text("Close group").frame(maxWidth: .infinity)
                }
                .confirmationDialog("Close this group?", isPresented: $closing, titleVisibility: .visible) {
                    Button("Close group", role: .destructive) { Task { await close() } }
                } message: {
                    Text("It leaves every list for everyone, and can't be opened again.")
                }
            }
        }
        .tint(Hue.ink)
        .disabled(saving)
    }

    /// The members picked, their faces and first names; opens the list to pick from.
    private var pickedRow: some View {
        let picked = (members ?? []).filter { draft.editors.contains($0.id) }
        return NavigationLink(value: Route.pick) {
            HStack(spacing: 10) {
                if !picked.isEmpty {
                    HStack(spacing: -Metric.faceOverlap) {
                        ForEach(picked.prefix(3)) { member in
                            Avatar(avatarUrl: member.person.avatarUrl, size: Metric.face)
                                .overlay { FaceShape().strokeBorder(Hue.surface, lineWidth: 2) }
                        }
                    }
                }
                Text(EditGroupDraft.pickedLine(picked.map(\.person.displayName)) ?? "No one yet")
                    .foregroundStyle(Hue.ink)
                    .lineLimit(1)
                Spacer(minLength: 0)
                Text(picked.isEmpty ? "Pick" : "Edit").foregroundStyle(Hue.inkSecondary)
            }
            .font(.sans(15))
        }
        .padding(.leading, Metric.subIndent)
        .disabled(members == nil)
    }

    /// Frame 5's cover: the Group's photo, wide, with Change cover over its foot.
    private var cover: some View {
        Group {
            if let image {
                Image(uiImage: image).resizable().scaledToFill()
            } else if let url = group.imageUrl ?? group.photos.first?.url {
                FeedCardURLPhoto(url: url, loadingFill: Hue.fill)
            } else {
                Image(systemName: "photo").font(.glyph(28)).foregroundStyle(Hue.inkSecondary)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: Metric.cover)
        .background(Hue.fill)
        .clipShape(RoundedRectangle(cornerRadius: Metric.coverCorner, style: .continuous))
        .overlay(alignment: .bottom) {
            Text("Change cover")
                .font(.sansSemibold(14))
                .foregroundStyle(.white)
                .padding(.horizontal, Metric.changeSide)
                .frame(height: Metric.change)
                .background(.black.opacity(0.55), in: Capsule())
                .padding(.bottom, Metric.changeBottom)
        }
        .contentShape(RoundedRectangle(cornerRadius: Metric.coverCorner, style: .continuous))
    }

    /// The six card colours; a tap picks one.
    private var swatches: some View {
        HStack(spacing: Metric.swatchGap) {
            ForEach(GroupCardColour.allCases) { colour in
                let on = draft.colour == colour
                Button {
                    Haptics.selection()
                    draft.colour = colour
                } label: {
                    Circle()
                        .fill(colour.fill)
                        .overlay {
                            Circle().strokeBorder(on ? Hue.ink : Hue.groupSwatchEdge, lineWidth: on ? Metric.swatchRing : 1)
                        }
                        .frame(width: Metric.swatch, height: Metric.swatch)
                }
                .buttonStyle(.press(.squish))
                .accessibilityLabel(colour.name)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .animation(reduceMotion ? nil : Motion.snappy, value: draft.colour)
    }

    /// The Group's own Kinds that aren't among the Kind page's chips (Veterans, Faith and service): kept as picked
    /// chips at the end of Community.
    private var ownKinds: [String] { GroupKind.own(start.kinds) }

    private func load() async {
        #if DEBUG
        // `-group-admin`: the sample neighbours as its members, two picked, with no read.
        if LaunchFlags.value(.groupAdmin) != nil {
            members = Neighbor.samples.prefix(8).map(GroupMember.init)
            start.editors = Set(Neighbor.samples.dropFirst(6).prefix(2).map(\.id))  // Junie and Dale, as the mock
            start.eventsBy = .picked
            draft = start
            switch LaunchFlags.value(.groupAdmin) {
            case "hand": path.append(Route.admin)
            case "close": closing = true
            default: break
            }
            return
        }
        #endif
        let api = CommunityAPI(.app)
        guard let read = try? await api.groupMembers(group.id) else { return }
        members = read.map { GroupMember(person: $0.person) }
        let picked = Set(read.filter(\.editor).map(\.person.id))
        // Picks read after a change was made still count as where it started.
        start.editors = picked
        draft.editors = draft.editors.union(picked)
    }

    /// Private and Who can add events land at once; a new name, kind, About or photo shows only once both checks say
    /// yes. A held edit keeps the sheet open with the reason under the name, and shakes the name.
    private func save() async {
        guard draft.canSave(from: start), !saving else { return }
        saving = true
        defer { saving = false }
        let api = CommunityAPI(.app)
        do {
            // The colour and Pinned land at once, with no check (start-a-group 10).
            if draft.lookChanged(from: start) {
                try await groups.saveLook(group.id, draft.look)
                start.colour = draft.colour
                start.pinned = draft.pinned
            }
            guard draft.groupChanged(from: start) else {
                Haptics.success()
                dismiss()
                return
            }
            var photo: URL?
            if draft.newPhoto, let image, let jpeg = ProfileModel.coverJPEG(image) {
                photo = try await api.uploadGroupEditPhoto(jpeg, id: group.id)
            }
            let checks = try await api.editGroup(group.id, draft, checks: draft.needsCheck(from: start),
                                                 editors: members == nil ? nil : draft.editors, photo: photo)
            var shown = group
            shown.isPrivate = draft.isPrivate || alwaysPrivate
            shown.eventsBy = draft.eventsBy.rawValue
            if checks, let reason = await api.checkGroupEdit(group.id) {
                saved(shown)
                start.isPrivate = draft.isPrivate
                start.eventsBy = draft.eventsBy
                start.editors = draft.editors
                held = reason
                Haptics.error()
                failures += 1
                return
            }
            shown.name = draft.cleanName
            shown.kind = draft.kind
            shown.kind2 = draft.kind2
            shown.about = draft.cleanAbout.isEmpty ? nil : draft.cleanAbout
            if let photo {
                shown.imageUrl = photo
                shown.photos = [PlacePicture(url: photo, kind: .photo)]
            }
            saved(shown)
            Haptics.success()
            dismiss()
        } catch {
            Log.network("EditGroupSheet: couldn't save \(group.id): \(error)")
            Haptics.error()
            failures += 1
        }
    }

    private func handOver() {
        dismiss()
        handedOver()
    }

    private func close() async {
        do {
            try await CommunityAPI(.app).closeGroup(group.id)
            Haptics.success()
            dismiss()
            closed()
        } catch {
            Log.network("EditGroupSheet: couldn't close \(group.id): \(error)")
            Haptics.error()
            failures += 1
        }
    }
}

/// About, a page of its own (mock frame 8's About row opens it).
private struct AboutEditor: View {
    @Binding var about: String

    var body: some View {
        Form {
            TextField("What the group does, when and where", text: $about, axis: .vertical)
                .lineLimit(6...)
                .onChange(of: about) { _, text in if text.count > 1000 { about = String(text.prefix(1000)) } }
        }
        .navigationTitle("About")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Members I pick: each member with a check.
private struct PickMembersPage: View {
    let members: [GroupMember]
    @Binding var picked: Set<String>

    var body: some View {
        List(members) { member in
            let on = picked.contains(member.id)
            Button {
                Haptics.selection()
                if on { picked.remove(member.id) } else { picked.insert(member.id) }
            } label: {
                HStack(spacing: 12) {
                    Avatar(avatarUrl: member.person.avatarUrl, size: InviteMetric.face, outlined: true)
                    Text(member.person.displayName).foregroundStyle(Hue.ink).lineLimit(1)
                    Spacer(minLength: 0)
                    Image(systemName: on ? "checkmark.circle.fill" : "circle")
                        .font(.glyph(22, weight: .light))
                        .foregroundStyle(on ? Hue.ink : Hue.inkSecondary)
                        .contentTransition(.symbolEffect(.replace))
                }
                .contentShape(Rectangle())
            }
            .accessibilityLabel(member.person.displayName)
            .accessibilityAddTraits(on ? .isSelected : [])
        }
        .navigationTitle("Members I pick")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// The Admin row's page: you, then the members; a tap asks, and a yes makes them the Admin.
private struct HandOverPage: View {
    let group: TownGroup
    let members: [GroupMember]?
    let done: () -> Void

    @State private var asking: GroupMember?
    @State private var failures = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        List {
            Section {
                LabeledContent("You", value: "Admin")
            }
            Section("Make a member the Admin") {
                if let members {
                    if members.isEmpty {
                        Text("No other members yet.").foregroundStyle(Hue.inkSecondary)
                    }
                    ForEach(members) { member in
                        Button { asking = member } label: {
                            HStack(spacing: 12) {
                                Avatar(avatarUrl: member.person.avatarUrl, size: InviteMetric.face, outlined: true)
                                Text(member.person.displayName).foregroundStyle(Hue.ink).lineLimit(1)
                            }
                        }
                    }
                } else {
                    LoadingRows()
                }
            }
        }
        .turnBackShake(failures: failures, shakes: !reduceMotion)
        .navigationTitle("Admin")
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog(asking.map { "Make \($0.person.firstName) the Admin?" } ?? "",
                            isPresented: Binding { asking != nil } set: { if !$0 { asking = nil } },
                            titleVisibility: .visible, presenting: asking) { member in
            Button("Make \(member.person.firstName) the Admin") { Task { await handOver(member) } }
        } message: { _ in
            Text("They'll edit, run and close the group. You stay a member.")
        }
        #if DEBUG
        .task { if LaunchFlags.value(.groupAdmin) == "hand", let first = members?.first { asking = first } }
        #endif
    }

    private func handOver(_ member: GroupMember) async {
        #if DEBUG
        if LaunchFlags.value(.groupAdmin) != nil { return done() }
        #endif
        do {
            try await CommunityAPI(.app).handOverGroup(group.id, to: member.id)
            Haptics.success()
            done()
        } catch {
            Log.network("HandOverPage: couldn't hand \(group.id) to \(member.id): \(error)")
            Haptics.error()
            failures += 1
        }
    }
}
