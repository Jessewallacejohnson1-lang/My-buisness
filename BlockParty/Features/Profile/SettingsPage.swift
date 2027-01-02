//
//  SettingsPage.swift
//  Block Party — Settings, pushed on the shell's stack (`ShellPages`) by the ☰ at the top right of your own page: your
//  Profile, or the Place or Organizer page you're switched to (BP app business-accounts 31; it was `ProfileView`'s own
//  page until then, so a business had no way to it or to Log out).
//
//  Motion: the house SpringReveal cascade; press-scale on every control.
//

import AuthenticationServices
import SwiftUI

/// Settings, on the shell's stack.
struct SettingsRoute: Hashable {}

/// Settings' Privacy page (BP app backlog 92), on the shell's stack by value as Settings is: a value link (Following)
/// pushed over a view link pops every view link, so Back from Following skipped Privacy.
struct PrivacyRoute: Hashable {}

/// Instagram's ☰ at the top right of your own page, opening Settings (you-tab 15).
struct SettingsButton: View {
    var ground: TopGround = .white
    @Environment(Opener.self) private var opener

    var body: some View {
        TopButton(glyph: Image(systemName: "line.3.horizontal"), label: "Settings", ground: ground) {
            Haptics.selection()
            opener.push(SettingsRoute())
        }
    }
}

struct SettingsPage: View {
    /// Your name, photo and switches, the shell's (`AppSession`).
    let model: ProfileModel
    @EnvironmentObject private var auth: AuthStore
    @Environment(\.authorizationController) private var authorization
    @Environment(Opener.self) private var opener
    @Environment(CalendarSync.self) private var calendarSync
    @Environment(FriendsBook.self) private var friendsBook
    @Environment(OwnerModel.self) private var owner
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The phone's light or dark, for Appearance's grey word.
    @ObservedObject private var appearance = AppearanceStore.shared

    @State private var revealed = false
    /// Edit profile, from the top card (BP app backlog 92).
    @State private var editingFromSettings = false
    /// Your Interests, from their row (BP app settings-appearance 01).
    @State private var showInterests = LaunchFlags.has(.profileInterests)
    @State private var showAbout = false
    @State private var showModeration = LaunchFlags.has(.profileModeration)
    @State private var confirmSignOut = false
    @State private var confirmDelete = false
    /// Remove business (BP app business-accounts 33): its question, a call out, and a count of failures, each of which
    /// shakes the row.
    @State private var confirmRemove = false
    @State private var removing = false
    @State private var removeFailures = 0
    /// The Phone and Code steps, changing your number or adding one (onboarding 17).
    @State private var changing: PhoneForm?

    /// DEBUG-only: `-profile-settings` (and `-profile-bottom`, scrolled to Log out) opens Settings.
    static func debugSettings() -> Bool {
        LaunchFlags.has(.profileSettings) || LaunchFlags.has(.profileBottom)
    }

    /// Settings off the stack: it is the top page when its back, Log out or Delete account is pressed.
    private func closeSettings() {
        if !opener.path.isEmpty { opener.path.removeLast() }
    }

    /// Your Place, while you're switched to it.
    private var place: PostingAs? { owner.pageAs }
    /// The Place or page you are switched to, for Remove business: also one Search has no page for, which You shows
    /// as your Profile, so its owner is never left with no way to let go.
    private var placeYouRun: PostingAs? { owner.actingAs }

