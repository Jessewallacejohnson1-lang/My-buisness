//
//  RootView.swift
//  Block Party — the account gate over the tab shell: no account → onboarding's Welcome; an account → tabs.
//

import SwiftUI

/// The destinations, in bar order (2026-09-18; Search took Business's slot on
/// 2026-09-29, Jesse; Friends came into the middle on 2026-11-01, BP app docs/plans/five-tabs;
/// the Block Party tab left on 2026-12-10, five-tabs 17: a neighbour's bar is four tabs, an
/// Owner's keeps Insights in its place, `bar(business:)`).
/// `Int`-backed because the page
/// slide derives its direction from the order: moving right through the bar slides
/// the content the way a thumb expects.
enum Tab: Int, CaseIterable, Identifiable {
    /// The town feed — everything happening on the block, for everyone.
    case town
    /// An Owner's Insights (Jesse, 2026-12-06, BP app business-accounts 11), in the slot the Block Party tab
    /// had (five-tabs 17: "it turns into an Insights tab"). A neighbour's bar has no such tab.
    case insights
    /// Friends, in the middle: neighbours, requests, what friends are going to, and Groups.
    /// It was a page pushed from the Town bar's friends mark until 2026-11-01.
    case friends
    /// Search: the magnifier that sat at the Town bar's leading edge until 2026-09-29.
    case search
    /// Their own profile.
    case you

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .town:     return "Town"
        case .insights: return "Insights"
        case .friends:  return "Friends"
        case .search:   return "Search"
        case .you:      return "You"
        }
    }

    /// The resting glyph, drawn as an ink outline. The selected tab shows the filled
    /// `selectedSymbol` in the same ink, as Instagram's bar does. Search draws BP's own
    /// traced magnifier instead (`MagnifierGlyph`), and Town BP's own rounder house
    /// (`HouseGlyph`, 2026-10-30); their names are only large-content stand-ins.
    /// Insights is Apple's bar chart (five-tabs 17). Friends is Apple's two people, the mark that
    /// led the Town bar, as Facebook's Friends tab draws them.
    var symbol: String {
        switch self {
        case .town:     return "house"
        case .insights: return "chart.bar"
        case .friends:  return "person.2"
        case .search:   return "magnifyingglass"
        case .you:      return "person"
        }
    }

    /// A magnifier has no fill: selected, it thickens instead (`MagnifierGlyph.bold`).
    var selectedSymbol: String { self == .search ? symbol : symbol + ".fill" }

    /// The tabs a bar shows, in order: an Owner's has Insights second (and Create in Friends' slot); a
    /// neighbour's is Town, Friends, Search and You (five-tabs 17).
    static func bar(business: Bool) -> [Tab] {
        business ? allCases : allCases.filter { $0 != .insights }
    }
}

struct RootView: View {
    @EnvironmentObject private var auth: AuthStore
    /// Your profile (BP app codebase-health-2 09): made here, where it reads while onboarding is up,
    /// and handed to the shell's `AppSession`; every screen finds it in the environment.
    @State private var profile = ProfileModel()

    /// The neighbour's System / Light / Dark choice (its switch went with the town
    /// menu on 2026-10-25; a saved choice still applies). Held
    /// here because THIS is the root of the presentation `.preferredColorScheme`
    /// acts on — the request has to be made once, at the top, or a sheet and the
    /// screen behind it can disagree about what appearance they are in.
    @StateObject private var appearance = AppearanceStore.shared

    var body: some View {
        Group {
            #if DEBUG
            if LaunchFlags.has(.feedCardGallery) {
                // Preview the static feed-card states full-screen (bypassing the auth
                // gate) so the component can be verified headlessly.
                FeedCardGallery()
            } else if LaunchFlags.has(.townFeedPreview) {
                // The Town feed over fixtures, without auth or network, so
                // both card shapes and the ranked order can be screenshotted.
                TownFeedPreview()
            } else if LaunchFlags.has(.reviewQueuePreview) {
                // The admin Review queue over made-up and real items, without auth or
                // network. Its only real entry is the admin's profile, which a clean
                // simulator can't reach. Add `-review-queue-fail` to make every decision
                // fail, so the row coming back with a shake can be recorded. An item's
                // Event page reads the shell's actions, so the preview gets its own.
                ModerationView(preview: true)
                    .environment(RealLifeActions.preview)
            } else if LaunchFlags.has(.showSkeletons) {
                // Preview the per-tab shimmer skeletons (bypassing the auth gate).
                SkeletonGalleryPreview()
            } else {
                gate
            }
            #else
            gate
            #endif
        }
        // THE APPEARANCE SWITCH, APPLIED ONCE, HERE — on the ROOT of the window's
        // content, not on `gate` below. `gate` is only the auth branch: every DEBUG
        // preview root above bypasses it, and a preference attached there would
        // silently do nothing on exactly the screens used to verify it.
        //
        // `.system` resolves to no request, so the app keeps following the phone —
        // except while the Town feed holds the clock (`AppearanceStore.holdsClock`),
        // when it requests the phone's own scheme: with no request iOS 26 inks the
        // clock from whatever scrolls under it, white over every dark photo.
        // `.light` / `.dark` turn the hosting window's interface style over, which is
        // why every `Hue` token, every `.glassEffect` surface and every presented
        // sheet move together.
        //
        // NOT `.environment(\.colorScheme, …)`: that forces a value into the SwiftUI
        // tree only, leaving the UIKit-backed materials resolving the device's
        // appearance underneath the ink drawn on them. It was removed a commit ago
        // (see the note further down this file) and must not come back.
        .preferredColorScheme(appearance.requestedScheme)
        // Above the shell, its sheets and covers, and the DEBUG preview roots: Edit interests and
        // the name sheet open from all of them.
        .environment(profile)
        #if DEBUG
        // The preview roots above show cards without the shell; the shell sets its own.
        .environment(RealLifeActions.preview)
        #endif
        .onAppear {
            // ponytail: the first window scene; per-scene following if iPad
            // multi-window ever matters.
            if let scene = UIApplication.shared.connectedScenes.first(where: { $0 is UIWindowScene }) as? UIWindowScene {
                appearance.followPhone(on: scene.screen)
            }
        }
        #if DEBUG
        // `-appearance <state>` / `-appearance-demo` set an appearance for screenshots;
        // nothing in the app sets one since the town menu went (2026-10-25).
        .task { appearance.applyDebugLaunchArguments() }
        #endif
    }

