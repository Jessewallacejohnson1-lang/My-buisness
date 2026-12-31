//
//  SupabaseRequestTests.swift
//  BlockPartyTests — what the app sends Supabase, request by request, through the one client and
//  a fake server (codebase-health 16): exact URLs, encoded query values, headers, bodies, the 401
//  hook and upload errors. Nothing leaves the phone.
//

import XCTest
@testable import BlockParty

@MainActor
final class SupabaseRequestTests: XCTestCase {
    private let rest = SupabaseConfig.restURL.absoluteString
    private lazy var auth = FakeTokenProvider()
    private lazy var server = FakeServer()

    private var community: CommunityAPI { CommunityAPI(Supabase(auth: auth, send: server.send)) }
    private var profiles: ProfileAPI { ProfileAPI(Supabase(auth: auth, send: server.send)) }
    private var last: URLRequest { server.requests.last! }
    private var lastBody: [String: AnyHashable]? { server.lastBody as? [String: AnyHashable] }

    // MARK: - The robot check (BP app feed-learns 22)

    /// The calls the live server checks carry a pass; one missed would fail every sign-up there.
    func testTheRobotCheckGuardsEverySignUpAndSignInTheServerChecks() {
        for path in ["signup", "token?grant_type=password", "otp", "recover"] {
            XCTAssertTrue(Captcha.guards(path), path)
        }
        for path in ["token?grant_type=refresh_token", "token?grant_type=id_token", "verify", "user", "logout"] {
            XCTAssertFalse(Captcha.guards(path), path)
        }
    }

    // MARK: - Query values

    func testEveryQueryValueIsEncodedAndPostgRESTsOwnMarksStay() {
        XCTAssertEqual(Supabase.encode([("host", "eq.A&B=C+D #x%y")]), "host=eq.A%26B%3DC%2BD%20%23x%25y")
        XCTAssertEqual(Supabase.encode([("select", "*,clubs(name)"), ("id", "in.(a,b)"),
                                        ("order", "event_date.asc.nullslast,created_at.desc"),
                                        ("select", "site:source_url")]),
                       "select=*,clubs(name)&id=in.(a,b)&order=event_date.asc.nullslast,created_at.desc&select=site:source_url")
        XCTAssertNil(Supabase.encode([]), "no query, no ?")
    }

    func testUnmuteSendsAnyHostSafely() async throws {
        _ = try await community.feedChoice(.unmute("Joe's Bar & Grill, St. Joseph (MN) + more"))
        XCTAssertEqual(last.httpMethod, "DELETE")
        XCTAssertEqual(last.url!.absoluteString,
                       "\(rest)/feed_mutes?host=eq.Joe's%20Bar%20%26%20Grill,%20St.%20Joseph%20(MN)%20%2B%20more")
    }

    // MARK: - Reads

    func testMapSpotsSignedOutReadWithThePublicKeyAlone() async throws {
        auth.throwOnToken = true
        auth.userId = nil
        _ = try await community.eventSpots(["a1", "b2"])
        XCTAssertEqual(server.requests.count, 1)
        XCTAssertEqual(last.httpMethod, "GET")
        XCTAssertEqual(last.url!.absoluteString,
                       "\(rest)/club_events?select=id,lat,lng,no_place&or=(lat.not.is.null,no_place.is.true)&id=in.(a1,b2)")
        XCTAssertNil(last.value(forHTTPHeaderField: "Authorization"), "no login: the public key alone")
        XCTAssertEqual(last.value(forHTTPHeaderField: "apikey"), SupabaseConfig.publishableKey)
    }

    /// An Event's spot, or no one place (`no_place`, inside-cards 19 and 20): the Event page's Map button reads
    /// it, so Online has none; one with neither isn't in the answer, and opens Apple Maps.
    func testMapSpotsSayAnEventAtNoOnePlace() async throws {
        server.answers["club_events"] = .init(body: """
        [{"id":"park","lat":45.57,"lng":-94.33,"no_place":false},{"id":"online","lat":null,"lng":null,"no_place":true}]
        """)
        let spots = try await community.eventSpots(["park", "online", "nowhere"])
        XCTAssertEqual(spots["park"]?.coordinate?.latitude, 45.57)
        XCTAssertEqual(spots["park"]?.coordinate?.longitude, -94.33)
        XCTAssertEqual(spots["online"], .noPlace)
        XCTAssertNil(spots["nowhere"], "no spot yet: Apple Maps")
    }

    func testMapSpotsSignedInReadWithTheTokenAndNoneAskNothing() async throws {
        _ = try await community.eventSpots([])
        XCTAssertEqual(server.requests.count, 0, "no events today: no read")
        _ = try await community.eventSpots(["a1"])
        XCTAssertEqual(server.requests.count, 1)
        XCTAssertEqual(last.value(forHTTPHeaderField: "Authorization"), "Bearer test-access-token")
        XCTAssertEqual(last.value(forHTTPHeaderField: "apikey"), SupabaseConfig.publishableKey)
    }

    // MARK: - Accounts

    func testSignUpLogInAndRefreshSendThePublicKeyAlone() async throws {
        server.answers["signup"] = .init(body: "{}")
        server.answers["token"] = .init(body: "{}")
        for path in ["signup", "token?grant_type=password", "token?grant_type=refresh_token"] {
            _ = try await SupabaseHTTP.auth(path, body: [:], send: server.send)
            XCTAssertEqual(last.value(forHTTPHeaderField: "apikey"), SupabaseConfig.publishableKey, path)
            XCTAssertNil(last.value(forHTTPHeaderField: "Authorization"), path)
        }
    }

