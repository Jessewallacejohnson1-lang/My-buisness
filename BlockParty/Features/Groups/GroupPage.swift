//
//  GroupPage.swift
//  Block Party — a group's own page (BP app docs/plans/rsvp-and-groups, ticket 05), pushed from
//  Search's Groups shelf onto the shell's stack like the Event page. Drawn to the Figma frame
//  "Group page" (page "Meetup depth", approved by Jesse on 2026-10-17) with the changes he took
//  at Check-in 1 on 2026-10-18: the group's own photos (else its logo) at the top under the
//  Event page's round back and share buttons; a sheet over their bottom edge with the name, what
//  kind of group and the town, when and where it meets, its members (from one up), About, its
//  next get-togethers and its own website; and Meetup's charcoal Join group pill floating at the
//  bottom, which joins in one tap (ticket 06, `RealLifeActions`). Since start-a-group 10 (Figma frames 4 and 7, Jesse's
//  yes 2026-12-11) the sheet's rows are Clubhouse's cards in the Admin's colour (`GroupCards`): Pinned, Next, Group
//  chat, Calendar, Members; and for a member the pill is "+ Invite", which opens Invite friends.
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

    init(group: TownGroup, groupChat: Bool = true) {
        _opened = State(initialValue: group)
        self.groupChat = groupChat
    }

    /// The Groups' copy (an Admin's edit, a status its checks set, shown here and in every list at once), else as
    /// opened.
    private var group: TownGroup { groups.group(opened.id) ?? opened }
    @Environment(GroupsModel.self) private var groups

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    /// Being in the group, shared with every screen that shows it (`RealLifeActions`).
    @Environment(RealLifeActions.self) private var actions
    /// `actions.memberFailureCount` at the last tap: a tap mid-shake stills it (as `RSVPArea`'s).
    @State private var tappedAt = 0
    @State private var cover = CoverPhotos()
    /// The Calendar (start-a-group 05): the Group's Events (`get_group_events`), its get-togethers 4 months ahead,
    /// whether you may add, its rule and the Events its Admin may take off (`get_group_calendar`).
    @State private var events: [FeedCardItem] = []
    @State private var calendar = GroupCalendar.Read()
    /// `get_group_calendar` has answered, so When you meet opens on its rule, not blank (BP app backlog 20).
    @State private var calendarRead = false
    @State private var newEvent = false
    @State private var settingMeets = false
    /// An Event opens on the stack this page is on: the shell's (architecture.md, The shell), or Start a group's sheet's.
    @Environment(\.hostOpener) private var opener
    @Environment(SearchModel.self) private var search
    @Environment(ProfileModel.self) private var profile
    /// The Admin's waiting asks on a private Group (start-a-group 03).
    @State private var waiting: Int?
    @State private var showingRequests = false
    /// Edit group, the Admin's, from the ••• (start-a-group 04).
    @State private var editing = false
    /// Leave group? on a Group that asks first (`TownGroup.asksToLeave`).
    @State private var leaving = false
    /// A member's •••: Leave group (start-a-group 10: the pill is Invite now).
    @State private var memberMenu = false
    /// Invite friends, the members' pill's sheet (start-a-group 10, frame 7).
    @State private var inviting = false
    /// The Calendar card's page.
    @State private var showingCalendar = false
    /// The faces on the cards (`get_group_faces`): none until read, and none for anyone not inside the Group.
    @State private var faces = GroupFaces()

    /// A private Group you aren't in: Ask to join, and none of its time, place, members or chat.
    private var locked: Bool { group.locked(member: actions.member(group).isMember) }

    /// One still waiting on its checks that you left: nothing here to join or ask for, and no longer yours to see.
    private var shut: Bool {
        group.status == .pending && !group.isAdmin && group.invitedBy == nil && !actions.member(group).isMember
    }

    /// The Figma frame's sizes, on a 420 pt phone. The round buttons, the sheet's corner, its
    /// side inset and the title's rhythm are the Event page's (`EventPage.Metric`).
    enum Metric {
        /// The sheet's edge 256 pt down a 420 pt phone; other widths keep the ratio.
        static let heroAspect: CGFloat = 420.0 / 256.0
        static let kindTop: CGFloat = 6
        static let whenTop: CGFloat = 2
        static let sectionTop: CGFloat = 24
        static let sectionBodyTop: CGFloat = 6
        /// The old Coming up's rows, kept by You's Coming up: a 64 pt date tile with 12 pt corners, the words 12 pt
        /// beside it, rows 12 pt apart.
        static let tile: CGFloat = 64
        static let tileCorner: CGFloat = 12
        static let rowGap: CGFloat = 12
        static let rowTop: CGFloat = 12
        static let linkTop: CGFloat = 24
        /// Join group, as Meetup's measures off its iOS screen at 3x: 54 pt tall, 24 pt in from each
        /// side, its bottom 35 pt above the screen's (1 pt over the 34 pt home-bar inset; Jesse took
        /// Meetup's own spot over the Figma page's 74 pt, 2026-10-18). The page fades to paper under
        /// it from 23 pt above its top, as under the Event page's bar.
        static let pillHeight: CGFloat = 54
        static let pillSide: CGFloat = 24
        static let pillBottom: CGFloat = 1
        static let fadeAbovePill: CGFloat = 23
    }

    private typealias Event = EventPage.Metric

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                hero
                sheet
            }
        }
        // The photo runs up under the status bar; with none the page starts below it.
        .ignoresSafeArea(edges: hasHero ? .top : [])
        .background(Hue.paper.ignoresSafeArea())
        // Outside the scroll, so the buttons stay put; read first by VoiceOver, as they sit.
        .overlay(alignment: .top) {
            topButtons
                .accessibilityElement(children: .contain)
                .accessibilitySortPriority(1)
        }
        .accessibilityElement(children: .contain)
        // An inset, so the page scrolls under the pill and its last line stops clear of it. Only
        // for someone who may act, as the Event page's RSVP bar: it comes up when the quiet
        // account arrives.
        .safeAreaInset(edge: .bottom, spacing: 0) {
            // A turned-down Group has nothing to join or invite to (start-a-group 02).
            if actions.canAct, group.status != .rejected, !shut {
                joinBar
                    .transition(reduceMotion ? .opacity : .move(edge: .bottom))
            }
        }
        .animation(Motion.smooth, value: actions.canAct)
        .animation(reduceMotion ? nil : Motion.smooth, value: shut)
        // Hidden, never `navigationBarBackButtonHidden`: `SwipeBack` (RootView) keeps the swipe.
        .toolbar(.hidden, for: .navigationBar)
        // A failed join shakes and buzzes only while the page is open.
        .onAppear { actions.pageOpened(group.id) }
        .onDisappear { actions.pageClosed(group.id) }
        .navigationDestination(isPresented: $showingRequests) {
            JoinRequestsPage(group: group, waiting: Binding { waiting ?? 0 } set: { waiting = $0 })
        }
        .sheet(isPresented: $editing) {
            EditGroupSheet(group: group, look: look) { groups.saved($0) } handedOver: {
                var handed = group
                handed.requests = nil
                groups.saved(handed)
            } closed: {
                opened = group
                groups.closed(group.id)
                dismiss()
            }
        }
        .navigationDestination(isPresented: $showingCalendar) { calendarPage }
        .sheet(isPresented: $inviting) {
            GroupInviteSheet(group: group, members: actions.member(group).count, inGroup: Set(faces.friendsIn.map { $0.lowercased() }))
                .presentationDragIndicator(.visible)
        }
        .modifier(LeaveGroupQuestion(group: group, asking: $leaving, edit: { editing = true }, leave: flip))
        // Left while still waiting on its checks, and the Groups were read again without it.
        .onChange(of: groups.all?.contains { $0.id == opened.id }) { _, listed in
            if listed == false, shut { dismiss() }
        }
        #if DEBUG
        // `-group-admin edit|hand|close`: Edit group open at launch.
        .task { if ["edit", "hand", "close"].contains(LaunchFlags.value(.groupAdmin) ?? "") { editing = true } }
        // `-group-admin event|meets`: the Calendar's page with New event (the Group as host) or Add when you meet open
        // over it at launch; `calendar` the page alone; `invite` Invite friends open.
        .task {
            switch LaunchFlags.value(.groupAdmin) {
            case "event": showingCalendar = true; newEvent = true
            case "meets": showingCalendar = true; setMeets()
            case "calendar": showingCalendar = true
            case "invite": inviting = true
            default: break
            }
        }
        #endif
    }

    /// New event's Place list, and Add when you meet's: Search's places.
    private var places: [SearchItem] { NewEventPlaces.ordered(search.items) }

    /// The Calendar's two reads at once. A failed or cut-off read keeps what's shown.
    private func loadCalendar() async {
        #if DEBUG
        if group.id == "sample-group" {
            let sample = GroupCalendar.sample(now: .now)
            events = sample.events
            calendar.meetings = sample.meetings
            calendar.adds = group.isAdmin
            calendar.rule = group.isAdmin ? sample.rule : nil
            calendar.takesOff = group.isAdmin ? Set(sample.events.map(\.id)) : []
            calendarRead = true
            return
        }
        #endif
        let read = await groups.calendar(group.id)
        if let found = read.events { events = found }
        if let read = read.calendar {
            calendar = read
            calendarRead = true
        }
    }

    /// The cards' look and faces. Only those inside the Group are sent faces; a failed read keeps what's shown.
    private func loadFaces() async {
        #if DEBUG
        if group.id == "sample-group" {
            let people = Neighbor.samples.filter { $0.relation != .blocked }
                .map { GroupFace(userId: $0.id, displayName: $0.displayName, avatarUrl: $0.avatarUrl) }
            faces = GroupFaces(members: Array(people.prefix(6)), chat: Array(people.dropFirst(1).prefix(3)),
                               next: Array(people.dropFirst(2).prefix(4)), nextCount: 8,
                               friendsIn: ["sample:Dale Brunner"])  // Edit group's sample members are Junie and Dale
            return
        }
        #endif
        guard inside else { faces = GroupFaces(); return }
        if let next { GroupAgenda.shared.shown(group, next) }
        if let read = await groups.faces(group.id, next: next) { faces = read }
    }

    private func loadLook() async {
        #if DEBUG
        if group.id == "sample-group" {
            if groups.looks[group.id] == nil {
                groups.showLook(group.id, GroupLook(colour: .green, pinned: "Bring what you're working on. Thread and tea are on us."))
            }
            return
        }
        #endif
        await groups.readLook(group.id)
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

    // MARK: Pictures

    private var photos: [PlacePicture] { cover.photos(group.photos) }

    /// No photo: its logo on its Search backdrop, as an Event page draws a place it has no photo of.
    private var heroLogo: SearchLogo? {
        photos.isEmpty ? group.logo.flatMap { FeedCardImageSource($0).logo } : nil
    }

    private var hasHero: Bool { !photos.isEmpty || heroLogo != nil }

    @ViewBuilder
    private var hero: some View {
        if hasHero {
            Color.clear
                .aspectRatio(Metric.heroAspect, contentMode: .fit)
                .overlay(alignment: .top) {
                    GeometryReader { proxy in
                        Group {
                            if let logo = heroLogo {
                                FeedCardPlaceLogo(logo: logo, topShare: 0.29, sideShare: 0.43)
                            } else {
                                PhotoPager(urls: photos.map(\.url), page: $cover.page, shown: $cover.shown,
                                           value: cover.spoken(photos)) { cover.fail($0, of: group.photos) }
                            }
                        }
                        .frame(width: proxy.size.width, height: proxy.size.height + Event.heroUnderlap)
                    }
                }
                .pullStretch()
                .overlay(alignment: .bottomLeading) { credit }
                .overlay(alignment: .bottomTrailing) { counter }
        }
    }

    /// The photo on screen's credit, once it is drawn: the group's own site. A tap on it reports
    /// the photo (BP app place-photos 06).
    @ViewBuilder private var credit: some View {
        if let credit = cover.credit(photos) {
            PhotoCredit(names: [credit.line], report: PhotoReport(place: group.name, photo: credit.photo),
                        spoken: credit.spoken)
                .padding(.leading, Event.inset - PhotoCredit.edgeInset)
                .padding(.bottom, Event.counterBottom - PhotoCredit.edgeInset)
        }
    }

    @ViewBuilder private var counter: some View {
        if let text = cover.counter(photos) {
            PhotoCounter(text: text)
                .padding(.trailing, Event.inset)
                .padding(.bottom, Event.counterBottom)
        }
    }

    // MARK: Buttons

    private var topButtons: some View {
        HStack(spacing: 0) {
            EventPage.circleButton(glyph: Image(systemName: "arrow.left"), label: "Back") { dismiss() }
            Spacer(minLength: 0)
            // The Admin's opens Edit group (start-a-group 04), beside Share as the Event page's heart is; a member's,
            // Leave group, which the pill said before it turned into Invite (start-a-group 10).
            if group.isAdmin {
                EventPage.circleButton(glyph: Image(systemName: "ellipsis"), label: "Edit group") { editing = true }
            } else if actions.member(group).isMember, group.status != .rejected {
                EventPage.circleButton(glyph: Image(systemName: "ellipsis"), label: "More") { memberMenu = true }
                    // On the button, so iOS opens it beside the •••, not mid-page.
                    .confirmationDialog("", isPresented: $memberMenu) {
                        Button("Leave group", role: .destructive) { toggle() }
                    }
            }
            EventPage.circleButton(
                glyph: Image(systemName: "square.and.arrow.up").font(.sansSemibold(15)), label: "Share"
            ) {
                ShareCenter.shared.present(.group(group))
            }
        }
        .padding(.horizontal, Event.inset - (Event.tapBox - Event.button) / 2)
        .padding(.top, Event.buttonTop - (Event.tapBox - Event.button) / 2)
    }

    // MARK: The sheet

    /// In it, or running it: the cards that are only for those inside (Pinned, Add, the faces).
    private var inside: Bool { (actions.member(group).isMember || group.isAdmin) && group.status != .rejected }

    private var look: GroupLook { groups.looks[group.id] ?? GroupLook() }

    /// The Next card's get-together.
    private var next: TownGroup.Meeting? { locked ? nil : GroupCards.next(calendarRead ? calendar.meetings : group.meetings, now: .now) }

    private var sheet: some View {
        VStack(alignment: .leading, spacing: 0) {
            head.padding(.horizontal, Event.inset)
            cards
                .padding(.horizontal, GroupCardMetric.side)
                .padding(.top, GroupCardMetric.firstCard)
            tail.padding(.horizontal, Event.inset)
        }
        .padding(.bottom, Event.contentBottom)
        .frame(maxWidth: .infinity, alignment: .leading)
        .animation(reduceMotion ? .easeInOut(duration: 0.15) : Motion.smooth, value: actions.member(group).count)
        .animation(reduceMotion ? .easeInOut(duration: 0.15) : Motion.smooth, value: events)
        .animation(reduceMotion ? nil : Motion.smooth, value: look)
        .animation(reduceMotion ? nil : Motion.smooth, value: faces)
        .task(id: group.id) { await loadCalendar() }
        .task(id: group.id) { await loadLook() }
        .task(id: "\(group.id)|\(inside)|\(next?.day ?? "")|\(next?.time ?? "")") { await loadFaces() }
        .background(Hue.paper, in: UnevenRoundedRectangle(topLeadingRadius: Event.sheetCorner,
                                                         topTrailingRadius: Event.sheetCorner, style: .continuous))
        .padding(.top, hasHero ? 0 : Event.buttonTop + Event.button + Event.noPhotoGap)
    }

    /// The name, then what kind of Group, the town and its members on one line (frame 4).
    @ViewBuilder private var head: some View {
        Text(group.name)
            .font(.display(28))
            .lineSpacing(Event.nameLineSpacing)
            .foregroundStyle(Hue.ink)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
            .padding(.top, Event.titleTop)

        if locked {
            // Mock frame 7: the lock and the count on one line, in the kind line's place.
            Label(Self.privateLine(actions.member(group).count), systemImage: "lock")
                .labelStyle(PrivateLineStyle())
                .font(.sans(15))
                .foregroundStyle(Hue.inkSecondary)
                .padding(.top, Metric.kindTop)
        } else {
            // Counts you the instant you join: the number rolls.
            Text(Self.headLine(group, members: actions.member(group).count))
                .font(.sans(15))
                .foregroundStyle(Hue.inkSecondary)
                .monospacedDigit()
                .contentTransition(.numericText())
                .padding(.top, Metric.kindTop)
        }

        // Both checks said no (start-a-group 02): only its starter sees it, and this.
        if group.status == .rejected {
            Label("Couldn't start this group", systemImage: "exclamationmark.circle")
                .font(.sansSemibold(15))
                .foregroundStyle(Hue.ink)
                .padding(.top, Metric.whenTop)
        }
    }

    /// Frame 4's cards, 10 pt apart, each only with something to say.
    private var cards: some View {
        let fill = look.fill
        let plans = locked ? [] : GroupCalendar.plans(group, meetings: calendar.meetings, events: events)
        return VStack(spacing: GroupCardMetric.gap) {
            // The Admin's asks waiting on a private Group (start-a-group 03).
            if group.isPrivate, let count = waiting ?? group.requests {
                Button { showingRequests = true } label: {
                    GroupCard(label: "Requests", fill: fill) {
                        if count > 0 { GroupCardTitle(text: "\(count) waiting") }
                    }
                }
                .buttonStyle(.press(.squish))
                .accessibilityHint("Opens the requests")
            }

            if inside, let pinned = look.pinned {
                GroupCard(label: "Pinned", fill: fill) {
                    Text(pinned)
                        .font(.sansSemibold(GroupCardMetric.pinned))
                        .foregroundStyle(Hue.ink)
                        .lineSpacing(GroupCardMetric.pinned * 0.3)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
                .transition(.opacity)
            }

            if let next { nextCard(next, fill: fill) }

            // Once you're in (the chat's own read says).
            if groupChat, !locked {
                ChatRoomRow(title: "Group chat", isIn: actions.member(group).isMember && group.status != .rejected,
                            listed: { [id = group.id] in $0.chat(forGroup: id) ?? Self.sampleChat(id) },
                            ruled: false, access: { [id = group.id] in try await $0.groupAccess(id) },
                            route: { [group] _ in .groupChat(group) }, card: fill, faces: faces.chat)
            }

            // The Calendar (start-a-group 05): with something on it, or for whoever adds to it. Its page has the month.
            if !locked, !plans.isEmpty || calendar.adds || group.isAdmin {
                calendarCard(plans, fill: fill)
            }

            if inside, !faces.members.isEmpty {
                let others = max(actions.member(group).count - (actions.member(group).isMember ? 1 : 0), faces.members.count)
                GroupCard(label: "Members", fill: fill) {
                    MemberFaces(faces: faces.members,
                                more: GroupCards.more(total: others, shown: min(faces.members.count, GroupCardMetric.members)),
                                ring: fill)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Self.membersText(actions.member(group).count) ?? "Members")
                .transition(.opacity)
            }
        }
    }

    /// Next (frame 4): the get-together's day and time, where, Add for a member, and the faces of who added it.
    private func nextCard(_ next: TownGroup.Meeting, fill: Color) -> some View {
        let added = GroupAgenda.shared.state(group, next) != .off
        let me = added && inside ? GroupFace(userId: "me", displayName: profile.displayName, avatarUrl: profile.avatarUrl) : nil
        let who = GroupCards.nextFaces(others: faces.next, othersCount: faces.nextCount, me: me)
        let shown = min(who.faces.count, 4)
        return GroupCard(label: "Next", fill: fill) {
            GroupCardTitle(text: FeedWhenLine(eventDate: next.day, startTime: next.time)?.text ?? next.what)
            if let place = Self.nonempty(next.place) ?? Self.nonempty(group.location) {
                Text(place)
                    .font(.sans(GroupCardMetric.quiet))
                    .foregroundStyle(Hue.groupQuiet)
                    .lineLimit(2)
                    .padding(.top, GroupCardMetric.quietTop)
            }
            if inside {
                Button {
                    Haptics.light()
                    GroupAgenda.shared.toggle(group, next)
                } label: {
                    ZStack {
                        Text("Add").opacity(added ? 0 : 1)
                        Text("Added").opacity(added ? 1 : 0)
                    }
                    .font(.displaySemi(15))
                }
                .buttonStyle(MeetupPillStyle(height: GroupCardMetric.add, minWidth: 0, grey: added,
                                             sidePadding: GroupCardMetric.addSide))
                .animation(.easeInOut(duration: reduceMotion ? 0.15 : RealLifeActions.flip), value: added)
                .accessibilityLabel(added ? "Added to your Calendar" : "Add to your Calendar")
                .padding(.vertical, GroupCardMetric.tapGrow).contentShape(Rectangle()).padding(.vertical, -GroupCardMetric.tapGrow)
                .padding(.top, GroupCardMetric.addTop)
            }
        } side: {
            if !who.faces.isEmpty {
                FaceHeap(faces: Array(who.faces.prefix(shown)), more: GroupCards.more(total: who.count, shown: shown),
                         ring: fill, spoken: "\(who.count) added")
                    .transition(.opacity)
            }
        }
        .animation(reduceMotion ? nil : Motion.smooth, value: who.count)
    }

    /// Calendar (frame 4): the next four days with something on, as date tiles; a tap opens the month on its page.
    private func calendarCard(_ plans: [DailyEvent], fill: Color) -> some View {
        let today = YouCalendar.calendar.startOfDay(for: .now)
        let days = Array(Set(plans.map { YouCalendar.calendar.startOfDay(for: $0.starts) }).filter { $0 >= today }
            .sorted().prefix(GroupCardMetric.tiles))
        return Button { showingCalendar = true } label: {
            GroupCard(label: "Calendar", fill: fill) {
                if days.isEmpty {
                    Text("Nothing planned yet")
                        .font(.sans(GroupCardMetric.quiet))
                        .foregroundStyle(Hue.groupQuiet)
                } else {
                    HStack(spacing: GroupCardMetric.tileGap) {
                        ForEach(days, id: \.self) { GroupDateTile(day: $0) }
                    }
                }
            }
        }
        .buttonStyle(.press(.squish))
        .accessibilityHint("Opens the calendar")
    }

    /// About and the Group's own website, under the cards as before.
    @ViewBuilder private var tail: some View {
        if let about = Self.nonempty(group.about) {
            section("About")
            Text(about)
                .font(.sans(15))
                .foregroundStyle(Hue.ink)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, Metric.sectionBodyTop)
        }

        if locked {
            MembersOnlyBox().padding(.top, Metric.sectionTop)
        }

        if let page = group.pageUrl, let row = BusinessPage.rows([PlaceLink(kind: "website", url: page)]).first {
            InfoPill(glyph: row.glyph, text: row.text, url: row.url, hint: "Opens the link",
                     glyphBox: SearchMetric.bizGlyphBox)
                .padding(.top, Metric.linkTop)
        }
    }

    /// The Calendar card's page: the month, its days' lists, the + and Add when you meet (start-a-group 05).
    private var calendarPage: some View {
        let plans = GroupCalendar.plans(group, meetings: calendar.meetings, events: events)
        return ScrollView(showsIndicators: false) {
            GroupCalendarView(plans: plans, adds: calendar.adds, admin: group.isAdmin,
                              meets: group.schedule != nil || calendar.rule != nil, takesOff: calendar.takesOff,
                              add: { newEvent = true }, setMeets: setMeets,
                              open: { opener?.push($0) }, takeOff: takeOff)
                .padding(.horizontal, Event.inset)
                .padding(.bottom, Event.contentBottom)
        }
        .background(Hue.paper.ignoresSafeArea())
        .navigationTitle("Calendar")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .animation(reduceMotion ? .easeInOut(duration: 0.15) : Motion.smooth, value: events)
        .sheet(isPresented: $newEvent) {
            NewPostSheet(places: places, me: profile, onShared: {
                HelloInbox.shared.add(.posted($0))
                Task { await loadCalendar() }
            }, group: group)
            .presentationDragIndicator(.visible)
        }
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

    /// The sample Group's chat (`-group-admin`), so its card shows a last word; nil for any other.
    private static func sampleChat(_ id: String) -> Chat? {
        #if DEBUG
        guard id == "sample-group" else { return nil }
        return Chat(chatId: "sample-chat", kind: .club, name: nil, others: [], lastKind: "text",
                    lastBody: "Who's bringing the good scissors Tuesday?", lastMine: false, lastSender: "Marlene Ostendorf",
                    lastAt: ISO8601DateFormatter().string(from: Date.now.addingTimeInterval(-120)), unread: true,
                    request: false, waiting: false, event: nil, lastHost: nil, isHost: nil, lights: nil, clubId: id)
        #else
        return nil
        #endif
    }

    private func section(_ title: String) -> some View {
        Text(title)
            .font(.displaySemi(17))
            .foregroundStyle(Hue.ink)
            .accessibilityAddTraits(.isHeader)
            .padding(.top, Metric.sectionTop)
    }

    // MARK: Join group

    /// Meetup's charcoal pill over a fade to the page. One tap joins: "You're in!" at once, the pill
    /// shrinks into Invite at the right and the Event page's glass bar comes up around it, with
    /// "Leave group?" under the words (Jesse, 2026-10-18: inside the group you can leave), over the
    /// RSVP pill's 0.18 s, both ways. It stays one button, so VoiceOver keeps its place. A join
    /// the server refuses holds, turns back, then shakes.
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
        .background {
            LinearGradient(colors: [Hue.paper.opacity(0), Hue.paper], startPoint: .top, endPoint: .bottom)
                .padding(.top, -Metric.fadeAbovePill)
                .ignoresSafeArea(edges: .bottom)
                .allowsHitTesting(false)
        }
    }

    /// Join group, full width; once you're in, "+ Invite" in the middle (frame 4), which opens Invite friends. It
    /// stays one button whose pill shrinks into the other over the RSVP pill's 0.18 s, both ways, so VoiceOver keeps
    /// its place. Leaving is the •••'s.
    private var memberBar: some View {
        let isMember = actions.member(group).isMember
        let failures = actions.memberFailureCount(group.id)
        let size = RSVPArea.Size.page
        return Button {
            if isMember { inviting = true } else { toggle() }
        } label: {
            // Both faces stay inside the pill and cross-fade as it shrinks.
            ZStack {
                Text("Join group")
                    .opacity(isMember ? 0 : 1)
                HStack(spacing: GroupCardMetric.invitePlus) {
                    Image(systemName: "plus").font(.glyph(size.top + 1, weight: .semibold))
                    Text("Invite")
                }
                .opacity(isMember ? 1 : 0)
            }
            .font(.displaySemi(size.top))
            .frame(maxWidth: isMember ? nil : .infinity)
        }
        .buttonStyle(MeetupPillStyle(height: Metric.pillHeight, minWidth: 0,
                                     sidePadding: isMember ? GroupCardMetric.invitePad : 20))
        .turnBackShake(failures: failures, shakes: !reduceMotion && tappedAt != failures)
        .accessibilityLabel(isMember ? "Invite" : "Join group")
        .accessibilityValue(isMember ? "Joined" : "")
        .accessibilityHint(isMember ? "Invite friends to the group" : "")
        .frame(maxWidth: .infinity)
        .padding(.horizontal, Metric.pillSide)
        // Reduce Motion: shorter, as the RSVP pill (`RSVPArea`).
        .animation(.easeInOut(duration: reduceMotion ? 0.15 : RealLifeActions.flip), value: isMember)
        .padding(.bottom, Metric.pillBottom)
        .background {
            LinearGradient(colors: [Hue.paper.opacity(0), Hue.paper], startPoint: .top, endPoint: .bottom)
                .padding(.top, -Metric.fadeAbovePill)
                .ignoresSafeArea(edges: .bottom)
                .allowsHitTesting(false)
        }
    }

    /// Join group and "Leave group?" both flip being in it; a write the server refuses turns back
    /// and shakes the pill.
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

    // MARK: Words (SearchModelTests)

    /// "Private group · 12 members", mock frame 7; "Private group" before anyone is in it.
    static func privateLine(_ members: Int) -> String {
        ["Private group", membersText(members)].compactMap { $0 }.joined(separator: " · ")
    }

    /// "Running · St. Joseph · 42 members", frame 4: the kind line and the members, never "0 members".
    static func headLine(_ group: TownGroup, members: Int) -> String {
        [kindLine(group), membersText(members)].compactMap { $0 }.joined(separator: " · ")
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

/// The lock glyph a little closer to its words than a Label's, as the mock's 6 pt.
private struct PrivateLineStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 6) {
            configuration.icon.font(.glyph(13, weight: .semibold))
            configuration.title
        }
        .accessibilityElement(children: .combine)
    }
}