    /// Only an account someone made or logged into gets past the Welcome (Jesse, 2026-11-02: "dont
    /// allow people in app without logged in", BP app onboarding 27). Screenshot runs
    /// (`-skip-onboarding`, or `-onboarding` opening one step) and UI tests reinstall with no
    /// account, so DEBUG lets those in without one; a launch with none of them meets the gate.
    private var hasAccount: Bool {
        #if DEBUG
        if LaunchFlags.has(.skipOnboarding) || LaunchFlags.has(.uiTests) || LaunchFlags.has(.onboarding) {
            return true
        }
        #endif
        return auth.hasAccount
    }

    /// No account on the phone, once the launch has looked for a kept one.
    private var signedOut: Bool { !auth.booting && !hasAccount }

    /// Onboarding is up: the Welcome with no account, else until the flow is done.
    private var flowUp: Bool { !Self.tabsUp(hasAccount: hasAccount, onboardingUp: onboardingUp) }

    /// The tabs come up only with an account and with onboarding done.
    nonisolated static func tabsUp(hasAccount: Bool, onboardingUp: Bool) -> Bool { hasAccount && !onboardingUp }

    /// A neighbour's code from the iPhone camera (friends 07), or a Group's link (start-a-group 07). The tabs open it (`Opener.openWaiting`)
    /// but it's caught here, above the gate, so it's known whether it came with no account and it's
    /// let go when an account ends. Left to SwiftUI, a link opened behind the Welcome waits for the
    /// next `onOpenURL` to appear, whoever's account that is.
    @State private var code = WaitingCode()

    /// A tap on an alert (notifications 02) waits like a link, once the launch has found the account; with none it's
    /// let go, so an alert never sends a friend request as a scanned code would.
    private func openTap() {
        guard !auth.booting, Push.taps.waiting != nil, let tap = Push.taps.take(), hasAccount else { return }
        switch tap {
        case .link(let url): code.opened(url, signedOut: false)
        case .chat(let id): code.openChat(id)
        case .bell, .town, .you: code.openPage(tap)
        }
    }

    /// Onboarding's steps and answers on the phone; its finish hands them to Your profile, which
    /// stamps and saves them once an account exists (BP app codebase-health-2 10).
    @State private var onboarding = OnboardingStore()

    /// A first launch shows onboarding (BP app docs/plans/onboarding, on since ticket 24). Every
    /// screenshot run reinstalls the app, so DEBUG `-skip-onboarding` skips it for other screens'
    /// proofs (eyes.py adds it), and so does `-ui-tests` without `-onboarding`.
    private var onboardingUp: Bool {
        #if DEBUG
        if LaunchFlags.has(.skipOnboarding) || (LaunchFlags.has(.uiTests) && !LaunchFlags.has(.onboarding)) {
            return false
        }
        #endif
        // Finished here, the last screen stays up under the Done island till the answers land.
        return !onboarding.finished || (onboarding.finishedHere && !profile.answersLanded)
    }

    private var gate: some View {
        // Onboarding (the Welcome, Log in and Create account with no account), then the tabs.
        Group {
            if flowUp {
                // Finished, the last screen waits under the island for the answers: nothing on it answers.
                OnboardingFlow(store: onboarding)
                    .allowsHitTesting(!onboarding.finished || !hasAccount)
                    .transition(.opacity)
            } else {
                MainTabsView(profile: profile, code: $code, welcoming: onboarding.welcoming).transition(.opacity)
            }
        }
        .animation(.smooth(duration: 0.35), value: flowUp)
        // The launch plays on over whatever a link opened.
        .onOpenURL { url in code.opened(url, signedOut: signedOut) }
        .onChange(of: Push.taps.waiting, initial: true) { openTap() }
        .onChange(of: auth.booting) { openTap() }
        .overlay {
            if onboarding.welcoming {
                OnboardingDone(name: onboarding.displayName ?? "") { onboarding.welcoming = false }
            }
        }
        // The launch's account, or a new one: your profile's read, and what onboarding owes it.
        .task(id: auth.userId) { await profile.arrived(onboarding) }
        // At the launch and each sign-in, the phone's push token goes to the account (notifications 02).
        .task(id: auth.userId) { if auth.userId != nil { await Push.refresh() } }
        // Signed out, or a token the server turned down: the next account starts on a clean Welcome.
        .onChange(of: signedOut, initial: true) { _, out in
            guard out else { return }
            onboarding.reset()
            profile.forgetOnboarding()
            code.foundNoAccount()
        }
        // An account ended (under-13's Close, a token the server turned down): a code still waiting
        // isn't the next person's. Not on `signedOut`, which fires as the launch finishes looking.
        .onChange(of: auth.userId) { old, new in if old != nil, new == nil { code.forget() } }
        .onChange(of: onboarding.finished) { _, done in
            guard done, onboarding.finishedHere else { return }
            // Here, before the tabs come up, so the hello pill doesn't say a second welcome.
            HelloDrop.saidWelcome()
            profile.finished(onboarding)
        }
    }
}

/// The authed shell: the five tabs and the sheets and covers they open.
struct MainTabsView: View {
    /// In its own app when that's on the phone, else in the in-app browser.
    private var openLink: (URL) -> Void { opener.openLink }

    /// A website stays inside Block Party, as Instagram's do, so the tap can't lose your place
    /// (Jesse, 2026-11-06, BP app backlog 21). Mail, Settings and Apple Maps go as ever.
    private var opensLinks: OpenURLAction {
        OpenURLAction { url in
            guard ["http", "https"].contains(url.scheme?.lowercased()),
                  url.host()?.lowercased() != "maps.apple.com" else { return .systemAction }
            openLink(url)
            return .handled
        }
    }

    /// The tab on screen, read only by the tab stack and the bar (`ReadTab`), so a switch redraws
    /// those two and not this whole view (tab-lag 01: it cost every switch about 60 ms on the iPhone).
    @State private var tabs: TabSelection
    private var tab: Tab {
        get { tabs.tab }
        nonmutating set { tabs.tab = newValue }
    }
    @EnvironmentObject private var auth: AuthStore
    @Environment(\.scenePhase) private var scenePhase
    /// A neighbour's code waiting for these tabs (`RootView`).
    @Binding private var code: WaitingCode
    /// Onboarding's Done island is up.
    private let welcoming: Bool
    private let launch = LaunchStage.shared

    /// Connect LinkedIn for someone who picked Business & networking before it asked (BP app friends 10).
    @State private var askingLinkedIn = false