    func testLogOutSendsTheLogin() async throws {
        server.answers["logout"] = .init(status: 204, body: "")
        _ = try await SupabaseHTTP.auth("logout", bearer: "a-login", send: server.send)
        XCTAssertEqual(last.value(forHTTPHeaderField: "Authorization"), "Bearer a-login")
        XCTAssertEqual(last.value(forHTTPHeaderField: "apikey"), SupabaseConfig.publishableKey)
    }

    /// What the server said for each, read live on 2026-11-05 (BP app backlog 11).
    private func refreshAnswer(_ status: Int, _ body: String) async throws -> Error {
        server.answers["token"] = .init(status: status, body: body)
        do {
            _ = try await SupabaseHTTP.auth("token?grant_type=refresh_token", body: [:], send: server.send)
        } catch {
            return error
        }
        throw SupabaseError(message: "The refresh should have failed", status: nil)
    }

    func testARefusedKeyDoesNotEndTheLogin() async throws {
        let refused = try await refreshAnswer(401, #"{"message":"Invalid API key","hint":"Double check your API key."}"#)
        XCTAssertFalse(AuthStore.isTokenRejected(refused))
    }

    func testADeadRefreshTokenEndsTheLogin() async throws {
        let dead = try await refreshAnswer(400, #"{"code":400,"error_code":"refresh_token_not_found","msg":"Invalid Refresh Token: Refresh Token Not Found"}"#)
        XCTAssertTrue(AuthStore.isTokenRejected(dead))
    }

    func testNoAnswerAndABusyServerDoNotEndTheLogin() async throws {
        XCTAssertFalse(AuthStore.isTokenRejected(URLError(.notConnectedToInternet)))
        let down = try await refreshAnswer(503, #"{"message":"upstream down"}"#)
        XCTAssertFalse(AuthStore.isTokenRejected(down))
        let limited = try await refreshAnswer(429, #"{"code":429,"error_code":"over_request_rate_limit","msg":"slow down"}"#)
        XCTAssertFalse(AuthStore.isTokenRejected(limited))
    }

    func testUpcomingTagsAskExactly() async throws {
        _ = try await community.upcomingTags()
        XCTAssertEqual(last.url!.absoluteString,
                       "\(rest)/club_events?select=interests,category,interests_tagged_at,place_entry_id,team_ids,activity_team,source_name&status=eq.approved&kind=eq.event&cancelled_at=is.null&event_date=gte.\(Town.day(Date()))&or=(submitted_by.not.is.null,source_name.not.is.null)&followers_only=is.false")
    }

    func testFunctionsPostTheirArguments() async throws {
        _ = try await community.getGroups()
        XCTAssertEqual(last.httpMethod, "POST")
        XCTAssertEqual(last.url!.absoluteString, "\(rest)/rpc/get_groups")
        XCTAssertEqual(lastBody, [:])
        let moment = Date(timeIntervalSince1970: 1_800_000_000)
        _ = try await community.getEventOfTheDay(at: moment)
        XCTAssertEqual(last.url!.absoluteString, "\(rest)/rpc/get_event_of_the_day")
        XCTAssertEqual(lastBody, ["p_now": ISO8601DateFormatter().string(from: moment)])
        // You's Liked (inside-cards 16): what you hearted, from a Town day on.
        _ = try await community.getMyLikes(from: "2026-11-01")
        XCTAssertEqual(last.url!.absoluteString, "\(rest)/rpc/get_my_likes")
        XCTAssertEqual(lastBody, ["p_from": "2026-11-01"])
        // Past the line (town-feed 108): with News asked for too, the later read brings the ads.
        _ = try await community.getTownFeedLater()
        XCTAssertEqual(last.url!.absoluteString, "\(rest)/rpc/get_town_feed")
        XCTAssertEqual(server.lastBody as? [String: Bool], ["p_news": true, "p_later": true])
        // The mix (town-feed 92): the round, the Events the phone holds and the last ones shown; live, the database's
        // ids alone.
        let id = UUID().uuidString
        _ = try await community.getTownMore(round: 2, shown: [id, "e1"], last: ["e1", id])
        XCTAssertEqual(last.url!.absoluteString, "\(rest)/rpc/get_town_more")
        let body = try XCTUnwrap(server.lastBody as? [String: Any])
        XCTAssertEqual(body.count, 3, "no p_opened: the mix has no Places")
        XCTAssertEqual(body["p_round"] as? Int, 2)
        XCTAssertEqual(body["p_shown"] as? [String], [id])
        XCTAssertEqual(body["p_last"] as? [String], [id])
    }

    // MARK: - Writes

    func testLikeGoingAndJoinWriteOnePresenceRow() async throws {
        try await community.setPresence(.heart, "e1", true)
        assertPresenceRow("event_likes", "event_id")
        try await community.setPresence(.going, "e1", true)
        assertPresenceRow("event_rsvps", "event_id")
        try await community.setPresence(.member, "e1", true)
        assertPresenceRow("club_members", "club_id")
    }

    /// A story's heart is a presence row in its own table, and taking it back deletes only yours (inside-cards 22).
    func testAStorysHeartIsItsOwnPresenceRow() async throws {
        try await community.setPresence(.newsHeart, "e1", true)
        assertPresenceRow("news_likes", "item_id")
        try await community.setPresence(.newsHeart, "e1", false)
        XCTAssertEqual(last.httpMethod, "DELETE")
        XCTAssertEqual(last.url!.absoluteString, "\(rest)/news_likes?item_id=eq.e1&user_id=eq.test-user")
    }

    private func assertPresenceRow(_ table: String, _ key: String, line: UInt = #line) {
        XCTAssertEqual(last.httpMethod, "POST", line: line)
        XCTAssertEqual(last.url!.absoluteString, "\(rest)/\(table)?on_conflict=\(key),user_id", line: line)
        XCTAssertEqual(last.value(forHTTPHeaderField: "Prefer"), "resolution=ignore-duplicates,return=minimal", line: line)
        XCTAssertEqual(lastBody, [key: "e1", "user_id": "test-user"], line: line)
    }

    func testUndoingDeletesOnlyYourRow() async throws {
        try await community.setPresence(.heart, "e1", false)
        XCTAssertEqual(last.url!.absoluteString, "\(rest)/event_likes?event_id=eq.e1&user_id=eq.test-user")
        try await community.setPresence(.going, "e1", false)
        XCTAssertEqual(last.url!.absoluteString, "\(rest)/event_rsvps?event_id=eq.e1&user_id=eq.test-user")
        try await community.setPresence(.member, "c1", false)
        XCTAssertEqual(last.url!.absoluteString, "\(rest)/club_members?club_id=eq.c1&user_id=eq.test-user")
        XCTAssertTrue(server.requests.allSatisfy { $0.httpMethod == "DELETE" && $0.httpBody == nil })
    }

    // When you meet (start-a-group 08): the server alone says a Place is new, and only then do the checks read it.
    private var meets: GroupMeetsDraft {
        GroupMeetsDraft(.init(days: ["tue"], weeks: [1, 3], time: "18:30"), place: "Millstream Park")
    }

    func testWhenYouMeetSavesAPlaceTheServerKnowsWithNoCheck() async throws {
        server.answers["rpc/set_group_meets"] = .init(body: #""1st & 3rd Tuesdays at 6:30 PM""#)
        let answer = try await community.setGroupMeets("c1", meets)
        XCTAssertEqual(answer, .saved("1st & 3rd Tuesdays at 6:30 PM"))
        XCTAssertEqual(server.requests.count, 1)
    }

    func testWhenYouMeetSendsANewPlaceToTheChecksWithItsDaysAndTime() async throws {
        server.answers["rpc/set_group_meets"] = .init(status: 409, body: #"{"code": "PT409", "message": "a new Place goes through the checks"}"#)
        server.answers["moderate-post"] = .init(body: #"{"ok": false, "reason": "Please leave out the phone number."}"#)
        let answer = try await community.setGroupMeets("c1", meets)
        XCTAssertEqual(answer, .held("Please leave out the phone number."))
        XCTAssertEqual(server.requests.count, 2)
        let body = try XCTUnwrap(server.lastBody as? [String: Any])
        XCTAssertEqual(body["group"] as? String, "c1")
        XCTAssertEqual(body["meets"] as? [String: AnyHashable],
                       ["days": ["tue"], "weeks": [1, 3], "time": "18:30", "place": "Millstream Park"])
    }

    func testWhenYouMeetRefusedForAnotherReasonAsksNoCheck() async throws {
        server.answers["rpc/set_group_meets"] = .init(status: 403, body: #"{"code": "42501", "message": "only the Admin sets when it meets"}"#)
        do {
            _ = try await community.setGroupMeets("c1", meets)
            XCTFail("a refusal throws")
        } catch {}
        XCTAssertEqual(server.requests.count, 1)
    }

    func testProfileSaveSendsNullToClearANameAndLeavesTheBioAlone() async throws {
        try await profiles.upsert(displayName: "", avatarUrl: nil, interests: ["music"], onboarded: false)
        XCTAssertEqual(last.url!.absoluteString, "\(rest)/town_profiles?on_conflict=user_id")
        XCTAssertEqual(last.value(forHTTPHeaderField: "Prefer"), "resolution=merge-duplicates,return=minimal")
        let body = try XCTUnwrap(server.lastBody as? [String: Any])
        XCTAssertTrue(body["display_name"] is NSNull)
        XCTAssertNil(body["avatar_url"], "no photo picked: the stored one stays (break-it 02)")
        XCTAssertEqual(body["user_id"] as? String, "test-user")
        XCTAssertNil(body["bio"])
        XCTAssertNil(body["cover_url"])
        XCTAssertNil(body["onboarded_at"])
    }

    func testTheOnboardedStampCarriesWhatTheFeedSortsBy() async throws {
        // Onboarding 24: the birthday, the gender (31) and the interests travel with the stamp, in one write before
        // the Town feed's first read; a name or photo already on the row is left alone.
        let birthday = try OnboardingAge.day.parse("2001-10-24")
        try await profiles.markOnboarded(birthday: birthday, gender: "female", interests: ["live_music", "coffee"])
        XCTAssertEqual(last.url!.absoluteString, "\(rest)/town_profiles?on_conflict=user_id")
        let body = try XCTUnwrap(server.lastBody as? [String: Any])
        XCTAssertEqual(body["birthday"] as? String, "2001-10-24")
        XCTAssertEqual(body["gender"] as? String, "female", "onboarding 31, private as the birthday")
        XCTAssertEqual(body["interests"] as? [String], ["live_music", "coffee"])
        XCTAssertNotNil(body["onboarded_at"])
        XCTAssertNil(body["display_name"])
        XCTAssertNil(body["avatar_url"])

        try await profiles.markOnboarded()
        let bare = try XCTUnwrap(server.lastBody as? [String: Any])
        XCTAssertEqual(Set(bare.keys), ["user_id", "onboarded_at"], "no picks: the row's own stay")
    }

    func testASwitchPatchesOnlyThatColumnOfYourRow() async throws {
        try await profiles.setSwitch("suggest_me", false)
        XCTAssertEqual(last.httpMethod, "PATCH")
        XCTAssertEqual(last.url!.absoluteString, "\(rest)/town_profiles?user_id=eq.test-user")
        XCTAssertEqual(lastBody, ["suggest_me": false])
    }

    func testWhosGoingAsksForThatEvent() async throws {
        let event = "3F2504E0-4F89-11D3-9A0C-0305E82C3301"
        let people = try await community.eventGoing(event)
        XCTAssertEqual(last.url!.absoluteString, "\(rest)/rpc/get_event_going")
        XCTAssertEqual(lastBody, ["p_event": event])
        XCTAssertTrue(people.isEmpty)
    }

    func testAWriteSignedOutThrowsAndSendsNothing() async {
        auth.userId = nil
        do {
            try await community.setPresence(.heart, "e1", true)
            XCTFail("a like with no account went through")
        } catch {
            XCTAssertEqual((error as? SupabaseError)?.status, 401)
        }
        XCTAssertTrue(server.requests.isEmpty)
    }

    // MARK: - Errors and the 401 hook

    func testA401TellsTheTokensOwnerOnceAndOtherErrorsDont() async throws {
        server.answers["rpc/get_blocked"] = .init(status: 500, body: #"{"hint":"try later"}"#)
        await XCTAssertThrowsStatus(500, message: "try later") { _ = try await self.community.getBlocked() }
        server.answers["rpc/get_blocked"] = .init(status: 401, body: #"{"message":"JWT expired"}"#)
        await XCTAssertThrowsStatus(401, message: "JWT expired") { _ = try await self.community.getBlocked() }
        try await waitWhile(self.auth.unauthorized == 0)
        // The 500's hook, had it fired, was queued first.
        XCTAssertEqual(auth.unauthorized, 1)
    }

    func testAnUnreadableRefusalStillSaysWhatHappened() async {
        server.answers["rpc/get_blocked"] = .init(status: 503, body: "<html>")
        await XCTAssertThrowsStatus(503, message: "The server couldn't complete this request. Check your connection and try again. (Code 503)") {
            _ = try await self.community.getBlocked()
        }
    }

    func testAMuteAnswerOfNullIsNoHostNotAFailure() async throws {
        let id = UUID().uuidString
        server.answers["rpc/mute_host"] = .init(body: "null")
        let host = try await community.feedChoice(.mute(id))
        XCTAssertNil(host)
        XCTAssertEqual(lastBody, ["p_item": id])
    }

    // MARK: - Photos

    func testAPhotoUploadsToYourFolderAndAnswersItsPublicURL() async throws {
        let photo = Data([0xFF, 0xD8, 0xFF])
        let url = try await profiles.uploadPhoto(photo)
        let sent = last.url!.absoluteString
        let storage = SupabaseConfig.storageURL.absoluteString
        XCTAssertTrue(sent.hasPrefix("\(storage)/object/avatars/test-user/avatar-"), sent)
        XCTAssertTrue(sent.hasSuffix(".jpg"), sent)
        XCTAssertEqual(last.httpMethod, "POST")
        XCTAssertEqual(last.httpBody, photo)
        XCTAssertEqual(last.value(forHTTPHeaderField: "Content-Type"), "image/jpeg")
        XCTAssertEqual(last.value(forHTTPHeaderField: "Authorization"), "Bearer test-access-token")
        XCTAssertEqual(url, sent.replacingOccurrences(of: "/object/avatars/", with: "/object/public/avatars/"))
    }

    func testAFailedUploadThrowsItsReason() async {
        server.answers["object/avatars"] = .init(status: 400, body: #"{"statusCode":"403","error":"Unauthorized","message":"new row violates row-level security policy"}"#)
        await XCTAssertThrowsStatus(400, message: "new row violates row-level security policy") {
            _ = try await self.profiles.uploadPhoto(Data([1]))
        }

        server.failure = URLError(.notConnectedToInternet)
        do {
            _ = try await profiles.uploadPhoto(Data([1]))
            XCTFail("an upload with no signal went through")
        } catch {
            XCTAssertTrue(error is URLError)
            XCTAssertTrue(SupabaseHTTP.noAnswer(error), "no signal keeps the photo for a retry")
        }

        auth.userId = nil
        server.failure = nil
        let before = server.requests.count
        await XCTAssertThrowsStatus(401, message: "Your session ended. Log in again.") {
            _ = try await self.profiles.uploadPhoto(Data([1]))
        }
        XCTAssertEqual(server.requests.count, before, "no account: nothing sent")
    }

    // MARK: - Live, samples or offline (codebase-health-3 07)

    private func client(_ mode: Supabase.Mode) -> Supabase { Supabase(auth: auth, send: server.send, mode: mode) }

    /// Showing samples, nothing leaves the phone (codebase-health-3 24): a write, an upload and an edge function are
    /// answered on the phone, accepted; the Town feed's and You's reads in the server's shape; a read open to everyone
    /// with no saved answer fails, and never goes out, with a session kept or none.
    func testNothingLeavesThePhoneUnderSamples() async throws {
        let db = client(.samples(refuse: false))
        try await CommunityAPI(db).setPresence(.going, UUID().uuidString, true)
        try await CommunityAPI(db).setPresence(.member, UUID().uuidString, true)
        _ = try await ProfileAPI(db).uploadPhoto(Data([1]))
        try await db.invoke("moderate-post", ["id": "a"])

        let feed = try await CommunityAPI(db).getTownFeed()
        XCTAssertEqual(feed.count, TownFixtures.feedRows().count, "the Town feed's sample answer, every row")
        let going = try await CommunityAPI(db).getMyGoing(from: "2026-01-01", to: "2026-12-31")
        XCTAssertEqual(going.count, YouCalendar.goingRows(now: Date()).count)
        let liked = try await CommunityAPI(db).getMyLikes(from: "2026-01-01")
        XCTAssertEqual(liked.events.count + liked.news.count, YouCalendar.likedRows(now: Date()).count)
        let later = try await CommunityAPI(db).getTownFeedLater()
        XCTAssertEqual(later.count, TownFixtures.laterRows(now: Date()).count, "the later samples, every row")
        let listed = TownFixtures.townEntries().filter { $0.leavesAt > Date() }.compactMap(\.card)
        XCTAssertGreaterThanOrEqual(listed.count + later.count, 12, "the sample mix goes round after round, as a town of 12 does")
        let round = try await CommunityAPI(db).getTownMore(round: 1, shown: ["e1", "e2", "e3", "e4"], last: ["e4"])
        XCTAssertEqual(round.map(\.id), ["e1", "e2", "e4", "e3"],
                       "the samples' own ids turned on by three, with e4, shown last, kept out of the round's first half")
        await XCTAssertThrowsStatus(404, message: "no sample answer") {
            _ = try await db.rest("no_such_read", anon: true)
        }

        auth.userId = nil
        try await CommunityAPI(db).setPresence(.member, UUID().uuidString, true)
        _ = try await CommunityAPI(db).getTownFeed()
        XCTAssertEqual(server.requests.count, 0, "nothing left the phone")
    }

    /// `-town-refuse`: every write is refused on the phone, so the shake can be recorded.
    func testSamplesRefuseEveryWriteUnderRefuse() async {
        await XCTAssertThrowsStatus(403, message: "refused (-town-refuse)") {
            try await CommunityAPI(self.client(.samples(refuse: true))).setPresence(.going, UUID().uuidString, true)
        }
        XCTAssertEqual(server.requests.count, 0)
    }

    /// Offline, every call fails as no signal without sending, or as the server's 500; once it's back, the samples
    /// answer, and still nothing goes out.
    func testOfflineFailsEveryCallUntilItIsBack() async throws {
        let offline = CommunityAPI(client(.offline(back: .distantFuture, fault: false, kept: true)))
        let calls: [() async throws -> Void] = [{ _ = try await offline.eventSpots(["a1"]) }, { try await offline.setPresence(.going, "x", true) }]
        for call in calls {
            do { try await call(); XCTFail("offline went through") } catch {
                XCTAssertTrue(SupabaseHTTP.noSignal(error), "the bar's offline pill")
            }
        }
        await XCTAssertThrowsStatus(500, message: "server fault") {
            _ = try await CommunityAPI(self.client(.offline(back: .distantFuture, fault: true, kept: true))).eventSpots(["a1"])
        }
        XCTAssertEqual(server.requests.count, 0)

        let back = try await CommunityAPI(client(.offline(back: Date(), fault: false, kept: false))).getTownFeed()
        XCTAssertFalse(back.isEmpty, "back: the samples")
        XCTAssertEqual(server.requests.count, 0)
    }

    /// Only offline keeps the samples as from a last visit, and a first launch keeps none.
    func testOnlyOfflineKeepsSamples() {
        XCTAssertFalse(Supabase.Mode.live.keepsSamples)
        XCTAssertFalse(Supabase.Mode.samples(refuse: false).keepsSamples)
        XCTAssertTrue(Supabase.Mode.offline(back: .distantFuture, fault: false, kept: true).keepsSamples)
        XCTAssertFalse(Supabase.Mode.offline(back: .distantFuture, fault: false, kept: false).keepsSamples)
    }

    /// Every read a sample screen makes is answered on the phone through the real read and its decoder
    /// (codebase-health-3 26): the request finds its answer, not only the rows decode. Nothing leaves the phone.
    func testEverySampleReadAnswersThroughItsRead() async throws {
        let db = client(.samples(refuse: false)), api = CommunityAPI(db)
        let sam = Neighbor.samples[0], marlene = Neighbor.samples[3]

        let friends = try await api.getFriends()
        XCTAssertEqual(friends.map(\.kind), FriendsBook.samplePage().map(\.kind))
        XCTAssertEqual(friends.map(\.neighbor), FriendsBook.samplePage().map(\.neighbor))
        let blocked = try await api.getBlocked()
        XCTAssertEqual(blocked.map(\.displayName), ["Hank Feldner", "Tess Marrow"])
        let dot = try await api.friendsDot()
        XCTAssertTrue(dot)
        try await api.markFriendsSeen()
        let suggestions = try await api.peopleYouMayKnow()
        XCTAssertEqual(suggestions, Neighbor.sampleSuggestions)
        let found = try await api.searchNeighbors("sa")
        XCTAssertEqual(found.map(\.displayName), ["Sam Rivera", "Sarah Lindgren", "Ana Samuels"])
        let one = try await api.getNeighbor(sam.id)
        XCTAssertEqual(one, sam)
        let followers = try await api.myFollowers()
        XCTAssertEqual(followers, Array(Neighbor.samples.prefix(3)))
        let follows = try await api.myFollows()
        XCTAssertEqual(follows.map(\.targetType), [.profile, .profile, .team, .place, .page, .board])
        let place = try await api.followCard(FollowTarget(type: .place, id: "02280501-5d7d-4c2b-8a6b-2ec671ce9c7c"))
        XCTAssertEqual(place.followers, 128)
        XCTAssertEqual(place.friends.map(\.name), ["Sam Rivera", "Marlene Ostendorf", "Dale Brunner"])
        let person = try await api.followCard(FollowTarget(type: .profile, id: sam.id))
        XCTAssertTrue(person.following, "friends follow each other")
        XCTAssertNil(person.followers)

        let calendar = try await api.getTownCalendar()
        XCTAssertEqual(calendar.map(\.id), YouCalendar.samples(now: Date()).map(\.id))
        XCTAssertFalse(calendar.contains(where: \.rsvpd), "the Town's, none of them yours")
        let atPlace = try await api.getPlaceEventIDs("krewe", from: "2026-01-01")
        XCTAssertEqual(atPlace, Set(calendar.prefix(6).map(\.id)))
        let latest = try await api.getLatestNews(.place("krewe"))
        XCTAssertEqual(latest, [], "no sample Place is a Newsroom")

        let yours = try await ProfileAPI(db).getProfile(db.userID)
        XCTAssertEqual(yours, ProfileExtras(friends: 24, following: 9, followers: 3))
        let theirs = try await ProfileAPI(db).getProfile(marlene.id)
        XCTAssertEqual(theirs?.bio, "Dad of two. Coach at the rink in winter.")
        XCTAssertEqual(theirs?.bothGoing, ["you-sample-6", "you-sample-7"], "a friend's shared plans")
        let someone = try await ProfileAPI(db).getProfile(UUID().uuidString)
        XCTAssertEqual(someone?.friends, 12, "anyone else's page is a neighbour's, never yours")
        XCTAssertEqual(someone?.bothGoing, [])
        let contacts = try await api.matchContacts(emails: [], phones: ["c1", "c2"])
        XCTAssertEqual(contacts.map(\.code), ["c1", "c2"])

        let city = try await api.townPage(.city)
        XCTAssertEqual(city?.boards.count, 4)
        XCTAssertEqual(city?.events.first?.card?.heartCount, 12, "the hearted card")
        let town = try await api.townPage(.town)
        XCTAssertEqual(town?.events.map(\.title), ["Shop Small Crawl", "Winterwalk"])
        let meetings = try await api.boardMeetings("sample-board-1")
        XCTAssertEqual(meetings.map(\.title), ["City Council Meeting"])

        // Nothing found for a sample: an Event's parts, places and player lines, its place's name, a post's comments,
        // a Group's Calendar and Events, a school's Events.
        let parts = await api.parts(event: "e1")
        XCTAssertTrue(parts.isEmpty)
        let places = await api.morePlaces(event: "e1")
        XCTAssertTrue(places.isEmpty)
        let lines = await api.playerStats(event: "e1")
        XCTAssertNil(lines)
        let school = try await api.schoolFeed(UUID().uuidString)
        XCTAssertEqual(school.map { $0.coming.count + $0.past.count }, 0)
        let name = try await api.eventPlaceName("e1")
        XCTAssertNil(name)
        let comments = try await api.postComments("p1")
        XCTAssertTrue(comments.isEmpty)
        let group = try await api.groupCalendar(UUID().uuidString)
        XCTAssertEqual(group, GroupCalendar.Read())
        let groupEvents = try await api.groupEvents(UUID().uuidString)
        XCTAssertTrue(groupEvents.isEmpty)
        XCTAssertEqual(server.requests.count, 0, "nothing left the phone")
    }

    /// Who's Going to a sample Event: the card's friends first, four at most until you're Going, then everyone.
    func testWhosGoingToASampleShowsEveryoneOnceYoureGoing() async throws {
        let api = CommunityAPI(client(.samples(refuse: false)))
        // The run's Going taps last the whole test run: start from not Going, whatever an earlier test tapped.
        try await api.setPresence(.going, "e1", false)
        let before = try await api.eventGoing("e1")
        XCTAssertEqual(before.prefix(2).map(\.firstName), ["Sam", "Marlene"])
        try await api.setPresence(.going, "e1", true)
        let going = try await api.eventGoing("e1")
        XCTAssertGreaterThan(going.count, GoingWords.most)
        try await api.setPresence(.going, "e1", false)
        let after = try await api.eventGoing("e1")
        XCTAssertEqual(after.count, before.count)
        XCTAssertEqual(server.requests.count, 0)
    }

    /// The friend taps answer where you two now stand; `-friends-fail` and `-friends-limit` refuse them (a launch flag,
    /// so this checks the answer alone).
    func testASampleFriendTapAnswersWhereYouStand() async throws {
        let api = CommunityAPI(client(.samples(refuse: true)))
        let sent = try await api.friendWrite(.add, Neighbor.samples[2].id)
        XCTAssertEqual(sent, .sent, "accepted even under -town-refuse, as before")
        let friends = try await api.friendWrite(.confirm, Neighbor.samples[1].id)
        XCTAssertEqual(friends, .friends)
        try await api.hideSuggestion(Neighbor.sampleSuggestions[0].id)
        XCTAssertEqual(server.requests.count, 0)
    }

    // MARK: - Moderation

    func testAReportTheCheckShouldReadAgainAsksModeratePost() async throws {
        let id = UUID().uuidString
        server.answers["rpc/report_event"] = .init(body: "true")
        _ = try await community.feedChoice(.report(id, .scam))
        XCTAssertEqual(server.requests[0].url!.absoluteString, "\(rest)/rpc/report_event")
        XCTAssertEqual(server.requests[0].httpBody.flatMap { try? JSONSerialization.jsonObject(with: $0) } as? [String: String],
                       ["p_event": id, "p_reason": "scam"])
        try await waitWhile(self.server.requests.count < 2)
        XCTAssertEqual(last.url!.absoluteString, "\(SupabaseConfig.url.absoluteString)/functions/v1/moderate-post")
        XCTAssertEqual(last.value(forHTTPHeaderField: "Authorization"), "Bearer test-access-token")
        XCTAssertEqual(lastBody, ["recheck": id])
    }

    /// Backlog 26: Wrong info with a note sends the note, trimmed, then asks moderate-post to read it before the admin
    /// sees it; the reporter never waits for that.
    func testAWrongInfoNoteGoesWithTheReportAndTheCheckReadsIt() async throws {
        let id = UUID().uuidString
        server.answers["rpc/report_event"] = .init(body: "false")
        _ = try await community.feedChoice(.report(id, .wrongInfo, note: "  Starts at 6 now  "))
        XCTAssertEqual(server.requests[0].url!.absoluteString, "\(rest)/rpc/report_event")
        XCTAssertEqual(server.requests[0].httpBody.flatMap { try? JSONSerialization.jsonObject(with: $0) } as? [String: String],
                       ["p_event": id, "p_reason": "wrong_info", "p_note": "Starts at 6 now"])
        try await waitWhile(self.server.requests.count < 2)
        XCTAssertEqual(last.url!.absoluteString, "\(SupabaseConfig.url.absoluteString)/functions/v1/moderate-post")
        XCTAssertEqual(lastBody, ["note": id])
    }

    /// Backlog 26: Wrong info with an empty note is today's report, and the check is never asked.
    func testAnEmptyNoteIsNoNoteAndAsksNoCheck() async throws {
        let id = UUID().uuidString
        server.answers["rpc/report_event"] = .init(body: "false")
        _ = try await community.feedChoice(.report(id, .wrongInfo, note: "   "))
        XCTAssertEqual(server.requests[0].httpBody.flatMap { try? JSONSerialization.jsonObject(with: $0) } as? [String: String],
                       ["p_event": id, "p_reason": "wrong_info"])
        try await Task.sleep(for: .milliseconds(200))
        XCTAssertEqual(server.requests.count, 1)
    }

    /// A neighbour's post (town-feed 29): pending, kind post, its words, Place, photo and shape, who can
    /// see it and who's tagged, with no day or time.
    func testANewPostGoesInPendingAsAPost() async throws {
        try await community.addPost(NewPostInput(id: "p1", words: "Burger night", imageURL: "https://x/p1.jpg", aspect: 0.8,
                                                 place: "Sal's", friendsOnly: true, tagged: ["u2"]))
        XCTAssertEqual(last.httpMethod, "POST")
        XCTAssertEqual(last.url!.absoluteString, "\(rest)/club_events")
        let body = try XCTUnwrap(server.lastBody as? [String: Any])
        XCTAssertEqual(body["id"] as? String, "p1")
        XCTAssertEqual(body["kind"] as? String, "post")
        XCTAssertEqual(body["status"] as? String, "pending")
        XCTAssertEqual(body["title"] as? String, "Burger night")
        XCTAssertEqual(body["location"] as? String, "Sal's")
        XCTAssertEqual(body["image_aspect"] as? Double, 0.8)
        XCTAssertEqual(body["friends_only"] as? Bool, true)
        XCTAssertEqual(body["tagged"] as? [String], ["u2"])
        XCTAssertEqual(body["submitted_by"] as? String, "test-user")
        XCTAssertTrue(body["event_date"] is NSNull && body["start_time"] is NSNull)
    }

    /// Delete takes the row, then its photo through Storage's remove (a bare DELETE with a JSON type was
    /// refused live, 2026-11-02); a photo that won't go never brings the post back.
    func testDeletingYourPostTakesTheRowThenItsPhoto() async throws {
        try await community.deletePost("p1", photos: 1)
        XCTAssertEqual(server.requests.count, 2)
        XCTAssertEqual(server.requests[0].httpMethod, "DELETE")
        XCTAssertEqual(server.requests[0].url!.absoluteString, "\(rest)/club_events?id=eq.p1")
        XCTAssertEqual(last.httpMethod, "DELETE")
        XCTAssertEqual(last.url!.absoluteString, "\(SupabaseConfig.url.absoluteString)/storage/v1/object/event-images")
        XCTAssertEqual(server.lastBody as? [String: [String]], ["prefixes": ["test-user/p1.jpg"]])
        server.answers["object/event-images"] = .init(status: 400, body: "{}")
        try await community.deletePost("p2", photos: 1)
    }

    /// Town-feed 46: a post's photos all go with it, in one Storage call, named as they went up.
    func testDeletingAPostWithSeveralPhotosTakesEveryOne() async throws {
        try await community.deletePost("p3", photos: 3)
        XCTAssertEqual(server.requests.count, 2)
        XCTAssertEqual(server.lastBody as? [String: [String]],
                       ["prefixes": ["test-user/p3.jpg", "test-user/p3-2.jpg", "test-user/p3-3.jpg"]])
    }

    /// Town-feed 46: photos 2 to 10 go as more_photos, in the order picked; a post with one sends none.
    func testANewPostSendsItsLaterPhotosInOrder() async throws {
        try await community.addPost(NewPostInput(id: "p1", words: "", imageURL: "https://x/p1.jpg", aspect: 0.8,
                                                 morePhotos: ["https://x/p1-3.jpg", "https://x/p1-2.jpg"]))
        XCTAssertEqual((server.lastBody as? [String: Any])?["more_photos"] as? [String], ["https://x/p1-3.jpg", "https://x/p1-2.jpg"])
        try await community.addPost(NewPostInput(id: "p2", words: "One", imageURL: "https://x/p2.jpg", aspect: 0.8))
        XCTAssertTrue((server.lastBody as? [String: Any])?["more_photos"] is NSNull)
    }

    /// Deep-modules 25: a send tried again after its answer was lost is told it's already there, and that counts as
    /// sent, in the send itself: PostgREST's 409 for a row, Storage's 400 for a file. A photo send still answers its address.
    func testASendTriedAgainIsSentAndAPhotoAnswersItsAddress() async throws {
        let duplicate = FakeServer.Answer(status: 409, body: #"{"code":"23505","message":"duplicate key value violates unique constraint \"club_events_pkey\""}"#)
        let exists = FakeServer.Answer(status: 400, body: #"{"statusCode":"409","error":"Duplicate","message":"The resource already exists"}"#)
        let event = NewEventInput(id: "e1", title: "Porch concert", eventDate: "2026-11-30", startTime: "19:00", location: "Sal's")
        for answer in [duplicate, exists] {
            server.answers["club_events"] = answer
            server.answers["polls"] = answer
            server.answers["object/event-images"] = answer
            server.answers["object/copy"] = answer
            try await community.addPost(NewPostInput(id: "p1", words: "Burger night", imageURL: nil, aspect: nil))
            try await community.addEvents([event])
            try await community.addPoll(post: "p1", choices: ["Yes", "No"], days: 1)
            let first = try await community.uploadEventPhoto(Data([1]), id: "p1")
            let second = try await community.uploadEventPhoto(Data([1]), id: "p1", n: 2)
            let copy = try await community.copyEventPhoto(from: "e1", to: "e2")
            let base = "\(SupabaseConfig.url.absoluteString)/storage/v1/object/public/event-images/test-user"
            XCTAssertEqual(first.absoluteString, "\(base)/p1.jpg")
            XCTAssertEqual(second.absoluteString, "\(base)/p1-2.jpg")
            XCTAssertEqual(copy.absoluteString, "\(base)/e2.jpg")
        }
        // The address a retry answers is the one the first send did.
        server.answers = [:]
        let sent = try await community.uploadEventPhoto(Data([1]), id: "p1", n: 2)
        let copied = try await community.copyEventPhoto(from: "e1", to: "e2")
        server.answers["object/event-images"] = exists
        server.answers["object/copy"] = exists
        let again = try await community.uploadEventPhoto(Data([1]), id: "p1", n: 2)
        let copiedAgain = try await community.copyEventPhoto(from: "e1", to: "e2")
        XCTAssertEqual(again, sent)
        XCTAssertEqual(copiedAgain, copied)
    }

    /// Only "already there" is sent: a refusal still throws from every send, and an Event with no id of its own
    /// can't be a retry, so its 409 throws too.
    func testARefusedSendStillThrows() async {
        let refused = FakeServer.Answer(status: 403, body: #"{"code":"42501","message":"new row violates row-level security policy"}"#)
        for path in ["club_events", "polls", "object/event-images", "object/copy"] { server.answers[path] = refused }
        let why = "new row violates row-level security policy"
        await XCTAssertThrowsStatus(403, message: why) {
            try await self.community.addPost(NewPostInput(id: "p1", words: "Burger night", imageURL: nil, aspect: nil))
        }
        await XCTAssertThrowsStatus(403, message: why) {
            try await self.community.addEvents([NewEventInput(id: "e1", title: "T", eventDate: "2026-11-30", startTime: "19:00", location: "L")])
        }
        await XCTAssertThrowsStatus(403, message: why) { try await self.community.addPoll(post: "p1", choices: ["Yes", "No"], days: 1) }
        await XCTAssertThrowsStatus(403, message: why) { _ = try await self.community.uploadEventPhoto(Data([1]), id: "p1") }
        await XCTAssertThrowsStatus(403, message: why) { _ = try await self.community.copyEventPhoto(from: "e1", to: "e2") }
        server.answers["club_events"] = .init(status: 409, body: #"{"code":"23503","message":"insert or update on table \"club_events\" violates foreign key constraint"}"#)
        await XCTAssertThrowsStatus(409, message: "insert or update on table \"club_events\" violates foreign key constraint") {
            try await self.community.addEvents([NewEventInput(title: "T", eventDate: "2026-11-30", startTime: "19:00", location: "L")])
        }
    }

    /// The first photo keeps the name one photo always had; the rest are numbered, as claim_submit accepts.
    func testAPostsPhotosAreNamedForThePost() {
        XCTAssertEqual(CommunityAPI.photoName(id: "p1", n: 1), "p1.jpg")
        XCTAssertEqual(CommunityAPI.photoName(id: "p1", n: 2), "p1-2.jpg")
        XCTAssertEqual(CommunityAPI.photoName(id: "p1", n: 10), "p1-10.jpg")
    }

    func testDecliningAPostSaysWhy() async throws {
        try await community.declinePost("p1", reason: .wrongWhen)
        XCTAssertEqual(last.httpMethod, "PATCH")
        XCTAssertEqual(last.url!.absoluteString, "\(rest)/club_events?id=eq.p1")
        XCTAssertEqual(lastBody, ["status": "rejected", "review_reason": "wrong_when"])
        XCTAssertEqual(last.value(forHTTPHeaderField: "Prefer"), "return=minimal")
    }

    // MARK: - Helper

    private func XCTAssertThrowsStatus(_ status: Int, message: String, file: StaticString = #filePath,
                                       line: UInt = #line, _ call: () async throws -> Void) async {
        do {
            try await call()
            XCTFail("no error", file: file, line: line)
        } catch let error as SupabaseError {
            XCTAssertEqual(error.status, status, file: file, line: line)
            XCTAssertEqual(error.message, message, file: file, line: line)
        } catch {
            XCTFail("\(error)", file: file, line: line)
        }
    }
}
