//
//  FacebookSignInTests.swift
//  BlockPartyTests — Facebook sign-in and onboarding's two Facebook steps (BP app friends 09).
//

import XCTest
@testable import BlockParty

@MainActor
final class FacebookSignInTests: XCTestCase {
    private var defaults: UserDefaults!

    override func setUp() {
        defaults = UserDefaults(suiteName: "FacebookSignInTests")!
        defaults.removePersistentDomain(forName: "FacebookSignInTests")
    }

    private func store(offered: Bool = true) -> OnboardingStore {
        let store = OnboardingStore(defaults: defaults)
        store.facebookOffered = offered
        store.facebookOnAccount = { false }
        return store
    }

    // MARK: Supabase's page

    func testThePageAsksFacebookForTheFourPermissionsWithPKCE() {
        let ask = FacebookSignIn()
        let items = URLComponents(url: ask.url, resolvingAgainstBaseURL: false)!.queryItems!
        func value(_ name: String) -> String? { items.first { $0.name == name }?.value }
        XCTAssertEqual(value("provider"), "facebook")
        XCTAssertEqual(value("redirect_to"), "blockparty://auth-callback")
        XCTAssertEqual(value("code_challenge_method"), "s256")
        XCTAssertNotNil(value("code_challenge"))
        XCTAssertNotEqual(value("code_challenge"), ask.verifier, "the verifier itself never leaves the phone")
        XCTAssertEqual(value("scopes"), "email user_friends user_birthday user_gender")
        XCTAssertTrue(ask.linkPath.hasPrefix("user/identities/authorize?"))
        XCTAssertTrue(ask.linkPath.contains("skip_http_redirect=true"))
    }

    func testACodeComesBackAndNoIsACancel() throws {
        let ask = FacebookSignIn()
        XCTAssertEqual(try ask.code(in: URL(string: "blockparty://auth-callback?code=abc")!), "abc")
        XCTAssertNil(try ask.code(in: URL(string: "blockparty://auth-callback?error=access_denied&error_description=no")!))
        XCTAssertThrowsError(try ask.code(in: URL(string: "blockparty://auth-callback?error=server_error")!))
    }

    // MARK: Graph's answer

    func testTheProfileKeepsAFullBirthdayARealPhotoAndTwoGenders() throws {
        let graph = #"{"first_name":" Jesse ","last_name":"Johnson","birthday":"04/09/1998","gender":"male","picture":{"data":{"url":"https://x/p.jpg","is_silhouette":false}}}"#
        let me = FacebookProfile(graph: Data(graph.utf8))
        XCTAssertEqual(me.first, "Jesse")
        XCTAssertEqual(me.last, "Johnson")
        XCTAssertEqual(me.gender, "male")
        XCTAssertEqual(me.picture, URL(string: "https://x/p.jpg"))
        let day = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: try XCTUnwrap(me.birthday))
        XCTAssertEqual([day.year, day.month, day.day], [1998, 4, 9])

