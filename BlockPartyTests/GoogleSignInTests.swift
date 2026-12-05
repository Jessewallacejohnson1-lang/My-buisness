//
//  GoogleSignInTests.swift
//  BlockPartyTests — Continue with Google (BP app onboarding 39): what Google's page is asked, what counts as its
//  answer, the code swapped for an ID token and the token handed to GoTrue, and what the screens do with each end.
//  No test here opens a page, talks to Google or the live server, or keeps a session.
//

import AuthenticationServices
import CryptoKit
import XCTest
@testable import BlockParty

@MainActor
final class GoogleSignInTests: XCTestCase {
    private let ask = GoogleSignIn(verifier: "a-verifier", state: "a-state", nonce: "a-nonce")

    private func query(_ url: URL) -> [String: String] {
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        return Dictionary(uniqueKeysWithValues: items.map { ($0.name, $0.value ?? "") })
    }

    private func back(_ query: String) -> URL { URL(string: "\(GoogleSignIn.redirect)?\(query)")! }

    /// An ID token as Google writes one, signed by nobody: only its middle part is read.
    private func token(_ claims: String) -> String {
        "header.\(GoogleSignIn.base64url(Data(claims.utf8))).signature"
    }

    // MARK: What Google's page is asked

    func testThePageIsAskedForAnAccountWithPKCEStateAndAHashedNonce() {
        let asked = query(ask.url)
        XCTAssertEqual(ask.url.host, "accounts.google.com")
        XCTAssertEqual(asked["client_id"], GoogleSignIn.client)
        XCTAssertEqual(asked["redirect_uri"], "com.googleusercontent.apps.139911797433-0cfe5rpqgbholt344hn5gegccs6tr198:/oauth2redirect")
        XCTAssertEqual(asked["response_type"], "code")
        XCTAssertEqual(asked["scope"], "openid email profile", "a name and an email, nothing Google reviews")
        XCTAssertEqual(asked["prompt"], "select_account", "always asks which account")
        XCTAssertEqual(asked["state"], "a-state")
        XCTAssertEqual(asked["code_challenge_method"], "S256")
        XCTAssertEqual(asked["code_challenge"], GoogleSignIn.base64url(Data(SHA256.hash(data: Data("a-verifier".utf8)))))
        XCTAssertEqual(asked["nonce"], SHA256.hash(data: Data("a-nonce".utf8)).map { String(format: "%02x", $0) }.joined(),
                       "the hash goes to Google, the nonce itself to the server")
        XCTAssertNil(asked["client_secret"])
    }

    func testEveryAskIsItsOwn() {
        let one = GoogleSignIn(), other = GoogleSignIn()
        XCTAssertEqual(Set([one.verifier, one.state, one.nonce, other.verifier, other.state, other.nonce]).count, 6)
        XCTAssertTrue((43...128).contains(one.verifier.count), "PKCE's length")
    }

    // MARK: What came back

    func testACodeCountsOnlyWithTheStateThatWasSent() throws {
        XCTAssertEqual(try ask.code(in: back("state=a-state&code=4%2F0Abc")), "4/0Abc")
        XCTAssertThrowsError(try ask.code(in: back("state=someone-else&code=4")))
        XCTAssertThrowsError(try ask.code(in: back("code=4")))
        XCTAssertThrowsError(try ask.code(in: back("state=a-state")), "no code")
    }

    func testGooglesOwnCancelIsACancelAndItsOtherErrorsAreNot() throws {
        XCTAssertNil(try ask.code(in: back("state=a-state&error=access_denied")))
        XCTAssertThrowsError(try ask.code(in: back("state=a-state&error=server_error")))
        XCTAssertThrowsError(try ask.code(in: back("error=access_denied")), "not this ask's answer")
    }

    // MARK: The name

