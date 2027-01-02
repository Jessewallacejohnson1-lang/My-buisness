//
//  RootView.swift
//  Block Party — the account gate over the tab shell: no account → onboarding's Welcome; an account → tabs.
//

import SwiftUI

/// The destinations, in bar order (2026-09-18; Search took Business's slot on
/// 2026-09-29, Jesse; Friends came into the middle on 2026-11-01, BP app docs/plans/five-tabs;
/// the Block Party tab left on 2026-12-10, five-tabs 17, and You on 2026-12-17 for the round button at the top right,
/// you-tab 17: a neighbour's bar is three tabs, an Owner's keeps Insights in Friends' place, `bar(business:)`;
/// Search was in the middle from 2026-12-24 to 2026-12-30, when Jesse traded them back: "flip flop seach and
/// people tab", BP app backlog 165).
/// `Int`-backed because the page
/// slide derives its direction from the order: moving right through the bar slides
/// the content the way a thumb expects.
enum Tab: Int, CaseIterable, Identifiable {
    /// The town feed — everything happening on the block, for everyone.
    case town
    /// An Owner's Insights (Jesse, 2026-12-06, BP app business-accounts 11), in Friends' place in the
    /// middle. A neighbour's bar has no such tab.
    case insights
    /// Friends, in the middle (2026-12-30): neighbours, requests, what friends are going to, and Groups.
    /// It was a page pushed from the Town bar's friends mark until 2026-11-01.
    case friends
    /// Search, at the bar's end (2026-12-30): the magnifier that sat at the Town bar's leading edge until 2026-09-29.
    case search

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .town:     return "Town"
        case .insights: return "Insights"
        case .friends:  return "Friends"
        case .search:   return "Search"
        }
    }

    /// The resting glyph, drawn as an ink outline. The selected tab shows the filled
    /// `selectedSymbol` in the same ink, as Instagram's bar does. Search draws BP's own
    /// traced magnifier instead (`MagnifierGlyph`), and Town BP's own rounder house
    /// (`HouseGlyph`, 2026-10-30); their names are only large-content stand-ins.
    /// Insights is Apple's bar chart (five-tabs 17). Friends is Apple's two people (Jesse, 2026-12-27:
    /// "switch the tab back to two people three looks off"; three from 2026-12-24).
    var symbol: String {
        switch self {
        case .town:     return "house"
        case .insights: return "chart.bar"
        case .friends:  return "person.2"
        case .search:   return "magnifyingglass"
        }
    }

    /// A magnifier has no fill: selected, it thickens instead (`MagnifierGlyph.bold`).
    var selectedSymbol: String { self == .search ? symbol : symbol + ".fill" }

    /// The tabs a bar shows, in order: an Owner's is Town, Insights and Search (the Create tab in Friends' slot
    /// left on 2026-12-14, you-tab 15: the Post button posts); a neighbour's is Town, Friends and Search (2026-12-30).
    /// Your Profile is your picture at the top right of Town, Friends and Search (you-tab 20).
    static func bar(business: Bool) -> [Tab] {
        allCases.filter { $0 != (business ? .friends : .insights) }
    }
}

struct RootView: View {
    @EnvironmentObject private var auth: AuthStore
    /// Your profile (BP app codebase-health-2 09): made here, where it reads while onboarding is up,
    /// and handed to the shell's `AppSession`; every screen finds it in the environment.
    @State private var profile = ProfileModel()

    /// The neighbour's System / Light / Dark choice, from Settings' Appearance page
    /// (BP app settings-appearance 02; the town menu's until 2026-10-25). Held
    /// here because THIS is the root of the presentation `.preferredColorScheme`
    /// acts on — the request has to be made once, at the top, or a sheet and the
    /// screen behind it can disagree about what appearance they are in.
    @StateObject private var appearance = AppearanceStore.shared

