//
//  AppleSignInTests.swift
//  BlockPartyTests — Continue with Apple (BP app onboarding 25): what Apple's sheet is asked, Apple's token handed to
//  GoTrue, and what the screens do with each end. No test here opens Apple's sheet or talks to the live server.
//

import AuthenticationServices
import XCTest
@testable import BlockParty

@MainActor
final class AppleSignInTests: XCTestCase {
    private let ask = AppleSignIn(nonce: "a-nonce")
    private let session = #"{"access_token":"a","refresh_token":"r","expires_at":2000000000,"user":{"id":"u1","app_metadata":{}}}"#

    private func server() -> FakeServer {
        let server = FakeServer()
        server.answers["token"] = .init(body: session)
        return server
    }

    private func name(_ given: String?, _ family: String?) -> PersonNameComponents {
        var parts = PersonNameComponents()
        parts.givenName = given
        parts.familyName = family
        return parts
    }

    func testTheSheetIsAskedForANameAndEmailWithTheNoncesHash() {
        let request = ask.request
        XCTAssertEqual(Set(request.requestedScopes ?? []), [.fullName, .email])
        XCTAssertEqual(request.nonce, GoogleSignIn.hashed("a-nonce"), "the hash goes to Apple, the nonce itself to the server")
        XCTAssertNotEqual(AppleSignIn().nonce, AppleSignIn().nonce)
    }

    func testApplesTokenGoesToTheServerWithTheRawNonce() async throws {
        let server = server(), auth = AuthStore(send: server.send)
        let answer = await auth.signInWithApple(ask) { _ in (Data("apple.token.here".utf8), self.name("Avery", "Lind")) }
        XCTAssertEqual(answer, .signedIn(name: "Avery Lind"))
        XCTAssertEqual(auth.userId, "u1")
        XCTAssertEqual(server.requests.first?.url?.query, "grant_type=id_token")
        let sent = try XCTUnwrap(server.requests.first?.httpBody.flatMap { try? JSONSerialization.jsonObject(with: $0) } as? [String: String])
        XCTAssertEqual(sent, ["provider": "apple", "id_token": "apple.token.here", "nonce": "a-nonce"])
    }

    func testApplesNameOnlyCountsWhenThereIsOne() {
        XCTAssertEqual(AppleSignIn.name(name(" Åsa", "Öberg ")), "Åsa Öberg")
        XCTAssertEqual(AppleSignIn.name(name("Avery", nil)), "Avery")
        XCTAssertNil(AppleSignIn.name(name(nil, nil)))
        XCTAssertNil(AppleSignIn.name(nil), "a returning Apple ID sends no name")
    }

    func testCancelSendsNothingAndNoTokenIsANo() async {
        let server = server(), auth = AuthStore(send: server.send)
        let cancelled = await auth.signInWithApple(ask) { _ in throw ASAuthorizationError(.canceled) }
        XCTAssertEqual(cancelled, .cancelled)
        let empty = await auth.signInWithApple(ask) { _ in (nil, nil) }
        XCTAssertEqual(empty, .refused(AuthStore.Words.other))
        let failed = await auth.signInWithApple(ask) { _ in throw ASAuthorizationError(.failed) }
        XCTAssertEqual(failed, .refused(AuthStore.Words.other))
        XCTAssertEqual(server.requests.count, 0)
        XCTAssertNil(auth.userId)
    }

    /// A dropped connection, from the sheet's side or the server's, says so.
    func testNoSignalBeforeTheSheetSaysSo() async {
        let server = server()
        let answer = await AuthStore(send: server.send).signInWithApple(ask) { _ in throw URLError(.notConnectedToInternet) }
        XCTAssertEqual(answer, .refused(AuthStore.Words.offline))
        XCTAssertEqual(server.requests.count, 0)
    }

