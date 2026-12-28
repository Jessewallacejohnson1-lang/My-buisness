//
//  ReviewQueueTests.swift
//  The admin Review queue: each item's words and why it waits (BP app launch-ready 07), how its reads
//  decode, its decline reasons (ADR-021), and how a decision takes its row out and a failed write puts it back.
//

import XCTest
@testable import BlockParty

final class ReviewQueueTests: XCTestCase {

    func testWhenIsTheDayTheTimeThenWhere() {
        XCTAssertEqual(ReviewRow.when(eventDate: "2026-11-09", startTime: "5:30 PM", allDay: false,
                                      location: "Episcopal House of Prayer"),
                       "Mon, Nov 9 · 5:30 PM · Episcopal House of Prayer")
        XCTAssertEqual(ReviewRow.when(eventDate: "2026-11-09", startTime: nil, allDay: true, location: "610 County Rd 2"),
                       "Mon, Nov 9 · All day · 610 County Rd 2")
        // An everyday post has no day: only where, when it says.
        XCTAssertEqual(ReviewRow.when(eventDate: nil, startTime: nil, allDay: false, location: "Klinefelter Park"),
                       "Klinefelter Park")
        XCTAssertEqual(ReviewRow.when(eventDate: nil, startTime: nil, allDay: false, location: ""), "")
    }

    /// The instant check stamps `checked_at` when it was asked; a found Event's top line already says why.
    func testHeldTagSaysWhyItWaits() {
        XCTAssertEqual(ReviewRow.heldTag(found: false, checkedAt: "2026-11-07T19:00:00+00:00"), "Held: the check didn't answer")
        XCTAssertEqual(ReviewRow.heldTag(found: false, checkedAt: nil), "Held: not checked")
        XCTAssertNil(ReviewRow.heldTag(found: true, checkedAt: nil))
    }

    func testReportTagSaysWhenAndWhy() {
        XCTAssertEqual(ReviewRow.reportTag(reasons: ["wrong_info"], reports: 1, firstAt: "2026-10-26T14:00:00+00:00"),
                       "Reported Oct 26: Wrong info")
        // Late evening in town is still that day, though it is the next in UTC.
        XCTAssertEqual(ReviewRow.reportTag(reasons: ["wrong_info"], reports: 1, firstAt: "2026-10-27T03:30:00+00:00"),
                       "Reported Oct 26: Wrong info")
        XCTAssertEqual(ReviewRow.reportTag(reasons: ["scam", "wrong_info"], reports: 3, firstAt: "2026-10-26T14:00:00+00:00"),
                       "3 reports: Scam, fraud or spam, Wrong info")
        XCTAssertEqual(ReviewRow.reportTag(reasons: ["wrong_info"], reports: 1, firstAt: nil), "Reported: Wrong info")
    }

    func testAgeIsHowLongAgoOrWhenFound() {
        let now = DateHelpers.timestamp("2026-11-07T21:00:00+00:00")!
        XCTAssertEqual(ReviewRow.age(createdAt: "2026-11-07T19:00:00+00:00", found: false, now: now), "2h")
        XCTAssertEqual(ReviewRow.age(createdAt: "2026-11-07T13:00:00+00:00", found: true, now: now), "found today")
        XCTAssertEqual(ReviewRow.age(createdAt: "2026-10-19T17:00:00+00:00", found: true, now: now), "found Oct 19")
        XCTAssertNil(ReviewRow.age(createdAt: nil, found: true, now: now))
    }