    var body: some View {
        Group {
            #if DEBUG
            // A screenshot run's preview, past the account gate (`LaunchPreview`).
            if LaunchPreview.asked { LaunchPreview() } else { gate }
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
        //
        // While the launch's still holds, System asks for nothing, so iOS inks the clock white over its black (BP app
        // backlog 131: Robinhood's opening, and the Splash screen signed out); it turns back as the close sets off.
        // Not `.dark`: the whole app turned over under the black, and Town's bar buttons came in grey glass for
        // 0.15 s as the close showed them (recorded 2026-12-25).
        .preferredColorScheme(Self.scheme(launchHolds: LaunchStage.shared.holding, choice: appearance.choice.colorScheme,
                                          requested: appearance.requestedScheme))
        // Above the shell, its sheets and covers, and the DEBUG preview roots: Edit interests and
        // the name sheet open from all of them.
        .environment(profile)
        .onAppear {
            // ponytail: the first window scene; per-scene following if iPad
            // multi-window ever matters.
            if let scene = UIApplication.shared.connectedScenes.first(where: { $0 is UIWindowScene }) as? UIWindowScene {
                appearance.followPhone(on: scene.screen)
            }
        }
        #if DEBUG
        // `-appearance <state>` / `-appearance-demo` set an appearance for screenshots,
        // through the setter Settings' Appearance page uses.
        .task { appearance.applyDebugLaunchArguments() }
        #endif
    }

    /// What the root asks for: nothing while the launch holds under System, so the clock inks white over its black.
    nonisolated static func scheme(launchHolds: Bool, choice: ColorScheme?, requested: ColorScheme?) -> ColorScheme? {
        launchHolds && choice == nil ? nil : requested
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

    /// Links and alert taps waiting for the tabs (`Opener.Waiting`), caught here, above the gate; the tabs open them.
    @State private var waiting = Opener.Waiting()

    /// A tap on an alert (notifications 02) waits like a link, once the launch has found the account; with none it's
    /// let go, so an alert never sends a friend request as a scanned code would.
    private func openTap() {
        guard !auth.booting, Push.taps.waiting != nil, let tap = Push.taps.take(), hasAccount else { return }
        waiting.tapped(tap)
    }

    private var opensTown: Bool {
        MainTabsView.firstTab == .town && (auth.booting || (!flowUp && waiting.kinds.isEmpty))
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
                OnboardingFlow(store: onboarding, profile: profile)
                    .allowsHitTesting(!onboarding.finished || !hasAccount)
                    .transition(.opacity)
            } else {
                MainTabsView(profile: profile, waiting: $waiting, welcoming: onboarding.welcoming,
                             welcomeOwed: onboarding.welcomeOwed, setupClosed: onboarding.setupClosed,
                             firstVisit: FirstVisitAsk(owed: onboarding.firstVisitOwed, next: onboarding.firstVisitNext,
                                                       color: onboarding.color.flatMap(OnboardingColor.init(rawValue:)),
                                                       seen: onboarding.firstVisitSeen))
                    .transition(.opacity)
            }
        }
        .animation(.smooth(duration: 0.35), value: flowUp)
        // The Splash screen's still waits for Town where Town comes next: not for the Welcome, nor for what a link or
        // an alert opens (BP app backlog 138).
        .onChange(of: opensTown, initial: true) { _, opens in LaunchStage.shared.opensTown = opens }
        // The launch plays on over whatever a link opened.
        .onOpenURL { url in waiting.opened(url, signedOut: signedOut) }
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
            waiting.foundNoAccount()
        }
        // An account ended (under-13's Close, a token the server turned down): a code still waiting
        // isn't the next person's. Not on `signedOut`, which fires as the launch finishes looking.
        .onChange(of: auth.userId) { old, new in if old != nil, new == nil { waiting.forget() } }
        .onChange(of: onboarding.finished) { _, done in
            guard done, onboarding.finishedHere else { return }
            // Here, before the tabs come up, so the hello pill doesn't say a second welcome.
            HelloDrop.saidWelcome()
            profile.finished(onboarding)
        }
    }
}

