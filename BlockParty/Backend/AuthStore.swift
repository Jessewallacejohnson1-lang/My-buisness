//
//  AuthStore.swift
//  Block Party — session state + GoTrue auth flows. The app's single auth source.
//
//  Email + password, an emailed code proves a new account's email (BP app onboarding 60), persisted session,
//  proactive token refresh.
//

import AuthenticationServices
import Combine
import Foundation

@MainActor
final class AuthStore: ObservableObject, TokenProviding {
    @Published private(set) var session: Session?
    /// The launch hasn't finished looking for a kept session: no account yet doesn't mean signed out.
    @Published private(set) var booting = true

    static let shared = AuthStore()

    /// A session exists, real or anonymous: the person can act (Join, Save, Heart).
    var isSignedIn: Bool { session != nil }
    /// The session is a quiet account an install made for itself before 2026-11-02, not one
    /// someone signed into, so there is nothing to sign out of.
    var isAnonymous: Bool { session?.user.isAnonymous == true }
    var email: String? { session?.user.email }
    /// This account's checked number (BP app onboarding 17); nil when it has none. Only its own session says it.
    var phone: String? { session?.user.phone.flatMap { $0.isEmpty ? nil : $0 } }
    var isAdmin: Bool { session?.user.appMetadata?.admin == true }
    var userId: String? { session?.user.id }
    /// Apple's user id for this account, when it signs in with Apple (BP app onboarding 59).
    var appleID: String? { session?.user.appleID }
    /// Facebook is one of this account's ways in: the Friends page's row opens Facebook friends rather than Connect,
    /// and onboarding skips its Facebook step (BP app friends 14). The account says it, so it holds after a Log out.
    var facebookLinked: Bool {
        #if DEBUG
        // `-facebook-linked`: the row and page as for a connected account, on a proof account with no Facebook.
        if LaunchFlags.has(.facebookLinked) { return true }
        #endif
        return session?.user.facebook != nil
    }
    /// Disconnect Facebook is offered only when another way in stays: GoTrue refuses to take an account's last one.
    var facebookCanDisconnect: Bool {
        #if DEBUG
        if LaunchFlags.has(.facebookLinked) { return true }
        #endif
        return (session?.user.identities?.count ?? 0) > 1
    }

    /// Facebook's access token from this launch's Facebook sign-in or link (BP app friends 09): it fills the steps and
    /// finds Facebook friends here. In memory only, never kept on the phone.
    private(set) var facebookToken: String?

    private var refreshTask: Task<Void, Error>?
    /// Bumped whenever the signed-in identity intentionally changes (sign-out). An
    /// in-flight refresh captures this at start and refuses to write a session whose
    /// generation is stale — so a refresh resolving after sign-out can't resurrect
    /// the ended session.
    private var sessionGeneration = 0

    /// A test's fake server in place of the live one: what it answers is never kept on the phone.
    private let send: Supabase.Send?

    /// Back after iOS shut the app down, the account is there from the first frame: the launch
    /// that hides the Welcome until `restore` lands isn't playing (`LeftOff`).
    init(send: Supabase.Send? = nil, session: Session? = nil) {
        self.send = send
        self.session = session
        if send == nil, LeftOff.current != nil { self.session = Keychain.load() }
    }

    private func gotrue(_ path: String, method: String = "POST", body: [String: Any]? = nil,
                        bearer: String? = nil) async throws -> Data {
        try await SupabaseHTTP.auth(path, method: method, body: body, bearer: bearer, send: send)
    }

