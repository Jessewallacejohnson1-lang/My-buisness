//
//  SignInFlow.swift
//  Block Party — after a sign-in, what comes next (BP app codebase-health-5 03): the rules between Log in's and Create
//  account's boxes (`AccountForm`) and the steps (`OnboardingStore`). They were private methods of the onboarding
//  view, with no test. The view hands in what only a screen has (`SignInScreen`); what else a sign-in reaches is a door
//  (`SignInDoors`), the phone's own or, under a DEBUG launch flag, a stand-in that sends nothing.
//

import AuthenticationServices
import Contacts
import SwiftUI

/// What the screen hands the flow at a tap: Apple's two sheets, and how a move between steps is made.
struct SignInScreen {
    /// Apple's Sign in with Apple sheet (onboarding 25): the ID token, the name, and Apple's code; nil when it
    /// answered with anything but an Apple ID.
    var apple: (ASAuthorizationAppleIDRequest) async throws -> (token: Data?, name: PersonNameComponents?, code: Data?)?
    /// Apple's web sign-in sheet on `page` (onboarding 39), answering where `scheme` brought it back.
    var web: (_ page: URL, _ scheme: String) async throws -> URL
    /// A move between steps, on the slide's timing.
    var move: (@escaping () -> Void) -> Void = { $0() }
}

/// The account a sign-in landed in, as Your profile's read says.
struct SignedIn {
    /// It finished onboarding, on any phone.
    let onboarded: Bool
    /// It has a profile row at all. One with none is an account GoTrue just made.
    let row: Bool
}

/// What a sign-in reaches outside the form, the steps and the session (`AuthStore`). Two sets exist: the phone's
/// (`phone`), and the launch flags' stand-ins over it (`standIns`), which is what `app` answers in a DEBUG run that
/// asked for one.
struct SignInDoors {
    /// A pill's sign-in: no signal said first, then its sheet, then the server.
    var signIn: (SignInWay, SignInScreen) async -> AuthStore.SignInAnswer
    /// The Facebook step's: Facebook's page adds Facebook to the account that is signed in.
    var linkFacebook: (SignInScreen) async -> AuthStore.SignInAnswer
    /// Your profile, read for the account just signed in, by a pill (`pill`) or by Log in's boxes or a texted code
    /// (nil); nil when the read had no answer.
    var account: (_ pill: SignInWay?) async -> SignedIn?
    /// "No account found"'s delete of the account the sign-in just made: true once it is gone.
    var deleteEmpty: () async -> Bool
    /// Under 13's Close has an account to delete.
    var hasAccountToClose: () -> Bool
    /// Its delete: `gone` runs once the account is gone, before the phone signs out.
    var deleteTooYoung: (_ gone: () -> Void) async -> Bool
    /// What Facebook gave is read after its pill signs in to a new account.
    var readsFacebook = true
    /// The Facebook friends already here; nil with no answer.
    var facebookFriends: (_ token: String) async -> [FacebookFriend]?
    /// What Facebook says of the person, and their picture as the avatar's JPEG.
    var facebookProfile: (_ token: String) async -> (FacebookProfile, Data?)
    /// Apple's contacts question, which answers at once when it was settled before: allowed, all of them or some.
    var contacts: () async -> Bool
    /// Contacts allowed: the phone holds somebody to show on Contacts (`ContactBubbles.anyToShow`), read there and then.
    var contactsToShow: () async -> Bool = { true }
    /// Apple's alerts question, and whether this phone has answered it.
    var askAlerts: () async -> Void
    var alertsAnswered: () async -> Bool
    /// Enter the code is kept for a relaunch (`PendingCode`).
    var keepsCode = true
    /// An account screen that opens over the Welcome as the flow comes up, its boxes filled; none on the phone's own.
    var opens: (way: OnboardingAccount, email: String, password: String?)?
}

extension SignInDoors {
    /// The app's: the phone's own, or the stand-ins a DEBUG launch flag asked for.
    static func app(profile: ProfileModel) -> SignInDoors {
        let doors = phone(auth: .shared, profile: profile, supabase: .app, noSignal: { await GoogleSignIn.noSignal() },
                          graph: { token in
                              let profile = await FacebookGraph.profile(token: token) ?? FacebookProfile()
                              var picture: Data?
                              if let url = profile.picture { picture = await FacebookGraph.photo(url) }
                              return (profile, picture)
                          })
        #if DEBUG
        return doors.standIns()
        #else
        return doors
        #endif
    }

