//
//  EmailCodeTests.swift
//  BlockPartyTests — a new account's emailed code (BP app onboarding 60): Create account and Log in ask for it before
//  going on, the code takes the password just typed, and an email that already has an account says so. Fake server only.
//

import XCTest
@testable import BlockParty

@MainActor
final class EmailCodeTests: XCTestCase {
    private let session = #"{"access_token":"a","refresh_token":"r","expires_at":2000000000,"user":{"id":"u1","app_metadata":{}}}"#
    /// GoTrue's answer to a sign-up while the email check is on: the new user, no session.
    private let newUser = #"{"id":"u1","email":"avery@example.com","identities":[{"id":"i1","provider":"email"}]}"#

    private func form() -> AccountForm {
        let form = AccountForm()
        form.email = "avery@example.com"
        form.password = "joetown!"
        return form
    }

    private func body(_ request: URLRequest?) -> [String: String]? {
        request?.httpBody.flatMap { try? JSONSerialization.jsonObject(with: $0) } as? [String: String]
    }

    private func paths(_ server: FakeServer) -> [String] {
        server.requests.map { "\($0.httpMethod ?? "") \($0.url!.lastPathComponent)" }
    }

    func testCreateAccountAsksForTheCodeThenTheCodeSavesThePasswordAndGoesOn() async {
        let server = FakeServer(), auth = AuthStore(send: server.send), form = form()
        server.answers["signup"] = .init(body: newUser)
        var wentOn = 0
        await form.submit(.create, auth: auth) { wentOn += 1; return nil }
        XCTAssertEqual(form.codeFor, .create)
        XCTAssertNil(form.message)
        XCTAssertNil(auth.userId, "no session before the code")
        XCTAssertFalse(form.canSubmit(.confirm))

        server.answers["verify"] = .init(body: session)
        server.answers["user"] = .init(body: "{}")
        form.code = "482916"
        await form.submit(.confirm, auth: auth) { wentOn += 1; return nil }
        XCTAssertEqual(auth.userId, "u1")
        XCTAssertEqual(body(server.requests.first { $0.url!.lastPathComponent == "verify" }),
                       ["type": "email", "email": "avery@example.com", "token": "482916"])
        XCTAssertEqual(paths(server), ["POST signup", "POST verify", "PUT user"])
        XCTAssertEqual(body(server.requests.last), ["password": "joetown!"], "a first, unproved sign-up's password goes")
        XCTAssertEqual(wentOn, 2)
    }