    /// Restore a persisted session on launch, refreshing if it's stale. A hard
    /// refresh failure (revoked/expired/rotated token) clears the session so the
    /// app routes back to Login rather than wedging signed-in-but-broken.
    func restore() async {
        if let saved = Keychain.load() {
            session = saved
            // A session saved before the app kept `app_metadata` (2026-11-07) or `identities` (2026-12-06)
            // refreshes once, so the admin flag and the Apple id arrive at launch rather than when the token runs out.
            if saved.isExpired || saved.user.appMetadata == nil || saved.user.identities == nil {
                // refresh() clears the session only on a definitive token rejection;
                // a transient/offline failure leaves the stale session in place so a
                // later call can retry — don't sign the user out just for being offline.
                try? await refresh()
            }
        }
        #if DEBUG
        // bp-build's proof_login.sh: a throwaway proof account, logged in from the launch's
        // environment. Typing on the simulator's keyboard stopped landing (2026-10-21).
        let env = ProcessInfo.processInfo.environment
        if session == nil, let email = env["BP_PROOF_EMAIL"], let password = env["BP_PROOF_PASSWORD"] {
            _ = await signIn(email: email, password: password)
        }
        // Screenshot runs (`-skip-onboarding`, `-onboarding`) read signed out: anonymous sign-ups
        // are off at Supabase (BP app launch-ready 05), so they make no account.
        #endif
        booting = false
    }

    /// A unit or UI test run: it must never act for whatever account the simulator
    /// kept, so it sends no tap kept from before (`RealLifeActions`).
    static var isTestRun: Bool {
        if ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil { return true }
        #if DEBUG
        if LaunchFlags.has(.uiTests) { return true }
        #endif
        return false
    }

    /// A test install's account: the Town's rates and the importance signals leave its taps out (BP app feed-learns
    /// 12). Sign-up's `data` is the account's user_metadata, which its owner may write: the mark only ever takes their
    /// own taps out of the Town.
    private static let testMark = ["test": true]

    /// A sign-up's body; on a simulator the account it makes carries the test mark. Signing in to an account made
    /// elsewhere never marks it.
    private static func madeHere(_ body: [String: Any]) -> [String: Any] {
        #if targetEnvironment(simulator)
        body.merging(["data": testMark]) { $1 }
        #else
        body
        #endif
    }

    // MARK: - Flows (return a user-facing error string, nil on success)

    func signIn(email: String, password: String) async -> String? {
        do {
            let data = try await gotrue("token?grant_type=password",
                                                   body: ["email": email, "password": password])
            try setSession(from: data)
            return nil
        } catch {
            return Self.line(for: error)
        }
    }

    /// Returns (error, needsCode). With the email check on (BP app onboarding 60) a new account has no session until
    /// its emailed code is typed. An email that already has a proved account answers a user with no ways in and sends
    /// nothing (GoTrue's signup.go), which says so as before.
    func signUp(email: String, password: String) async -> (error: String?, needsCode: Bool) {
        do {
            let data = try await gotrue("signup", body: Self.madeHere(["email": email, "password": password]))
            if (try? JSONDecoder().decode(Session.self, from: data)) != nil {
                try setSession(from: data)
                return (nil, false)
            }
            return Self.isTaken(data) ? (Words.taken, false) : (nil, true)
        } catch {
            return Self.codeJustSent(error) ? (nil, true) : (Self.line(for: error), false)
        }
    }

    /// GoTrue's one-minute wait for one address: the code it sent under a minute ago still works. The project's
    /// hourly email cap has the same error_code and sent nothing, so only GoTrue's words tell them apart
    /// ("you can only request this after N seconds").
    nonisolated static func codeJustSent(_ error: Error) -> Bool {
        guard let e = error as? SupabaseError, e.code == "over_email_send_rate_limit" else { return false }
        return e.message.localizedCaseInsensitiveContains("seconds")
    }

    /// The sign-up's answer is a stand-in for an account already there: GoTrue's has no identities.
    nonisolated static func isTaken(_ answer: Data) -> Bool {
        let user = try? JSONSerialization.jsonObject(with: answer) as? [String: Any]
        return (user?["identities"] as? [Any])?.isEmpty ?? false
    }

    /// Emails a new account's code again (onboarding 60). An email whose code is in already gets nothing.
    /// `orRecent`: Log in counts a code sent under a minute ago as sent and opens its box; Send code again says wait.
    func sendSignUpCode(email: String, orRecent: Bool = false) async -> String? {
        do {
            _ = try await gotrue("resend", body: ["type": "signup", "email": email])
            return nil
        } catch {
            return orRecent && Self.codeJustSent(error) ? nil : Self.line(for: error)
        }
    }

