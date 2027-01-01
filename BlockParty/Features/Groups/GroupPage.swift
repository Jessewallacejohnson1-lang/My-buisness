//
//  GroupPage.swift
//  Block Party — a group's own page (BP app docs/plans/rsvp-and-groups, ticket 05), pushed onto the shell's stack like
//  the Event page. Since start-a-group 13 (mock `references/start-a-group-lex/r2/` 5, Jesse's "yes to all three",
//  2026-12-16) it is Messages' group details in Block Party's look: Apple's glass back and ••• on white; the Group's
//  picture in an 80 pt circle over a soft wash of it, its name in Apple's bold, the town, Private and its Kinds; for those
//  inside, the round Chat, yellow Invite and Event buttons and Details | Group chat; then grey cards for Coming up, About,
//  Members and Join requests (Coming up first and the name's font: start-a-group 15, Jesse, 2026-12-31).
//  The Group chat is a tab (start-a-group 14, mock 6): the head shrinks to the small
//  picture, the name in a glass capsule and the tabs, and the thread scrolls under it; Messages keeps the full chat. Anyone outside keeps Meetup's charcoal Join group (or Ask to join) at the bottom,
//  which joins in one tap (`RealLifeActions`).
//
//  PRODUCT RULE: never a zero count or a placeholder. Every row is absent when its data is.
//

import SwiftUI

struct GroupPage: View {
    /// As opened, until the Groups have it; the last of it once it leaves them (closed, or left while waiting on
    /// its checks), so the page shows that as it goes.
    @State private var opened: TownGroup
    /// False inside Start a group's sheet, whose stack can't open the chat (as the map's Event page's Going chat).
    private let groupChat: Bool
    /// Pushed from its chat's bar: its Group chat tab goes back to that chat, so only one thread is ever alive.
    private let fromChat: Bool
    /// Opened from the Review queue (BP app break-it 16): a waiting Group the Groups never list for its reviewer, so
    /// the page stays open when they are read.
    private let reviewing: Bool

    init(group: TownGroup, groupChat: Bool = true, fromChat: Bool = false, reviewing: Bool = false) {
        _opened = State(initialValue: group)
        self.groupChat = groupChat
        self.fromChat = fromChat
        self.reviewing = reviewing
    }

    enum Tab { case details, chat }
    @State private var tab = Tab.details
    /// The Group chat tab's chat, kept from its first open for as long as this page is: its thread, typed words and
    /// anything unsent stay while Details shows (start-a-group 14).
    @State private var chatKept = false
    /// "Leave this chat?" from the ••• while the chat tab is up, and its Leave, for the chat to act on.
    @State private var askingLeaveChat = false
    @State private var leavingChat = false
    /// "Block Marlene?" from the ••• for a message held in the chat tab, and its Block, for the chat to act on.
    @State private var blockingInChat: Neighbor?
    @State private var blockedInChat: Neighbor?
    /// Whether the chat shows for you, and its birthday ask (`ChatGate`, as an Event's Going chat row).
    @State private var gate = ChatGate()
    @Environment(ChatBook.self) private var chats: ChatBook?
    /// Details comes back at its top.
    @State private var position = ScrollPosition(edge: .top)
    /// The picture and the tabs, between the big head and the small.
    @Namespace private var heads

