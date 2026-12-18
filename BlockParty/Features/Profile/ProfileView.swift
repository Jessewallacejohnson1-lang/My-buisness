//
//  ProfileView.swift
//  Block Party — your Profile (five-tabs 03), pushed on the shell's stack from the round button at the top right of
//  Town and Search (you-tab 17; it was the You tab until then), the profile page (`ProfilePage`, BP app
//  references/profile-simple, you-tab 15): Instagram's head, then three tabs, Going (your full Calendar
//  and Agenda, `YouPage`), Groups and Liked (`LikedList`); only you see them. Back at the top left; at the top right
//  ☰ in a flat white circle (and an Owner's paper plane): your settings push from it, as an Event page does. Under
//  your bio, Edit profile and Share profile.
//
//  Motion: the house SpringReveal cascade on Settings; press-scale on every control.
//

import AuthenticationServices
import SwiftUI

/// Settings, your Profile's own page on the shell's stack.
struct SettingsRoute: Hashable {}

/// Your Profile on the shell's stack (you-tab 17): `Opener.Target.profile`.
struct ProfileRoute: Hashable {}

struct ProfileView: View {
    /// Your name, photo and switches, kept in the shell (`AppSession`) so coming back to You
    /// shows them at once while they read again.
    let model: ProfileModel
    /// What you hearted, the Liked tab's read (`AppSession.likes`).
    let likes: YouModel
    @EnvironmentObject private var auth: AuthStore
    @Environment(\.authorizationController) private var authorization
    /// Where a tap goes: the shell's stack, and the map as the Town bar's yellow disc opens it.
    @Environment(Opener.self) private var opener
    @Environment(CalendarSync.self) private var calendarSync
    /// For Muted: a page pushed on the shell's stack reads the stack's environment, not this page's, so its link
    /// hands it on (`RootView` gives it to the You tab).
    @Environment(TownFeed.self) private var townFeed
    @Environment(FriendsBook.self) private var friendsBook
    @Environment(RealLifeActions.self) private var actions
    /// Your three weeks of Going, the You tab's (`RootView`), and the Town's Groups, for yours.
    @Environment(YouModel.self) private var you
    @Environment(GroupsModel.self) private var groups
    @Environment(OwnerModel.self) private var owner
    @Environment(SearchModel.self) private var search
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dismiss) private var dismiss

    @State private var revealed = false
    @State private var editing = ProfileView.debugEdit()
    @State private var showAbout = false
    @State private var showModeration = ProfileView.debugModeration()
    @State private var confirmSignOut = false
    @State private var confirmDelete = false
    /// The Phone and Code steps, changing your number or adding one (onboarding 17).
    @State private var changing: PhoneForm?
    @State private var showingCode = false
    /// Start a group's sheet, from the last row of your Groups (BP app start-a-group 02).
    @State private var startingGroup = false
    /// Groups just joined from Groups to join, held there on Joined a moment, as on Friends (first-look 07).
    @State private var holding: Set<String> = []
    /// Switch, from a tap on your name (business-accounts 09).
    @State private var switching = false
    /// Connect LinkedIn, from Add your LinkedIn's Add (onboarding-fixes 08).
    @State private var addingLinkedIn = false
    /// Add your LinkedIn's ✕ was tapped for this account: the row never comes back.
    @State private var linkedInHidden = LinkedIn.hidden(AuthStore.shared.userId)

    /// DEBUG-only: force the edit sheet open on launch so it can be screenshotted
    /// headlessly. No effect in release.
    private static func debugEdit() -> Bool {
        LaunchFlags.has(.profileEdit)
    }
    /// DEBUG-only: `-profile-moderation` opens the admin review queue on launch.
    private static func debugModeration() -> Bool {
        LaunchFlags.has(.profileModeration)
    }
    /// DEBUG-only: `-profile-settings` (and `-profile-bottom`, scrolled to Log out) opens Settings.
    static func debugSettings() -> Bool {
        LaunchFlags.has(.profileSettings) || LaunchFlags.has(.profileBottom)
    }

    var body: some View {
        ProfilePage(face: face, calendar: YouPage(model: you, open: { opener.open(.event($0)) }, openGroup: { opener.open(.group($0)) },
                                                       findEvents: { opener.open(.calendar(opener.firstEventDay(from: $0))) }),
                    liked: LikedList(model: likes), business: business, linkedIn: linkedInRow,
                    canSwitch: owner.linked != nil,
                    // An Owner's tab bar has no Friends tab: the list of every Group in its place. Not before the
                    // Groups are read, so a member is never told "No Groups yet".
                    findGroups: groups.all == nil ? nil : { opener.open(owner.business ? .friends(.groups) : .groupsTab) }) {
            HStack(spacing: ProfileMetric.glassBoxGap) {
                // Back, as a neighbour's Profile has it (you-tab 17).
                ProfileGlassButton(glyph: Image(systemName: "arrow.left"), label: "Back", flat: true) { dismiss() }
                Spacer(minLength: 0)
                // A business account's tab bar has no Friends tab: Messages comes here until Switch
                // (Jesse, 2026-12-06, business-accounts 03 and 09).
                if owner.business { MessagesPlane(circled: true) }
                // Instagram's ☰ for Settings (you-tab 15).
                ProfileGlassButton(glyph: Image(systemName: "line.3.horizontal"), label: "Settings", flat: true) {
                    Haptics.selection()
                    opener.push(SettingsRoute())
                }
            }
        } row: {
            RelationButtons.rowButton("Edit profile", ink: false, label: "Edit profile") {
                Haptics.selection()
                editing = true
            }
            // Your code: only a real account can be found, so the quiet one's would lead nowhere.
            if friendsBook.hasAccount() {
                RelationButtons.rowButton("Share profile", ink: false, label: "Share your profile") {
                    Haptics.selection()
                    showingCode = true
                }
            }
        } edit: {
            Haptics.selection()
            editing = true
        } openEvent: { opener.open(.event($0)) } openGroup: { opener.open(.group($0)) }
        openFriends: { opener.open(.friends(.allFriends)) } openFollowing: { opener.open(.following) }
        openFollowers: { opener.open(.friends(.followers)) }
        startGroup: { startingGroup = true }
        joined: { hold($0) }
        switchName: { Haptics.selection(); switching = true }
        // On every visit, and for another account while it is open (`AppSession` has cleared the last one's).
        .visitTask(id: auth.accountKey) { await model.load() }
        // A value on the shell's stack, as every page is, so Following's page pushes over it (codebase-health-3
        // 06): pushed by `isPresented`, a page on the stack went under it. Its rows and sheets are this view's, so its
        // page is made here.
        .navigationDestination(for: SettingsRoute.self) { _ in settingsPage.timesOpen("settings") }
        #if DEBUG
        .onChange(of: OpenCycle.shared.settings) { _, on in if on { opener.push(SettingsRoute()) } else { closeSettings() } }
        #endif
        .sheet(isPresented: $editing) { EditProfileView(model: model) }
        .sheet(isPresented: $switching) { OwnerSwitchSheet(me: model, places: search.items) }
        .sheet(isPresented: $startingGroup) {
            StartGroupSheet(groups: groups.all ?? []) { opener.open(.group($0)) }
        }
        // As the Friends tab's Your code opens it (`FriendsWaysCard`).
        .sheet(isPresented: $showingCode) { YourCodeSheet { opener.push($0) } }
        .sheet(isPresented: $addingLinkedIn) {
            LinkedInCard { model.linkedin = $0.absoluteString }
        }
        // The row fades in when your Going offers it, and out on ✕ or a saved link, the tabs gliding with it.
        .animation(Motion.smooth, value: showsLinkedInRow)
        .onChange(of: auth.accountKey) { linkedInHidden = LinkedIn.hidden(auth.userId) }
    }

    /// Once your row is read, so a link you saved never flashes the row while it loads.
    private var showsLinkedInRow: Bool {
        let samples = LaunchFlags.has(.linkedinRow)
        return (model.rowRead || samples)
            && LinkedIn.showsRow(offered: model.linkedInOffered, link: model.linkedin,
                                 realAccount: model.canDescribe || samples, hidden: linkedInHidden)
    }

    /// Add your LinkedIn under your buttons: offered by your pick or your Going, with no link yet (onboarding-fixes 08).
    private var linkedInRow: AddLinkedInRow? {
        guard showsLinkedInRow else { return nil }
        return AddLinkedInRow {
            Haptics.selection()
            addingLinkedIn = true
        } hide: {
            Haptics.selection()
            LinkedIn.hide(auth.userId)
            linkedInHidden = true
        }
    }

    /// Your Place under your buttons: your Claim, else your open Add your business request (business-accounts 19).
    private var business: YourBusinessRow? {
        if let mine = owner.mine { return YourBusinessRow(mine: mine) }
        return owner.asked.map { YourBusinessRow(mine: nil, asked: $0) }
    }

    /// Your page: your counts, the groups you're in (this session's joins laid over the read), your
    /// bio or "+ Add bio".
    private var face: ProfileFace {
        let bio = model.bio.trimmingCharacters(in: .whitespacesAndNewlines)
        let mine = (groups.all ?? []).filter { actions.member($0).isMember && !holding.contains($0.id) }
        return ProfileFace(
            name: model.displayName.isEmpty ? "Add your name" : model.displayName,
            avatarUrl: model.avatarUrl,
            bio: bio.isEmpty ? nil : bio,
            friends: model.extras?.friends,
            following: model.extras?.following,
            followers: model.extras?.followers,
            countsLoading: model.countsLoading,
            groups: mine,
            toJoin: Self.toJoin(groups.all ?? [], mine: mine, now: Date()),
            addsBio: bio.isEmpty && model.canDescribe,
            // Only while it's offered to you (your pick, or two Business & networking Events): Edit profile changes it.
            linkedin: model.linkedInOffered ? model.linkedin.flatMap(URL.init(string:)) : nil)
    }

    /// Until you're in a Group, the Friends tab's first two Groups to join (its order: invited first, then the soonest
    /// get-together), so a new neighbour's Groups is more than Start a group (BP app first-look 07). None once you're in one.
    static func toJoin(_ all: [TownGroup], mine: [TownGroup], now: Date) -> [TownGroup] {
        guard mine.isEmpty else { return [] }
        let ids = Set(mine.map(\.id))
        return Array(FriendsHomePage.groups(all, member: { ids.contains($0.id) }, now: now).open.prefix(2))
    }

    /// Joined shows on its row, then the Group moves up into yours (`FriendsHomePage.hold`).
    private func hold(_ group: TownGroup) {
        holding.insert(group.id)
        Task {
            try? await Task.sleep(for: FriendsMetric.joinedHold)
            _ = holding.remove(group.id)
        }
    }

    // MARK: - Settings

    /// Settings off the stack: it is the top page when its back, Log out or Delete account is pressed.
    private func closeSettings() {
        if !opener.path.isEmpty { opener.path.removeLast() }
    }

    private var settingsPage: some View {
        ScrollViewReader { proxy in
            // The rows a moment after the push starts: making them first held the tap 87 ms (tab-lag 02).
            MadeAfterOpen {
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 22) {
                        if model.isAdmin { organizerBadge.springReveal(0, revealed: revealed) }
                        rows.springReveal(1, revealed: revealed)
                        // Hidden when there is no session to end. The quiet anonymous account every
                        // install gets counts as not signed in: signing out would only throw away
                        // its Going.
                        if AuthStore.shared.hasAccount {
                            VStack(spacing: 2) {
                                signOutButton
                                deleteAccountButton
                                if model.deleteFailed {
                                    Text(ProfileModel.deleteFailedLine)
                                        .font(.sans(13))
                                        .foregroundStyle(Hue.inkSecondary)
                                        .multilineTextAlignment(.center)
                                        .padding(.horizontal, 6)
                                }
                            }
                            .springReveal(2, revealed: revealed)
                            .id("bottom")
                        }
                        // Pushed over the tab bar, so it only needs breathing room.
                        Color.clear.frame(height: 40)
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 12)
                }
                .onAppear {
                    revealed = true
                    debugScrollBottom(proxy)
                }
            }
            .safeAreaInset(edge: .top, spacing: 0) { PageBar(title: "Settings") { closeSettings() } }
        }
        // While a delete runs nothing here takes a tap, so its answer can't go unseen.
        .disabled(model.deletingAccount)
        .onDisappear { model.deleteFailed = false }
        .background(Hue.paper.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $showAbout) {
            AboutBlockPartySheet()
                .presentationDetents([.medium])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $showModeration) { ModerationView() }
        .fullScreenCover(item: $changing) { form in
            PhoneSignInScreen(form: form, close: { changing = nil }, done: {
                changing = nil
                return nil
            })
        }
        .confirmationDialog("Log out of BlockParty?", isPresented: $confirmSignOut, titleVisibility: .visible) {
            // Back to You, which starts over for the account that follows (`AppSession`).
            Button("Log out", role: .destructive) { Task { await model.signOut(); closeSettings() } }
            Button("Cancel", role: .cancel) {}
        }
        // Superlist's words (BP app references/delete-account): one question, no second screen (Jesse,
        // 2026-11-06). An alert, not Log out's confirmationDialog: on iOS 26.5 that shows no Cancel, and the
        // only button in sight is the one that can't be undone.
        .alert("Delete your account?", isPresented: $confirmDelete) {
            Button("Delete account", role: .destructive) {
                Task { if await model.deleteAccount(askApple: askApple) { closeSettings() } }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Your profile, posts, messages and photos will be erased. This can't be undone.")
        }
    }

    /// An account made with Apple asks Apple's own sheet once more at Delete, for a fresh code (BP app onboarding 59).
    private var askApple: (() async throws -> Data?)? {
        guard auth.appleID != nil else { return nil }
        return { [authorization] in
            guard case .appleID(let credential) = try await authorization.performRequest(AppleSignIn().request) else {
                return nil
            }
            return credential.authorizationCode
        }
    }

    /// DEBUG-only: `-profile-bottom` scrolls to the sign-out row on appear so the
    /// bottom of Settings can be screenshotted headlessly. No effect in release.
    private func debugScrollBottom(_ proxy: ScrollViewProxy) {
        #if DEBUG
        guard LaunchFlags.has(.profileBottom) else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) {
            withAnimation(.easeOut(duration: 0.3)) { proxy.scrollTo("bottom", anchor: .bottom) }
        }
        #endif
    }

    private var organizerBadge: some View {
        HStack(spacing: 5) {
            Image(systemName: "checkmark.seal.fill").font(.sansBold(11))
            Text("Town organizer").font(.sansSemibold(12))
        }
        .foregroundStyle(Hue.ink)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(Hue.fill.opacity(0.92), in: Capsule())
    }

    // MARK: - Rows

    /// One group of rows, as in the mock (ticket 04); Liked left for its tab on your page (you-tab 15).
    private var rows: some View {
        VStack(alignment: .leading, spacing: 0) {
            GlassGroup {
                ProfileRow(icon: "person.badge.plus", title: "Invite a neighbor",
                           action: { ShareCenter.shared.present(.appInvite()) })
                ProfileRowDivider()
                calendarRow
                ProfileRowDivider()
                // `plans-to-friends` (town-feed 28), beside the Calendar switch: only a real
                // account can have friends.
                if friendsBook.hasAccount() {
                    plansRow
                    ProfileRowDivider()
                    neighborsRow
                    ProfileRowDivider()
                    // `suggest-me-switch` (daily-tab 22).
                    suggestRow
                    ProfileRowDivider()
                }
                if model.isAdmin {
                    ProfileRow(icon: "checkmark.shield", title: "Review queue",
                               action: { Haptics.selection(); showModeration = true })
                    ProfileRowDivider()
                }
                // A switch for each kind of alert (notifications 03); only an account gets alerts. With none, Apple's
                // ask the first time, then the iPhone's Settings.
                if friendsBook.hasAccount() {
                    NavigationLink { NotificationSettingsPage() } label: {
                        ProfileRow(icon: "bell", title: "Notifications")
                    }
                    .buttonStyle(.press(.squish))
                } else {
                    ProfileRow(icon: "bell", title: "Notifications",
                               action: { Task { if await Push.notAsked() { await Push.ask() } else { openSystemSettings() } } })
                }
                ProfileRowDivider()
                // `blocked-row` (BP app docs/plans/friends, ticket 04): only a real account can
                // have blocked anyone.
                if friendsBook.hasAccount() {
                    // `following-row` (follows 02), beside Blocked.
                    // On the shell's stack, so a row's page pushes over it (codebase-health-3 06).
                    NavigationLink(value: FollowingRoute()) {
                        ProfileRow(icon: "person.2", title: "Following")
                    }
                    .buttonStyle(.press(.squish))
                    ProfileRowDivider()
                    NavigationLink { BlockedPage() } label: {
                        ProfileRow(icon: "hand.raised", title: "Blocked")
                    }
                    .buttonStyle(.press(.squish))
                    ProfileRowDivider()
                    // `muted-row` (town-feed 21): the hosts you muted from a Town card.
                    NavigationLink { MutedPage().environment(townFeed) } label: {
                        ProfileRow(icon: "speaker.slash", title: "Muted")
                    }
                    .buttonStyle(.press(.squish))
                    ProfileRowDivider()
                }
                ProfileRow(icon: "info.circle", title: "About BlockParty.",
                           action: { showAbout = true })
                // Only a real account has a number to change; only you see it (onboarding 17).
                if PhoneSignIn.isOn, friendsBook.hasAccount() {
                    ProfileRowDivider()
                    ProfileRow(icon: "phone", title: "Phone number",
                               subtitle: auth.phone.map { PhoneNumber.spaced(PhoneNumber.digits($0)) },
                               action: { changing = .change() })
                }
                if let email = model.email, !email.isEmpty {
                    ProfileRowDivider()
                    ProfileRow(icon: "envelope", title: "Account", subtitle: email, accessory: .none)
                }
                // launch-ready 02: the website's two pages in the in-app browser, and an email to Jesse, last (the mock).
                ProfileRowDivider()
                ProfileRow(icon: "doc.text", title: "Terms", action: { InAppBrowser.open(Legal.terms) })
                ProfileRowDivider()
                ProfileRow(icon: "lock", title: "Privacy Policy", action: { InAppBrowser.open(Legal.privacy) })
                ProfileRowDivider()
                ProfileRow(icon: "camera", title: "Photo credits", action: { InAppBrowser.open(Legal.credits) })
                ProfileRowDivider()
                ProfileRow(icon: "questionmark.circle", title: "Contact us",
                           action: { UIApplication.shared.open(Legal.contact) })
            }
            if calendarSync.refused {
                // Words picked from popular apps' calendar sync screens (Jesse, 2026-10-12:
                // "just use recommended words"). A tap opens the app's Settings, as
                // Notifications does.
                Button { openSystemSettings() } label: {
                    Text("Calendar access is off. Turn it on in Settings.")
                        .font(.sans(13))
                        .foregroundStyle(Hue.inkSecondary)
                        .frame(minHeight: 44)
                        .padding(.leading, 6)
                }
                .buttonStyle(.press(.squish))
            }
        }
    }

    /// Your Going in your iPhone Calendar (ticket 05): Apple's switch, on while iOS is
    /// asked; a refusal flips it back, then shakes it.
    private var calendarRow: some View {
        HStack(spacing: 13) {
            Image(systemName: "calendar")
                .font(.sansSemibold(16))
                .foregroundStyle(Hue.ink)
                .frame(width: 26)
            // Todoist's and Grab's word for it (Mobbin, 2026-10-12).
            Text("Sync to Calendar")
                .font(.sansMedium(16))
                .foregroundStyle(Hue.ink)
                .accessibilityHidden(true)
            Spacer(minLength: 8)
            Toggle("Sync to Calendar", isOn: Binding(
                get: { calendarSync.isOn || calendarSync.asking },
                set: { on in
                    if on { Task { await calendarSync.turnOn() } } else { calendarSync.turnOff() }
                }))
                .labelsHidden()
                .disabled(calendarSync.asking)
                .turnBackShake(failures: calendarSync.refusals, shakes: !reduceMotion)
        }
        .frame(minHeight: 52)                   // the rows' height (`ProfileRow`)
    }

    /// Whether friends see your Going on the Events themselves (town-feed 28), on by default.
    private var plansRow: some View {
        switchRow("Show my plans to friends", icon: "person.2", value: model.plansToFriends,
                  failures: model.plansFailures) { on in await model.setPlansToFriends(on) }
    }

    /// Whether neighbours who aren't friends see you among who's going (inside-cards 36), on by default.
    private var neighborsRow: some View {
        switchRow("Show me to neighbors going", icon: "person.3", value: model.plansToNeighbors,
                  failures: model.neighborsFailures) { on in await model.setPlansToNeighbors(on) }
    }

    /// Whether you show on others' People you may know (daily-tab 22), on by default.
    private var suggestRow: some View {
        switchRow("Suggest me to people I may know", icon: "person.line.dotted.person", value: model.suggestMe,
                  failures: model.suggestFailures) { on in await model.setSuggestMe(on) }
    }

    /// Apple's switch, laid out as the Calendar row; it waits for the server's answer.
    private func switchRow(_ title: String, icon: String, value: Bool?, failures: Int,
                           set: @escaping (Bool) async -> Void) -> some View {
        HStack(spacing: 13) {
            Image(systemName: icon)
                .font(.sansSemibold(16))
                .foregroundStyle(Hue.ink)
                .frame(width: 26)
            Text(title)
                .font(.sansMedium(16))
                .foregroundStyle(Hue.ink)
                .accessibilityHidden(true)
            Spacer(minLength: 8)
            Toggle(title, isOn: Binding(
                get: { value ?? true },
                set: { on in Task { await set(on) } }))
                .labelsHidden()
                .disabled(value == nil)
                .turnBackShake(failures: failures, shakes: !reduceMotion)
        }
        .frame(minHeight: 52)                   // the rows' height (`ProfileRow`)
    }

    private var signOutButton: some View {
        Button { Haptics.light(); confirmSignOut = true } label: {
            HStack(spacing: 8) {
                Image(systemName: "rectangle.portrait.and.arrow.right").font(.sansSemibold(15))
                Text("Log out").font(.displaySemi(16))
            }
            .foregroundStyle(Hue.ink)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 15)
            .glassPanel(Radius.card)
        }
        .buttonStyle(.press(.squish))
        .opacity(model.deletingAccount ? 0.45 : 1)
    }

    /// Under Log out, as Uxcel Go's (Jesse, 2026-11-06): quiet red words at Log out's height.
    private var deleteAccountButton: some View {
        Button { Haptics.light(); confirmDelete = true } label: {
            Text(model.deletingAccount ? "Deleting…" : "Delete account")
                .font(.displaySemi(15))
                .foregroundStyle(model.deletingAccount ? Hue.inkSecondary : Hue.canceled)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 15)
                .contentShape(Rectangle())
        }
        .buttonStyle(.press(.dim))
        .turnBackShake(failures: model.deleteFailures, shakes: !reduceMotion)
    }

    // MARK: - Helpers

    private func openSystemSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
        }
    }
}