    // MARK: Forgot password (BP app onboarding 40): an emailed 6-digit code, then a new password.

    /// Emails a reset code to `email`. The server answers the same whether or not an account
    /// has that email, so nobody can learn who is on Block Party from it.
    func sendResetCode(email: String) async -> String? {
        do {
            _ = try await gotrue("recover", body: ["email": email])
            return nil
        } catch {
            return Self.line(for: error)
        }
    }

    /// The emailed code, a new account's or Forgot password's (GoTrue's `email` type takes both), signs this phone in
    /// to that account: a new one is proved, a reset one is ready for its new password.
    func verifyEmailCode(email: String, code: String) async -> String? {
        do {
            let data = try await gotrue("verify", body: ["type": "email", "email": email, "token": code])
            try setSession(from: data)
            return nil
        } catch {
            return Self.line(for: error)
        }
    }

    /// The signed-in account's new password.
    func setPassword(_ password: String) async -> String? {
        do {
            let token = try await validAccessToken()
            _ = try await gotrue("user", method: "PUT", body: ["password": password], bearer: token)
            return nil
        } catch {
            return Self.line(for: error)
        }
    }

    // MARK: Phone sign-in (BP app onboarding 17): a texted 6-digit code is the whole sign-in.

    /// What the server said to a texted code.
    nonisolated enum CodeAnswer: Equatable {
        case right
        /// Wrong, or too late: GoTrue answers both the same.
        case wrong
        case refused(String)
    }

    /// The server texts one number this often (its `sms_max_frequency`), and the code it sent still works: sooner, a
    /// second ask answers as if it had sent, from whichever screen (the pencil, or the X and back in).
    static let resendWait: TimeInterval = 30
    private var texted: [String: Date] = [:]

    private func justTexted(_ phone: String) -> Bool {
        texted[phone].map { Date().timeIntervalSince($0) < Self.resendWait } ?? false
    }

    /// Texts a code to `phone` (+ and the country code). A number nobody has makes its account here, so
    /// the answer is the same whether or not it's on Block Party.
    func sendCode(to phone: String) async -> String? {
        if justTexted(phone) { return nil }
        do {
            _ = try await gotrue("otp", body: Self.madeHere(["phone": phone]))
            texted[phone] = Date()
            return nil
        } catch {
            return Self.phoneLine(for: error)
        }
    }

    /// The texted code signs this phone in. Left while it was out (the X, the pencil), nothing is signed in.
    func verifyCode(_ code: String, for phone: String) async -> CodeAnswer {
        await answer {
            let data = try await self.gotrue("verify", body: ["type": "sms", "phone": phone, "token": code])
            try Task.checkCancellation()
            try self.setSession(from: data)
        }
    }

    /// Texts a code to the number this account changes to, or adds (Settings). The old one stays the
    /// account's until that code is right.
    func sendChangeCode(to phone: String) async -> String? {
        if justTexted("change " + phone) { return nil }
        do {
            let token = try await validAccessToken()
            _ = try await gotrue("user", method: "PUT", body: ["phone": phone], bearer: token)
            texted["change " + phone] = Date()
            return nil
        } catch {
            return Self.phoneLine(for: error)
        }
    }

    /// The code makes `phone` this account's number. GoTrue finds the account by the number alone, so an
    /// answer for any other account is thrown away.
    func verifyChangeCode(_ code: String, for phone: String) async -> CodeAnswer {
        await answer {
            let me = self.userId
            let data = try await self.gotrue("verify", body: ["type": "phone_change", "phone": phone, "token": code])
            try Task.checkCancellation()
            guard let me, try JSONDecoder().decode(Session.self, from: data).user.id == me else {
                throw SupabaseError(message: "Another account's answer", status: 403)
            }
            try self.setSession(from: data)
        }
    }