    init(profile: ProfileModel, code: Binding<WaitingCode>, welcoming: Bool) {
        _code = code
        self.welcoming = welcoming
        // Town, or a DEBUG `-open-tab` override.
        _tabs = State(initialValue: TabSelection(MainTabsView.initialTab()))
        let session = AppSession(profile: profile)
        _session = State(initialValue: session)
        // Back after iOS shut the app down: the feed you left, and the Event page on top while the
        // feed still has it (`LeftOff`).
        if let left = LeftOff.claim() {
            session.resume(left)
            if let tab = Tab(rawValue: left.tab) { _tabs = State(initialValue: TabSelection(tab)) }
        }
        // DEBUG `-profile-settings`: Settings on the stack from the first frame, as a page put back is (`ProfileView`
        // holds its page).
        if ProfileView.debugSettings() { session.opener.push(SettingsRoute()) }
    }

    /// DEBUG-only: `-open-tab town|insights|friends|search|you` launch argument selects
    /// the starting tab, so simulator verification can screenshot any tab
    /// without UI driving. No effect in release builds or without the flag.
    private static func initialTab() -> Tab {
        #if DEBUG
        // Your Profile is the You tab now (five-tabs 03); the old flag still lands there.
        if LaunchFlags.has(.openProfile) { return .you }
        if let tab = LaunchFlags.value(.openTab) {
            switch tab {
            case "town":     return .town
            case "insights": return .insights
            case "friends":  return .friends
            case "search":   return .search
            case "you":      return .you
            default:         break
            }
        }
        #endif
        return .town
    }

