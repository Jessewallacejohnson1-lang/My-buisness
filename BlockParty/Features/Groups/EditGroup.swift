//
//  EditGroup.swift
//  Block Party — Edit group (BP app docs/plans/start-a-group, ticket 04; Figma frame 8, beside GroupMe's group
//  settings). The Admin opens it from the ••• on the Group page: Apple's sheet with Cancel, Edit group and Save over a
//  grouped form: photo and name, Kind, About, Private; Who can add events (Only me, Members I pick, All members); the
//  Admin row, which hands the Group to a member; and Close group. A new name, kind, About or photo goes through the
//  same two checks as a new Group before anyone sees it (`edit_group`, then moderate-post's `group` mode).
//  Since start-a-group 10 (Figma frame 5) it opens on the cover with Change cover; the Card colour and Pinned left with
//  the Group page's cards (start-a-group 13), and a new photo is cropped round, as the page shows it.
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

    init(_ group: TownGroup, editors: Set<String>) {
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
        ready && groupChanged(from: start)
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
    /// Group's and one still waiting on its checks), or someone's outside it (`outsider` a public one, `asker` a private
    /// one); `requests` yours, private, with 2 asks waiting; `chat`, `chat-empty` and `teen` a member's.
    static var sampleForAdmin: TownGroup? { LaunchFlags.value(.groupAdmin).map(sample(admin:)) }

    static func sample(admin state: String) -> TownGroup {
        var group = TownGroup(id: "sample-group", name: "Joetown Sewing Circle", kind: "Crafts",
                              photos: Bundle.main.url(forResource: "millstream-arts-festival", withExtension: "jpg")
                                  .map { [PlacePicture(url: $0, kind: .photo)] } ?? [], memberCount: 7)
        group.kind2 = "Making friends"
        group.created = "2026-12-16T18:00:00Z"
        group.about = "We sew, mend and quilt together. Bring what you're working on."
        group.joined = !["outsider", "asker"].contains(state)
        group.isPrivate = ["private", "asker", "requests"].contains(state)
        if state == "waiting" { group.status = .pending }
        // `chat-empty`: started today at 9:40 AM, for its tab's start line (start-a-group 14).
        if state == "chat-empty", let started = Calendar.current.date(bySettingHour: 9, minute: 40, second: 0, of: .now) {
            group.created = ISO8601DateFormatter().string(from: started)
        }
        group.requests = ["member", "private", "waiting", "outsider", "asker", "chat", "chat-empty", "chat-long", "teen"].contains(state) ? nil
            : state == "requests" ? 2 : 0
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
    /// The Group as saved: the page shows it at once.
    let saved: (TownGroup) -> Void
    /// Handed to a member: you're no longer its Admin.
    let handedOver: () -> Void
    /// Closed: the page goes too.
    let closed: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var start: EditGroupDraft
    @State private var draft: EditGroupDraft
    /// The members but you, longest in first; nil until read.
    @State private var members: [GroupMember]?
    /// The members' last read failed (break-it 15).
    @State private var membersFailed = false
    @State private var image: UIImage?
    @State private var pick: PhotosPickerItem?
    @State private var adjusting: UIImage?
    /// Why the checks held the edit back, under the name.
    @State private var held: String?
    @State private var closing = false
    @State private var path = NavigationPath()

    init(group: TownGroup, saved: @escaping (TownGroup) -> Void, handedOver: @escaping () -> Void,
         closed: @escaping () -> Void) {
        self.group = group
        self.saved = saved
        self.handedOver = handedOver
        self.closed = closed
        let draft = EditGroupDraft(group, editors: [])
        _start = State(initialValue: draft)
        _draft = State(initialValue: draft)
    }

    enum Metric {
        /// Mock frame 8: the picked members' faces, 26 pt, 8 pt over each other, under Members I pick, 28 pt further in.
        static let face: CGFloat = 26
        static let faceOverlap: CGFloat = 8
        static let subIndent: CGFloat = 28
        /// From a row's words to its arrow, as the list's own.
        static let arrowGap: CGFloat = 12
        /// Frame 5: the cover 150 pt tall with 20 pt corners, Change cover a 32 pt pill 12 pt over its foot.
        static let cover: CGFloat = 150
        static let coverCorner: CGFloat = 20
        static let change: CGFloat = 32
        static let changeSide: CGFloat = 14
        static let changeBottom: CGFloat = 12
    }

    /// Fixed on by who started the Group, never by who runs it now (`group_held`).
    private var alwaysPrivate: Bool { group.alwaysPrivate }

    private enum Route: Hashable { case about, kind, pick, admin }

    var body: some View {
        NavigationStack(path: $path) {
            form
                .editSheet("Edit group", changed: draft != start, canSave: draft.canSave(from: start)) {
                    try await save()
                }
                .navigationDestination(for: Route.self) { route in
                    switch route {
                    case .about: AboutEditor(about: $draft.about)
                    case .kind: GroupKindPage(kinds: $draft.kinds, own: ownKinds)
                    case .pick: PickMembersPage(members: members ?? [], picked: $draft.editors)
                    case .admin: HandOverPage(group: group, members: members, failed: membersFailed, retry: load) { handOver() }
                    }
                }
                // The Kind page hides the bar, which turns the swipe back off.
                .background { SwipeBack().frame(width: 0, height: 0) }
        }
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
        .photoAdjust($adjusting, shape: .face) { cut in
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

            Section {
                TextField("Group name", text: $draft.name)
                    .textInputAutocapitalization(.words)
                    .onChange(of: draft.name) { _, name in
                        held = nil
                        if name.count > 60 { draft.name = String(name.prefix(60)) }
                    }
            } footer: {
                if let held {
                    Text(held.isEmpty ? "Couldn't check that. Try again." : held).foregroundStyle(Hue.ink)
                }
            }
            .listRowBackground(Hue.groupedFill)

            // Kind, About and Private each in their own capsule, as Start a group's (break-it 48, pick A).
            Section {
                opens(.kind) {
                    LabeledContent("Kind", value: draft.kinds.isEmpty ? "None" : draft.kinds.joined(separator: ", "))
                }
            }
            .listRowBackground(Hue.groupedFill)

            Section {
                opens(.about) {
                    LabeledContent("About") {
                        Text(draft.cleanAbout.isEmpty ? "Add" : draft.cleanAbout).lineLimit(1)
                    }
                }
            }
            .listRowBackground(Hue.groupedFill)

            Section {
                // Start a group's switch: no lock.
                Toggle("Private", isOn: Binding { draft.isPrivate || alwaysPrivate } set: { draft.isPrivate = $0 })
                    .tint(Hue.switchOn)
                    .disabled(alwaysPrivate)
            } footer: {
                if alwaysPrivate { Text("Groups started by teens are private.") }
            }
            .listRowBackground(Hue.groupedFill)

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
                    .buttonStyle(.press(.dim))
                    .accessibilityAddTraits(draft.eventsBy == option ? .isSelected : [])
                    if option == .picked, draft.eventsBy == .picked { pickedRow }
                }
            }
            .listRowBackground(Hue.groupedFill)

            Section {
                opens(.admin) {
                    LabeledContent("Admin", value: "You")
                }
            }
            .listRowBackground(Hue.groupedFill)

            Section {
                Button(role: .destructive) { closing = true } label: {
                    Text("Close group").foregroundStyle(.red).frame(maxWidth: .infinity).contentShape(Rectangle())
                }
                .buttonStyle(.press(.dim))
                .confirmationDialog("Close this group?", isPresented: $closing, titleVisibility: .visible) {
                    Button("Close group", role: .destructive) { Task { await close() } }
                } message: {
                    Text("It leaves every list for everyone, and can't be opened again.")
                }
            }
            .listRowBackground(Hue.groupedFill)
        }
        .tint(Hue.ink)
        // Start a group's look (break-it 48, pick A): grey cards on the app's white, its gap between them.
        .listSectionSpacing(StartGroupSheet.Metric.cardGap)
        .scrollContentBackground(.hidden)
        .background(Hue.paper.ignoresSafeArea())
    }

    /// A row that opens a page. The capsules' own fill hides the grey a list puts on a pressed link, and a link in a
    /// list never tells its style it's down, so the row is a button that dims, with the list's own arrow drawn.
    private func opens(_ route: Route, @ViewBuilder row: () -> some View) -> some View {
        Button { path.append(route) } label: {
            HStack(spacing: Metric.arrowGap) {
                row().frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.forward")
                    .font(.sansSemibold(14))
                    .foregroundStyle(Color(.tertiaryLabel))
                    .accessibilityHidden(true)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.press(.dim))
    }

    /// The members picked, their faces and first names; opens the list to pick from.
    private var pickedRow: some View {
        let picked = (members ?? []).filter { draft.editors.contains($0.id) }
        return opens(.pick) {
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
            } else {
                PhotoOr(group.imageUrl ?? group.photos.first?.url, loadingFill: Hue.fill) {
                    Image(systemName: "photo").font(.glyph(28)).foregroundStyle(Hue.inkSecondary)
                }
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
        guard let read = try? await api.groupMembers(group.id) else { membersFailed = members == nil; return }
        membersFailed = false
        members = read.map { GroupMember(person: $0.person) }
        let picked = Set(read.filter(\.editor).map(\.person.id))
        // Picks read after a change was made still count as where it started.
        start.editors = picked
        draft.editors = draft.editors.union(picked)
    }

    /// Private and Who can add events land at once; a new name, kind, About or photo shows only once both checks say
    /// yes. A held edit keeps the sheet open with the reason under the name; the shell shakes the check.
    private func save() async throws {
        guard draft.canSave(from: start) else { return }
        let api = CommunityAPI(.app)
        do {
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
                throw EditSheetRefused(reason: reason.isEmpty ? "Couldn't check that. Try again." : reason)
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
            throw error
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
    let failed: Bool
    let retry: () async -> Void
    let done: () -> Void

    @State private var asking: GroupMember?
    @State private var failures = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        List {
            Section {
                LabeledContent("You", value: "Admin")
            }
            if members == nil, failed {
                // No members to pick from: the whole note, under your row (Jesse, 2026-12-26).
                PageNote.failed(retry: retry)
                    .padding(.top, PageNoteMetric.inline)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
            } else {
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