    private func answer(_ verify: () async throws -> Void) async -> CodeAnswer {
        do {
            try await verify()
            texted = [:]   // the code is spent
            return .right
        } catch {
            if (error as? SupabaseError)?.code == "otp_expired" { return .wrong }
            return .refused(Self.phoneLine(for: error))
        }
    }

    /// `line(for:)`, with the phone's own: a number that isn't one, or can't be texted, or someone else has.
    nonisolated static func phoneLine(for error: Error) -> String {
        switch (error as? SupabaseError)?.code {
        case "validation_failed": Words.badPhone
        // A number no text reaches, or texting is down: the server says the same for both.
        case "sms_send_failed": Words.notTexted
        case "phone_exists": Words.phoneTaken
        default: line(for: error)
        }
    }

    // MARK: Google (BP app onboarding 39)

    /// `open` puts Google's page up and answers where it came back to.
    func signInWithGoogle(_ ask: GoogleSignIn = GoogleSignIn(), open: (URL) async throws -> URL) async -> SignInAnswer {
        do {
            guard let code = try ask.code(in: await open(ask.url)) else { return .cancelled }
            let token = try await ask.idToken(for: code, send: send ?? .live)
            try await signIn(provider: "google", token: token, nonce: ask.nonce)
            return .signedIn(name: GoogleSignIn.name(in: token))
        } catch let error as ASWebAuthenticationSessionError where error.code == .canceledLogin {
            return .cancelled
        } catch {
            return .refused(Self.signInLine(for: error))
        }
    }

    /// The fake server a test gave, for `FacebookSignIn`'s calls.
    var facebookSend: Supabase.Send? { send }

    /// A Facebook sign-in's or link's session, and the Facebook token that rides in it (friends 09).
    func takeFacebookSession(_ data: Data) throws {
        try setSession(from: data)
        facebookToken = (try? JSONSerialization.jsonObject(with: data) as? [String: Any])?["provider_token"] as? String
        Task { await markIfMadeHere(data) }
    }

    /// Hands Apple's or Google's ID token to GoTrue, with the nonce whose hash is inside it.
    func signIn(provider: String, token: String, nonce: String) async throws {
        let data = try await gotrue("token?grant_type=id_token",
                                    body: ["provider": provider, "id_token": token, "nonce": nonce])
        try setSession(from: data)
        await markIfMadeHere(data)
    }

    /// An ID-token sign-in takes no `data`, so an account it makes on a simulator gets the test mark just after
    /// (BP app backlog 20). An account made elsewhere stays unmarked.
    private func markIfMadeHere(_ answer: Data) async {
        #if targetEnvironment(simulator)
        guard Self.isNewAccount(answer), let token = session?.accessToken else { return }
        _ = try? await gotrue("user", method: "PUT", body: ["data": Self.testMark], bearer: token)
        #endif
    }

    /// The server made this account with this sign-in: its two times, read from the answer, never this phone's clock.
    nonisolated static func isNewAccount(_ answer: Data) -> Bool {
        let user = (try? JSONSerialization.jsonObject(with: answer) as? [String: Any])?["user"] as? [String: Any]
        guard let made = DateHelpers.timestamp(user?["created_at"] as? String),
              let signedIn = DateHelpers.timestamp(user?["last_sign_in_at"] as? String) else { return false }
        return abs(signedIn.timeIntervalSince(made)) < 60
    }

    /// Deletes this account and everything tied to it on the server, then signs out: "Come back
    /// when you're 13"'s Close, so "We didn't save anything you entered" stays true (BP app onboarding
    /// 19, 27). ponytail: signs out even when the delete didn't go through (offline); the account
    /// then stays on the server with no way back in. Retry it if that ever matters.
    func deleteAccount() async {
        do { try await Supabase(auth: self, send: send ?? .live, mode: LaunchFlags.mode).rpc("delete_my_account") } catch {
            Log.network("AuthStore: account not deleted: \(error)")
        }
        await signOut()
    }