    /// The Groups' copy (an Admin's edit, a status its checks set, shown here and in every list at once), else as
    /// opened.
    private var group: TownGroup { groups.group(opened.id) ?? opened }
    @Environment(GroupsModel.self) private var groups

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.openURL) private var openURL
    /// Being in the group, shared with every screen that shows it (`RealLifeActions`).
    @Environment(RealLifeActions.self) private var actions
    /// `actions.memberFailureCount` at the last tap: a tap mid-shake stills it (as `RSVPArea`'s).
    @State private var tappedAt = 0
    /// The Calendar (start-a-group 05): the Group's Events (`get_group_events`), its get-togethers 4 months ahead,
    /// whether you may add, its rule and the Events its Admin may take off (`get_group_calendar`).
    @State private var events: [FeedCardItem] = []
    @State private var calendar = GroupCalendar.Read()
    /// `get_group_calendar` has answered, so When you meet opens on its rule, not blank (BP app backlog 20).
    @State private var calendarRead = false
    /// Both of its reads have answered; until then the Calendar's page reads again as it opens (BP app break-it 54).
    @State private var calendarWhole = false
    @State private var newEvent = false
    /// The day New event opens on: a day on Coming up's week, or today from Plan an Event; nil for its usual time.
    @State private var newEventDay: Date?
    @State private var settingMeets = false
    /// An Event or a person opens on the stack this page is on: the shell's (architecture.md, The shell), or Start a
    /// group's sheet's.
    @Environment(\.hostOpener) private var opener
    /// The shell, for your own Profile, pushed on this page's stack (you-tab 17).
    @Environment(Opener.self) private var shell: Opener?
    @Environment(SearchModel.self) private var search
    @Environment(ProfileModel.self) private var profile
    /// The Admin's waiting asks on a private Group (start-a-group 03).
    @State private var waiting: Int?
    @State private var showingRequests = false
    /// Edit group, the Admin's, from the ••• (start-a-group 04).
    @State private var editing = false
    /// Leave group? on a Group that asks first (`TownGroup.asksToLeave`).
    @State private var leaving = false
    /// Invite friends, the yellow Invite's sheet.
    @State private var inviting = false
    /// The Calendar's page, from a Coming up row.
    @State private var showingCalendar = false
    /// The week's day a tap opened the Calendar on; nil for a row, which opens on the next plan.
    @State private var calendarDay: Date?
    /// The faces under Members (`get_group_faces`): none until read, and none for anyone not inside the Group.
    @State private var faces = GroupFaces()
    /// The page has scrolled: Apple's soft edge comes in under the glass circles, as the mock's.
    @State private var scrolled = false
    @State private var scrollY: CGFloat = 0

    /// A private Group you aren't in: Ask to join, and none of its time, place, members or chat.
    private var locked: Bool { group.locked(member: actions.member(group).isMember) }

    /// One still waiting on its checks that you left: nothing here to join or ask for, and no longer yours to see.
    private var shut: Bool {
        group.status == .pending && !group.isAdmin && group.invitedBy == nil && !actions.member(group).isMember
    }

    /// In it, or running it: the round buttons, Details | Group chat and Members are only for them.
    private var inside: Bool { (actions.member(group).isMember || group.isAdmin) && group.status != .rejected }

    /// The chat's own rule (`ChatGate`): in it, not locked, not hidden, not an ask on a phone too young. A Group still
    /// on its checks has no chat yet (`get_group_chat` says none until it's approved): its tab shows those inside the
    /// wait line.
    private var chatShows: Bool {
        guard groupChat, !locked else { return false }
        if group.status == .pending { return inside }
        return gate.shows(listed: chats?.chat(forGroup: group.id), isIn: actions.member(group).isMember && group.status != .rejected)
    }

    /// The Group chat tab is up.
    private var onChat: Bool { tab == .chat && chatShows }

    /// The mock's sizes (`references/start-a-group-lex/r2/kit.css`), 1 pt to its px on the 402 pt phone. Measured from
    /// Messages' group details (messages-1 to 3) there.
    enum Metric {
        /// The old hero's ratio, kept for the Town's and a school's pages, which share it.
        static let heroAspect: CGFloat = 420.0 / 256.0
        /// The old Coming up's rows, kept by You's Coming up: a 64 pt date tile with 12 pt corners, the words 12 pt
        /// beside it, rows 12 pt apart.
        static let tile: CGFloat = 64
        static let tileCorner: CGFloat = 12
        static let rowGap: CGFloat = 12
        static let rowTop: CGFloat = 12
        static let sectionTop: CGFloat = 24
        /// Join group, as Meetup's measures off its iOS screen at 3x: 54 pt tall, 24 pt in from each
        /// side, its bottom 35 pt above the screen's (1 pt over the 34 pt home-bar inset; Jesse took
        /// Meetup's own spot over the Figma page's 74 pt, 2026-10-18). The page fades to paper under
        /// it from 23 pt above its top, as under the Event page's bar.
        static let pillHeight: CGFloat = 54
        static let pillSide: CGFloat = 24
        static let pillBottom: CGFloat = 1
        static let fadeAbovePill: CGFloat = 23

        /// The glass back and •••' room (`TopButton`), the picture 5 pt under the status bar.
        static let circle: CGFloat = 44
        static let side: CGFloat = 16
        static let barTop: CGFloat = 5
        /// The picture, the name 14 pt under it in Apple's Bold 28, the line 6 pt under that, the Kinds 12 pt under that.
        static let picture: CGFloat = 80
        static let name: CGFloat = 28
        static let nameTop: CGFloat = 14
        static let nameSide: CGFloat = 24
        static let metaTop: CGFloat = 6
        static let kindsTop: CGFloat = 12
        static let kind: CGFloat = 30
        static let kindPad: CGFloat = 13
        static let kindGap: CGFloat = 8
        /// The wash: the picture blurred behind the top, 380 pt tall and 40 pt past each side, fading out from 30%.
        static let wash: CGFloat = 380
        static let washSide: CGFloat = 40
        static let washBlur: CGFloat = 48
        static let washSaturation: Double = 1.8
        static let washOpacity: Double = 0.28
        static let washSolid: CGFloat = 0.3
        /// Round buttons: 48 pt, 20 pt apart, 18 pt under the Kinds, the label 6 pt under in Inter Tight 12.
        static let action: CGFloat = 48
        static let actionGap: CGFloat = 20
        static let actionsTop: CGFloat = 18
        static let actionLabel: CGFloat = 6
        /// Details | Group chat: 34 pt capsules 16 pt wide at the sides, 14 pt apart, 22 pt under the buttons, an 8 pt
        /// dot; the first section 26 pt under them.
        static let segment: CGFloat = 34
        static let segmentPad: CGFloat = 16
        static let segmentGap: CGFloat = 14
        static let segmentTop: CGFloat = 22
        static let dot: CGFloat = 8
        static let firstSection: CGFloat = 26
        /// Grey cards 16 pt in with 26 pt corners; their words 16 pt in (32 from the phone's side), sections 28 pt apart,
        /// a header 8 pt over its card.
        static let corner: CGFloat = 26
        static let words: CGFloat = 32
        static let section: CGFloat = 28
        static let headerBottom: CGFloat = 8
        static let row: CGFloat = 52
        static let aboutPad = EdgeInsets(top: 13, leading: 16, bottom: 14, trailing: 16)
        static let startedTop: CGFloat = 8
        static let creditTop: CGFloat = 4
        /// Coming up: the white date tile 52 pt with 12 pt corners, the words 12 pt beside it. The row's 10 pt over and
        /// under is PICKED (the mock draws no row).
        static let dateTile: CGFloat = 52
        static let dateTileCorner: CGFloat = 12
        static let planRowPad: CGFloat = 10
        static let rows = 3
        /// The week: 38 pt days, the weekday 6 pt over each, 12 pt over and 14 under, 8 pt in. Over the rows it is 10 pt
        /// under, with a 6 pt dot 3 pt under each day that has something on.
        static let day: CGFloat = 38
        static let weekDot: CGFloat = 6
        static let weekDotTop: CGFloat = 3
        static let weekBottom: CGFloat = 14
        static let weekOverRows: CGFloat = 10
        static let planIcon: CGFloat = 30
        /// Members: 3 columns of 110 pt, 16 pt apart, 90 pt circles, the name 7 pt under, rows 18 pt apart, 4 pt under
        /// the header; 6 faces, then Invite; the invited at 55%.
        static let face: CGFloat = 90
        static let faceColumn: CGFloat = 110
        static let faceColumnGap: CGFloat = 16
        static let faceRowGap: CGFloat = 18
        static let faceName: CGFloat = 7
        static let facesTop: CGFloat = 4
        static let faces = 6
        static let invited: Double = 0.55
        static let joinRequestsTop: CGFloat = 26
        static let bottom: CGFloat = 40
        /// The Group chat tab's small head (mock 6, from messages-4): the picture 56 pt, its top 4 pt over the circles',
        /// the name in Apple's Bold 17 in a 34 pt glass capsule 16 pt in, over the picture's foot by 6 pt, the tabs 14 pt
        /// under. Scrolled to its oldest, the thread's first stamp has its letters 24 pt under the tabs, as messages-4's
        /// under its capsule (71 px at 3x): about 3 pt of the stamp's line over them, then its own 22 pt and the thread's
        /// 8 pt, so the bar ends 9 pt over the tabs' foot. The wash behind it at 16%.
        static let smallPicture: CGFloat = 56
        static let smallTop: CGFloat = barTop - 4
        static let capsule: CGFloat = 34
        static let capsuleName: CGFloat = 17
        static let capsulePad: CGFloat = 16
        static let capsuleOverlap: CGFloat = 6
        static let smallTabsTop: CGFloat = 14
        static let smallBottom: CGFloat = 24 - 3 - ChatMetric.stampTop - ChatMetric.threadY
        static let chatWash: Double = 0.16
    }

    var body: some View {
        // Each part a `PagePart`: built in one go with the page, they ran past the iPhone's stack (BP app backlog 136).
        // What comes and goes as you join or leave isn't one, so it keeps its last look as it leaves; the chat tab is
        // an `AnyView`, which keeps its long type out of the page's.
        ZStack {
            PagePart { detailsTab }
                .opacity(onChat ? 0 : 1)
                .allowsHitTesting(!onChat)
                .accessibilityHidden(onChat)
            if chatKept, chatShows {
                AnyView(chatTab)
                    .opacity(onChat ? 1 : 0)
                    .allowsHitTesting(onChat)
                    .accessibilityHidden(!onChat)
                    .transition(.opacity)
            }
        }
        // Over both tabs, so they hold still while the page under them cross-fades.
        .overlay(alignment: .top) {
            PagePart { topBar }
                .accessibilityElement(children: .contain)
                .accessibilitySortPriority(1)
        }
        .background(alignment: .top) { PagePart { wash } }
        .background(Hue.paper.ignoresSafeArea())
        .accessibilityElement(children: .contain)
        .animation(Motion.smooth, value: actions.canAct)
        .animation(reduceMotion ? nil : Motion.smooth, value: shut)
        .animation(.easeInOut(duration: reduceMotion ? 0.15 : RealLifeActions.flip), value: inside)
        // Hidden, never `navigationBarBackButtonHidden`: `SwipeBack` (RootView) keeps the swipe.
        .toolbar(.hidden, for: .navigationBar)
        // A failed join shakes and buzzes only while the page is open.
        .onAppear { actions.pageOpened(group.id) }
        .onDisappear { actions.pageClosed(group.id) }
        .task(id: group.id) { await loadCalendar() }
        .task(id: "\(group.id)|\(inside)") { await loadFaces() }
        .task(id: actions.member(group).isMember) { await loadGate() }
        .sheet(isPresented: $gate.asking) {
            if let chats {
                ChatBirthday(chats: chats) { saved in
                    Task { if await gate.asked(saved: saved, chats, access: groupAccess) { switchTab(.chat) } }
                }
            }
        }
        .navigationDestination(isPresented: $showingRequests) {
            JoinRequestsPage(group: group, waiting: Binding { waiting ?? 0 } set: { waiting = $0 })
        }
        .sheet(isPresented: $editing) {
            EditGroupSheet(group: group) { groups.saved($0) } handedOver: {
                var handed = group
                handed.requests = nil
                groups.saved(handed)
            } closed: {
                opened = group
                groups.closed(group.id)
                dismiss()
            }
        }
        .navigationDestination(isPresented: $showingCalendar) { PagePart { calendarPage } }
        .sheet(isPresented: $inviting) {
            GroupInviteSheet(group: group, members: actions.member(group).count, inGroup: Set(faces.friendsIn.map { $0.lowercased() }))
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $newEvent, onDismiss: { newEventDay = nil }) {
            NewPostSheet(places: places, me: profile, onShared: {
                HelloInbox.shared.add(.posted($0))
                Task { await loadCalendar() }
            }, group: group, day: newEventDay)
            .presentationDragIndicator(.visible)
        }
        // Left while still waiting on its checks, and the Groups were read again without it.
        .onChange(of: groups.all?.contains { $0.id == opened.id }) { _, listed in
            if listed == false, shut, !reviewing { dismiss() }
        }
        #if DEBUG
        // `-group-admin edit|hand|close`: Edit group open at launch.
        .task { if ["edit", "hand", "close"].contains(LaunchFlags.value(.groupAdmin) ?? "") { editing = true } }
        // `-group-admin event|meets`: the Calendar's page with New event (the Group as host) or Add when you meet open
        // over it at launch; `calendar` the page alone; `invite` Invite friends open; `chat|chat-empty` the chat tab.
        .task {
            switch LaunchFlags.value(.groupAdmin) {
            case "event": showingCalendar = true; newEvent = true
            case "meets": showingCalendar = true; setMeets()
            case "calendar": showingCalendar = true
            case "invite": inviting = true
            // `chat|chat-empty`: the Group chat tab up at launch (start-a-group 14).
            case "chat", "chat-empty", "chat-long": tab = .chat; chatKept = true
            default: break
            }
        }
        #endif
    }

    private var detailsTab: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 0) {
                PagePart { head }
                if inside {
                    roundButtons
                        .transition(.opacity)
                }
                PagePart { details }
            }
            // On the circles' line: the bar's height back, so the picture sits between them, not under them.
            .padding(.top, -(Metric.barTop + Metric.circle))
            .padding(.bottom, Metric.bottom)
            .frame(maxWidth: .infinity)
        }
        .scrollPosition($position)
        .onScrollGeometryChange(for: CGFloat.self) { $0.contentOffset.y + $0.contentInsets.top } action: { _, y in
            scrollY = y
            if (y > EventPage.Metric.scrolledAfter) != scrolled { scrolled.toggle() }
        }
        .scrollEdgeEffectStyle(.soft, for: .top)
        .scrollEdgeEffectHidden(!scrolled, for: .top)
        // The circles' room: they float over both tabs (`body`), and Apple's soft edge comes in under them.
        .safeAreaBar(edge: .top, spacing: 0) {
            Color.clear.frame(height: Metric.barTop + Metric.circle)
        }
        // An inset, so the page scrolls under the pill and its last line stops clear of it. Only for someone who may
        // act and isn't in: once you join, it leaves the way it came and the round buttons fade in.
        .safeAreaInset(edge: .bottom, spacing: 0) {
            // A turned-down Group has nothing to join (start-a-group 02).
            if actions.canAct, group.status != .rejected, !shut, !inside {
                joinBar
                    .transition(reduceMotion ? .opacity : .move(edge: .bottom))
            }
        }
    }

    // MARK: The Group chat tab

    /// The thread under the small head, as Messages' (messages-4): it scrolls under the head with Apple's soft edge. A
    /// Group still on its checks has no chat yet: a line in the hello's place, and no composer, since a send would fail.
    private var chatTab: some View {
        Group {
            if group.status == .pending {
                Text("The chat opens once your group is checked.")
                    .appleFont(15)
                    .foregroundStyle(Hue.inkSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, Metric.side)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ChatPage(chat: nil, club: group,
                         tab: ChatTab(shown: onChat, close: closeChat, leaving: $leavingChat,
                                      blocking: $blockingInChat, blocked: $blockedInChat,
                                      hello: ChatHello(faces: faces.members, name: group.name,
                                                       created: DateHelpers.timestamp(group.created))))
            }
        }
        .safeAreaBar(edge: .top, spacing: 0) { smallHead }
        .scrollEdgeEffectStyle(.soft, for: .top)
    }

    /// Mock 6's head: the picture between the circles, the name in a glass capsule over its foot, the tabs. A tap on
    /// the picture or the name goes back to Details.
    private var smallHead: some View {
        VStack(spacing: 0) {
            Button { switchTab(.details) } label: {
                VStack(spacing: -Metric.capsuleOverlap) {
                    pictureCircle(Metric.smallPicture)
                        .matchedGeometryEffect(id: "picture", in: heads, isSource: onChat)
                    Text(group.name)
                        .font(.sansBold(Metric.capsuleName))
                        .foregroundStyle(Hue.ink)
                        .lineLimit(1)
                        .padding(.horizontal, Metric.capsulePad)
                        .frame(height: Metric.capsule)
                        .glassEffect(.regular, in: Capsule())
                        .environment(\.colorScheme, .light)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.press(.squish))
            .accessibilityLabel(group.name)
            .accessibilityHint("Shows the details")
            // Clear of the circles on either side.
            .padding(.horizontal, Metric.side + Metric.circle)
            tabs(unread: false, source: onChat)
                .padding(.top, Metric.smallTabsTop)
        }
        .padding(.top, Metric.smallTop)
        .padding(.bottom, Metric.smallBottom)
        .frame(maxWidth: .infinity)
    }

    /// The Group chat tab, or the Chat button: from its chat's bar, back to that chat; with no birthday yet, the ask
    /// first, staying on Details.
    private func pickChat() {
        if fromChat { dismiss(); return }
        if gate.read?.state == .ask { gate.asking = true; return }
        switchTab(.chat)
    }

    /// Tap only, never a swipe (the thread's drags are its times and its replies): the head shrinks or grows and the
    /// two cross-fade, both ways and interruptible, with a light tick. Details comes back at its top.
    private func switchTab(_ to: Tab) {
        guard tab != to else { return }
        Haptics.light()
        if to == .details { position.scrollTo(edge: .top) }
        withAnimation(reduceMotion ? nil : Motion.smooth) {
            tab = to
            if to == .chat { chatKept = true }
        }
    }

    /// The chat was left, or is gone: back to Details, and a fresh thread on the next open.
    private func closeChat() {
        switchTab(.details)
        withAnimation(reduceMotion ? nil : Motion.smooth) { chatKept = false }
    }

    private func groupAccess(_ api: ChatAPI) async throws -> ChatAccess { try await api.groupAccess(group.id) }

    private func loadGate() async {
        #if DEBUG
        // `-group-admin`: the chat open to you, or hidden (`teen`), with no read.
        if group.id == "sample-group" {
            gate.read = ChatAccess(state: LaunchFlags.value(.groupAdmin) == "teen" ? .hidden : .open, isHost: false)
            return
        }
        #endif
        guard groupChat, !locked, actions.member(group).isMember else { return }
        await gate.load(chats, access: groupAccess)
    }

    /// Details | Group chat: the one up on a glass capsule. The Group chat's red dot shows while Details is up.
    private func tabs(unread: Bool, source: Bool) -> some View {
        HStack(spacing: Metric.segmentGap) {
            segment("Details", on: !onChat, unread: false) { switchTab(.details) }
            segment("Group chat", on: onChat, unread: unread && !onChat, action: pickChat)
        }
        .matchedGeometryEffect(id: "tabs", in: heads, isSource: source)
    }

    private func segment(_ word: String, on: Bool, unread: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Text(word)
                if unread {
                    Circle().fill(Hue.unread)
                        .frame(width: Metric.dot, height: Metric.dot)
                        .accessibilityLabel("Unread")
                }
            }
            .font(on ? .displaySemi(17) : .sans(17))
            .foregroundStyle(on ? Hue.ink : Hue.inkSecondary)
            .padding(.horizontal, Metric.segmentPad)
            .frame(height: Metric.segment)
            .glassEffect(on ? .regular : .identity, in: Capsule())
            .environment(\.colorScheme, .light)
            // 44 pt to the finger without moving it.
            .padding(.vertical, 5).contentShape(Rectangle()).padding(.vertical, -5)
        }
        .buttonStyle(.press(.dim))
        .accessibilityAddTraits(on ? [.isSelected] : [])
    }

    /// New event's Place list, and Add when you meet's: Search's places.
    private var places: [SearchItem] { NewEventPlaces.ordered(search.items) }

    /// The Calendar's two reads at once. A failed or cut-off read keeps what's shown. The get-together next, seen by
    /// someone inside, tells the server it is on their Agenda when the toast put the whole Group there.
    private func loadCalendar() async {
        #if DEBUG
        if group.id == "sample-group" {
            let sample = GroupCalendar.sample(now: .now)
            let empty = LaunchFlags.value(.groupAdmin) == "empty"
            events = empty ? [] : sample.events
            calendar.meetings = empty ? [] : sample.meetings
            calendar.adds = group.isAdmin
            calendar.rule = group.isAdmin && !empty ? sample.rule : nil
            calendar.takesOff = group.isAdmin ? Set(events.map(\.id)) : []
            calendarRead = true
            calendarWhole = true
            return
        }
        #endif
        let read = await groups.calendar(group.id)
        if read.events != nil, read.calendar != nil { calendarWhole = true }
        // Coming up is the first card, so one that arrives with the read eases About down instead of shoving it.
        withAnimation(reduceMotion ? nil : Motion.smooth) {
            if let found = read.events { events = found }
            if let read = read.calendar {
                calendar = read
                calendarRead = true
            }
        }
        if inside, !locked, let next = GroupCards.next(meetings, now: .now) {
            GroupAgenda.shared.shown(group, next)
        }
    }

    /// The faces under Members. Only those inside the Group are sent them; a failed read keeps what's shown.
    private func loadFaces() async {
        #if DEBUG
        if group.id == "sample-group" {
            let people = Neighbor.samples.filter { $0.relation != .blocked }
                .map { GroupFace(userId: $0.id, displayName: $0.displayName, avatarUrl: $0.avatarUrl) }
            // Yours to run: you're the Admin, with two invited; else the first sample neighbour is.
            let yours = group.requests != nil
            faces = GroupFaces(members: Array(people.prefix(yours ? 3 : 5)),
                               friendsIn: ["sample:Dale Brunner"],  // Edit group's sample members are Junie and Dale
                               invited: yours ? Array(people.dropFirst(5).prefix(2)) : [],
                               admin: yours ? nil : people.first?.id.lowercased())
            return
        }
        #endif
        guard inside else { faces = GroupFaces(); return }
        if let read = await groups.faces(group.id) { faces = read }
    }

    /// When you meet opens on the rule the Calendar read: a tap before the read answers reads it first, as Save
    /// there would otherwise send a blank rule and take the Place and days off (BP app backlog 20). A failed read
    /// keeps it shut.
    private func setMeets() {
        guard !calendarRead else { settingMeets = true; return }
        Task {
            await loadCalendar()
            if calendarRead { settingMeets = true } else { Haptics.error() }
        }
    }

    /// The Admin's take-off (SPEC decision 8): it leaves the Calendar at once; a refused or lost write puts it back.
    private func takeOff(_ event: FeedCardItem) {
        let kept = events
        events.removeAll { $0.id == event.id }
        #if DEBUG
        if group.id == "sample-group" { return }
        #endif
        Task {
            do {
                try await groups.takeOff(event.id)
                calendar.takesOff.remove(event.id)
            } catch {
                Haptics.error()
                events = kept
            }
        }
    }

    // MARK: The top

    /// Apple's glass circles on white, pinned light (taste.md, Chrome over content): back, and the ••• menu.
    private var topBar: some View {
        HStack(spacing: 0) {
            TopBack(.glass()) { dismiss() }
            Spacer(minLength: 0)
            // A turned-down Group has none: `edit_group` refuses it, and there's nothing to share or leave.
            if group.status != .rejected {
                Menu {
                    if group.isAdmin {
                        Button("Edit group", systemImage: "pencil") { editing = true }
                    }
                    Button("Share", systemImage: "square.and.arrow.up") { ShareCenter.shared.present(.group(group)) }
                    // With the chat tab up: leave the chat alone, and stay in the Group.
                    if onChat, group.status != .pending {
                        Button("Leave chat", systemImage: "rectangle.portrait.and.arrow.right", role: .destructive) {
                            askingLeaveChat = true
                        }
                    }
                    if actions.member(group).isMember {
                        Button("Leave group", systemImage: "rectangle.portrait.and.arrow.right", role: .destructive) {
                            toggle()
                        }
                    }
                } label: {
                    TopCircle(glyph: Image(systemName: "ellipsis"), ground: .glass())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("More")
                // Each asks in Apple's list, from the ••• that asked (break-it 42).
                .modifier(LeaveGroupQuestion(group: group, asking: $leaving, edit: { editing = true }, leave: flip))
                .modifier(LeaveChatQuestion(asking: $askingLeaveChat, why: LeaveChatQuestion.stillInGroup) {
                    leavingChat = true
                })
                .modifier(BlockChatQuestion(blocking: $blockingInChat) { blockedInChat = $0 })
            }
        }
        .padding(.horizontal, PageMetric.backLead)
        .environment(\.colorScheme, .light)
    }

    /// The picture blurred behind the top, scrolling away with the page and stretching as it's pulled down (`wash(at:)`);
    /// none for its initials or under Reduce Transparency.
    @ViewBuilder private var wash: some View {
        if !reduceTransparency, YouGroupPicture.draws(group) {
            picture(Metric.picture)
                .frame(width: nil, height: Metric.wash)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, -Metric.washSide)
                .clipped()
                .blur(radius: Metric.washBlur)
                .saturation(Metric.washSaturation)
                // Fainter behind the chat tab's small head, as messages-4's glow; the two cross-fade on the switch.
                .opacity(onChat ? Metric.chatWash : Metric.washOpacity)
                .mask {
                    LinearGradient(stops: [.init(color: .black, location: Metric.washSolid), .init(color: .clear, location: 1)],
                                   startPoint: .top, endPoint: .bottom)
                }
                .scaleEffect(y: onChat ? 1 : Self.wash(at: scrollY).stretch, anchor: .top)
                .offset(y: onChat ? 0 : Self.wash(at: scrollY).offset)
                .ignoresSafeArea()
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }

    /// The Group's picture as the circle draws it: its logo first, else its photo, else its initials.
    private func picture(_ size: CGFloat) -> some View {
        let scale = Metric.picture / YouMetric.highlightPhoto
        return YouGroupPicture(group: group, side: size, logoSide: YouMetric.groupLogo * scale, circle: true)
    }

    /// The picture in its circle, a hairline round it.
    private func pictureCircle(_ size: CGFloat) -> some View {
        picture(size)
            .frame(width: size, height: size)
            .background(Hue.groupedFill)
            .clipShape(Circle())
            .overlay { Circle().strokeBorder(Hue.ink.opacity(0.06), lineWidth: 0.5) }
            .accessibilityHidden(true)
    }

    /// The picture, the name, the town and Private, the Kinds; a turned-down Group's line.
    private var head: some View {
        VStack(spacing: 0) {
            pictureCircle(Metric.picture)
                .matchedGeometryEffect(id: "picture", in: heads, isSource: !onChat)
                .padding(.top, Metric.barTop)

            Text(group.name)
                .font(.sansBold(Metric.name))
                .foregroundStyle(Hue.ink)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .padding(.horizontal, Metric.nameSide)
                .padding(.top, Metric.nameTop)

            metaLine.padding(.top, Metric.metaTop)

            let kinds = [group.kind, group.kind2].compactMap { Self.nonempty($0) }
            if !kinds.isEmpty {
                HStack(spacing: Metric.kindGap) {
                    ForEach(kinds, id: \.self) { kind in
                        Text(kind)
                            .font(.sans(15))
                            .foregroundStyle(Hue.ink)
                            .lineLimit(1)
                            .padding(.horizontal, Metric.kindPad)
                            .frame(height: Metric.kind)
                            .background(Hue.groupedFill, in: Capsule())
                    }
                }
                .padding(.horizontal, Metric.side)
                .padding(.top, Metric.kindsTop)
            }

            // Both checks said no (start-a-group 02): only its starter sees it, and this.
            if group.status == .rejected {
                Label("Couldn't start this group", systemImage: "exclamationmark.circle")
                    .font(.sansSemibold(15))
                    .foregroundStyle(Hue.ink)
                    .padding(.top, Metric.kindsTop)
            }
        }
    }

    /// "St. Joseph · Private", with the count at the end for anyone outside it (those inside see it on Members).
    private var metaLine: some View {
        let words = Self.metaWords(group, members: actions.member(group).count, inside: inside)
        return HStack(spacing: 5) {
            PinGlyph()
                .fill(style: FillStyle(eoFill: true))
                .frame(width: 8.75, height: 11.4)
            Text(words[0])
            ForEach(words.dropFirst(), id: \.self) { word in
                Text("·").padding(.horizontal, 2)
                if word == Self.privateWord {
                    Image(systemName: "lock.fill").font(.glyph(11, weight: .semibold))
                }
                Text(word)
                    .monospacedDigit()
                    .contentTransition(.numericText())
            }
        }
        .font(.sans(15))
        .foregroundStyle(Hue.inkSecondary)
        .lineLimit(1)
        .padding(.horizontal, Metric.side)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(words.joined(separator: ", "))
    }

    // MARK: Round buttons

    /// Chat, the yellow Invite and Event, then Details | Group chat. Chat and the Group chat follow the chat's own
    /// rule (`chatShows`); Chat picks the Group chat tab.
    private var roundButtons: some View {
        let open: (() -> Void)? = chatShows ? { pickChat() } : nil
        return actionsAndTabs(unread: chats?.chat(forGroup: group.id)?.unread == true, open: open)
    }

    private var addsEvents: Bool { calendar.adds || group.isAdmin }

    private func actionsAndTabs(unread: Bool, open: (() -> Void)?) -> some View {
        VStack(spacing: 0) {
            HStack(alignment: .top, spacing: Metric.actionGap) {
                if let open {
                    roundButton("Chat", glyph: "message.fill", action: open)
                        .transition(.opacity)
                }
                roundButton("Invite", glyph: "person.fill.badge.plus", yellow: true) { inviting = true }
                if addsEvents {
                    roundButton("Event", glyph: "calendar.badge.plus") { newEventDay = nil; newEvent = true }
                        .transition(.opacity)
                }
            }
            .padding(.top, Metric.actionsTop)

            if open != nil {
                tabs(unread: unread, source: !onChat)
                    .padding(.top, Metric.segmentTop)
                    .transition(.opacity)
            }
        }
        .animation(reduceMotion ? nil : Motion.smooth, value: open != nil)
        .animation(reduceMotion ? nil : Motion.smooth, value: addsEvents)
    }

    /// Messages' round button: a 48 pt grey circle, or the one yellow, its word under it.
    private func roundButton(_ word: String, glyph: String, yellow: Bool = false,
                             action: @escaping () -> Void) -> some View {
        Button {
            Haptics.selection()
            action()
        } label: {
            VStack(spacing: Metric.actionLabel) {
                Image(systemName: glyph)
                    .font(.glyph(18, weight: .semibold))
                    .foregroundStyle(yellow ? Hue.onBrandDisc : Hue.ink)
                    .frame(width: Metric.action, height: Metric.action)
                    .background {
                        if yellow {
                            YellowDiscStyle.lit(Circle()).meetupPillDepth(pressed: false, strength: 0.75)
                        } else {
                            // The mock's grey circle: a line of light inside its top and a faint shadow (kit .act).
                            Circle().fill(Hue.groupedFill.shadow(.inner(color: .white.opacity(0.9), radius: 0, x: 0, y: 0.5)))
                                .shadow(color: Hue.ink.opacity(0.05), radius: 7, y: 4)
                        }
                    }
                Text(word)
                    .font(.displaySemi(12))
                    .foregroundStyle(Hue.ink)
                    .lineLimit(1)
                    .fixedSize()
            }
            .frame(width: Metric.action)
            .contentShape(Rectangle())
        }
        .buttonStyle(.press(.squish))
        .accessibilityLabel(word)
    }

    // MARK: Details

    @ViewBuilder private var details: some View {
        let first = Metric.firstSection
        VStack(spacing: 0) {
            if showsComingUp {
                header("Coming up").padding(.top, first)
                comingUpCard
            }
            if hasAbout {
                header("About").padding(.top, showsComingUp ? Metric.section : first)
                aboutCard
            }
            if locked {
                MembersOnlyBox()
                    .padding(.horizontal, Metric.side)
                    .padding(.top, hasAbout ? Metric.section : first)
            }
            if inside {
                header(Self.membersTitle(actions.member(group).count))
                    .contentTransition(.numericText())
                    .padding(.top, hasAbout || showsComingUp ? Metric.section : first)
                members
            }
            if group.isPrivate, group.isAdmin, let count = waiting ?? group.requests {
                joinRequests(count)
                    .padding(.top, Metric.joinRequestsTop)
            }
        }
        .animation(reduceMotion ? .easeInOut(duration: 0.15) : Motion.smooth, value: events)
        .animation(reduceMotion ? nil : Motion.smooth, value: faces)
    }

    /// Inter Tight 15 in the second ink, 16 pt into the cards.
    private func header(_ text: String) -> some View {
        Text(text)
            .font(.displaySemi(15))
            .foregroundStyle(Hue.inkSecondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Metric.words)
            .padding(.bottom, Metric.headerBottom)
            .accessibilityAddTraits(.isHeader)
    }

    private func card<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(spacing: 0) { content() }
            .background(Hue.groupedFill)
            .clipShape(RoundedRectangle(cornerRadius: Metric.corner, style: .continuous))
            .padding(.horizontal, Metric.side)
    }

    /// A line between rows, 16 pt in from both sides of the card.
    private var separator: some View {
        Hue.hairline.frame(height: 1).padding(.horizontal, Metric.side)
    }

    // MARK: About

    private var aboutText: String? { Self.nonempty(group.about) }
    private var started: String? { Self.startedLine(group.created) }
    private var website: BusinessPage.LinkRow? {
        group.pageUrl.flatMap { BusinessPage.rows([PlaceLink(kind: "website", url: $0)]).first }
    }

    /// The photo the circle shows, when it is one of the Group's own site photos: its credit and report.
    private var sitePhoto: (line: String, photo: URL)? {
        guard group.logo.flatMap({ FeedCardImageSource($0).logo }) == nil, group.imageUrl == nil,
              let photo = group.photos.first, let line = photo.creditLine else { return nil }
        return (line, photo.url)
    }

    private var hasAbout: Bool { aboutText != nil || started != nil || sitePhoto != nil || website != nil }

    /// The About words, when it started, the photo's credit, then the website under a line.
    private var aboutCard: some View {
        card {
            if aboutText != nil || started != nil || sitePhoto != nil {
                VStack(alignment: .leading, spacing: 0) {
                    if let aboutText {
                        Text(aboutText)
                            .font(.sans(17))
                            .foregroundStyle(Hue.ink)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if let started {
                        Text(started)
                            .font(.sans(13))
                            .foregroundStyle(Hue.inkSecondary)
                            .padding(.top, aboutText == nil ? 0 : Metric.startedTop)
                    }
                    if let sitePhoto {
                        // A tap reports the photo (BP app place-photos 06), as the old cover's credit did.
                        Menu {
                            Section("Photo from \(sitePhoto.line)") {
                                Button(role: .destructive) {
                                    openURL(PhotoReport(place: group.name, photo: sitePhoto.photo).mail)
                                } label: {
                                    Label("Report photo", systemImage: "exclamationmark.bubble")
                                }
                            }
                        } label: {
                            Text("Photo: \(sitePhoto.line)")
                                .font(.sans(13))
                                .foregroundStyle(Hue.inkSecondary)
                                .lineLimit(1)
                                // 44 pt to the finger without moving the line.
                                .padding(.vertical, 14).contentShape(Rectangle()).padding(.vertical, -14)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Photo from \(sitePhoto.line)")
                        .accessibilityHint("Report photo")
                        .padding(.top, aboutText == nil && started == nil ? 0 : Metric.creditTop)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(Metric.aboutPad)
            }
            if let website {
                if aboutText != nil || started != nil || sitePhoto != nil { separator }
                Button { openURL(website.url) } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "link")
                            .font(.glyph(17, weight: .medium))
                            .foregroundStyle(Hue.ink)
                        Text(website.text)
                            .font(.sans(17))
                            .foregroundStyle(Hue.ink)
                            .lineLimit(1)
                        Spacer(minLength: 0)
                        chevron
                    }
                    .padding(.horizontal, Metric.side)
                    .frame(height: Metric.row)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.press(.row))
                .accessibilityHint("Opens the link")
            }
        }
    }

    private var chevron: some View {
        Image(systemName: "chevron.right")
            .font(.glyph(14, weight: .semibold))
            .foregroundStyle(.tertiary)
            .accessibilityHidden(true)
    }

    // MARK: Coming up

    private var plans: [DailyEvent] {
        locked ? [] : GroupCalendar.plans(group, meetings: meetings, events: events)
    }

    private var upcoming: [DailyEvent] { Self.comingUp(plans, now: .now) }

    /// The get-togethers Coming up and the Calendar page list, one rule for both (`GroupCalendar.meetings`).
    private var meetings: [TownGroup.Meeting] {
        GroupCalendar.meetings(group, read: calendar, answered: calendarRead)
    }

    /// With something coming up, or for whoever may add to it once the read says nothing is, as the Calendar card was.
    private var showsComingUp: Bool { !locked && (!upcoming.isEmpty || addsEvents && calendarRead) }

    /// The week, a dot under each day with something on, over up to three rows, Events and get-togethers alike; a day and
    /// a row each open the Calendar. With none, the week, whose days open New event, and Plan an Event.
    private var comingUpCard: some View {
        let all = plans
        let rows = Self.comingUp(all, now: .now)
        return card {
            if rows.isEmpty {
                week(dots: nil) { day in
                    newEventDay = day
                    newEvent = true
                }
                planRow
            } else {
                week(dots: Self.busy(all, now: .now)) { day in
                    calendarDay = day
                    showingCalendar = true
                }
                ForEach(Array(rows.enumerated()), id: \.element.id) { index, plan in
                    if index > 0 { separator }
                    planRow(plan)
                }
            }
        }
    }

    private func planRow(_ plan: DailyEvent) -> some View {
        let tile = Self.tile(Town.day(plan.starts))
        let line = Self.planLine(plan)
        return Button {
            calendarDay = nil
            showingCalendar = true
        } label: {
            HStack(spacing: 12) {
                VStack(spacing: 0) {
                    Text(tile.month)
                        .font(.displaySemi(11))
                        .tracking(0.4)
                        .foregroundStyle(Hue.dateTileMonth)
                    Text(tile.day)
                        .font(.sans(22))
                        .foregroundStyle(Hue.ink)
                        .monospacedDigit()
                }
                .frame(width: Metric.dateTile, height: Metric.dateTile)
                .background {
                    RoundedRectangle(cornerRadius: Metric.dateTileCorner, style: .continuous)
                        .fill(Hue.paper)
                        .shadow(color: Hue.ink.opacity(0.06), radius: 4, y: 2)
                        .overlay {
                            RoundedRectangle(cornerRadius: Metric.dateTileCorner, style: .continuous)
                                .strokeBorder(Hue.ink.opacity(0.06), lineWidth: 0.5)
                        }
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(plan.item.title)
                        .font(.sans(17))
                        .foregroundStyle(Hue.ink)
                        .lineLimit(1)
                    if !line.isEmpty {
                        Text(line)
                            .font(.sans(15))
                            .foregroundStyle(Hue.inkSecondary)
                            .lineLimit(1)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, Metric.side)
            .padding(.vertical, Metric.planRowPad)
            .contentShape(Rectangle())
        }
        .buttonStyle(.press(.row))
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens the calendar")
    }

    /// The seven days from today, today in an ink circle. `dots`: the days with something on, over the rows; nil with
    /// nothing coming up, where a day plans an Event.
    private func week(dots: Set<Date>?, pick: @escaping (Date) -> Void) -> some View {
        HStack(spacing: 0) {
            ForEach(Self.week(from: .now), id: \.self) { day in
                let today = Town.gregorian.isDate(day, inSameDayAs: .now)
                let busy = dots?.contains(day) == true
                Button { pick(day) } label: {
                    VStack(spacing: 6) {
                        Text(Town.format(day, "EEE").uppercased())
                            .font(.displaySemi(12))
                            .tracking(0.3)
                            .foregroundStyle(Hue.inkSecondary)
                        Text(Town.format(day, "d"))
                            .font(today ? .sansSemibold(19) : .sans(19))
                            .foregroundStyle(today ? Hue.surface : Hue.ink)
                            .monospacedDigit()
                            .frame(width: Metric.day, height: Metric.day)
                            .background { if today { Circle().fill(Hue.ink) } }
                            .padding(.bottom, dots == nil ? 0 : Metric.weekDotTop + Metric.weekDot)
                            .overlay(alignment: .bottom) {
                                if busy {
                                    Circle().fill(Hue.dateTileMonth).frame(width: Metric.weekDot, height: Metric.weekDot)
                                }
                            }
                    }
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.press(.squish))
                .accessibilityLabel(Town.format(day, "EEEEMMMMd"))
                .accessibilityValue(busy ? "Something on" : "")
                .accessibilityHint(dots == nil ? "Plans an Event on this day" : "Opens the calendar")
            }
        }
        .padding(.horizontal, 8)
        .padding(.top, 12)
        .padding(.bottom, dots == nil ? Metric.weekBottom : Metric.weekOverRows)
    }

    private var planRow: some View {
        Button {
            newEventDay = .now
            newEvent = true
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "calendar.badge.plus")
                    .font(.glyph(15, weight: .semibold))
                    .foregroundStyle(Hue.ink)
                    .frame(width: Metric.planIcon, height: Metric.planIcon)
                    .background(Hue.paper, in: Circle())
                    .shadow(color: Hue.ink.opacity(0.06), radius: 1.5, y: 1)
                Text("Plan an Event")
                    .font(.displaySemi(17))
                    .foregroundStyle(Hue.ink)
                Spacer(minLength: 0)
                chevron
            }
            .padding(.horizontal, Metric.side)
            .frame(height: Metric.row)
            .contentShape(Rectangle())
        }
        .buttonStyle(.press(.row))
    }

    // MARK: Members

    /// One face under Members: you, a member or someone invited.
    private struct Face: Identifiable {
        let id: String
        let name: String
        let avatar: String?
        var role: String? = nil
        var invited = false
        var me = false
    }

    /// You first, then the members, then the Admin's invited, 6 in all.
    private var shownFaces: [Face] {
        var all = [Face(id: "me", name: "You", avatar: profile.avatarUrl, role: group.isAdmin ? "Admin" : nil, me: true)]
        all += faces.members.map {
            Face(id: $0.id, name: Self.firstName($0.displayName), avatar: $0.avatarUrl,
                 role: $0.userId.lowercased() == faces.admin ? "Admin" : nil)
        }
        if group.isAdmin {
            all += faces.invited.map {
                Face(id: $0.id, name: Self.firstName($0.displayName), avatar: $0.avatarUrl, role: "Invited", invited: true)
            }
        }
        return Array(all.prefix(Metric.faces))
    }

    private var members: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.fixed(Metric.faceColumn), spacing: Metric.faceColumnGap),
                                 count: 3),
                  spacing: Metric.faceRowGap) {
            ForEach(shownFaces) { face($0) }
            if actions.member(group).isMember || group.isAdmin {
                Button { inviting = true } label: {
                    VStack(spacing: Metric.faceName) {
                        Image(systemName: "plus")
                            .font(.glyph(30, weight: .light))
                            .foregroundStyle(Hue.ink)
                            .frame(width: Metric.face, height: Metric.face)
                            .background(Hue.groupedFill, in: Circle())
                        Text("Invite")
                            .font(.sans(17))
                            .foregroundStyle(Hue.ink)
                    }
                    .frame(maxHeight: .infinity, alignment: .top)
                }
                .buttonStyle(.press(.squish))
                .accessibilityLabel("Invite")
            }
        }
        .padding(.top, Metric.facesTop)
    }

    private func face(_ face: Face) -> some View {
        Button { open(face) } label: {
            VStack(spacing: 0) {
                Avatar(avatarUrl: face.avatar, size: Metric.face)
                    .clipShape(Circle())
                    .opacity(face.invited ? Metric.invited : 1)
                Text(face.name)
                    .font(.sans(17))
                    .foregroundStyle(Hue.ink)
                    .lineLimit(1)
                    .padding(.top, Metric.faceName)
                if let role = face.role {
                    Text(role)
                        .font(.sans(13))
                        .foregroundStyle(Hue.inkSecondary)
                        .lineLimit(1)
                }
            }
            .frame(maxHeight: .infinity, alignment: .top)
        }
        // A face keeps its squish (framed-card 04).
        .buttonStyle(.press(.squish))
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens the profile")
    }

    /// Yours or anyone else's, on this stack.
    private func open(_ face: Face) {
        if face.me {
            shell?.open(.profile)
        } else {
            opener?.open(FollowRow(targetType: .profile, targetId: face.id, name: face.name == "You" ? "" : face.name,
                                   kind: nil, picture: face.avatar, pictureKind: nil))
        }
    }

    // MARK: Join requests

    private func joinRequests(_ count: Int) -> some View {
        card {
            Button { showingRequests = true } label: {
                HStack(spacing: 12) {
                    Image(systemName: "tray")
                        .font(.glyph(18, weight: .medium))
                        .foregroundStyle(Hue.ink)
                        .frame(width: Metric.planIcon, height: Metric.planIcon)
                    Text("Join requests")
                        .font(.displaySemi(17))
                        .foregroundStyle(Hue.ink)
                    Spacer(minLength: 0)
                    if count > 0 {
                        Text("\(count)")
                            .font(.sans(17))
                            .foregroundStyle(Hue.inkSecondary)
                            .monospacedDigit()
                    }
                    chevron
                }
                .padding(.horizontal, Metric.side)
                .frame(height: Metric.row)
                .contentShape(Rectangle())
            }
            .buttonStyle(.press(.row))
            .accessibilityElement(children: .combine)
            .accessibilityHint("Opens the requests")
        }
    }

    /// The Calendar's page: the month, its days' lists, the + and Add when you meet (start-a-group 05).
    private var calendarPage: some View {
        let plans = GroupCalendar.plans(group, meetings: meetings, events: events)
        return ScrollView(showsIndicators: false) {
            GroupCalendarView(plans: plans, adds: calendar.adds, admin: group.isAdmin,
                              meets: group.schedule != nil || calendar.rule != nil, takesOff: calendar.takesOff,
                              add: { newEventDay = nil; newEvent = true }, setMeets: setMeets,
                              open: { opener?.push($0) }, takeOff: takeOff, start: calendarDay)
                .padding(.horizontal, EventPage.Metric.inset)
                .padding(.bottom, EventPage.Metric.contentBottom)
        }
        .background(Hue.paper.ignoresSafeArea())
        .navigationTitle("Calendar")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .animation(reduceMotion ? .easeInOut(duration: 0.15) : Motion.smooth, value: events)
        .task { if !calendarWhole { await loadCalendar() } }
        .sheet(isPresented: $settingMeets) {
            GroupMeetsSheet(group: group, rule: calendar.rule, places: places) { schedule, place in
                var met = group
                met.schedule = schedule
                met.location = place
                groups.saved(met)
                Task { await loadCalendar() }
            }
        }
    }

    // MARK: Join group

    /// Meetup's charcoal pill over a fade to the page, for anyone outside. One tap joins: the pill leaves the way it
    /// came while the round buttons fade in, over the RSVP pill's 0.18 s, both ways. A join the server refuses holds,
    /// turns back, then shakes.
    @ViewBuilder private var joinBar: some View {
        if locked { askBar } else { memberBar }
    }

    /// A private Group you aren't in (mock frame 7): Ask to join, then Asked in the light face, as Join's
    /// Joined; a tap on Asked takes it back.
    private var askBar: some View {
        let asked = groups.isAsked(group)
        return Button {
            Task { await groups.toggleAsk(group) }
        } label: {
            ZStack {
                Text("Ask to join").opacity(asked ? 0 : 1)
                Text("Asked").opacity(asked ? 1 : 0)
            }
            .font(.displaySemi(RSVPArea.Size.page.top))
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(MeetupPillStyle(height: Metric.pillHeight, minWidth: 0, light: asked))
        .turnBackShake(failures: groups.askFailures[group.id] ?? 0, shakes: !reduceMotion)
        .animation(.easeInOut(duration: reduceMotion ? 0.15 : RealLifeActions.flip), value: asked)
        .accessibilityLabel(asked ? "Asked to join" : "Ask to join")
        .accessibilityHint(asked ? "Takes your ask back" : "")
        .padding(.horizontal, Metric.pillSide)
        .padding(.bottom, Metric.pillBottom)
        .background { pillFade }
    }

    /// Join group, full width.
    private var memberBar: some View {
        let failures = actions.memberFailureCount(group.id)
        return Button(action: toggle) {
            Text("Join group")
                .font(.displaySemi(RSVPArea.Size.page.top))
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(MeetupPillStyle(height: Metric.pillHeight, minWidth: 0))
        .turnBackShake(failures: failures, shakes: !reduceMotion && tappedAt != failures)
        .accessibilityLabel("Join group")
        .padding(.horizontal, Metric.pillSide)
        .padding(.bottom, Metric.pillBottom)
        .background { pillFade }
    }

    private var pillFade: some View {
        LinearGradient(colors: [Hue.paper.opacity(0), Hue.paper], startPoint: .top, endPoint: .bottom)
            .padding(.top, -Metric.fadeAbovePill)
            .ignoresSafeArea(edges: .bottom)
            .allowsHitTesting(false)
    }

    /// Join group and Leave group both flip being in it; a write the server refuses turns back and shakes the pill.
    private func toggle() {
        // The Admin hands over or closes first (start-a-group 04); the server won't let them leave either.
        if actions.member(group).isMember, group.asksToLeave {
            leaving = true
        } else {
            flip()
        }
    }

    private func flip() {
        tappedAt = actions.memberFailureCount(group.id)
        let joining = !actions.member(group).isMember
        actions.toggleMember(group)
        // Joined: the toast asks whether its get-togethers go on your Agenda (rsvp-and-groups 09).
        if joining, actions.member(group).isMember { GroupAgenda.shared.joined(group) }
        // The invite that let you in goes as you leave (`leaving_ends_invite`): Ask to join, not a Join that's refused.
        if !joining, group.invitedBy != nil {
            var left = group
            left.invitedBy = nil
            opened = left
            groups.show(left)
        }
    }

    // MARK: Words (SearchModelTests, GroupPageTests)

    static let privateWord = "Private"

    /// "St. Joseph · Private · 12 members": the town, Private on a private Group, and for anyone outside it the count
    /// from 3 (taste 2026-12-10); those inside see it on Members.
    static func metaWords(_ group: TownGroup, members: Int, inside: Bool) -> [String] {
        var words = [Town.everyday]
        if group.isPrivate { words.append(privateWord) }
        if !inside, members >= 3, let count = membersText(members) { words.append(count) }
        return words
    }

    /// "Members", and "Members · 12" from 3.
    static func membersTitle(_ count: Int) -> String {
        count >= 3 ? "Members · \(count)" : "Members"
    }

    /// "Started Dec 16, 2026", from `get_groups`' created; nil without it.
    static func startedLine(_ created: String?) -> String? {
        DateHelpers.timestamp(created).map { "Started " + Town.format($0, "MMMdyyyy") }
    }

    /// Coming up's rows: the next three still to come, soonest first.
    static func comingUp(_ plans: [DailyEvent], now: Date) -> [DailyEvent] {
        Array(plans.filter { $0.ends > now }.sorted { $0.starts < $1.starts }.prefix(Metric.rows))
    }

    /// A row's second line: the time, when it has one, and where.
    static func planLine(_ plan: DailyEvent) -> String {
        let time = plan.timed ? EventWhen.minutes(plan.item.startTime).map { Town.clock(minutes: $0) } : nil
        return [time, nonempty(plan.item.location)].compactMap { $0 }.joined(separator: " · ")
    }

    /// The seven days from today, each at its start.
    static func week(from now: Date) -> [Date] {
        let today = Town.gregorian.startOfDay(for: now)
        return (0..<7).compactMap { Town.gregorian.date(byAdding: .day, value: $0, to: today) }
    }

    /// The days of that week with something still to come on them, one that runs over days on each.
    static func busy(_ plans: [DailyEvent], now: Date) -> Set<Date> {
        let ahead = plans.filter { $0.ends > now }
        return Set(week(from: now).filter { day in
            guard let next = Town.gregorian.date(byAdding: .day, value: 1, to: day) else { return false }
            return ahead.contains { $0.starts < next && ($0.ends > day || $0.starts >= day) }
        })
    }

    /// Where the wash sits at a scroll of `y`: up with the page, and never down with a pull (`y` under 0), which showed the
    /// white page over it (start-a-group 15); it keeps the top edge and stretches by the pull.
    static func wash(at y: CGFloat) -> (offset: CGFloat, stretch: CGFloat) {
        (-max(0, y), 1 + max(0, -y) / Metric.wash)
    }

    /// "Sam" of "Sam Rivera"; "" with no name.
    static func firstName(_ name: String?) -> String {
        name?.split(separator: " ").first.map(String.init) ?? ""
    }

    /// "Book club · St. Joseph": the town alone when the group doesn't say what kind it is.
    static func kindLine(_ group: TownGroup) -> String {
        return [nonempty(group.kind), Town.everyday].compactMap { $0 }.joined(separator: " · ")
    }

    /// "1st Tuesdays at 9:30 AM · Fireside Room, Resurrection Lutheran"; nil with neither.
    static func whenLine(_ group: TownGroup) -> String? {
        let parts = [nonempty(group.schedule), nonempty(group.location)].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    /// Never "0 members".
    static func membersText(_ count: Int) -> String? {
        switch count {
        case ..<1: nil
        case 1: "1 member"
        default: "\(count) members"
        }
    }

    /// "Tue, Oct 20 · 6 PM", with its place when it isn't the group's usual one.
    static func meetingLine(_ meeting: TownGroup.Meeting) -> String {
        [EventWhen.dated(date: meeting.day, time: meeting.time), nonempty(meeting.place)]
            .compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
    }

    /// The date tile's words: "OCT" and "20".
    static func tile(_ day: String) -> (month: String, day: String) {
        guard let date = Town.midnight(day) else { return ("", "") }
        return (Town.format(date, "MMM").uppercased(), Town.format(date, "d"))
    }

    static func nonempty(_ value: String?) -> String? {
        guard let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else { return nil }
        return trimmed
    }
}

extension YouGroupPicture {
    /// Whether it draws a picture (a logo or a photo), not its initials: the Group page's wash and the Groups tab's
    /// dark fade need one.
    static func draws(_ group: TownGroup) -> Bool {
        group.logo.flatMap({ FeedCardImageSource($0).logo }) != nil || group.imageUrl != nil || !group.photos.isEmpty
    }
}