    /// The models every tab shares, and what an account change, coming back and going away do
    /// to them (BP app codebase-health 22).
    @State private var session: AppSession
    private var searchModel: SearchModel { session.searchModel }
    private var townFeed: TownFeed { session.townFeed }
    private var actions: RealLifeActions { session.actions }
    private var friendsBook: FriendsBook { session.friendsBook }
    private var chats: ChatBook { session.chats }
    private var you: YouModel { session.you }
    /// Switched to your Place and You shows it: the tab bar's You is its logo (business-accounts 14).
    private var youPlace: PostingAs? {
        let owner = session.owner
        guard owner.youShows(places: searchModel.items, placesLoaded: searchModel.placesLoaded) != .profile else { return nil }
        return owner.postingAs(places: searchModel.items)
    }
    private var likes: YouModel { session.likes }
    private var eventOfTheDay: EventOfTheDay { session.eventOfTheDay }
    private var notices: Notices { session.notices }
    private var opener: Opener { session.opener }
    /// Your Going in your iPhone Calendar, kept up to date from here while its switch in
    /// Profile is on (BP app docs/plans/you-tab, ticket 05).
    @State private var calendarSync = CalendarSync()
    /// Counts taps on the Town tab while on Town (`TownView.tappedAgain`).
    @State private var townTappedAgain = 0
    /// New post as a sheet: Create, your Place's page, your post on its way (BP app references/post-screen).
    @State private var creating = false
    /// New post from the Post button, opened and closed with Cash App's circle (BP app backlog 45).
    @State private var reveal = PostReveal()
    /// The Town feed is reading down (`TabBarCompactKey`): the tab bar rests small.
    @State private var tabBarCompact = false
    /// Your profile: the You tab's photo in the bar, and New post's name line.
    private var profile: ProfileModel { session.profile }
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// One stack over the whole shell, so a pushed event page covers the tab bar
    /// and the edge swipe brings the town back under the finger. The shell draws
    /// its own chrome, so the system bar is hidden with `.toolbar(.hidden)` —
    /// never `navigationBarBackButtonHidden`, which kills the swipe back.
    /// `SwipeBack` keeps that swipe alive once the pushed page hides the bar too.
    var body: some View {
        @Bindable var open = opener
        NavigationStack(path: $open.path) {
            shell
                .toolbar(.hidden, for: .navigationBar)
                .background { SwipeBack().frame(width: 0, height: 0) }
                .modifier(ShellPages(session: session))
        }
        // The doors the cards and pages read, made once by the opener (codebase-health-3 06).
        .environment(\.hostOpener, opener.hostDoor)
        .environment(\.openNews, opener.newsDoor)
        .environment(\.viewOnMap, opener.mapDoor)
        .environment(opener)
        // The Event calendar, for Search's pill and small map, the Week, Place pages and the map (codebase-health-4 03).
        .environment(session.calendar)
        // The map is a destination, not a tab: full screen, with its own close, and its card opens the Event page on
        // the map's own stack (BP app references/map-reset). Out here, not on the stack's root, so it rises over a
        // pushed Event page too (inside-cards 19), and closing it lands back on that page where it was.
        .fullScreenCover(isPresented: $open.showMap, onDismiss: { opener.mapDoor.ask = nil }) {
            SJMapView(onClose: { opener.showMap = false }, request: opener.mapDoor)
                .environment(\.hostOpener, nil)
                .environment(actions)
                .environment(friendsBook)
                .environment(townFeed)
                .environment(searchModel)
                .environment(session.calendar)
                .environment(session.liveGames)
                .timesOpen("map")
        }
        // A neighbour's code from the iPhone camera (friends 07): their page once the launch and the
        // Done island are over, so it opens where it can be seen (Jesse, 2026-11-06).
        .onChange(of: code.id, initial: true) { openWaitingCode() }
        .onChange(of: code.group, initial: true) { openWaitingCode() }
        .onChange(of: code.event, initial: true) { openWaitingCode() }
        .onChange(of: code.chat, initial: true) { openWaitingCode() }
        .onChange(of: code.page, initial: true) { openWaitingCode() }
        .onChange(of: codeReady) { openWaitingCode() }
        // A Group's link the Town can't see yet (start-a-group 07).
        .alert("This group isn't ready yet", isPresented: $open.groupNotReady) {}
        // The ask before Apple's, at the first Attend, message or Add friend (notifications 03).
        .sheet(item: Bindable(PushAsk.shared).showing) { PushAskSheet(moment: $0) }
        // Picked Business & networking before Connect LinkedIn came: asked once, when your row is read and the launch
        // and welcome are done (friends 10).
        .onChange(of: codeReady && (profile.rowRead || LaunchFlags.has(.linkedinAsk)), initial: true) { _, ready in
            let auth = AuthStore.shared
            guard ready, LaunchFlags.has(.linkedinAsk)
                    || (Supabase.app.mode == .live
                        && LinkedIn.shouldAsk(picked: profile.interestIds, link: profile.linkedin,
                                              realAccount: auth.hasAccount, asked: LinkedIn.asked(auth.userId)))
            else { return }
            askingLinkedIn = true
        }
        .sheet(isPresented: $askingLinkedIn) {
            LinkedInCard { profile.linkedin = $0.absoluteString }
                .onAppear { LinkedIn.markAsked(AuthStore.shared.userId) }
        }
        .sheet(isPresented: $creating) {
            NewPostSheet(places: NewEventPlaces.ordered(searchModel.items), me: profile, onShared: shared, onPosted: posted)
                .presentationDragIndicator(.visible)
        }
        // The Post button's New post: presented with no slide of its own over its circle, fading in and out on it.
        .fullScreenCover(isPresented: Bindable(reveal).presented) {
            NewPostSheet(places: NewEventPlaces.ordered(searchModel.items), me: profile, onShared: shared, onPosted: posted,
                         close: { reveal.close(reduceMotion: reduceMotion) })
                // Faded in under a sheet of its own paper, not by its own opacity: faded itself, its parts faded one by one
                // and the grey Post pill went dark on the way (eyes pass, 2026-12-10).
                .overlay { Hue.paper.opacity(reveal.shown ? 0 : 1).ignoresSafeArea().allowsHitTesting(false) }
                .presentationBackground(.clear)
        }
        // The business setup: from a business sign-up once the app is up, or a Place page's "Is this your business?"
        // (business-accounts 03). Closing it reads your Place again; See your page opens it.
        .fullScreenCover(item: Bindable(session.owner).setup) { start in
            BusinessSetup(api: session.owner.api, start: start, seeRequest: {
                // You under the cover first, so the cover goes down onto it, not onto the tab it came from; its row,
                // read at the launch, reads again meanwhile (business-accounts 19).
                opener.open(.tab(.you))
                session.owner.setup = nil
                Task { await session.owner.refresh() }
            }) { page in
                session.owner.setup = nil
                Task {
                    await session.owner.refresh()
                    if let page, page.isPage {
                        opener.open(.townPage(.page(id: page.entryId, name: page.name)))
                    } else if let page {
                        // A Place the owner just added isn't in Search yet.
                        if !searchModel.items.contains(where: { $0.entryId == page.entryId }) { await searchModel.reloadPlaces() }
                        opener.openPlace(entry: page.entryId)
                    }
                }
            }
            .environment(searchModel)
            .environment(session.calendar)
        }
        .onChange(of: codeReady, initial: true) { if codeReady { session.owner.openSetupIfAsked() } }
        // An Owner's bar has Insights, a neighbour's not (five-tabs 17): off a tab the bar no longer has, back to Town.
        .onChange(of: session.owner.business, initial: true) {
            tabs.bar = bar
            leaveTabNotInBar()
        }
        .onChange(of: session.owner.read) { leaveTabNotInBar() }
        // Post on your Place's page.
        .onChange(of: session.owner.composing) { _, asked in
            guard asked else { return }
            session.owner.composing = false
            creating = true
        }
        // Edit on your own post's ••• (town-feed 44), from Town, Following or the bell's post page: New post on it.
        .sheet(item: Bindable(townFeed.hides).editing) { post in
            NewPostSheet(places: NewEventPlaces.ordered(searchModel.items), me: profile, editing: post,
                         onEdited: { townFeed.hides.saved($0) })
                .presentationDragIndicator(.visible)
        }
        #if DEBUG
        // `-new-post`: New post open at launch; `-new-post-state <state>`: the faded card on Town.
        .task {
            if let state = LaunchFlags.value(.newPostState) { PostOutbox.shared.sample(state) }
            if LaunchFlags.has(.newPost) { creating = true }
            // `-group-admin admin|member|edit|hand|close`: a sample Group's page, yours to run or not (start-a-group 04).
            // With `-start-group`, its sheet opens it instead.
            if let group = TownGroup.sampleForAdmin, LaunchFlags.value(.startGroup) == nil {
                actions.read([group])
                opener.open(.group(group))
            }
        }
        #endif
        .onAppear {
            // The opener asks the shell which tab is up and switches it as a tap does.
            let tabs = tabs
            opener.tab = { tabs.tab }
            opener.select = { [self] in select($0) }
        }
        // The day's first open says hello, then one thing about the town (hello-drop 01).
        .overlay(alignment: .top) {
            HelloDropView(pill: session.helloPill, open: { opener.open(hello: $0) })
        }
        // After Join group: "Add to your Agenda?" (rsvp-and-groups 09), over the Group page's bar
        // or the tab bar.
        .overlay(alignment: .bottom) { AgendaToast() }
        // The iPhone Calendar follows the Going (ticket 05).
        .background { CalendarFollower(sync: calendarSync) }
        // Outside the stack, so pushed pages and sheets read the same one.
        .environment(actions)
        // Every tap on a card or page, whatever the tab (feed-learns 02).
        .environment(\.feedViews, townFeed.views)
        // A game's newest score, on whichever page shows it (codebase-health-2 08).
        .environment(session.liveGames)
        // The bell's dot and its page.
        .environment(notices)
        .environment(friendsBook)
        .environment(chats)
        // Your Place, for its page, You and the tab bar (business-accounts 03).
        .environment(session.owner)
        .onAppear {
            // Who the share sheet's people row lists and sends through (BP app share-sheet 01).
            ShareCenter.shared.chats = chats
            ShareCenter.shared.friends = friendsBook
            ShareCenter.shared.groups = session.groups
            ShareCenter.shared.actions = actions
            // The pencil's sheet and a Profile open a chat on the shell's stack.
            chats.push = { opener.push($0) }
            // A chat's +: your Going and your hearts, read now if nothing has read them yet, else the Town's.
            chats.eventsToSend = {
                if you.going == nil { await you.refresh() }
                if likes.going == nil { await likes.refresh() }
                let now = Date()
                return ChatLook.eventsToSend(
                    going: YouCalendar.going(read: you.going ?? [], tapped: Array(actions.goingTapped.values),
                                             isGoing: { actions.going($0).isGoing }, first: YouCalendar.firstDay(of: now)),
                    liked: YouCalendar.liked(read: likes.going ?? [], tapped: Array(actions.likedTapped.values),
                                             isLiked: { actions.heart($0).isHearted }, now: now),
                    town: townFeed.cards, now: now)
            }
        }
        // A neighbour's page lays their groups and your shared plans over the You tab's reads.
        .environment(you)
        // The Town's Groups, for every screen that shows one.
        .environment(session.groups)
        // The Event of the day's picks, for the You Agenda's empty day (first-look 06).
        .environment(session.eventOfTheDay)
        .environment(session.dayPicks)
        // The friend sheet and its refusals (follows 05).
        .friendSurfaces(friendsBook, actions: actions)
        // Each list the Town feed lands, kept or read: Events of what you follow found since the
        // last look go to the hello pill and the bell (hello-drop 07), and ask for their pictures (added-pill 05).
        .onChange(of: townFeed.entries?.map(\.id)) {
            session.helloPill.look(at: townFeed.entries?.compactMap(\.card) ?? [])
        }
        // Another account, none, or the same one logged in for real: the session resets every
        // model, then reads for this one, so Join comes up at once even on an event page already
        // open. Here, not on the stack's root, which a pushed page covers. The key's first part
        // is the account's id, "" for none.
        .onChange(of: auth.accountKey) { old, _ in
            session.accountChanged(from: old[0].isEmpty ? nil : old[0], to: auth.userId,
                                   signedIn: auth.isSignedIn)
        }
        // Onboarding's answers landed after the tabs opened: the feed reads again, sorted to them.
        .onChange(of: profile.lateLandings) { Task { await townFeed.reload() } }
        .task { await session.launched() }
        .task(id: codeReady) { await buildTabsEarly() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { session.wentAway() }
            if phase == .active { session.cameForward(on: tab) }
        }
        // The notification, not `scenePhase`: that waits on a redraw, and on a busy phone iOS can
        // suspend the app first (measured, 2026-11-06).
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didEnterBackgroundNotification)) { _ in
            session.keepSpot(on: tab)
        }
        // An alert while the app is open goes to the iPhone's list; the dots read again (notifications 03).
        .onReceive(NotificationCenter.default.publisher(for: Push.arrived)) { _ in session.pushArrived() }
        .onAppear { openLaunchPages() }
        .environment(\.openURL, opensLinks)
    }

    /// The pages DEBUG launch flags open (`-open-friends`, `-open-team` and the rest). Its own
    /// function, out of `body`: Xcode 26.6 couldn't type-check the body with it inside in time.
    private func openLaunchPages() {
        // DEBUG: `-open-friends` lands on the Friends tab.
        if LaunchFlags.has(.openFriends) { tab = .friends }
        if LaunchFlags.has(.openNotifications) { opener.open(.notifications) }
        // `-open-map` raises the map on launch, for screenshots: its real way in is a tap.
        if LaunchFlags.has(.openMap) { opener.open(.townMap) }
        #if DEBUG
        // `-open-team <uuid>` pushes that local school's page (school-activities 02).
        if let id = LaunchFlags.value(.openTeam),
           let team = try? JSONDecoder().decode(Game.Team.self, from: Data(
               #"{"name":"","id":"\#(id)","local":true}"#.utf8)) {
            opener.open(.team(team))
        }
        // `-open-page town|city|<page uuid>` pushes that page (follows 04; any other by its id, business-accounts 08).
        if let kind = LaunchFlags.value(.openPage).flatMap({ value in
            TownPageKind(slug: value) ?? UUID(uuidString: value).map { _ in .page(id: value, name: "") } }) {
            opener.open(.townPage(kind))
        }
        // `-open-event <id>` pushes that Event's page once the Town feed has it (e1 to e7
        // under `-town-samples`, or a live id), so a photo check needn't scroll for it.
        if let id = LaunchFlags.value(.openEvent) {
            Task {
                for _ in 0..<120 {
                    if let card = townFeed.entries?.lazy.compactMap(\.card).first(where: { $0.id == id }) {
                        opener.open(.event(card))
                        return
                    }
                    try? await Task.sleep(for: .milliseconds(250))
                }
            }
        }
        #endif
    }

    /// The tabs this account's bar shows (five-tabs 17).
    private var bar: [Tab] { Tab.bar(business: session.owner.business) }

    /// What the Week at the top of Friends shows (five-tabs 17): each day's Events from the Event calendar's read,
    /// the friends going, and a day's tap opening the Event calendar on it.
    private var weekTop: FriendsWeekTop {
        FriendsWeekTop(friends: weekFriends, calendar: session.calendar.days, open: { opener.open(.calendar($0)) })
    }

    /// The friends going each day under the Week, at the top of Friends (five-tabs 17): the Town feed's, or under
    /// DEBUG `-daily-samples` the sample faces.
    private var weekFriends: [String: [FeedFriend]] {
        #if DEBUG
        if DailySamples.on { return DailyWeek.sampleFriends(from: DailyClock.now(Date())) }
        #endif
        return DailyWeek.friendsGoing(in: townFeed.cards + friendGames)
    }

    /// The Event calendar's games a friend is Going to that the Town feed leaves out (BP app game-card 42): Friends are
    /// going reads them after the feed's cards, on the Friends tab.
    private var friendGames: [FeedCardItem] {
        session.calendar.friendGames(without: townFeed.cards, hides: townFeed.hides, now: Date())
    }

    /// New post as a sheet, for a real account (Jesse, 2026-11-01: "anyone signed in").
    private func create() {
        guard auth.hasAccount else { return }
        creating = true
    }

    /// The Post button: its circle grows over the screen and New post fades in on it (BP app backlog 45).
    /// No account check: the tabs, and so the button, are only up with one (`RootView.tabsUp`).
    private func openPost() {
        reveal.open(reduceMotion: reduceMotion)
    }

    /// A post New post saved: faded on Town until the check answers; a yes reads Town again.
    private func posted(_ sent: PostOutbox.Sent) {
        PostOutbox.shared.check(sent, api: CommunityAPI(.app)) { await townFeed.reload() }
    }

    /// What New post's Event shared: the pill says it at once, and Town reads again so it's there.
    private func shared(_ posted: HelloItem.Posted) {
        HelloInbox.shared.add(.posted(posted))
        Task { await townFeed.reload() }
    }

    private var codeReady: Bool { launch.finished && !welcoming }

    private func openWaitingCode() {
        opener.openWaiting(&code, ready: codeReady)
        // A comment's alert opens the bell, a post review's the Town feed (notifications 03).
        switch code.takePage(ready: codeReady) {
        case .bell?: opener.open(.notifications)
        case .town?: opener.open(.tab(.town))
        case .you?: opener.open(.tab(.you))
        default: break
        }
        // An alert's chat (notifications 02): read the chats first, since a new one may not be on the list yet; one
        // that still isn't (left, or blocked since) opens Messages.
        guard let id = code.takeChat(ready: codeReady) else { return }
        Task {
            await chats.refresh()
            let chat = chats.chats?.first { $0.chatId.lowercased() == id }
            opener.open(.chat(chat.map(ChatRoute.chat) ?? .messages))
        }
    }

    private var shell: some View {
        ZStack(alignment: .bottom) {
            Hue.paper.ignoresSafeArea()

            // Tab content only — the tab BAR lives OUTSIDE this GlassEffectContainer,
            // deliberately. When the two shared one (2026-07-19 "one continuous bottom
            // glass"), the map sheet's glass metaball-merged with the bar into a single
            // tall panel on the Map tab ONLY, so switching tabs visibly swapped between
            // "one attached panel" and "a lone floating capsule" — two different bars
            // (Jesse's round-2 ask 6). Out here the bar's silhouette can never fuse
            // with anything: one identical capsule on every tab.
            GlassEffectContainer(spacing: 22) {
                ZStack(alignment: .bottom) {
                    // Every tab visited stays built (TabPages.swift); the one on screen and the one
                    // sliding off show, each offset to its side, so a switch is the same coupled
                    // slide as before without building the page again.
                    ReadTab(tabs) { tabs in
                        ZStack {
                            ForEach(bar.filter { tabs.visited.contains($0) || $0 == tabs.tab }) { page in
                                // Each page's own: a Town re-tap draws only its tab again.
                                let key: [AnyHashable?] = page == .town ? [townTappedAgain] : []
                                KeptTab(page: page, key: key) { tabContent(page) }
                                    .equatable()
                                    .tabPage(page, current: tabs.tab, leaving: tabs.leaving, reduceMotion: reduceMotion)
                            }
                        }
                    }
                    // NO LOADING COVER. A tab that is still fetching renders its own
                    // skeleton in its own layout (Features/Components/Skeleton.swift);
                    // nothing is ever hidden behind a full-screen cover. The dark
                    // rainbow-wave cover that used to sit here was deleted 2026-09-21 —
                    // it had begun covering content that was already on screen.

                }
            }
            .onPreferenceChange(TabBarCompactKey.self) { tabBarCompact = $0 }

            ReadTab(tabs) { tabs in
                // The Post button beside the bar on Town; elsewhere it shrinks away and the bar takes its room (BP app
                // backlog 45). The launch's yellow lands on it (five-tabs 17).
                let posting = tabs.tab == .town
                ZStack(alignment: .bottomTrailing) {
                    BlockPartyTabBar(tabs: bar, selection: tabs.tab, onSelect: select,
                                     avatarURL: profile.avatarUrl, place: youPlace, compact: tabBarCompact,
                                     friendsDot: friendsBook.dot || chats.unread,
                                     friendsLabel: friendsBook.dot ? "Friends, new friend request"
                                         : chats.unread ? "Friends, unread message" : nil,
                                     create: session.owner.business,
                                     room: posting ? PostButtonMetric.room : 0)
                    PostButton(shown: posting, compact: tabBarCompact, reveal: reveal, action: openPost)
                        .padding(.trailing, TabBarMetric.margin)
                }
            }
                // Apple's measured spot: 21pt above the PHYSICAL bottom edge, not
                // above the home-indicator safe area. The full-height frame is what
                // lets `ignoresSafeArea` reach the edge: on the fixed-height bar alone
                // it moved nothing, and the capsule sat 34pt too high (measured).
                .padding(.bottom, TabBarMetric.margin)
                .frame(maxHeight: .infinity, alignment: .bottom)
                .ignoresSafeArea(edges: .bottom)
                .zIndex(10)
            // The Post button's circle, over the bar, under New post.
            PostRevealCircle(reveal: reveal, compact: tabBarCompact)
                .zIndex(11)
            // THE `.environment(\.colorScheme, .light)` THAT USED TO BE HERE IS GONE.
            //
            // It existed because the app was light-only BY CONSTRUCTION — every `Hue`
            // token was a fixed light hex — while `.glassEffect` (the tab bar AND the
            // map sheet) was the one appearance-ADAPTIVE surface in the tree. Under
            // iOS Dark Mode the glass resolved charcoal and everything drawn on it
            // stayed light, so the peek line and the tab labels fell to ~1:1: the
            // primary navigation, unreadable. Its own comment named the exit — "a full
            // dark ramp + a dark basemap palette" — and that is what has now been
            // built: `Hue` carries both appearances, so ink on charcoal glass is
            // near-white and the contrast runs the right way round.
            //
            // The basemap did NOT get a dark palette, and deliberately: Mapbox renders
            // light-v11 cartography in both modes, so map INK is pinned to its light
            // value instead (`Color.onLightCanvas`). See `BlockPartyColor`.
        }
        // A card's picture under a finger: everything else on the screen dims, the bars too (the Picture press, BP
        // app framed-card 01; Jesse: "i want everywhere but the card to dim").
        .picturePressDim()
        #if DEBUG
        .onAppear {
            // `-tab-cycle` walks the bar end to end on a loop so the bubble travel, the
            // icon swap and the page slide can be recorded headlessly — there is no
            // tap automation in this setup, and motion is the whole point of the bar.
            if LaunchFlags.has(.tabCycle) {
                cycleTabs(from: 1, after: LaunchFlags.value(.tabCycleWait).flatMap(Double.init) ?? 1.4)
            }
            // Once: this shell's onAppear runs again each time a pushed page goes back.
            if LaunchFlags.has(.openCycle), !Self.cyclingOpens {
                Self.cyclingOpens = true
                cycleOpens()
            }
            if LaunchFlags.has(.shareDemo) {
                // The Town feed's first Event with a photo, once the feed is in; else a plain one. `-share-demo <words>`:
                // the first whose title holds the words, for each picture shape (BP app framed-card 05).
                let words = LaunchFlags.value(.shareDemo).flatMap { $0.hasPrefix("-") ? nil : $0 }
                let wanted: (FeedCardItem) -> Bool = { card in
                    SharePayload.photo(card.image) != nil && (words.map { card.title.localizedCaseInsensitiveContains($0) } ?? true)
                }
                Task {
                    for _ in 0..<40 where !townFeed.cards.contains(where: wanted) {
                        try? await Task.sleep(for: .milliseconds(250))
                    }
                    if let card = townFeed.cards.first(where: wanted) {
                        ShareCenter.shared.present(.event(card))
                    } else {
                        ShareCenter.shared.present(.event(title: "Farmers Market", dateLabel: "Saturday, Jul 12",
                                                          time: "9:00 AM", location: "College Ave"))
                    }
                }
            }
        }
        #endif
    }

    /// One tab's page, built on its first visit and kept (`TabSelection.visited`).
    @ViewBuilder private func tabContent(_ page: Tab) -> some View {
        switch page {
        case .town:
            TownView(
                onOpenMap: { opener.open(.townMap) },
                onOpenNotifications: { opener.open(.notifications) },
                onCreate: create,
                onOpenPage: { opener.open(.townPage($0)) },
                townFeed: townFeed,
                eventOfTheDay: eventOfTheDay,
                places: searchModel.place,
                going: { [you, actions] in GoingSection.events(model: you, actions: actions, now: $0) ?? [] },
                tappedAgain: townTappedAgain
            )
            // The Going section's list is the You tab's: read it here when nothing has yet (town-feed 87).
            .visitTask { if you.going == nil { await you.refresh() } }
        // An Owner's Insights (Jesse, 2026-12-06; BP app business-accounts 11). Only an Owner's bar has the tab.
        case .insights:
            // A neighbour put back on tab 1 (the Block Party tab's, before 2026-12-10): nothing until the Claim read
            // sends them to Town.
            if session.owner.business { InsightsTab(places: searchModel.items) }
        // Neighbours and Groups (five-tabs 02): the Friends page as a tab, the
        // Town feed's cards and the calendar's friends' games for what friends are going to; on top the
        // Block Party tab's old top, the wordmark, Joetown's logo and the Week (five-tabs 17).
        case .friends:
            FriendsHomePage(tab: true, cards: townFeed.cards + friendGames, week: weekTop)
                // Start a group's sheet: a Group page's New event and When you meet there.
                .environment(searchModel)
                // The Town tab reads the feed; a launch straight onto Friends reads it here.
                .visitTask { if townFeed.entries == nil { await townFeed.refresh() } }
        // Places, businesses and the Town feed's Events (five-tabs 04).
        case .search:
            // A failed read with nothing kept is no Events, not a shimmer for good.
            SearchPage(model: searchModel,
                       cards: townFeed.entries == nil ? (townFeed.failed ? [] : nil) : townFeed.cards,
                       news: townFeed.news)
                // Its map's bubbles and the full map it opens (happening-now 09).
                .environment(townFeed)
                // The Town tab reads the feed; a launch straight onto Search reads it here.
                .visitTask { if townFeed.entries == nil { await townFeed.refresh() } }
        // Your Profile, with your full Calendar and Agenda (five-tabs 03).
        case .you:
            // Switched to your Place, its page (business-accounts 14); else your Profile, whose Map button opens the map
            // as the Town bar's yellow disc does.
            OwnerYou(me: session.profile) {
                ProfileView(model: session.profile)
                    // Settings' Calendar switch.
                    .environment(calendarSync)
            }
            // What Muted and Following read, and a Place page's Events.
            .environment(townFeed)
            .environment(searchModel)
        }
    }

    #if DEBUG
    /// Walks forward through the bar, one tab every 1.4s, wrapping at the end. Each
    /// step goes through `switchTab`, so what gets recorded is the real transition,
    /// not a preview of it.
    private func cycleTabs(from index: Int, after wait: Double = 1.4) {
        DispatchQueue.main.asyncAfter(deadline: .now() + wait) {
            if index == 1, FrameGapLog.enabled { print("FrameGapLog: cycle starts, \(FrameGapLog.memoryMB) MB") }
            let all = bar
            switchTab(to: all[index % all.count])
            cycleTabs(from: index + 1)
        }
    }

    /// `-open-cycle` (with `-frame-gap-log`, from Town): once the Town feed is in, each screen a tap opens, in
    /// turn 3 s after the last step, timed as a tap (`FrameGapLog.tapped`), and back 1.5 s later, so the phone can
    /// be timed with no hand on it (BP app tab-lag 02). It writes nothing: an Event open isn't counted, Messages but
    /// no chat.
    struct BlankRoute: Hashable {}
    private static var cyclingOpens = false
    private func cycleOpens() {
        Task {
            for _ in 0..<120 where townFeed.cards.isEmpty { try? await Task.sleep(for: .milliseconds(250)) }
            guard !townFeed.cards.isEmpty else { return print("FrameGapLog: open cycle found no Town cards") }
            if friendsBook.friends.isEmpty { await friendsBook.refresh(); await friendsBook.refreshSuggestions() }
            if friendsBook.friends.isEmpty, friendsBook.suggested.isEmpty { print("FrameGapLog: open cycle has no person for a Profile") }
            // 3 s after the last step: Town reads its feed again on each return, and that read lands about 1.4 s
            // later with a freeze of its own, which fell on the next open at 1.5 s.
            @MainActor func step(_ name: String, open: () -> Void, back: () -> Void) async {
                try? await Task.sleep(for: .seconds(3))
                FrameGapLog.shared.tapped(name)
                open()
                try? await Task.sleep(for: .seconds(1.5))
                back()
            }
            for round in 0... {
                let cards = townFeed.cards
                let card = cards[round % cards.count]
                // A blank page, then another pushed from it: the push's own floor, from the shell and from a light page.
                await step("blank", open: { opener.push(BlankRoute()) }, back: {})
                await step("blank2", open: { opener.push(BlankRoute()) }, back: { opener.path.removeLast(2) })
                await step("event", open: { opener.reopened = card.id; opener.open(.event(card)) },
                           back: { opener.path.removeLast() })
                await step("bell", open: { opener.open(.notifications) }, back: { opener.path.removeLast() })
                await step("map", open: { opener.open(.townMap) }, back: { opener.showMap = false })
                if let person = friendsBook.friends.first ?? friendsBook.suggested.first {
                    await step("profile", open: { opener.open(.person(person)) }, back: { opener.path.removeLast() })
                }
                if let place = searchModel.items.first(where: { $0.kind == .business && $0.opens }) {
                    await step("place", open: { opener.open(.place(place)) }, back: { opener.path.removeLast() })
                }
                await step("messages", open: { opener.open(.chat(.messages)) }, back: { opener.path.removeLast() })
                await step("town-page", open: { opener.open(.townPage(.town)) }, back: { opener.path.removeLast() })
                // ☰ Settings is the You tab's own push.
                switchTab(to: .you)
                await step("settings", open: { OpenCycle.shared.settings = true }, back: { OpenCycle.shared.settings = false })
                try? await Task.sleep(for: .seconds(1))
                switchTab(to: .town)
            }
        }
    }
    #endif

    /// A tab-bar tap. The haptic lives here (not the button) so it fires once per
    /// real change. Town tapped again goes to its top, then reads again, as Instagram's
    /// Home does (BP app town-feed 61); the other tabs' second tap is a no-op.
    private func select(_ newTab: Tab) {
        // A business account's Create, in Friends' slot: New post, and the tab stays (business-accounts 03).
        if newTab == .friends, session.owner.business {
            Haptics.selection()
            creating = true
            return
        }
        guard newTab != tabs.going else {
            if newTab == .town {
                Haptics.selection()
                townTappedAgain += 1
            }
            return
        }
        Haptics.selection()
        switchTab(to: newTab)
    }

    /// Each tab's page is made before its first tap, so its first slide is as even as a revisit's (BP app tab-lag 05):
    /// one at a time from a second after the launch and a second after the last touch, never while a finger scrolls
    /// or a tab slides. What a page reads
    /// waits for its visit (`visitTask`, `onScreen`). A tap that comes first makes its page as before.
    private func buildTabsEarly() async {
        // Not under onboarding's Welcome island either: it is still moving.
        guard codeReady else { return }
        #if DEBUG
        if FrameGapLog.enabled { print("FrameGapLog: launch over +\(FrameGapLog.sinceStartMs)ms, \(FrameGapLog.memoryMB) MB") }
        if LaunchFlags.has(.tabsAtTap) { return }
        #endif
        while !Task.isCancelled, !tabs.allBuilt {
            try? await Task.sleep(for: .seconds(1))
            LastTouch.watch()  // once there is a window
            // The run loop's default mode only: UIKit holds it off while a scroll moves.
            await withCheckedContinuation { done in RunLoop.main.perform(inModes: [.default]) { done.resume() } }
            guard !Task.isCancelled, CACurrentMediaTime() - LastTouch.at >= 1, let page = tabs.nextEarly() else { continue }
            tabs.visited.insert(page)
            #if DEBUG
            if FrameGapLog.enabled { print("FrameGapLog: BUILT \(page)") }
            #endif
        }
    }

    /// An Owner's Insights is gone once the account's Claim reads as none (or the Claim went): to Town. Before that
    /// read, a reopened Insights tab stays (`OwnerModel.read`).
    private func leaveTabNotInBar() {
        if session.owner.read, !bar.contains(tabs.tab) { switchTab(to: .town) }
    }

    /// The tab change itself, with its horizontal page slide. Direction is derived
    /// from the tab order (`Tab: Int`), so moving right through the bar slides content
    /// the way your thumb expects. The bar's bubble rides its own fitted spring
    /// (`TabBarMetric.travel`); Reduce Motion swaps both for a short crossfade.
    /// Shared, so a route-driven change feels exactly like a tapped one.
    private func switchTab(to newTab: Tab) {
        let old = tab
        // Back to the tab on screen while another's first visit waits: that slide is let go.
        guard newTab != old else { tabs.going = newTab; return }
        #if DEBUG
        if FrameGapLog.enabled { print("FrameGapLog: switch \(old) -> \(newTab)\(tabs.visited.contains(newTab) ? "" : " (first build)")") }
        #endif
        tabs.visited.insert(old)
        tabs.going = newTab
        // Under the business setup's cover nothing would see the slide, which then ran as the cover went down: the
        // tab changes at once, so the cover goes down onto it (business-accounts 19, See your request).
        if session.owner.setup != nil {
            tabs.visited.insert(newTab)
            tab = newTab
            return
        }
        // A tab's first visit is built off to its side first, so it slides in like the rest.
        let slide = {
            guard tabs.going == newTab else { return }
            tabs.leaving = old
            withAnimation(reduceMotion
                ? .easeInOut(duration: 0.2)
                : .spring(response: 0.44, dampingFraction: 0.86)) {
                tab = newTab
            } completion: {
                if tabs.leaving == old { tabs.leaving = nil }
            }
        }
        if tabs.visited.insert(newTab).inserted {
            // Drawn there before the slide starts: on iOS 27 a slide started in the frame its page is made
            // shows no page until the slide ends (measured on the iPhone, BP app tab-lag 04).
            AfterFrames.run(2, slide)
        } else {
            slide()
        }
        if newTab == .town { Task { await friendsBook.refreshDot() } }
    }
}