    /// What the Log in and Create account screens say when the server says no, matched on
    /// GoTrue's code or the status, never its English (BP app backlog 08, onboarding 27). Only `codeJustSent` reads
    /// its words, for want of any other sign; if they change, the line falls back to tooMany.
    nonisolated static func line(for error: Error) -> String {
        if error is URLError { return Words.offline }
        let failure = error as? SupabaseError
        switch failure?.code {
        case "invalid_credentials": return Words.wrong
        case "user_already_exists", "email_exists": return Words.taken
        case "weak_password": return Words.leaked
        case "email_address_invalid", "validation_failed": return Words.badEmail
        case "over_request_rate_limit", "over_email_send_rate_limit", "over_sms_send_rate_limit": return Words.tooMany
        case "otp_expired": return Words.badCode
        case "email_not_confirmed": return Words.noCodeYet
        case "same_password": return Words.samePassword
        default: break
        }
        switch failure?.status {
        case 429: return Words.tooMany
        case let status? where status == 0 || status >= 500: return Words.offline
        default: return Words.other
        }
    }

    nonisolated enum Words {
        static let wrong = "Wrong email or password. Try again."
        static let taken = "There's already an account with this email. Log in instead."
        /// The app asks for 8 before it sends, so the server's no is its leaked-password check (BP app data-audit 06).
        static let leaked = "This password showed up in a data leak. Pick another one."
        static let badEmail = "Check your email address."
        static let tooMany = "Too many tries. Wait a minute, then try again."
        static let offline = "Couldn't reach BlockParty. Check your connection and try again."
        static let other = "Something went wrong. Try again."
        static let badCode = "That code didn't work. Check it, or send a new one."
        /// Log in, for an account whose emailed code was never typed: the screen sends one and asks for it (onboarding 60).
        static let noCodeYet = "Enter the code we emailed you."
        static let samePassword = "That's your old password. Pick a new one."
        static let badPhone = "Check your phone number."
        static let notTexted = "We couldn't text that number. Check it and try again."
        static let phoneTaken = "That number is on another account."
        /// Connect on the Friends page, with a Facebook already linked to another account (friends 14).
        static let facebookTaken = "That Facebook is on another account."
        static let samePhone = "That's already your number."
        /// The Code step's, in the pencil line's place (BP app onboarding 45).
        static let wrongCode = "That code didn't work. Try again."
    }

    /// Disconnect Facebook (friends 14): GoTrue takes Facebook off this account, then the session is read again so it
    /// no longer lists Facebook. A session kept from before the app read GoTrue's identity ids is read first. Answers
    /// the line to show, nil when it went.
    func unlinkFacebook() async -> String? {
        do {
            if session?.user.facebook?.identityID == nil { try await refresh() }
            guard let id = session?.user.facebook?.identityID else { return Words.other }
            _ = try await gotrue("user/identities/\(id)", method: "DELETE", bearer: try await validAccessToken())
            // It went: off the list here at once, so a refresh that fails offline can't leave Facebook showing on.
            if let s = session {
                var user = s.user
                user.identities?.removeAll { $0.provider == "facebook" }
                session = Session(accessToken: s.accessToken, refreshToken: s.refreshToken, expiresAt: s.expiresAt,
                                  user: user)
            }
            try? await refresh()
            facebookToken = nil
            return nil
        } catch {
            return Self.line(for: error)
        }
    }

    func signOut() async {
        // Invalidate any in-flight refresh and clear local state *before* the network
        // round trip, so a concurrent refresh can neither outlive nor resurrect the
        // signed-out session (see sessionGeneration).
        sessionGeneration += 1
        refreshTask?.cancel()
        refreshTask = nil
        let token = session?.accessToken
        clear()
        if let token {
            _ = try? await gotrue("logout", bearer: token)
        }
    }

    /// BlockParty turned off in the phone's Settings > Sign in with Apple: signed out, back to the Welcome (BP app
    /// onboarding 59). Only `.revoked`: an email login to an account with Apple linked, on a phone signed in to another
    /// Apple ID, reads `.notFound`, and offline reads as no answer.
    func checkApple(_ state: (String) async -> ASAuthorizationAppleIDProvider.CredentialState? = { id in
        try? await ASAuthorizationAppleIDProvider().credentialState(forUserID: id)
    }) async {
        guard let id = appleID, await state(id) == .revoked, appleID == id else { return }
        Log.network("AuthStore: Apple sign-in turned off in Settings, signing out")
        await signOut()
    }