    /// The phone's own: the sheets, the server through `auth`, `profile` and `supabase` (a test's are on its fake
    /// server), and Apple's questions. `noSignal` is asked before a sheet goes up: Google's would open on an error
    /// page, and Apple's says nothing of why. `graph` is Facebook's own server.
    static func phone(auth: AuthStore, profile: ProfileModel, supabase: Supabase, noSignal: @escaping () async -> Bool,
                      graph: @escaping (String) async -> (FacebookProfile, Data?)) -> SignInDoors {
        /// This launch's last Apple sign-in code, so deleting an account it just made takes BlockParty off Apple's
        /// list (good for about 5 minutes), and whose account it is: after Back's Log out another account can sign in,
        /// and its delete never sends it. Kept until the account is gone, so a try that never reached the server sends
        /// it again.
        final class Kept { var apple: (code: Data, account: String)? }
        let kept = Kept()
        /// The one delete (`ProfileModel`, BP app codebase-health-5 01), with Apple's code when the sign-in was Apple's.
        let delete: (() -> Void) async -> Bool = { gone in
            let code = kept.apple.flatMap { $0.account == auth.userId ? String(data: $0.code, encoding: .utf8) : nil }
            guard await profile.deleteAccount(appleCode: code, gone: gone) else { return false }
            kept.apple = nil
            return true
        }
        return SignInDoors(
            signIn: { way, screen in
                if await noSignal() { return .refused(AuthStore.Words.offline) }
                switch way {
                case .apple:
                    var code: Data?
                    let outcome = await auth.signInWithApple { request in
                        guard let answer = try await screen.apple(request) else { return (nil, nil) }
                        code = answer.code
                        return (answer.token, answer.name)
                    }
                    if case .signedIn = outcome, let code, let account = auth.userId { kept.apple = (code, account) }
                    return outcome
                case .google:
                    return await auth.signInWithGoogle { try await screen.web($0, GoogleSignIn.scheme) }
                case .facebook:
                    return await auth.signInWithFacebook { try await screen.web($0, FacebookSignIn.scheme) }
                }
            },
            linkFacebook: { screen in
                if await noSignal() { return .refused(AuthStore.Words.offline) }
                return await auth.linkFacebook { try await screen.web($0, FacebookSignIn.scheme) }
            },
            account: { _ in
                guard await profile.read() else { return nil }
                return SignedIn(onboarded: profile.onboardedAt != nil, row: profile.rowRead)
            },
            deleteEmpty: { await delete {} },
            hasAccountToClose: { auth.hasAccount },
            deleteTooYoung: { gone in await delete(gone) },
            facebookFriends: { token in
                guard let data = try? await supabase.invoke("facebook-friends", ["facebook_token": token]) else { return nil }
                struct Answer: Decodable { let friends: [FacebookFriend] }
                return (try? JSONDecoder().decode(Answer.self, from: data).friends) ?? []
            },
            facebookProfile: graph,
            contacts: {
                _ = try? await CNContactStore().requestAccess(for: .contacts)
                let status = CNContactStore.authorizationStatus(for: .contacts)
                return status == .authorized || status == .limited
            },
            contactsToShow: {
                await Task.detached { ContactBubbles.anyToShow(ContactsMatch.read(CNContactStore(), photos: false)) }.value
            },
            askAlerts: { await Push.ask() },
            alertsAnswered: { !(await Push.notAsked()) })
    }