    func testTheNameIsReadFromTheTokenAndTrimmed() {
        XCTAssertEqual(GoogleSignIn.name(in: token(#"{"name":" Åsa Öberg "}"#)), "Åsa Öberg")
        XCTAssertNil(GoogleSignIn.name(in: token(#"{"name":"  "}"#)))
        XCTAssertNil(GoogleSignIn.name(in: token(#"{"email":"avery@example.com"}"#)))
        XCTAssertNil(GoogleSignIn.name(in: "not a token"))
    }

    // MARK: Google, then GoTrue

    private let session = #"{"access_token":"a","refresh_token":"r","expires_at":2000000000,"user":{"id":"u1","email":"avery@example.com","app_metadata":{}}}"#

    private func server() -> FakeServer {
        let server = FakeServer()
        server.answers["/token"] = .init(body: #"{"access_token":"x","id_token":"\#(token(#"{"name":"Avery Lind"}"#))"}"#)
        server.answers["token"] = .init(body: session)
        return server
    }

    private func signIn(_ server: FakeServer, _ auth: AuthStore? = nil, back answer: String = "state=a-state&code=4%2F0Abc%2B") async -> AuthStore.SignInAnswer {
        let auth = auth ?? AuthStore(send: server.send)
        return await auth.signInWithGoogle(ask) { _ in self.back(answer) }
    }

    func testTheCodeIsSwappedAndTheTokenHandedToTheServerWithTheRawNonce() async throws {
        let server = server(), auth = AuthStore(send: server.send)
        let answer = await signIn(server, auth)
        XCTAssertEqual(answer, .signedIn(name: "Avery Lind"))
        XCTAssertEqual(auth.userId, "u1")
        XCTAssertEqual(server.requests.count, 2)

        let swap = server.requests[0]
        XCTAssertEqual(swap.url?.absoluteString, "https://oauth2.googleapis.com/token")
        XCTAssertNil(swap.value(forHTTPHeaderField: "apikey"), "our key isn't Google's to see")
        XCTAssertEqual(swap.value(forHTTPHeaderField: "Content-Type"), "application/x-www-form-urlencoded")
        let form = query(URL(string: "x:?" + String(decoding: try XCTUnwrap(swap.httpBody), as: UTF8.self))!)
        XCTAssertEqual(form, ["client_id": GoogleSignIn.client, "code": "4/0Abc+", "code_verifier": "a-verifier",
                              "grant_type": "authorization_code", "redirect_uri": GoogleSignIn.redirect])
        XCTAssertTrue(String(decoding: swap.httpBody!, as: UTF8.self).contains("%2B"), "a + left bare is a space")

        XCTAssertEqual(server.requests[1].url?.query, "grant_type=id_token")
        let sent = try XCTUnwrap(server.lastBody as? [String: String])
        XCTAssertEqual(sent["provider"], "google")
        XCTAssertEqual(sent["nonce"], "a-nonce")
        XCTAssertEqual(sent["id_token"], token(#"{"name":"Avery Lind"}"#))
        XCTAssertEqual(sent.count, 3)
    }

    /// A Google sign-up on a simulator gets the test mark after the swap; signing in to an older account never does
    /// (BP app backlog 20). Tests run on a simulator.
    func testAGoogleAccountMadeOnASimulatorIsMarkedTest() async throws {
        func user(made: String, signedIn: String) -> String {
            #"{"access_token":"a","refresh_token":"r","expires_at":2000000000,"user":{"id":"u1","app_metadata":{},"created_at":"\#(made)","last_sign_in_at":"\#(signedIn)"}}"#
        }
        let new = server()
        new.answers["token"] = .init(body: user(made: "2026-12-02T13:30:00.123456Z", signedIn: "2026-12-02T13:30:00.130912Z"))
        _ = await signIn(new)
        XCTAssertEqual(new.requests.count, 3)
        XCTAssertEqual(new.requests.last?.httpMethod, "PUT")
        XCTAssertEqual(new.requests.last?.url?.lastPathComponent, "user")
        XCTAssertEqual((new.lastBody as? [String: [String: Bool]])?["data"], ["test": true])

        let old = server()
        old.answers["token"] = .init(body: user(made: "2026-11-20T09:00:00Z", signedIn: "2026-12-02T13:30:00.130912Z"))
        _ = await signIn(old)
        XCTAssertEqual(old.requests.count, 2, "an account made before stays as it is")
    }

    func testCancelOnApplesQuestionOrInGooglesPageSendsNothing() async {
        let server = server(), auth = AuthStore(send: server.send)
        let apple = await auth.signInWithGoogle(ask) { _ in throw ASWebAuthenticationSessionError(.canceledLogin) }
        XCTAssertEqual(apple, .cancelled)
        let google = await signIn(server, auth, back: "state=a-state&error=access_denied")
        XCTAssertEqual(google, .cancelled)
        XCTAssertEqual(server.requests.count, 0)
        XCTAssertNil(auth.userId)
    }

    func testAnAnswerToAnotherAskSignsNobodyIn() async {
        let server = server(), auth = AuthStore(send: server.send)
        let answer = await signIn(server, auth, back: "state=someone-else&code=4")
        XCTAssertEqual(answer, .refused(AuthStore.Words.other))
        XCTAssertEqual(server.requests.count, 0)
        XCTAssertNil(auth.userId)
    }

    /// What `OnboardingFlow` throws in the page's place with no connection.
    func testNoSignalBeforeThePageSaysSo() async {
        let server = server()
        let answer = await AuthStore(send: server.send).signInWithGoogle(ask) { _ in throw URLError(.notConnectedToInternet) }
        XCTAssertEqual(answer, .refused(AuthStore.Words.offline))
        XCTAssertEqual(server.requests.count, 0)
    }

    func testNoSignalAndARefusedSwapSayTheLinesTheAppHas() async {
        let offline = server()
        offline.failure = URLError(.notConnectedToInternet)
        let none = await signIn(offline)
        XCTAssertEqual(none, .refused(AuthStore.Words.offline))

        let refused = server()
        refused.answers["/token"] = .init(status: 400, body: #"{"error":"invalid_grant"}"#)
        let no = await signIn(refused)
        XCTAssertEqual(no, .refused(AuthStore.Words.other))
        XCTAssertEqual(refused.requests.count, 1, "nothing goes to our server")

        let down = server()
        down.answers["/token"] = .init(status: 503)
        let busy = await signIn(down)
        XCTAssertEqual(busy, .refused(AuthStore.Words.offline))
    }

    /// The live trigger's refusal (`google_never_joins`), as GoTrue answers it to an app with no API version.
    func testAnEmailThatHasAnAccountIsRefusedWithTheLineThatSaysLogIn() async {
        let server = server(), auth = AuthStore(send: server.send)
        server.answers["token"] = .init(status: 409, body: #"{"code":409,"error_code":"PT409","msg":"other account"}"#)
        let answer = await signIn(server, auth)
        XCTAssertEqual(answer, .refused("There's already an account with this email. Log in instead."))
        XCTAssertNil(auth.userId)
    }

    func testABadTokenNeverBlamesTheEmailAddress() async {
        for code in ["validation_failed", "email_address_invalid", "invalid_credentials"] {
            let server = server()
            server.answers["token"] = .init(status: 400, body: #"{"code":400,"error_code":"\#(code)"}"#)
            let answer = await signIn(server)
            XCTAssertEqual(answer, .refused(AuthStore.Words.other), code)
        }
    }

    // MARK: The screens

    func testItsLineIsItsOwnAndTypingOrAnotherTryClearsIt() async {
        let form = AccountForm()
        await form.signIn(.google, { .refused("No.") }) { _ in XCTFail("nothing comes after a no"); return nil }
        XCTAssertEqual(form.signInLine, "No.")
        XCTAssertEqual(form.googleRefusals, 1)
        XCTAssertEqual(form.refusals, 0, "the black pill holds still")
        XCTAssertFalse(form.signingIn)
        form.email = "a"
        XCTAssertNil(form.signInLine)

        await form.signIn(.google, { .refused("No.") }) { _ in nil }
        await form.signIn(.google, { .cancelled }) { _ in XCTFail("nor after a cancel"); return nil }
        XCTAssertNil(form.signInLine)
        XCTAssertEqual(form.googleRefusals, 2, "a cancel shakes nothing")
    }

    func testWhatComesNextGetsTheNameAndItsLineShakesToo() async {
        let form = AccountForm()
        var named: String?
        await form.signIn(.google, { .signedIn(name: "Avery Lind") }) { named = $0; return AuthStore.Words.offline }
        XCTAssertEqual(named, "Avery Lind")
        XCTAssertEqual(form.signInLine, AuthStore.Words.offline)
        XCTAssertEqual(form.googleRefusals, 1)
    }

    func testWhileGoogleIsOutNothingElseIsSent() async {
        let form = AccountForm(), server = FakeServer(), auth = AuthStore(send: server.send)
        form.email = "avery@example.com"
        form.password = "joetown"
        await form.signIn(.google, {
            XCTAssertTrue(form.signingIn)
            await form.submit(.logIn, auth: auth) { nil }
            await form.signIn(.google, { XCTFail("a second ask"); return .cancelled }) { _ in nil }
            return .cancelled
        }) { _ in nil }
        XCTAssertEqual(server.requests.count, 0)
    }

    private func store() -> OnboardingStore {
        let defaults = UserDefaults(suiteName: "GoogleSignInTests")!
        defaults.removePersistentDomain(forName: "GoogleSignInTests")
        return OnboardingStore(defaults: defaults)
    }

    func testANewAccountsNameBoxIsFilledAndItLandsOnTheNameStep() {
        let store = store()
        store.loggedIn(onboarded: false, name: "Avery Lind")
        XCTAssertEqual(store.name, "Avery Lind")
        XCTAssertEqual(store.step, .profile)
    }

    func testATypedNameAndAFinishedAccountsNameAreLeftAlone() {
        let typed = store()
        typed.name = "Ave"
        typed.loggedIn(onboarded: false, name: "Avery Lind")
        XCTAssertEqual(typed.name, "Ave")

        let finished = store()
        finished.loggedIn(onboarded: true, name: "Avery Lind")
        XCTAssertEqual(finished.name, "", "a filled box would be saved over the account's own name")
        XCTAssertTrue(finished.finished)
    }

    func testLogInHasNoIconCircle() {
        XCTAssertNil(OnboardingAccount.logIn.symbol)
        XCTAssertNotNil(UIImage(named: "GoogleG"))
    }
}