    func testTheirOwnPasswordAlreadyOnTheAccountIsFine() async {
        let server = FakeServer(), auth = AuthStore(send: server.send), form = form()
        server.answers["signup"] = .init(body: newUser)
        await form.submit(.create, auth: auth) { nil }
        server.answers["verify"] = .init(body: session)
        server.answers["user"] = .init(status: 422, body: #"{"code":422,"error_code":"same_password"}"#)
        form.code = "482916"
        var wentOn = false
        await form.submit(.confirm, auth: auth) { wentOn = true; return nil }
        XCTAssertNil(form.message)
        XCTAssertTrue(wentOn)
    }

    func testANoWhileSavingThePasswordTriesOnlyThatAgain() async {
        let server = FakeServer(), auth = AuthStore(send: server.send), form = form()
        server.answers["signup"] = .init(body: newUser)
        await form.submit(.create, auth: auth) { nil }
        server.answers["verify"] = .init(body: session)
        server.answers["user"] = .init(status: 503)
        form.code = "482916"
        await form.submit(.confirm, auth: auth) { XCTFail("went on"); return nil }
        XCTAssertEqual(form.message, AuthStore.Words.offline)
        server.answers["user"] = .init(body: "{}")
        await form.submit(.confirm, auth: auth) { nil }
        XCTAssertEqual(paths(server), ["POST signup", "POST verify", "PUT user", "PUT user"], "the code isn't sent twice")
    }

    /// GoTrue's stand-in user and its email_exists no both open "You already have an account" (onboarding 69), with no
    /// line under the boxes and no shake.
    func testAnEmailThatAlreadyHasAnAccountAsksForTheSheet() async {
        for answer in [FakeServer.Answer(body: #"{"id":"made-up","email":"avery@example.com","identities":[]}"#),
                       FakeServer.Answer(status: 422, body: #"{"code":422,"error_code":"email_exists"}"#)] {
            let server = FakeServer(), auth = AuthStore(send: server.send), form = form()
            server.answers["signup"] = .init(status: 503)
            await form.submit(.create, auth: auth) { XCTFail("went on"); return nil }
            XCTAssertEqual(form.message, AuthStore.Words.offline)
            server.answers["signup"] = answer
            await form.submit(.create, auth: auth) { XCTFail("went on"); return nil }
            XCTAssertTrue(form.taken)
            XCTAssertNil(form.message, "an earlier line doesn't stay behind the sheet")
            XCTAssertEqual(form.refusals, 1, "no shake for taken")
            XCTAssertNil(form.codeFor)
        }
    }

    /// The sheet never tells a stranger which way this account was made.
    func testTheTakenSheetNamesNoWay() {
        for words in [TakenEmailSheet.title, TakenEmailSheet.words] {
            for way in ["Apple", "Google", "Facebook", "password", "email"] {
                XCTAssertFalse(words.localizedCaseInsensitiveContains(way), "\(words) names \(way)")
            }
        }
    }

    func testLogInWithACodeNeverTypedSendsOneAndAsksForIt() async {
        let server = FakeServer(), auth = AuthStore(send: server.send), form = form()
        server.answers["token"] = .init(status: 400, body: #"{"code":400,"error_code":"email_not_confirmed"}"#)
        server.answers["resend"] = .init(body: "{}")
        await form.submit(.logIn, auth: auth) { nil }
        XCTAssertEqual(form.codeFor, .logIn)
        XCTAssertNil(form.message)
        XCTAssertEqual(body(server.requests.last), ["type": "signup", "email": "avery@example.com"])

        server.answers["verify"] = .init(body: session)
        form.code = "482916"
        await form.submit(.confirm, auth: auth) { nil }
        XCTAssertEqual(auth.userId, "u1")
        XCTAssertFalse(paths(server).contains("PUT user"), "Log in's password is already the account's")
    }

    func testACodeSentInTheLastMinuteStillGetsTheBox() async {
        let server = FakeServer(), auth = AuthStore(send: server.send), form = form()
        server.answers["token"] = .init(status: 400, body: #"{"code":400,"error_code":"email_not_confirmed"}"#)
        server.answers["resend"] = .init(status: 429, body: Self.minuteWait)
        await form.submit(.logIn, auth: auth) { nil }
        XCTAssertEqual(form.codeFor, .logIn)
        XCTAssertNil(form.message)

        // The project's hourly cap sent nothing: no empty box, the wait line.
        server.answers["resend"] = .init(status: 429, body: Self.hourCap)
        await form.submit(.logIn, auth: auth) { nil }
        XCTAssertNil(form.codeFor)
        XCTAssertEqual(form.message, AuthStore.Words.tooMany)

        server.answers["resend"] = .init(status: 503)
        await form.submit(.logIn, auth: auth) { nil }
        XCTAssertNil(form.codeFor)
        XCTAssertEqual(form.message, AuthStore.Words.offline)
    }

    static let minuteWait = #"{"code":429,"error_code":"over_email_send_rate_limit","msg":"For security purposes, you can only request this after 41 seconds."}"#
    static let hourCap = #"{"code":429,"error_code":"over_email_send_rate_limit","msg":"Email rate limit exceeded"}"#

    func testCreateAccountAgainInsideTheMinuteGetsTheBoxNotTheWaitLine() async {
        let server = FakeServer(), auth = AuthStore(send: server.send), form = form()
        server.answers["signup"] = .init(status: 429, body: Self.minuteWait)
        await form.submit(.create, auth: auth) { nil }
        XCTAssertEqual(form.codeFor, .create)
        XCTAssertNil(form.message)

        server.answers["signup"] = .init(status: 429, body: Self.hourCap)
        await form.submit(.create, auth: auth) { nil }
        XCTAssertNil(form.codeFor)
        XCTAssertEqual(form.message, AuthStore.Words.tooMany)
    }

    func testSendCodeAgainInsideTheMinuteSaysWaitNotSent() async {
        let server = FakeServer(), auth = AuthStore(send: server.send), form = form()
        server.answers["resend"] = .init(status: 429, body: Self.minuteWait)
        await form.resend(.confirm, auth: auth)
        XCTAssertFalse(form.resent)
        XCTAssertEqual(form.message, AuthStore.Words.tooMany)
    }

    func testSendCodeAgainSendsTheNewAccountsCode() async {
        let server = FakeServer(), auth = AuthStore(send: server.send), form = form()
        server.answers["resend"] = .init(body: "{}")
        await form.resend(.confirm, auth: auth)
        XCTAssertEqual(server.requests.last?.url?.lastPathComponent, "resend")
        XCTAssertTrue(form.resent)
        let reset = AccountForm()
        reset.email = "avery@example.com"
        await reset.resend(.code, auth: auth)
        XCTAssertEqual(server.requests.last?.url?.lastPathComponent, "recover", "Forgot password's own")
    }

    // A minute between codes (BP app onboarding-fixes 07): Send code again waits it out, so ten taps send one email.

    private func resends(_ server: FakeServer) -> Int {
        server.requests.filter { ["resend", "recover"].contains($0.url!.lastPathComponent) }.count
    }

    func testTenTapsOfSendCodeAgainInAMinuteSendOneEmail() async {
        let server = FakeServer(), auth = AuthStore(send: server.send), form = form()
        server.answers["resend"] = .init(body: "{}")
        for _ in 0..<10 { await form.resend(.confirm, auth: auth) }
        XCTAssertEqual(resends(server), 1)
        XCTAssertTrue(form.resent)
        XCTAssertTrue(form.resendWait.waiting, "greyed out for the minute")
    }

    func testSendCodeAgainWaitsOutTheMinuteOfTheCodeCreateAccountSent() async {
        let server = FakeServer(), auth = AuthStore(send: server.send), form = form()
        server.answers["signup"] = .init(body: newUser)
        server.answers["resend"] = .init(body: "{}")
        await form.submit(.create, auth: auth) { nil }
        XCTAssertTrue(form.resendWait.waiting)
        XCTAssertFalse(form.resent, "it says Send code again, greyed, until a tap")
        for _ in 0..<10 { await form.resend(.confirm, auth: auth) }
        XCTAssertEqual(resends(server), 0, "the server would refuse each: none goes")
    }

    func testSendCodeAgainComesBackAfterTheMinute() async {
        let server = FakeServer(), auth = AuthStore(send: server.send), form = form()
        server.answers["resend"] = .init(body: "{}")
        await form.resend(.confirm, auth: auth)
        form.resendWait.start(from: Date().addingTimeInterval(-ResendWait.wait))
        XCTAssertFalse(form.resendWait.waiting)
        await form.resend(.confirm, auth: auth)
        XCTAssertEqual(resends(server), 2)
    }

    func testForgotPasswordsCodeStartsTheMinute() async {
        let server = FakeServer(), auth = AuthStore(send: server.send), form = form()
        server.answers["recover"] = .init(body: "{}")
        await form.submit(.forgot, auth: auth) { nil }
        for _ in 0..<10 { await form.resend(.code, auth: auth) }
        XCTAssertEqual(resends(server), 1, "Forgot password's own send, then nothing for the minute")
    }

    func testARefusedSendLeavesTheLinkOn() async {
        let server = FakeServer(), auth = AuthStore(send: server.send), form = form()
        server.answers["resend"] = .init(status: 500, body: "{}")
        await form.resend(.confirm, auth: auth)
        XCTAssertFalse(form.resendWait.waiting)
    }

    func testBackAfterARelaunchWaitsOnlyWhatIsLeftOfTheMinute() {
        let form = AccountForm()
        form.resume(PendingCode(way: .confirm, codeFor: .create, email: "avery@example.com",
                                sentAt: Date().addingTimeInterval(-20)), password: nil)
        XCTAssertTrue(form.resendWait.waiting)
        XCTAssertEqual(form.resendWait.sentAt?.timeIntervalSinceNow ?? 0, -20, accuracy: 1, "kept as it went, not moved")
        form.resume(PendingCode(way: .confirm, codeFor: .create, email: "avery@example.com",
                                sentAt: Date().addingTimeInterval(-300)), password: nil)
        XCTAssertFalse(form.resendWait.waiting)
    }

    func testTheWaitEndsByItself() async throws {
        let wait = ResendWait()
        wait.start(from: Date().addingTimeInterval(0.2 - ResendWait.wait))
        XCTAssertTrue(wait.waiting)
        try await Task.sleep(for: .seconds(1))
        XCTAssertFalse(wait.waiting)
    }

    func testTheResendCarriesTheRobotCheck() {
        XCTAssertTrue(Captcha.guards("resend"))
    }

    // Paste into the code box (BP app onboarding-fixes 02): whatever is pasted, the six digits land.

    func testPastedCodeFillsTheSixDigits() {
        XCTAssertEqual(AccountForm.codeDigits("123456"), "123456")
    }

    func testPastedCodeWithASpaceFillsTheSixDigits() {
        XCTAssertEqual(AccountForm.codeDigits("123 456"), "123456")
    }

    func testPastedLineFromTheEmailFillsTheSixDigits() {
        XCTAssertEqual(AccountForm.codeDigits("Your code is 123456"), "123456")
    }

    func testPastedCodeBesideOtherNumbersTakesTheCode() {
        XCTAssertEqual(AccountForm.codeDigits("Sent 12/15: your code is 123456"), "123456")
    }

    func testPasteAfterTypedDigitsTakesThePastedCode() {
        XCTAssertEqual(AccountForm.code(after: "12", typed: "12123456"), "123456")
        XCTAssertEqual(AccountForm.code(after: "12", typed: "1Your code is 1234562"), "123456", "pasted mid-way")
    }

    func testTypingAfterDigitsKeepsThem() {
        XCTAssertEqual(AccountForm.code(after: "12", typed: "123"), "123")
        XCTAssertEqual(AccountForm.code(after: "123456", typed: "1234567"), "123456")
        XCTAssertEqual(AccountForm.code(after: "12", typed: "1234"), "1234", "a paste of part of a code adds to it")
    }

    func testTypingKeepsDigitsOnlyUpToSix() {
        XCTAssertEqual(AccountForm.codeDigits("12"), "12")
        XCTAssertEqual(AccountForm.codeDigits("1234567"), "123456")
        XCTAssertEqual(AccountForm.codeDigits("12½٣"), "12", "only the digits the server reads")
    }
}