    /// `list_held` as the server sends it: an Event opens its page, an everyday post (no date) still comes
    /// through with its words and poster, and a deleted poster is no poster.
    @MainActor func testHeldItemsDecodeEvenWithoutADate() throws {
        let json = """
        [{"id": "e1", "kind": "event", "checked_at": "2026-11-07T19:00:00+00:00",
          "card": {"id": "e1", "title": "Bingo night", "event_date": "2026-11-10", "start_time": "6:30 PM",
                   "location": "Sal's", "description": "Bring a friend", "going_count": 0,
                   "created_at": "2026-11-07T19:00:00+00:00", "image_url": null, "source_name": null},
          "poster": {"id": "u1", "name": "Maya", "photo": null, "tagged": []}},
         {"id": "p1", "kind": "post", "checked_at": null,
          "card": {"id": "p1", "title": "Lost cat", "event_date": null, "going_count": 0,
                   "created_at": "2026-11-07T17:00:00+00:00",
                   "image_url": "https://lxdgwhvqjqmqliobwjpi.supabase.co/storage/v1/object/public/event-images/u1/a.jpg"},
          "poster": null}]
        """
        let rows = try Supabase.decode(Data(json.utf8), as: [PendingPost].self)
        XCTAssertEqual(rows.map(\.id), ["e1", "p1"])
        XCTAssertEqual(rows[0].card.event?.title, "Bingo night")
        XCTAssertEqual(rows[0].card.description, "Bring a friend")
        XCTAssertEqual(rows[0].poster?.name, "Maya")
        XCTAssertNotNil(rows[0].checkedAt)
        XCTAssertEqual(rows[1].kind, .post)
        XCTAssertNil(rows[1].card.event, "a post has no day, so no Event page")
        XCTAssertEqual(rows[1].card.picture?.lastPathComponent, "a.jpg")
        XCTAssertNil(rows[1].poster)
    }

    func testAReportedEventDecodesItsCardAndPoster() throws {
        let json = """
        [{"event_id": "e1", "title": "Craft fair", "event_date": "2026-11-09", "reasons": ["wrong_info"], "reports": 1,
          "first_at": "2026-10-26T14:00:00+00:00",
          "card": {"id": "e1", "title": "Craft fair", "event_date": "2026-11-09", "going_count": 4,
                   "created_at": "2026-10-19T17:00:00+00:00", "description": "Local makers",
                   "source_name": "CSB SJU Campus Events"},
          "poster": null}]
        """
        let report = try XCTUnwrap(Supabase.decode(Data(json.utf8), as: [ReportedEvent].self).first)
        XCTAssertEqual(report.tag, "Reported Oct 26: Wrong info")
        XCTAssertEqual(report.card.description, "Local makers")
        XCTAssertEqual(report.card.found, true)
        XCTAssertEqual(report.card.event?.goingCount, 4)
    }

    /// Backlog 26: the notes the post check kept come with the report, quoted on their own lines; a server from
    /// before the notes sends none, and the row shows none.
    func testAReportedEventDecodesItsKeptNotesAndQuotesThem() throws {
        let json = """
        [{"event_id": "e1", "title": "Chi Kung", "event_date": "2026-11-16", "reasons": ["wrong_info"], "reports": 2,
          "card": {"id": "e1", "title": "Chi Kung", "event_date": "2026-11-16"}, "poster": null,
          "notes": ["Starts at 6 now", "Wrong room"]},
         {"event_id": "e2", "title": "Fair", "event_date": "2026-11-16", "reasons": ["scam"], "reports": 1,
          "card": {"id": "e2", "title": "Fair", "event_date": "2026-11-16"}, "poster": null}]
        """
        let reports = try Supabase.decode(Data(json.utf8), as: [ReportedEvent].self)
        XCTAssertEqual(reports.map(\.notes), [["Starts at 6 now", "Wrong room"], nil])
        XCTAssertEqual(ReviewRow.quoted("Starts at 6 now"), "\u{201C}Starts at 6 now\u{201D}")
    }

    /// Backlog 29: a post edited after its report brings the words and Place that were reported; the row says
    /// "Reported as" with them. One never edited, or from a server before this, brings neither and shows nothing.
    func testAnEditedReportShowsWhatWasReported() throws {
        let json = """
        [{"event_id": "p1", "title": "Farmers market", "event_date": null, "reasons": ["scam"], "reports": 2,
          "card": {"id": "p1", "title": "Farmers market"}, "poster": {"name": "Avery", "photo": null},
          "was_title": "BUY CHEAP FOLLOWERS NOW", "was_place": "Centennial Park"},
         {"event_id": "p2", "title": "Porch lights", "event_date": null, "reasons": ["scam"], "reports": 1,
          "card": {"id": "p2", "title": "Porch lights"}, "poster": null, "was_title": "", "was_place": null},
         {"event_id": "p3", "title": "Plain", "event_date": null, "reasons": ["scam"], "reports": 1,
          "card": {"id": "p3", "title": "Plain"}, "poster": null}]
        """
        let reports = try Supabase.decode(Data(json.utf8), as: [ReportedEvent].self)
        XCTAssertEqual(reports.map(\.reportedAs),
                       ["\u{201C}BUY CHEAP FOLLOWERS NOW\u{201D} · Centennial Park", "Photo", nil])
    }