// MARK: - About sheet

struct AboutBlockPartySheet: View {
    @Environment(\.dismiss) private var dismiss

    private var versionLine: String {
        let v = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let b = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "Version \(v) (\(b))"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("About BlockParty.").font(.display(26)).foregroundStyle(Hue.ink)
                Spacer()
                Button { dismiss() } label: {
                    Image(systemName: "xmark")
                        .font(.sansSemibold(14)).foregroundStyle(Hue.ink)
                        .frame(width: 34, height: 34).background(Hue.fill, in: Circle())
                        .contentShape(TapArea())
                }
                .buttonStyle(.press(.squish))
                .accessibilityLabel("Close About Block Party")
            }
            Text("BlockParty puts today's events, the town calendar, and a live map of \(Town.everyday) in one place. Neighbors can share events, groups, and trails.")
                .font(.sans(16)).foregroundStyle(Hue.inkSecondary).lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
            Text(versionLine).font(.monoMedium(13)).monospacedDigit().foregroundStyle(Hue.inkSecondary)
            Spacer()
        }
        .padding(24)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Hue.paper.ignoresSafeArea())
    }
}

#if DEBUG
/// `-open-cycle`'s hand on Settings (`RootView.cycleOpens`), which is this tab's own push.
@MainActor @Observable
final class OpenCycle {
    static let shared = OpenCycle()
    var settings = false
}
#endif