    /// The live trigger's refusal (`google_never_joins` covers every provider but email and phone).
    func testAnEmailThatHasAnAccountIsRefusedWithTheLineThatSaysLogIn() async {
        let server = server(), auth = AuthStore(send: server.send)
        server.answers["token"] = .init(status: 409, body: #"{"code":409,"error_code":"PT409","msg":"other account"}"#)
        let answer = await auth.signInWithApple(ask) { _ in (Data("t".utf8), nil) }
        XCTAssertEqual(answer, .refused(AuthStore.Words.taken))
        XCTAssertNil(auth.userId)
    }

    // MARK: Turned off in Settings, and the Apple id (onboarding 59)

    private func appleSession(_ identities: String) -> String {
        #"{"access_token":"a","refresh_token":"r","expires_at":2000000000,"user":{"id":"u1","app_metadata":{},"identities":\#(identities)}}"#
    }

    private func signedIn(_ identities: String) async throws -> (AuthStore, FakeServer) {
        let server = FakeServer()
        server.answers["token"] = .init(body: appleSession(identities))
        let auth = AuthStore(send: server.send)
        _ = await auth.signInWithApple(ask) { _ in (Data("t".utf8), nil) }
        XCTAssertEqual(auth.userId, "u1")
        return (auth, server)
    }

    func testTheSessionKnowsItsAppleIdAndAnOddIdentityCantSignAnyoneOut() throws {
        let decode = { (identities: String) in
            try JSONDecoder().decode(Session.self, from: Data(self.appleSession(identities).utf8))
        }
        XCTAssertEqual(try decode(#"[{"provider":"email","id":"u1"},{"provider":"apple","id":"001234.abc"}]"#).user.appleID, "001234.abc")
        XCTAssertNil(try decode(#"[{"provider":"email","id":"u1"}]"#).user.appleID)
        XCTAssertNil(try decode(#"[{"provider":7,"id":null},"odd"]"#).user.appleID, "an odd identity reads as none")
        let kept = try decode(#"[{"provider":"apple","id":"001234.abc"}]"#)
        XCTAssertEqual(try JSONDecoder().decode(Session.self, from: JSONEncoder().encode(kept)), kept, "the Keychain copy keeps it")
    }

    func testTurnedOffInSettingsSignsOutAndNothingElseDoes() async throws {
        let (auth, _) = try await signedIn(#"[{"provider":"apple","id":"001234.abc"}]"#)
        var asked: [String] = []
        for state: ASAuthorizationAppleIDProvider.CredentialState? in [.authorized, .notFound, .transferred, nil] {
            await auth.checkApple { asked.append($0); return state }
            XCTAssertEqual(auth.userId, "u1", "\(String(describing: state)) keeps the account")
        }
        XCTAssertEqual(asked, Array(repeating: "001234.abc", count: 4))
        await auth.checkApple { _ in .revoked }
        XCTAssertNil(auth.userId)
    }

    func testAnAccountWithoutAppleNeverAsksApple() async throws {
        let (auth, _) = try await signedIn(#"[{"provider":"email","id":"u1"}]"#)
        await auth.checkApple { _ in XCTFail("asked Apple"); return .revoked }
        XCTAssertEqual(auth.userId, "u1")
    }

    // MARK: The screens

    func testApplesNameIsKeptForATryAfterAFailedOne() async {
        let form = AccountForm()
        var named: [String?] = []
        await form.signIn(.apple, { .signedIn(name: "Avery Lind") }) { named.append($0); return AuthStore.Words.offline }
        await form.signIn(.apple, { .signedIn(name: nil) }) { named.append($0); return nil }
        XCTAssertEqual(named, ["Avery Lind", "Avery Lind"], "Apple sends it once")
        XCTAssertEqual(form.appleRefusals, 1)
        XCTAssertEqual(form.googleRefusals, 0, "only the pressed pill shakes")

        var googled: String??
        await form.signIn(.google, { .signedIn(name: nil) }) { googled = $0; return nil }
        XCTAssertEqual(googled, .some(nil), "Apple's name is Apple's alone")
    }

    func testLogInPointsATakenEmailAtItsOwnBoxes() async {
        let form = AccountForm()
        await form.signIn(.apple, logIn: true, { .refused(AuthStore.Words.taken) }) { _ in nil }
        XCTAssertEqual(form.signInLine, AuthStore.Words.takenHere)
        await form.signIn(.google, logIn: true, { .refused(AuthStore.Words.offline) }) { _ in nil }
        XCTAssertEqual(form.signInLine, AuthStore.Words.offline, "only the taken line changes")
        await form.signIn(.apple, { .refused(AuthStore.Words.taken) }) { _ in nil }
        XCTAssertEqual(form.signInLine, AuthStore.Words.taken, "the Welcome keeps Log in instead")
    }

    func testOnlyThePressedPillSpinsAndNothingElseIsSent() async {
        let form = AccountForm()
        await form.signIn(.apple, {
            XCTAssertEqual(form.asking, .apple)
            XCTAssertTrue(form.signingIn)
            await form.signIn(.google, { XCTFail("a second ask"); return .cancelled }) { _ in nil }
            return .cancelled
        }) { _ in nil }
        XCTAssertNil(form.asking)
    }
}