    /// Break-it 16 and 56: a waiting Group's row reads its photo, Kind and starter off `list_held_groups`, which
    /// names a starter the reviewer can't find too, so the app asks nothing else about them; it never names the
    /// Group twice; its tag says the Kind; its page opens on what the row holds, still waiting.
    @MainActor func testAWaitingGroupShowsItsStarterPhotoAndKind() async throws {
        let server = FakeServer(), model = ModerationModel()
        server.answers["rpc/list_held_groups"] = .init(body: """
            [{"id": "g1", "submitted_by": "u1", "status": "pending", "name": "Thursday Book Club", "host": null,
              "schedule": null, "location": null, "vibe": null, "description": "One book a month.",
              "expectations": null, "created_at": "2026-11-07T16:00:00+00:00",
              "image_url": "https://example.com/books.jpg", "kind": "Book club", "kind2": "Making friends",
              "private": true, "starter": {"name": "Sam", "photo": "https://example.com/sam.jpg"}},
             {"id": "g2", "submitted_by": "u2", "status": "pending", "name": "Knitters", "host": null,
              "schedule": null, "location": null, "vibe": null, "description": null, "expectations": null,
              "created_at": "2026-11-06T16:00:00+00:00", "image_url": null, "kind": null, "kind2": null,
              "private": false, "starter": null}]
            """)
        await model.load(CommunityAPI(Supabase(auth: FakeTokenProvider(), send: server.send)))

        let club = try XCTUnwrap(model.clubs.first)
        XCTAssertEqual(club.imageUrl, "https://example.com/books.jpg")
        XCTAssertEqual(model.clubs.map(\.starter),
                       [ReviewPoster(name: "Sam", photo: "https://example.com/sam.jpg"), nil], "a gone account has none")
        let asked = server.requests.compactMap { $0.url?.path }
        XCTAssertFalse(asked.contains { $0.hasSuffix("/clubs") || $0.contains("get_neighbor") },
                       "the one read names the starter: \(asked)")
        XCTAssertEqual(ReviewRow.groupTag(kind: club.kind), "New group · Book club")
        XCTAssertEqual(ReviewRow.groupTag(kind: nil), "New group")
        XCTAssertEqual(ReviewRow.groupTag(kind: ""), "New group")

        let group = club.group
        XCTAssertEqual(group.name, "Thursday Book Club")
        XCTAssertEqual(group.about, "One book a month.")
        XCTAssertEqual([group.kind, group.kind2], ["Book club", "Making friends"])
        XCTAssertEqual(group.imageUrl?.absoluteString, "https://example.com/books.jpg")
        XCTAssertEqual(group.status, .pending)
        XCTAssertTrue(group.isPrivate)
        XCTAssertFalse(group.joined, "nothing to join or leave from the queue")
    }

    /// The database's check constraint accepts exactly these values.
    func testDeclineReasonsMatchTheDatabase() {
        XCTAssertEqual(DeclineReason.allCases.map(\.rawValue),
                       ["not_event", "wrong_when", "wrong_place", "wrong_title", "other"])
    }

    // MARK: - Deciding: the row leaves at once and a failed write puts it back

    @MainActor private func post(_ id: String) -> PendingPost {
        PendingPost(id: id, kind: .post, checkedAt: nil, card: ReviewCard(title: id), poster: nil)
    }