    /// A REST call came back 401 — the access token was rejected server-side even
    /// though the local clock still thinks it's valid (e.g. the session was revoked
    /// from another device, or the JWT secret rotated). Force a refresh: if the
    /// refresh token is also dead, refresh() clears the session and the auth gate
    /// routes back to Login; if the token had merely expired in a network-latency
    /// window, this silently re-arms a valid one instead of signing the user out.
    /// Called by `Supabase` on a 401 (`TokenProviding`).
    func handleUnauthorized() async {
        guard session != nil else { return }
        try? await refresh()
    }

    // MARK: - Tokens

    /// A guaranteed-fresh access token for API calls. Refreshes if needed.
    func validAccessToken() async throws -> String {
        guard let s = session else {
            throw SupabaseError.sessionEnded
        }
        if s.isExpired { try await refresh() }
        guard let token = session?.accessToken else {
            throw SupabaseError.sessionEnded
        }
        return token
    }

    /// Refresh the access token. Concurrent callers coalesce onto a single
    /// in-flight request — GoTrue rotates the refresh token on use, so firing
    /// several at once would invalidate all but the first. A hard failure clears
    /// the session (the token family is dead) and rethrows.
    private func refresh() async throws {
        if let task = refreshTask {
            try await task.value
            return
        }
        guard let refreshToken = session?.refreshToken else {
            throw SupabaseError.sessionEnded
        }
        let generation = sessionGeneration
        let task = Task { () throws -> Void in
            do {
                let data = try await gotrue("token?grant_type=refresh_token",
                                                       body: ["refresh_token": refreshToken])
                // A sign-out during the round trip bumps the generation — don't write
                // a session the user has already ended.
                guard generation == sessionGeneration else { return }
                try setSession(from: data)
            } catch {
                // Only a definitive token rejection (GoTrue 4xx) means the token family
                // is dead; a transient/offline error must NOT destroy a still-valid
                // session. Skip the clear if we've since signed out, too.
                if generation == sessionGeneration, Self.isTokenRejected(error) {
                    // An anonymous account can't be signed back into: its Going goes
                    // with it. Logged so losses can be counted.
                    if isAnonymous { Log.network("AuthStore: anonymous session rejected and cleared: \(error)") }
                    clear()
                }
                throw error
            }
        }
        refreshTask = task
        defer { refreshTask = nil }
        try await task.value
    }

    /// True only for a definitive token rejection: GoTrue's own 400/401/403 with its `error_code`
    /// (`refresh_token_not_found`, `refresh_token_already_used`), not a transient transport error
    /// (offline, timeout, 5xx, rate-limit). The gateway refusing the app's key answers 401 with no
    /// `error_code` and says nothing about the login, so a key retired or mistyped can't log
    /// everyone out (BP app backlog 11). Only a definitive failure clears the session.
    static func isTokenRejected(_ error: Error) -> Bool {
        guard let failure = error as? SupabaseError, failure.code != nil else { return false }
        switch failure.status {
        case 400, 401, 403: return true
        default: return false
        }
    }

    /// The account is gone from this phone, by sign-out or a token the server turned down: the next
    /// account inherits none of its name, interests, onboarded stamp or kept Town feed (its Going).
    /// Onboarding starts over on the Welcome (`RootView`).
    private func clear() {
        session = nil
        facebookToken = nil
        // A test's fake server kept nothing on the phone.
        guard send == nil else { return }
        Keychain.clear()
        ProfileModel.forget()
        TownFeedCache.clear()
    }

    private func setSession(from data: Data) throws {
        let s = try JSONDecoder().decode(Session.self, from: data)
        session = s
        if send == nil { Keychain.save(s) }
    }
}