/// The stack's swipe back, kept alive while the bar is hidden. With the event page
/// hiding the bar as well, UIKit refused every swipe back (recorded 2026-09-26; with the
/// bar shown it followed the finger). Two recognizers do that swipe on iOS 26:
/// `interactivePopGestureRecognizer` from the leading edge, and
/// `interactiveContentPopGestureRecognizer` anywhere else on the page. This delegate lets
/// both begin whenever there is a page to go back to and no push or pop is running; at
/// the root they stay off, as UIKit leaves them. That is a defensive guard against the
/// known root-pop freeze, which did not reproduce here on iOS 26.5. With a page to go back
/// to, the edge one also beats a horizontal scroll under the finger, so an edge swipe on the
/// photo carousel pops the page (`EventCardPhotoTapTests`), while a swipe that starts on a
/// photo away from the edge still pages or rubber-bands the carousel. Vertical scrolls, and
/// every scroll at the root, never wait on it.
struct SwipeBack: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> Controller { Controller() }
    func updateUIViewController(_ controller: Controller, context: Context) {}

    final class Controller: UIViewController, UIGestureRecognizerDelegate {
        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            navigationController?.interactivePopGestureRecognizer?.delegate = self
            navigationController?.interactiveContentPopGestureRecognizer?.delegate = self
        }

        /// Both swipes begin only with a page to go back to. Off at the root is a guard
        /// against the known root-pop freeze; it did not reproduce on iOS 26.5.
        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            guard let navigation = navigationController else { return false }
            return navigation.viewControllers.count > 1 && navigation.transitionCoordinator == nil
        }

        /// With a page to go back to, the edge swipe beats a horizontal scroll under the finger
        /// (the photo carousel): its pan waits for the edge swipe to fail, which it does at
        /// once off the edge. A vertical scroll (the page, the feed) never waits, and nothing
        /// waits at the root, where the edge swipe can't begin.
        func gestureRecognizer(
            _ gestureRecognizer: UIGestureRecognizer,
            shouldBeRequiredToFailBy other: UIGestureRecognizer
        ) -> Bool {
            guard let navigation = navigationController,
                  gestureRecognizer === navigation.interactivePopGestureRecognizer,
                  navigation.viewControllers.count > 1,
                  other is UIPanGestureRecognizer,
                  let scroll = other.view as? UIScrollView
            else { return false }
            // A point of slack: the event page's vertical scroll measures a fraction of a
            // point off its own width (420.17 in 420.33 on iPhone Air).
            return scroll.isPagingEnabled || scroll.contentSize.width > scroll.bounds.width + 1
        }
    }
}