    /// The queue on the fake server, with every write (a PATCH) held on `gate` until it opens.
    @MainActor private func queue(_ server: FakeServer, _ gate: WriteGate) -> CommunityAPI {
        let send = Supabase.Send { @MainActor request in
            if request.httpMethod == "PATCH" { await gate.wait() }
            return try await server.send.run(request)
        }
        return CommunityAPI(Supabase(auth: FakeTokenProvider(), send: send))
    }

    /// Waits up to 1 s for the row's shake: it is counted in the put-back animation's completion.
    @MainActor private func shakeCount(_ model: ModerationModel, _ id: String) async -> Int? {
        let end = Date().addingTimeInterval(1)
        while model.rollbacks[id] == nil, Date() < end { try? await Task.sleep(for: .milliseconds(20)) }
        return model.rollbacks[id]
    }

    /// While its write is out a post stays gone: a second tap sends nothing and a reload leaves it out. The
    /// write landing keeps it gone.
    @MainActor func testADecidedPostStaysGoneWhileItsWriteIsOut() async {
        let server = FakeServer(), gate = WriteGate(), model = ModerationModel()
        server.answers["rpc/list_held"] = .init(body: """
            [{"id": "a", "kind": "post", "checked_at": null, "card": {"title": "a"}, "poster": null},
             {"id": "b", "kind": "post", "checked_at": null, "card": {"title": "b"}, "poster": null},
             {"id": "c", "kind": "post", "checked_at": null, "card": {"title": "c"}, "poster": null}]
            """)
        let api = queue(server, gate)
        model.posts = [post("a"), post("b"), post("c")]

        let deciding = Task { await model.decidePost(api, post("b"), reason: nil) }
        while gate.held == 0 { await Task.yield() }
        XCTAssertEqual(model.posts.map(\.id), ["a", "c"], "gone at once")

        await model.decidePost(api, post("b"), reason: .other)
        XCTAssertEqual(gate.held, 1, "a second tap sends nothing")
        await model.load(api)
        XCTAssertEqual(model.posts.map(\.id), ["a", "c"], "a reload leaves it out")

        gate.open()
        await deciding.value
        XCTAssertEqual(model.posts.map(\.id), ["a", "c"])
        XCTAssertNil(model.rollbacks["b"])
    }

    @MainActor func testAPostWhoseWriteFailsComesBackWhereItWas() async {
        let server = FakeServer(), model = ModerationModel()
        server.failure = SupabaseError(message: "down", status: 500)
        model.posts = [post("a"), post("b"), post("c")]

        await model.decidePost(CommunityAPI(Supabase(auth: FakeTokenProvider(), send: server.send)), post("b"), reason: .wrongWhen)
        XCTAssertEqual(model.posts.map(\.id), ["a", "b", "c"])
        // The shake waits on the animation's completion, which a model with no view may never get.
        if let shakes = await shakeCount(model, "b") { XCTAssertEqual(shakes, 1, "one shake") }
    }

    /// A group matched by its id, the same as a post: gone while out, its reload left out, kept gone after.
    @MainActor func testADecidedGroupStaysGoneWhileItsWriteIsOut() async {
        let server = FakeServer(), gate = WriteGate(), model = ModerationModel()
        server.answers["rpc/list_held_groups"] = .init(body: """
            [{"id": "x", "status": "pending", "name": "Chess", "created_at": ""},
             {"id": "y", "status": "pending", "name": "Knitting", "created_at": ""},
             {"id": "z", "status": "pending", "name": "Running", "created_at": ""}]
            """)
        let api = queue(server, gate)
        model.clubs = [ClubRow(id: "x", name: "Chess"), ClubRow(id: "y", name: "Knitting"), ClubRow(id: "z", name: "Running")]

        let deciding = Task { await model.decideClub(api, ClubRow(id: "y", name: "Knitting"), approve: true) }
        while gate.held == 0 { await Task.yield() }
        XCTAssertEqual(model.clubs.map(\.id), ["x", "z"], "gone at once")

        await model.decideClub(api, ClubRow(id: "y", name: "Knitting"), approve: false)
        XCTAssertEqual(gate.held, 1, "a second tap sends nothing")
        await model.load(api)
        XCTAssertEqual(model.clubs.map(\.id), ["x", "z"], "a reload leaves it out")

        gate.open()
        await deciding.value
        XCTAssertEqual(model.clubs.map(\.id), ["x", "z"])
        XCTAssertNil(model.rollbacks["y"])
    }