    #if DEBUG
    /// These doors with the launch flags' stand-ins over them. Each sends nothing, so a screen can be shot or tested
    /// with no sheet, no account and no server.
    func standIns() -> SignInDoors {
        var doors = self
        // `-ui-tests`: UI tests can't reset Apple's answer, so they never meet the alerts ask.
        if LaunchFlags.has(.uiTests) { doors.alertsAnswered = { true } }
        // A code screen opened by `-onboarding-account` had no code sent: kept, it would open the next launch (a later
        // UI test's) on Enter the code (onboarding-fixes 13, main red 2026-12-19). One an older build kept goes too.
        if LaunchFlags.has(.onboardingAccount) { doors.keepsCode = false }
        // `-onboarding-account create|logIn|…`: that account screen opens with sam.rivera@example.com in its email box
        // and nothing sent; `-sign-up-taken` fills Create account's password too.
        if let way = LaunchFlags.value(.onboardingAccount).flatMap(OnboardingAccount.init(rawValue:)) {
            doors.opens = (way, "sam.rivera@example.com", LaunchFlags.has(.signUpTaken) ? "joetown!" : nil)
        }
        // `-town-offline` (with `-onboarding`, which makes no account): under 13's Close asks anyway, and after a
        // second of the wait, as `-sign-in-refused` gives the pills, gets no answer, so its spinner can be shot.
        doors.hasAccountToClose = { [has = hasAccountToClose] in
            if case .offline = Supabase.app.mode { return true }
            return has()
        }
        doors.deleteTooYoung = { [delete = deleteTooYoung] gone in
            if case .offline = Supabase.app.mode { try? await Task.sleep(for: .seconds(1)) }
            return await delete(gone)
        }
        // `-log-in-no-account`: a pill signs in to a way with no finished account, with no sheet and nothing sent or
        // read, and Log in another way only closes "No account found".
        if LaunchFlags.has(.logInNoAccount) {
            doors.signIn = { _, _ in .signedIn(name: nil) }
            doors.account = { [account] pill in
                pill == nil ? await account(nil) : SignedIn(onboarded: false, row: false)
            }
            doors.readsFacebook = false
            doors.deleteEmpty = { true }
        }
        // `-phone-sign-in stand-in`: a right code is a new account's, with nothing read.
        if PhoneSignIn.standsIn { doors.account = { _ in SignedIn(onboarded: false, row: true) } }
        // `-sign-in-refused taken|offline`: that no's shake and line a second after the tap, with no sheet and nothing sent.
        if let why = LaunchFlags.value(.signInRefused) {
            doors.signIn = { _, _ in
                try? await Task.sleep(for: .seconds(1))
                return .refused(why == "offline" ? AuthStore.Words.offline : AuthStore.Words.taken)
            }
        }
        return doors
    }
    #endif
}

/// After a sign-in, what comes next: the Town feed, the first question, "No account found", or a line to try again.
@MainActor @Observable
final class SignInFlow {
    /// Log in's and Create account's boxes, kept while you go back to the Welcome and in again.
    let form: AccountForm
    /// Phone or its texted code is up, over the Welcome or Log in (onboarding 17). Never saved: a relaunch opens on
    /// the Welcome.
    private(set) var phone: PhoneForm?
    /// "No account found"'s Log in another way is deleting the empty account; `noAccountLine` when it couldn't.
    private(set) var deletingEmpty = false
    private(set) var noAccountLine: String?
    /// Under 13's Close is deleting the account made before Birthday. When it couldn't: `closeFailed` shows Settings'
    /// line under Close, and each of `closeFailures` shakes it.
    private(set) var closing = false
    private(set) var closeFailed = false
    private(set) var closeFailures = 0
    /// What "You already have an account" does once it has closed: Apple's and Google's sheets wait for it to go.
    @ObservationIgnored private var afterTaken: (() -> Void)?

    @ObservationIgnored private let store: OnboardingStore
    @ObservationIgnored private let auth: AuthStore
    @ObservationIgnored private let doors: SignInDoors

    init(store: OnboardingStore, auth: AuthStore, doors: SignInDoors) {
        self.store = store
        form = AccountForm()
        self.auth = auth
        self.doors = doors
    }

    // MARK: Log in and Create account

    /// The Welcome's Continue with phone, or Continue with email until texts work (`PhoneSignIn`, onboarding 17).
    func start() {
        if PhoneSignIn.isOn { phone = .signIn() } else { store.open(.create) }
    }

    /// Out of the phone number: back to the Welcome.
    func closePhone() {
        phone = nil
        store.open(nil)
    }

    /// A stand-in's account screen opens as the flow comes up (`SignInDoors.opens`).
    func openStandIn() {
        guard let opens = doors.opens else { return }
        form.email = opens.email
        if let password = opens.password { form.password = password }
        store.open(opens.way)
    }