        let thin = FacebookProfile(graph: Data(#"{"birthday":"04/09","gender":"custom","picture":{"data":{"url":"https://x/s.jpg","is_silhouette":true}}}"#.utf8))
        XCTAssertNil(thin.birthday, "no year: Block Party asks")
        XCTAssertNil(thin.gender, "the Birthday step's pick is Female or Male")
        XCTAssertNil(thin.picture, "Facebook's grey stand-in is no photo")
        XCTAssertNil(FacebookProfile.fullDate("1998"))
        XCTAssertNil(FacebookProfile.fullDate("13/40/1998"))
    }

    // MARK: Onboarding

    func testTheFacebookStepComesRightAfterTheTypedWelcomeAndIsTheFirstQuestion() {
        let store = store()
        store.next()
        XCTAssertEqual(store.step, .greeting, "the typed welcome first (onboarding 73)")
        store.next()
        XCTAssertEqual(store.step, .facebook)
        XCTAssertEqual(store.firstQuestion, .facebook)
        store.back()
        XCTAssertEqual(store.step, .facebook, "its back is the sign-out")
        store.next()
        XCTAssertEqual(store.step, .name, "Not now goes on to the name")
        store.back()
        XCTAssertEqual(store.step, .facebook)
    }

    func testLinkedOrNotOfferedTheFacebookStepIsSkipped() {
        let off = store(offered: false)
        off.next(); off.next()
        XCTAssertEqual(off.step, .name)
        XCTAssertEqual(off.firstQuestion, .name)

        defaults.removePersistentDomain(forName: "FacebookSignInTests")
        let linked = store()
        linked.fill(from: FacebookProfile(first: "Jesse"), photo: nil)
        linked.next(); linked.next()
        XCTAssertEqual(linked.step, .name, "signed up with Facebook: no offer")
        XCTAssertEqual(linked.name, "Jesse", "Facebook's name fills the one line (onboarding 73)")
        XCTAssertTrue(OnboardingStore(defaults: defaults).facebookLinked, "kept over a relaunch")
    }

    func testFacebookFillsOnlyWhatIsStillEmpty() throws {
        let store = store()
        store.firstName = "Jess"
        let day = try XCTUnwrap(FacebookProfile.fullDate("04/09/1998"))
        store.fill(from: FacebookProfile(first: "Jesse", last: "Johnson", birthday: day, gender: "male"), photo: Data([1]))
        XCTAssertEqual(store.first, "Jess", "what Apple or Google gave stays")
        XCTAssertEqual(store.last, "Johnson")
        XCTAssertEqual(store.name, "Jess Johnson", "and the one line starts on both")
        XCTAssertEqual(store.photo, Data([1]))
        XCTAssertEqual(store.birthday, day)
        XCTAssertEqual(store.gender, "male")
        XCTAssertTrue(store.interests.isEmpty, "interests are always asked")
    }

    func testTheFacebookFriendsStepShowsOnlyWithFriendsAndAddsADash() {
        let store = store(offered: false)
        let without = store.barTotal
        while store.step != .schools { store.next() }
        store.next()
        XCTAssertEqual(store.step, .friends, "none found: straight to Find your friends")

        store.facebookFriends = [FacebookFriend(id: "u1", name: "Ann Lee", avatarUrl: nil, town: nil)]
        XCTAssertEqual(store.barTotal, without + 1)
        store.back()
        XCTAssertEqual(store.step, .facebookFriends)
        store.toggleRequest("u1")
        store.next()
        XCTAssertEqual(store.step, .friends)
        store.skipFriends()
        XCTAssertEqual(store.requests, ["u1"], "Not now on Contacts keeps the Facebook picks")
    }

    func testContactsCountsOnlyItsOwnTicks() {
        let store = store(offered: false)
        store.facebookFriends = [FacebookFriend(id: "u1", name: "Ann Lee", avatarUrl: nil, town: nil)]
        store.toggleRequest("u1")
        XCTAssertEqual(store.contactsButton, "Next", "a Facebook pick isn't counted on Contacts")
        store.toggleRequest("c1")
        XCTAssertEqual(store.contactsButton, "Add 1 friend")
        XCTAssertEqual(store.requests, ["u1", "c1"], "both still go")
    }

    // MARK: Connecting later, from the Friends page (friends 14)

    func testTheAccountSaysWhetherFacebookIsAWayInAndKeepsItsIdentityID() throws {
        let json = Data(#"{"id":"u1","email":"a@b.co","identities":[{"provider":"email","id":"u1","identity_id":"e-1"},{"provider":"facebook","id":"10223","identity_id":"f-9"}]}"#.utf8)
        let user = try JSONDecoder().decode(AuthUser.self, from: json)
        XCTAssertEqual(user.facebook?.identityID, "f-9", "the id GoTrue's unlink names")
        XCTAssertEqual(user.facebook?.id, "10223")
        let kept = try JSONDecoder().decode(AuthUser.self, from: JSONEncoder().encode(user))
        XCTAssertEqual(kept.facebook?.identityID, "f-9", "kept on the phone with the session")

        let none = try JSONDecoder().decode(AuthUser.self, from: Data(#"{"id":"u1","email":null,"identities":[{"provider":"apple"}]}"#.utf8))
        XCTAssertNil(none.facebook)
    }

    func testDisconnectTakesFacebookOffAtOnceEvenWhenTheRefreshAfterFails() async throws {
        let json = #"{"access_token":"a","refresh_token":"r","expires_at":2000000000,"user":{"id":"u1","email":"a@b.co","identities":[{"provider":"email","identity_id":"e-1"},{"provider":"facebook","identity_id":"f-9"}]}}"#
        let server = FakeServer()
        server.answers["user/identities"] = .init(body: "{}")
        server.answers["token"] = .init(status: 500, body: "{}")
        let auth = AuthStore(send: server.send, session: try JSONDecoder().decode(Session.self, from: Data(json.utf8)))
        XCTAssertTrue(auth.facebookLinked)

        let line = await auth.unlinkFacebook()
        XCTAssertNil(line)
        XCTAssertEqual(server.requests.first?.httpMethod, "DELETE")
        XCTAssertEqual(server.requests.first?.url?.lastPathComponent, "f-9", "Facebook's own way in, not the email's")
        XCTAssertFalse(auth.facebookLinked, "the row says Connect again, though the account wasn't read again")
    }

    func testAFacebookAnotherAccountUsesGetsItsOwnLine() {
        let taken = SupabaseError(message: "Facebook's page: Identity is already linked to another user", status: nil,
                                  code: "identity_already_exists")
        XCTAssertEqual(AuthStore.signInLine(for: taken), AuthStore.Words.facebookTaken)
    }

    func testTheFacebookStepIsSkippedWhenTheAccountAlreadyHasFacebook() {
        let store = store()
        store.facebookOnAccount = { true }
        store.next(); store.next()
        XCTAssertEqual(store.step, .name, "back in after a Log out: no offer again")
    }

    func testTheFacebookFriendsPageReadsAgainAfterAFailure() async {
        var answers: [Result<[Neighbor], Error>] = [.failure(SupabaseError(message: "down", status: 503)),
                                                    .success(Array(Neighbor.samples.prefix(2)))]
        let list = FacebookFriendsList { try answers.removeFirst().get() }
        XCTAssertEqual(list.state, .loading)
        await list.load()
        XCTAssertEqual(list.state, .failed)
        await list.load()
        XCTAssertEqual(list.state, .ready(Array(Neighbor.samples.prefix(2))))
    }
}