/// The authed shell: the tabs and the pages, sheets and covers they open.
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
    /// Links and alert taps waiting for these tabs (`RootView`).
    @Binding private var waiting: Opener.Waiting
    /// Onboarding's Done island is up.
    private let welcoming: Bool
    /// A business sign-up's Done island waits for the setup to close (business-accounts 27): the hello pill holds too.
    private let welcomeOwed: Bool
    /// The setup's cover went down.
    private let setupClosed: () -> Void
    /// Town's first-visit page, as onboarding owes it (BP app intro-sheets 02).
    private let firstVisit: FirstVisitAsk
    /// What its page and the Event of the day's poster share.
    @State private var townVisit: TownFirstVisit
    private let launch = LaunchStage.shared

    init(profile: ProfileModel, waiting: Binding<Opener.Waiting>, welcoming: Bool, welcomeOwed: Bool,
         setupClosed: @escaping () -> Void, firstVisit: FirstVisitAsk) {
        _waiting = waiting
        self.welcoming = welcoming
        self.welcomeOwed = welcomeOwed
        self.setupClosed = setupClosed
        self.firstVisit = firstVisit
        _townVisit = State(initialValue: TownFirstVisit(watching: firstVisit.owed))
        // Town, or a DEBUG screenshot run's first tab (`Opener.launchTab`).
        _tabs = State(initialValue: TabSelection(MainTabsView.firstTab))
        let session = AppSession(profile: profile)
        _session = State(initialValue: session)
        #if DEBUG
        // What a screenshot run's flags open, once the Splash screen is over (`Opener.launch`).
        session.opener.launch()
        #endif
        // Back after iOS shut the app down: the feed you left, and the Event page on top while the
        // feed still has it (`LeftOff`).
        if let left = LeftOff.claim() {
            session.resume(left)
            if let tab = Tab(rawValue: left.tab) { _tabs = State(initialValue: TabSelection(tab)) }
        }
        // DEBUG `-profile-settings`: your Profile and Settings over it on the stack from the first frame, as a page put
        // back is.
        if SettingsPage.debugSettings() {
            session.opener.open(.profile)
            session.opener.push(SettingsRoute())
            if LaunchFlags.has(.profileAppearance) { session.opener.push(AppearanceRoute()) }
        }
    }

    fileprivate static var firstTab: Tab {
        #if DEBUG
        if let tab = Opener.launchTab() { return tab }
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
    private var notices: Notices { session.notices }
    private var opener: Opener { session.opener }
    /// Your Going in your iPhone Calendar, kept up to date from here while its switch in
    /// Profile is on (BP app docs/plans/you-tab, ticket 05).
    @State private var calendarSync = CalendarSync()
    /// Counts taps on the Town tab while on Town (`TownView.tappedAgain`).
    @State private var townTappedAgain = 0
    /// New post as a sheet: Create, your Place's page, your post on its way (BP app references/post-screen). DEBUG
    /// `-new-post` opens it at launch.
    @State private var creating = LaunchFlags.has(.newPost)
    /// New post from the Post button, opened and closed with Cash App's circle (BP app backlog 45).
    @State private var reveal = PostReveal()
    /// The Post button's New post opens with this Event in it: yours, turned down in Review (BP app break-it 03).
    @State private var again: HelloItem.Posted?
    /// The Town feed is reading down (`TabBarCompactKey`): the tab bar rests small.
    @State private var tabBarCompact = false
    /// Your profile: New post's name line.
    private var profile: ProfileModel { session.profile }
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @Namespace private var eventZoom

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
                .background { SwipeBack(on: !profile.deletingAccount).frame(width: 0, height: 0) }
                .modifier(ShellPages(session: session))
        }
        // The doors the cards and pages read, made once by the opener (codebase-health-3 06).
        .environment(\.hostOpener, opener.hostDoor)
        // The Town cards' pictures and the Event pages that zoom out of them (card-opens-luma 03).
        .environment(\.eventZoom, eventZoom)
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
        // Links and alert taps: their pages once the launch and the Done island are over, so it opens where it can be
        // seen (Jesse, 2026-11-06).
        .onChange(of: waiting.kinds, initial: true) { opener.openWaiting(&waiting, ready: codeReady) }
        .onChange(of: codeReady) { opener.openWaiting(&waiting, ready: codeReady) }
        // A Group's link the Town can't see yet (start-a-group 07).
        .alert("This group isn't ready yet", isPresented: $open.groupNotReady) {}
        // The ask before Apple's, at the first Attend, message or Add friend (notifications 03).
        .sheet(item: Bindable(PushAsk.shared).showing) { PushAskSheet(moment: $0) }
        #if DEBUG
        .task { await PushAsk.shared.debugLaunch() }
        #endif
        .sheet(isPresented: $creating) {
            newPost()
                .presentationDragIndicator(.visible)
        }
        // The Post button's New post: presented with no slide of its own over its circle, fading in and out on it.
        .fullScreenCover(isPresented: Bindable(reveal).presented) {
            // Swiped, it has already gone: no shrink into the button.
            newPost(again: again, close: { slid in reveal.close(reduceMotion: slid || reduceMotion) })
                // Faded in under a sheet of its own paper, not by its own opacity: faded itself, its parts faded one by one
                // and the grey Post pill went dark on the way (eyes pass, 2026-12-10).
                .overlay { Hue.paper.opacity(reveal.shown ? 0 : 1).ignoresSafeArea().allowsHitTesting(false) }
                // The post as it starts to fall, over New post while it fades (backlog 64).
                .overlay { PostFallLayer(reveal: reveal) }
                .presentationBackground(.clear)
        }
        // The business setup: from a business sign-up once the app is up, or a Place page's "Is this yours?"
        // (business-accounts 03). Closing it reads your Place again; See your page opens it.
        .fullScreenCover(item: Bindable(session.owner).setup) { start in
            BusinessSetup(api: session.owner.api, start: start, seeRequest: {
                // Your Profile under the cover first, so the cover goes down onto it, not onto the tab it came from;
                // its row, read at the launch, reads again meanwhile (business-accounts 19).
                opener.open(.profile)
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
        .onChange(of: codeReady, initial: true) {
            guard codeReady else { return }
            session.owner.openSetupIfAsked()
            // Nothing opened: a held welcome never waits on a setup that isn't coming.
            if session.owner.setup == nil { setupClosed() }
        }
        // Every way the cover goes down: a sign-up's held welcome drops then (business-accounts 27).
        .onChange(of: session.owner.setup == nil) { _, closed in if closed { setupClosed() } }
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
            newPost(editing: post)
                .presentationDragIndicator(.visible)
        }
        .onAppear {
            // The opener asks the shell which tab is up and switches it as a tap does.
            let tabs = tabs
            opener.tab = { tabs.tab }
            opener.select = { [self] in select($0) }
            // "Your post didn't go up", its pill or its bell row: New post again with why while it still waits (backlog
            // 64); once the phone no longer holds it, New post as it opens fresh, so the tap is never dead
            // (codebase-health-5 15).
            opener.newPost = { [self] in PostOutbox.shared.again = nil; PostOutbox.shared.reopen(); create() }
            // Your post turned down in Review: New post with its words and photos (break-it 55).
            opener.postAgain = { [self] in PostOutbox.shared.again = $0; create() }
            // Your Event turned down in Review: New post with Event on, from the Post button's circle (break-it 03).
            opener.newEvent = { [self] in openPost(again: $0) }
            // A turned-down request's "send a new one" (business-accounts 21).
            opener.addBusiness = { [self] in session.owner.setup = .find }
        }
        // The day's first open says hello, then one thing about the town (hello-drop 01).
        .overlay(alignment: .top) {
            HelloDropView(pill: session.helloPill, open: { opener.open(hello: $0) }, held: welcoming || welcomeOwed)
        }
        // After Join group: "Add to your Agenda?" (rsvp-and-groups 09), over the Group page's bar
        // or the tab bar.
        .overlay(alignment: .bottom) { AgendaToast() }
        // Report's question, its thanks note and its failure, for every screen but a sheet's (codebase-health-5 09).
        // Inside the friends book's environment, which the note's Block reads.
        .reports()
        // Send to went: "Sent" drops from the top as the share sheet goes down (backlog 48).
        .overlay(alignment: .top) { SentPill() }
        // Town's first-visit page, over the tabs and their bar: after a business's setup, before the welcome.
        .overlay {
            if firstVisit.next {
                TownFirstVisitPage(visit: townVisit, ready: { [self] in townBare },
                                   onTown: { [self] in tab == .town && opener.path.isEmpty }, color: firstVisit.color,
                                   done: firstVisit.seen)
            }
        }
        .environment(townVisit)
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
        // Every tab, page and sheet reads these from here, set once (codebase-health-4 04): a tab never needs a line
        // of its own in this file.
        .environment(townFeed)
        .environment(searchModel)
        // Settings' Calendar switch.
        .environment(calendarSync)
        // A neighbour's page lays their groups and your shared plans over the You tab's reads.
        .environment(you)
        // The Town's Groups, for every screen that shows one.
        .environment(session.groups)
        // The Event of the day's picks, for the You Agenda's empty day (first-look 06).
        .environment(session.eventOfTheDay)
        .environment(session.dayPicks)
        // The friend menu's questions and its refusals (follows 05).
        .friendSurfaces(friendsBook)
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
        // Back after an hour or more, on Town with nothing over it: the Splash screen plays again while the new top
        // five loads (Jesse, 2026-12-26). The notification, not `scenePhase`: its still has to be up in the first frame.
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.willEnterForegroundNotification)) { _ in
            if session.comingForward(), tab == .town, opener.path.isEmpty, !Self.sheetUp { launch.replay() }
        }
        // The notification, not `scenePhase`: that waits on a redraw, and on a busy phone iOS can
        // suspend the app first (measured, 2026-11-06).
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didEnterBackgroundNotification)) { _ in
            session.keepSpot(on: tab)
        }
        // An alert while the app is open goes to the iPhone's list; the dots read again (notifications 03).
        .onReceive(NotificationCenter.default.publisher(for: Push.arrived)) { _ in session.pushArrived() }
        .environment(\.openURL, opensLinks)
    }

    /// A sheet or a cover over the shell, any of them. Every scene, not the active one: none is as the app comes forward.
    private static var sheetUp: Bool {
        UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows)
            .contains { $0.rootViewController?.presentedViewController != nil }
    }

    /// The tabs this account's bar shows (five-tabs 17).
    private var bar: [Tab] { session.owner.bar }

    /// New post, every way the shell opens it (codebase-health-4 05): the sheet, the Post button's cover, or Edit post on
    /// your own post, whose save every list shows at once.
    private func newPost(editing: TownPost? = nil, again: HelloItem.Posted? = nil,
                         close: ((_ slid: Bool) -> Void)? = nil) -> NewPostSheet {
        NewPostSheet(places: NewEventPlaces.ordered(searchModel.items), me: profile, onShared: shared, onPosted: posted,
                     editing: editing, onEdited: { townFeed.hides.saved($0) }, again: again, close: close)
    }

    /// New post as a sheet, for a real account (Jesse, 2026-11-01: "anyone signed in").
    /// No account check, as the Post button's: the tabs, and so this, are only up with one (`RootView.tabsUp`).
    private func create() {
        creating = true
    }

    /// The Post button: its circle grows over the screen and New post fades in on it (BP app backlog 45).
    /// No account check: the tabs, and so the button, are only up with one (`RootView.tabsUp`).
    private func openPost(again: HelloItem.Posted? = nil) {
        self.again = again
        reveal.open(reduceMotion: reduceMotion)
    }

    /// A post New post saved: from the Post button it falls into it as New post closes (backlog 64; Reduce Motion
    /// skips the fall); faded on Town until the check answers, which the button and the pill say; a yes reads Town again.
    private func posted(_ sent: PostOutbox.Sent) {
        if reveal.presented, !reduceMotion, var fall = sent.fall {
            fall.compact = tabBarCompact
            reveal.drop(fall)
        }
        let api = CommunityAPI(.app)
        let lines = PostLines.Reads(own: { await api.myPosts(leaving: $0) },
                                    weather: { await EventWeather.days(at: NowMapFrame.center) },
                                    name: { YouPage.firstName(Interests.displayName()) })
        PostOutbox.shared.check(sent, button: reveal, lines: lines, ask: { await api.checkNewPost(sent.id) }) {
            async let photo: Void = PostOutbox.photoReady(sent)
            await townFeed.reload(for: sent.id)
            await photo
        }
    }

    /// What New post's Event shared: the pill says it at once, and Town reads again so it's there.
    private func shared(_ posted: HelloItem.Posted) {
        HelloInbox.shared.add(.posted(posted))
        Task { await townFeed.reload() }
    }

    private var codeReady: Bool { launch.finished && !welcoming }

    /// Town at its root with nothing over it, the launch over: Town's first-visit page may come up. Asked by that
    /// page as it waits, never read in `body`, so a tab switch still redraws only the tab stack and the bar.
    private var townBare: Bool {
        codeReady && tab == .town && opener.path.isEmpty && session.owner.setup == nil && !Self.sheetUp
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
                // The Post button beside the bar (`PostButton.shows`); elsewhere it shrinks away and the bar takes its room
                // (BP app backlog 45). The launch's yellow lands on it (five-tabs 17).
                let posting = PostButton.shows(on: tabs.tab)
                ZStack(alignment: .bottomTrailing) {
                    BlockPartyTabBar(tabs: bar, selection: tabs.tab, onSelect: select, compact: tabBarCompact,
                                     friendsDot: friendsBook.dot || chats.unread,
                                     friendsLabel: friendsBook.dot ? "Friends, new friend request"
                                         : chats.unread ? "Friends, unread message" : nil,
                                     room: posting ? PostButtonMetric.room : 0)
                    PostButton(shown: posting, compact: tabBarCompact, reveal: reveal, action: { openPost() })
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
            // The post falling into the button, over its circle (backlog 64).
            PostFallLayer(reveal: reveal)
                .zIndex(12)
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
        .picturePressDim(overToasts: true)
        #if DEBUG
        // The timing runs and the share demo a launch asked for (`FrameGapRuns`, `ShareCenter.demoAtLaunch`).
        .onAppear {
            FrameGapRuns.start(session) { switchTab(to: $0) }
            ShareCenter.demoAtLaunch(feed: townFeed)
        }
        #endif
    }

    /// One tab's page, built on its first visit and kept (`TabSelection.visited`).
    @ViewBuilder private func tabContent(_ page: Tab) -> some View {
        switch page {
        case .town:
            TownView(onCreate: create, townFeed: townFeed, tappedAgain: townTappedAgain)
        // An Owner's Insights (Jesse, 2026-12-06; BP app business-accounts 11). Only an Owner's bar has the tab.
        case .insights:
            // A neighbour put back on this tab's number (LeftOff keeps the number, and the numbers moved on
            // 2026-12-24 and 2026-12-30): nothing until the Claim read sends them to Town.
            if session.owner.business { InsightsTab() }
        // Neighbours and Groups (five-tabs 02): the Friends page as a tab; on top the Block Party tab's old top, the
        // wordmark, Joetown's logo and the Week (five-tabs 17).
        case .friends:
            FriendsHomePage()
        // Places, businesses and the Town feed's Events (five-tabs 04).
        case .search:
            SearchPage(model: searchModel)
        }
    }

    /// A tab-bar tap. The haptic lives here (not the button) so it fires once per
    /// real change. Town tapped again goes to its top, then reads again, as Instagram's
    /// Home does (BP app town-feed 61); the other tabs' second tap is a no-op.
    private func select(_ newTab: Tab) {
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
    /// Off while something saves: the page's own back is off then too.
    var on = true

    func makeUIViewController(context: Context) -> Controller { Controller() }
    func updateUIViewController(_ controller: Controller, context: Context) { controller.on = on }

    final class Controller: UIViewController, UIGestureRecognizerDelegate {
        var on = true

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            navigationController?.interactivePopGestureRecognizer?.delegate = self
            navigationController?.interactiveContentPopGestureRecognizer?.delegate = self
        }

        /// Both swipes begin only with a page to go back to. Off at the root is a guard
        /// against the known root-pop freeze; it did not reproduce on iOS 26.5.
        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            guard on, let navigation = navigationController else { return false }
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