    @MainActor func testAGroupWhoseWriteFailsComesBackWhereItWas() async {
        let server = FakeServer(), model = ModerationModel()
        server.failure = SupabaseError(message: "down", status: 500)
        model.clubs = [ClubRow(id: "x", name: "Chess"), ClubRow(id: "y", name: "Knitting"), ClubRow(id: "z", name: "Running")]

        await model.decideClub(CommunityAPI(Supabase(auth: FakeTokenProvider(), send: server.send)), ClubRow(id: "y", name: "Knitting"), approve: true)
        XCTAssertEqual(model.clubs.map(\.id), ["x", "y", "z"])
        if let shakes = await shakeCount(model, "y") { XCTAssertEqual(shakes, 1, "one shake") }
    }

    /// A reported person (launch-ready 38) decodes as `get_person_reports` answers, one row a person.
    func testAReportedPersonDecodes() throws {
        let rows = try Supabase.decode(Data(#"""
            [{"person_id": "p1", "name": "Avery Test", "avatar_url": "https://x/a.jpg", "bio": null,
              "reasons": ["bullying", "nudity"], "reports": 2, "first_at": "2026-12-15T16:00:00+00:00"}]
            """#.utf8), as: [ReportedPerson].self)
        XCTAssertEqual(rows, [ReportedPerson(personId: "p1", name: "Avery Test", avatarUrl: "https://x/a.jpg", bio: nil,
                                             reasons: ["bullying", "nudity"], reports: 2,
                                             firstAt: "2026-12-15T16:00:00+00:00")])
        XCTAssertEqual(rows[0].id, "p1")
    }

    /// Remove sends the person and `p_remove`; the row leaves at once.
    @MainActor func testRemovingAPersonsPhotoSendsThePersonAndLeaves() async throws {
        let server = FakeServer(), model = ModerationModel()
        let avery = ReportedPerson(personId: "p1", name: "Avery", avatarUrl: nil, bio: nil, reasons: ["bullying"],
                                   reports: 1, firstAt: nil)
        model.people = [avery]

        await model.decidePerson(CommunityAPI(Supabase(auth: FakeTokenProvider(), send: server.send)), avery, remove: true)
        XCTAssertEqual(model.people, [])
        XCTAssertEqual(server.requests.last?.url?.path.hasSuffix("rpc/settle_person_report"), true)
        let sent = try XCTUnwrap(server.lastBody as? [String: Any])
        XCTAssertEqual(sent["p_person"] as? String, "p1")
        XCTAssertEqual(sent["p_remove"] as? Bool, true)
    }

    @MainActor func testAPersonWhoseWriteFailsComesBack() async {
        let server = FakeServer(), model = ModerationModel()
        server.failure = SupabaseError(message: "down", status: 500)
        let avery = ReportedPerson(personId: "p1", name: "Avery", avatarUrl: nil, bio: nil, reasons: ["bullying"],
                                   reports: 1, firstAt: nil)
        model.people = [avery]

        await model.decidePerson(CommunityAPI(Supabase(auth: FakeTokenProvider(), send: server.send)), avery, remove: false)
        XCTAssertEqual(model.people, [avery])
    }
}

/// Holds each write that waits on it until `open`.
@MainActor
private final class WriteGate {
    private var waiting: [CheckedContinuation<Void, Never>] = []
    var held: Int { waiting.count }

    func wait() async { await withCheckedContinuation { waiting.append($0) } }

    func open() {
        waiting.forEach { $0.resume() }
        waiting = []
    }
}

/// A pending group with only what these tests read.
private extension ClubRow {
    @MainActor init(id: String, name: String) {
        self.init(id: id, submittedBy: nil, status: .pending, name: name, host: nil, schedule: nil, location: nil, vibe: nil,
                  description: nil, expectations: nil, createdAt: "")
    }
}