    /// Log in or Create account's Next, or a Forgot password step's. A new account goes on to the
    /// first question; a logged-in one (Log in, or the new password) reads Your profile first, and
    /// its onboarded stamp sends it straight in or to the first question. No answer from the read
    /// keeps the screen up with a line, to try again. The email's code sent goes on to the code, and
    /// the code taken to the new password. An email that still wants its code (onboarding 60) goes to it first, and
    /// the code then goes on as Create account or Log in would have.
    func submit(on screen: SignInScreen) async {
        guard let way = store.account else { return }
        await form.submit(way, auth: auth) { [form, store] in
            if way != .confirm, let after = form.codeFor, after == way {
                screen.move { store.open(.confirm) }
                return nil
            }
            switch way == .confirm ? form.codeFor ?? .create : way {
            case .logIn, .newPassword:
                guard let texted = form.textedPhone else { return await self.loggedIn(on: screen) }
                screen.move { self.phone = .signIn(texted: texted) }
            case .create: screen.move { store.created() }
            case .forgot: screen.move { store.open(.code) }
            case .code: screen.move { store.open(.newPassword) }
            case .confirm: break
            }
            return nil
        }
    }

    /// Another account screen, or none. A code sent is kept for its hour, so a relaunch comes back to it, and any other
    /// screen forgets it; coming back to Create account starts with "You already have an account" shut.
    func accountChanged() {
        keepPendingCode()
        if store.account == .create { form.taken = false }
    }

    /// Enter the code keeps its email and when it went (and Create account's password); any other screen clears it.
    func keepPendingCode() {
        guard let way = store.account, way.takesCode, doors.keepsCode else { return PendingCode.clear() }
        PendingCode(way: way, codeFor: way == .confirm ? form.codeFor : nil, email: form.mail,
                    sentAt: form.resendWait.sentAt ?? .now)
            .save(password: way == .confirm ? form.password : nil)
    }

    /// Back on Enter the code after a relaunch: its email, and Create account's password for after the code.
    func resumePendingCode() {
        guard let kept = PendingCode.load(), store.account == kept.way, form.mail.isEmpty else { return }
        form.resume(kept, password: PendingCode.password())
    }

    /// The back chevron. The code signed the phone in for its new password, and the first question's account is made
    /// (Instagram's back, launch-ready 25): back out of either is a sign-out, the account kept for Log in. The Welcome
    /// comes at once, before the sign-out lands (`RootView` resets again then).
    func back() {
        if store.account == .newPassword || store.screen == .step(store.firstQuestion) { Task { [auth] in await auth.signOut() } }
        if store.screen == .step(store.firstQuestion) {
            store.reset()
        } else if store.account != nil {
            store.accountBack(to: store.account == .confirm ? form.codeFor : nil)
        } else if store.tooYoung {
            store.notTooYoung()
        } else if store.askingBusiness {
            store.notBusiness()
        } else {
            store.back()
        }
    }

    // MARK: Signed in

    /// Logged in (an email, a new password, a texted code or Google, which has a name): Your profile's onboarded stamp
    /// sends the account straight in or to the first question. A line when the read had no answer, to try again.
    func loggedIn(name: String? = nil, way: SignInWay? = nil, on screen: SignInScreen) async -> String? {
        guard let account = await doors.account(way) else { return AuthStore.Words.offline }
        // Facebook fills a new account's steps only: someone logging back in waits on no Graph read.
        if way == .facebook, !account.onboarded, doors.readsFacebook { await fillFromFacebook() }
        screen.move { [store] in
            self.phone = nil
            // Only an account with no profile row at all asks first: one GoTrue just made. A real neighbour's row with no
            // onboarded stamp (made while onboarding was off) never gets "No account found", whose Log in another way deletes.
            store.loggedIn(onboarded: account.onboarded, name: name, way: account.row ? nil : way)
        }
        return nil
    }

    /// Continue with Apple, Google or Facebook, on the Welcome and Log in (onboardings 25, 39). Signed in with no
    /// answer from Your profile, the phone signs out again, so the Welcome never holds a half-made sign-in.
    func signIn(_ way: SignInWay, on screen: SignInScreen) async {
        await form.signIn(way) { [doors] in
            await doors.signIn(way, screen)
        } then: { [auth] name in
            let stuck = await self.loggedIn(name: name, way: way, on: screen)
            if stuck != nil { Task { await auth.signOut() } }
            return stuck
        }
    }

    /// A tap on "You already have an account" (Create account's email has one, onboarding 69): the sheet closes, the
    /// screen becomes `way`, then `then` runs. Each way in turns the screen into Log in first, so Apple or Google with
    /// no account here gets "No account found", not a new account.
    func closeTaken(to way: OnboardingAccount, on screen: SignInScreen, then: @escaping () -> Void) {
        afterTaken = { [store] in
            screen.move { store.open(way) }
            then()
        }
        form.taken = false
    }