    var body: some View {
        ScrollViewReader { proxy in
            // The rows a moment after the push starts: making them first held the tap 87 ms (tab-lag 02).
            MadeAfterOpen {
                ScrollView(showsIndicators: false) {
                    // Luma's Settings (BP app backlog 92): your card, titled groups, Log out alone, then the foot.
                    VStack(spacing: 0) {
                        if model.isAdmin {
                            organizerBadge
                                .padding(.bottom, 12)
                                .springReveal(0, revealed: revealed)
                        }
                        SettingsMeCard(name: model.displayName.isEmpty ? "Add your name" : model.displayName,
                                       avatarUrl: model.avatarUrl,
                                       // Switched to your Place, it is on top, and a tap goes back to its page.
                                       place: place,
                                       // With no name yet, the top row asks for one: it opens Edit profile, not your Profile.
                                       open: { if place == nil, model.displayName.isEmpty { editingFromSettings = true } else { closeSettings() } },
                                       edit: { editingFromSettings = true })
                            .padding(.bottom, SettingsMetric.cardGap)
                            .springReveal(1, revealed: revealed)
                        Group {
                            accountCard
                            preferences
                            resources
                        }
                        .springReveal(2, revealed: revealed)
                        // Hidden when there is no session to end. The quiet anonymous account every
                        // install gets counts as not signed in: signing out would only throw away
                        // its Going.
                        if AuthStore.shared.hasAccount {
                            VStack(spacing: 2) {
                                SettingsCard {
                                    if let placeYouRun {
                                        SettingsRow(icon: SettingsIcon(symbol: "storefront.fill", tint: Hue.settingsGrey),
                                                    title: Self.removeWords(placeYouRun.kind), accessory: .none) { confirmRemove = true }
                                            .turnBackShake(failures: removeFailures, shakes: !reduceMotion)
                                        SettingsDivider()
                                    }
                                    SettingsRow(icon: SettingsIcon(symbol: "rectangle.portrait.and.arrow.right", tint: Hue.settingsRed),
                                                title: "Log out", accessory: .none) { confirmSignOut = true }
                                }
                                .opacity(model.deletingAccount || removing ? 0.45 : 1)
                                deleteAccountButton
                                // Where and as Delete account's own failure line shows.
                                if removeFailures > 0, !removing {
                                    Text(Self.removeFailedLine)
                                        .font(.sans(13))
                                        .foregroundStyle(Hue.inkSecondary)
                                        .multilineTextAlignment(.center)
                                        .padding(.horizontal, 6)
                                }
                                if model.deleteFailed {
                                    Text(ProfileModel.deleteFailedLine)
                                        .font(.sans(13))
                                        .foregroundStyle(Hue.inkSecondary)
                                        .multilineTextAlignment(.center)
                                        .padding(.horizontal, 6)
                                }
                            }
                            .springReveal(3, revealed: revealed)
                        }
                        SettingsFoot()
                            .springReveal(3, revealed: revealed)
                            .id("bottom")
                        // Pushed over the tab bar, so it only needs breathing room.
                        Color.clear.frame(height: 40)
                    }
                    .padding(.horizontal, SettingsMetric.side)
                    .padding(.top, 12)
                }
                .onAppear {
                    revealed = true
                    debugScrollBottom(proxy)
                }
            }
            .safeAreaInset(edge: .top, spacing: 0) {
                PageBar(title: "Settings", ground: Hue.settingsGround) { closeSettings() }
            }
        }
        // While a delete or a remove runs nothing here takes a tap, so its answer can't go unseen.
        .disabled(model.deletingAccount || removing)
        .onDisappear { model.deleteFailed = false }
        .background(Hue.settingsGround.ignoresSafeArea())
        // Edit profile, from Settings' top card: its own sheet, as the Profile's sits under this page.
        .sheet(isPresented: $editingFromSettings) { EditProfileView(model: model) }
        .sheet(isPresented: $showInterests) { InterestsSheet(model: model) }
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
            // The chevron's own ways: from the code back to the number, else out, and what the server still has out
            // answers nobody.
            .swipesAway(ask: form.stage == .code && !form.checked ? { _ = form.back() } : nil) { form.close(); changing = nil }
            // The clock white on the night sky, on this cover alone.
            .preferredColorScheme(.dark)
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
            // Switched, the business's name tops this page: say its page isn't what goes (Jesse, 2026-12-28).
            Text(Self.deleteLine(place: place != nil))
        }
        // Delete account's box, for its Cancel (Jesse's yes to the mock, 2026-12-28).
        .alert("Remove \(placeYouRun?.name ?? "")?", isPresented: $confirmRemove) {
            Button(Self.removeWords(placeYouRun?.kind), role: .destructive) { Task { await remove() } }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("You won't run its page anymore. The page stays in BlockParty.")
        }
    }

    /// Lets go of your Place and lands on your own Profile, still signed in. A failure keeps the Place and says so.
    private func remove() async {
        removing = true
        defer { removing = false }
        do {
            try await owner.cancel()
            closeSettings()
        } catch {
            removeFailures += 1
            Haptics.error()
            AccessibilityNotification.Announcement(Self.removeFailedLine).post()
        }
    }

    static let removeFailedLine = "Couldn't remove it. Try again."

    static func removeWords(_ kind: PostingAs.Kind?) -> String {
        kind == .page ? "Remove organization" : "Remove business"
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

    static func deleteLine(place: Bool) -> String {
        "Your profile, posts, messages and photos will be erased. " + (place ? "Your business's page stays. " : "") + "This can't be undone."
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

    /// Your number and email, Luma's Account card; only a real account has either (onboarding 17).
    @ViewBuilder private var accountCard: some View {
        let phone = PhoneSignIn.isOn && friendsBook.hasAccount()
        let email = model.email.flatMap { $0.isEmpty ? nil : $0 }
        if phone || email != nil {
            SettingsCard {
                if phone {
                    SettingsRow(icon: SettingsIcon(symbol: "phone.fill", tint: Hue.settingsGreen), title: "Phone number",
                                subtitle: auth.phone.map { PhoneNumber.spaced(PhoneNumber.digits($0)) },
                                action: { changing = .change() })
                }
                if phone, email != nil { SettingsDivider() }
                if let email {
                    SettingsRow(icon: SettingsIcon(symbol: "envelope.fill", tint: Hue.settingsGrey), title: "Account",
                                subtitle: email, accessory: .none)
                }
            }
            .padding(.bottom, SettingsMetric.cardGap)
        }
    }

    /// Notifications, Appearance, Interests, your Calendar's switch and Privacy.
    private var preferences: some View {
        VStack(alignment: .leading, spacing: 0) {
            SettingsTitle("Preferences")
            SettingsCard {
                // A switch for each kind of alert (notifications 03); only an account gets alerts. With none, Apple's
                // ask the first time, then the iPhone's Settings.
                let bell = SettingsIcon(symbol: "bell.fill", tint: Hue.settingsRed)
                if friendsBook.hasAccount() {
                    SettingsLink(icon: bell, title: "Notifications") { NotificationSettingsPage() }
                } else {
                    SettingsRow(icon: bell, title: "Notifications",
                                action: { Task { if await Push.notAsked() { await Push.ask() } else { openSystemSettings() } } })
                }
                // The phone's light or dark, so it stays while you're switched to your Place (settings-appearance 02).
                SettingsDivider()
                NavigationLink(value: AppearanceRoute()) {
                    SettingsLabel(icon: SettingsIcon(symbol: "paintpalette.fill", tint: Hue.settingsPink), title: "Appearance") {
                        SettingsValue(appearance.choice.label)
                        SettingsAccessory.chevron.view
                    }
                }
                .buttonStyle(.press(.row))
                .accessibilityValue(appearance.choice.label)
                // Yours, not your Place's: it leaves while you're switched to it (settings-appearance 01).
                if place == nil {
                    SettingsDivider()
                    let count = Interests.count(model.interestIds)
                    SettingsRow(icon: SettingsIcon(symbol: "star.fill", tint: Hue.settingsIndigo), title: "Interests",
                                value: count == 0 ? nil : "\(count)", action: { showInterests = true })
                        .accessibilityValue(count == 0 ? "" : "\(count) chosen")
                }
                SettingsDivider()
                // Your Going in your iPhone Calendar (ticket 05): Apple's switch, on while iOS is asked; a refusal
                // flips it back, then shakes it. Todoist's and Grab's words (Mobbin, 2026-10-12).
                SettingsSwitchRow(icon: SettingsIcon(symbol: "calendar", tint: Hue.settingsOrange), title: "Sync to calendar",
                                  isOn: calendarSync.asking ? nil : calendarSync.isOn, failures: calendarSync.refusals) { on in
                    if on { Task { await calendarSync.turnOn() } } else { calendarSync.turnOff() }
                }
                // Who sees your plans and you, and the people you follow, blocked or muted (backlog 92): only a real
                // account can have friends.
                if friendsBook.hasAccount() {
                    SettingsDivider()
                    NavigationLink(value: PrivacyRoute()) {
                        SettingsLabel(icon: SettingsIcon(symbol: "lock.fill", tint: Hue.settingsBlue), title: "Privacy") {
                            SettingsAccessory.chevron.view
                        }
                    }
                    .buttonStyle(.press(.row))
                }
            }
            if calendarSync.refused {
                // The line says what is off, the button where it goes, as Contacts and Notifications (BP app
                // break-it 58). A tap opens the app's Settings.
                Button { openSystemSettings() } label: {
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Calendar access is off.")
                            .foregroundStyle(Hue.inkSecondary)
                        Text("Open Settings")
                            .font(.sansSemibold(13))
                            .foregroundStyle(Hue.link)
                    }
                    .font(.sans(13))
                    .frame(minHeight: 44)
                    .padding(.leading, SettingsMetric.lead)
                }
                .buttonStyle(.press(.squish))
            }
        }
        .padding(.bottom, SettingsMetric.cardGap)
    }

    /// Invite, Contact us and About; the review queue first for an admin. Terms, Privacy and Photo credits are the foot's.
    private var resources: some View {
        VStack(alignment: .leading, spacing: 0) {
            SettingsTitle("Resources")
            SettingsCard {
                if model.isAdmin {
                    SettingsRow(icon: SettingsIcon(symbol: "checkmark.shield.fill", tint: Hue.settingsIndigo), title: "Review queue",
                                action: { Haptics.selection(); showModeration = true })
                    SettingsDivider()
                }
                SettingsRow(icon: SettingsIcon(symbol: "person.fill.badge.plus", tint: Hue.brandDisc, ink: Hue.onBrandDisc),
                            title: "Invite a neighbor", accessory: .out,
                            action: { ShareCenter.shared.present(.appInvite()) })
                SettingsDivider()
                // launch-ready 02: an email to Jesse.
                SettingsRow(icon: SettingsIcon(symbol: "bubble.left.fill", tint: Hue.settingsPurple), title: "Contact us",
                            accessory: .out, action: { UIApplication.shared.open(Legal.contact) })
                SettingsDivider()
                SettingsRow(icon: SettingsIcon(symbol: "info", tint: Hue.settingsInk), title: "About BlockParty.",
                            action: { showAbout = true })
            }
        }
        .padding(.bottom, SettingsMetric.cardGap)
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

    /// "Version 1.4 (812)": here and at the foot of Settings (`SettingsFoot`).
    static var versionLine: String {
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
            Text(Self.versionLine).font(.monoMedium(13)).monospacedDigit().foregroundStyle(Hue.inkSecondary)
            Spacer()
        }
        .padding(24)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Hue.paper.ignoresSafeArea())
    }
}
