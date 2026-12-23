//
//  PollTests.swift
//  BlockPartyTests — Polls (BP app backlog 95): how a post's poll reads off the feed, what its card says under the
//  choices, what New post sends, and a vote's answer kept for the session.
//

import XCTest
@testable import BlockParty

@MainActor
final class PollTests: XCTestCase {
    private func post(_ poll: String) throws -> TownPost {
        let json = """
        [{"id": "p1", "kind": "post", "title": "Which day works for a block cleanup?", "created_at": "2026-12-22T15:00:00+00:00",
          "leaves_at": "2026-12-29T15:00:00+00:00",
          "poster": {"id": "u1", "name": "Sam Rivera"\(poll.isEmpty ? "" : ", \"poll\": \(poll)")}}]
        """
        guard case .post(let post) = try XCTUnwrap(CommunityAPI.townFeedLines(from: Data(json.utf8)).first) else {
            throw XCTSkip("not a post")
        }
        return post
    }

    func testAPostsPollReadsOffTheFeedWithItsCountsOnlyWhenSent() throws {
        let before = try XCTUnwrap(post(#"{"choices": ["Saturday morning", "Sunday"], "ends_at": "2026-12-25T15:00:00.123456+00:00"}"#).poll)
        XCTAssertEqual(before.choices, ["Saturday morning", "Sunday"])
        XCTAssertNil(before.mine)
        XCTAssertNil(before.votes)
        let after = try XCTUnwrap(post(#"{"choices": ["A", "B", "C"], "ends_at": "2026-12-25T15:00:00+00:00", "mine": 1, "votes": [13, 8, 3]}"#).poll)
        XCTAssertEqual(after.mine, 1)
        XCTAssertEqual(after.votes, [13, 8, 3])
        XCTAssertEqual(after.percents, [54, 33, 13])
    }

    func testAPlainPostHasNoPollAndABadPollNeverHidesThePost() throws {
        XCTAssertNil(try post("").poll)
        XCTAssertNil(try post(#"{"choices": ["Only one"], "ends_at": "2026-12-25T15:00:00+00:00"}"#).poll)
        XCTAssertNil(try post(#"{"choices": ["A", "B"]}"#).poll)
        // Counts that don't match the choices are left out, not drawn wrong.
        XCTAssertNil(try post(#"{"choices": ["A", "B"], "ends_at": "2026-12-25T15:00:00+00:00", "votes": [1]}"#).poll?.votes)
    }

    func testTheLineUnderTheChoices() {
        let now = Date(timeIntervalSince1970: 1_000_000)
        let ends = now.addingTimeInterval(2 * 86_400 + 3_600)
        XCTAssertEqual(TownPoll(choices: ["A", "B"], endsAt: ends).tally(now), "2 days left")
        XCTAssertEqual(TownPoll(choices: ["A", "B"], endsAt: ends, mine: 0, votes: [14, 10]).tally(now), "24 votes · 2 days left")
        XCTAssertEqual(TownPoll(choices: ["A", "B"], endsAt: ends, mine: 0, votes: [1, 0]).tally(now), "1 vote · 2 days left")
        XCTAssertEqual(TownPoll(choices: ["A", "B"], endsAt: now, votes: [3, 4]).tally(now), "7 votes · Final results")
        XCTAssertEqual(TownPoll.left(3 * 86_400 - 90), "3 days left", "a new 3-day poll")
        XCTAssertEqual(TownPoll.left(86_400), "1 day left")
        XCTAssertEqual(TownPoll.left(36 * 3_600 - 60), "1 day left")
        XCTAssertEqual(TownPoll.left(5 * 3_600 + 59 * 60), "6 hours left")
        XCTAssertEqual(TownPoll.left(3_600), "1 hour left")
        XCTAssertEqual(TownPoll.left(59 * 60), "59 minutes left")
        XCTAssertEqual(TownPoll.left(20), "1 minute left")
        XCTAssertEqual(TownPoll(choices: ["A", "B"], endsAt: ends, votes: [0, 0]).percents, [0, 0])
    }

    func testPostLightsWithAQuestionAndTwoChoices() {
        var draft = NewPostDraft()
        draft.poll = PollDraft()
        XCTAssertFalse(draft.ready(photo: false))
        draft.words = "Best pizza in St. Joseph?"
        draft.poll?.choices = ["Bad Habit", "  "]
        XCTAssertFalse(draft.ready(photo: true), "a photo doesn't stand in for a choice")
        draft.poll?.choices = ["Bad Habit", "bad habit "]
        XCTAssertFalse(draft.ready(photo: false), "the same choice twice is one")
        draft.poll?.choices = [" Bad Habit ", "", "Kay's Kitchen"]
        XCTAssertTrue(draft.ready(photo: false))
        XCTAssertEqual(draft.poll?.kept, ["Bad Habit", "Kay's Kitchen"])
    }

    func testLengthsAndChoices() {
        XCTAssertEqual(TownPoll.lengths.map(PollDraft.length), ["1 day", "3 days", "1 week"])
        XCTAssertEqual(PollDraft().days, 3)
        var poll = PollDraft()
        poll.choices += ["C", "D", "E"]
        XCTAssertTrue(poll.canAdd)
        poll.choices.append("F")
        XCTAssertFalse(poll.canAdd, "6 at most")
        poll.choices = ["x" + String(repeating: "y", count: 100), "B"]
        XCTAssertEqual(poll.kept.first?.count, TownPoll.choiceLimit)
    }

    func testAVotesAnswerIsKeptForThePostAndAFailedOneLeavesTheChoices() async {
        let votes = PollVotes()
        let given = TownPoll(choices: ["A", "B"], endsAt: .distantFuture)
        let went = await votes.vote("p1", choice: 1) { _, choice in
            TownPoll(choices: ["A", "B"], endsAt: .distantFuture, mine: choice, votes: [2, 3])
        }
        XCTAssertTrue(went)
        XCTAssertEqual(votes.poll("p1", given: given).mine, 1)
        XCTAssertEqual(votes.poll("p1", given: given).votes, [2, 3])
        let failed = await votes.vote("p2", choice: 0) { _, _ in throw URLError(.notConnectedToInternet) }
        XCTAssertFalse(failed)
        XCTAssertEqual(votes.poll("p2", given: given), given)
        XCTAssertTrue(votes.sending.isEmpty)
        XCTAssertTrue(votes.picked.isEmpty, "a failed vote's check goes")
    }

    func testTheCheckShowsAtTheTapAndAFresherReadBringsNewCounts() async {
        let votes = PollVotes()
        let given = TownPoll(choices: ["A", "B"], endsAt: .distantFuture)
        let went = await votes.vote("p1", choice: 0) { post, choice in
            let picked = await MainActor.run { votes.picked[post] }
            XCTAssertEqual(picked, choice, "the check shows while the vote is on its way")
            return TownPoll(choices: ["A", "B"], endsAt: .distantFuture, mine: choice, votes: [1, 0])
        }
        XCTAssertTrue(went)
        XCTAssertNil(votes.picked["p1"])
        let refreshed = TownPoll(choices: ["A", "B"], endsAt: .distantFuture, mine: 0, votes: [4, 2])
        XCTAssertEqual(votes.poll("p1", given: refreshed).votes, [4, 2], "a refresh after your vote wins")
        XCTAssertEqual(votes.poll("p1", given: given).votes, [1, 0], "an older read before your vote doesn't")
    }
}