    /// "You already have an account" has gone: what its tap asked for runs.
    func takenClosed() {
        afterTaken?()
        afterTaken = nil
    }

    // MARK: No account found, and under 13

    /// "No account found"'s Create account: on to the first question with the account just made.
    func createAnyway(on screen: SignInScreen) {
        screen.move { [store] in
            self.noAccountLine = nil
            store.createAnyway()
        }
    }

    /// "No account found"'s Log in another way: the account the sign-in just made goes, the phone signs out and Log in
    /// stays. No answer keeps the sheet up, signed in, with the offline line, to try again.
    func deleteEmptyAccount(on screen: SignInScreen) async {
        guard !deletingEmpty else { return }
        noAccountLine = nil
        deletingEmpty = true
        defer { deletingEmpty = false }
        guard await doors.deleteEmpty() else {
            noAccountLine = AuthStore.Words.offline
            Haptics.error()
            AccessibilityNotification.Announcement(AuthStore.Words.offline).post()
            return
        }
        screen.move { [store] in store.noAccountClosed() }
    }

    /// Under 13's Close: the account made before Birthday goes first, so "We didn't save anything you entered" is
    /// true on the server too, then every answer is dropped and the Welcome is back. Not gone (no signal): the screen
    /// stays, signed in, Close shakes and Settings' line shows under it, to try again (Jesse's pick A, BP app
    /// codebase-health-5 01). With no account there is nothing to delete.
    func closeTooYoung(on screen: SignInScreen) async {
        guard !closing else { return }
        guard doors.hasAccountToClose() else { return screen.move { [store] in store.reset() } }
        closing = true
        defer { closing = false }
        closeFailed = false
        if await doors.deleteTooYoung({ screen.move { [store] in store.reset() } }) { return }
        closeFailed = store.tooYoung
        closeFailures += 1   // the pill's shake buzzes
        AccessibilityNotification.Announcement(ProfileModel.deleteFailedLine).post()
    }

    /// Off the Under 13 page, or onto it: Close's line goes.
    func forgetCloseFailure() { closeFailed = false }

    // MARK: Facebook

    /// The Facebook step's Continue with Facebook: Facebook's page in Apple's sheet adds Facebook to this account, then
    /// fills the steps and reads the friends. Cancel or a no stays on the step, Not now under it going on.
    func linkFacebook(on screen: SignInScreen) async {
        await form.signIn(.facebook) { [doors] in
            let answer = await doors.linkFacebook(screen)
            if case .signedIn = answer { await self.fillFromFacebook() }
            return answer
        } then: { [store] _ in
            screen.move { store.next() }
            return nil
        }
    }

    /// What Facebook gave fills the empty steps, and the friends already here are read for their step. Each read
    /// gives up quietly (no signal, a refusal): that step is asked, or skipped (friends 09).
    private func fillFromFacebook() async {
        guard let token = auth.facebookToken else { store.facebookLinked = true; return }
        // The friends read starts first, beside the profile's, so it lands before Birthday more often.
        store.friendsRead = Task { [store, doors] in
            guard let friends = await doors.facebookFriends(token), !Task.isCancelled else { return }
            // An answer after Birthday would add a dash mid-flow: too late, the step is skipped.
            guard store.step.rawValue < OnboardingStep.birthday.rawValue else { return }
            store.facebookFriends = friends
        }
        let (profile, picture) = await doors.facebookProfile(token)
        store.fill(from: profile, photo: picture)
    }

    // MARK: Apple's questions

    /// Find your friends' Next: Apple's contacts prompt. Allowed, all of them or some, goes on to Contacts; refused
    /// ends the flow, with no nag.
    func askContacts(on screen: SignInScreen) async {
        let allowed = await doors.contacts()
        // Read only once allowed: nobody on the phone to show goes past Contacts (BP app onboarding 52).
        let toShow = allowed ? await doors.contactsToShow() : true
        screen.move { [store] in store.answeredContacts(allowed: allowed, toShow: toShow) }
    }

    /// The ask's Next: Apple's alerts question; either answer goes on to Done (notifications 05).
    func askAlerts(on screen: SignInScreen) async {
        await doors.askAlerts()
        screen.move { [store] in store.answeredAlerts() }
    }

    /// Whether this phone has answered Apple's alerts question, read as the flow opens: answered, no ask before Done.
    func readAlertsAnswered() async {
        if await doors.alertsAnswered() { store.alertsAnswered = true }
    }
}
