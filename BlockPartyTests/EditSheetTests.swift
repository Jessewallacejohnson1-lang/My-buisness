//
//  EditSheetTests.swift
//  BlockPartyTests — the one edit sheet shell (BP app codebase-health-5 10): a second Save while saving does nothing; a
//  change holds the swipe and the X asks; a failed save keeps the sheet open with its reason.
//

import XCTest
@testable import BlockParty

@MainActor
final class EditSheetTests: XCTestCase {
    func testASecondSaveWhileSavingDoesNothing() async {
        let shell = EditSheetSave()
        var runs = 0
        var letGo: CheckedContinuation<Void, Never>?
        let first = Task {
            await shell.save {
                runs += 1
                await withCheckedContinuation { letGo = $0 }
            }
        }
        while letGo == nil { await Task.yield() }
        XCTAssertTrue(shell.saving)
        XCTAssertTrue(EditSheetSave.blocksSwipe(changed: false, saving: shell.saving), "mid-save the swipe is held")
        let second = await shell.save { runs += 1 }
        XCTAssertFalse(second, "the tap while saving is dropped")
        var closed = false
        shell.close(changed: false) { closed = true }
        XCTAssertFalse(closed, "the X does nothing mid-save")
        letGo?.resume()
        let saved = await first.value
        XCTAssertTrue(saved)
        XCTAssertEqual(runs, 1)
        XCTAssertFalse(shell.saving)
    }

    func testAChangeHoldsTheSwipeAndTheXAsks() {
        let shell = EditSheetSave()
        XCTAssertFalse(EditSheetSave.blocksSwipe(changed: false, saving: false), "nothing to lose: the swipe closes it")
        XCTAssertTrue(EditSheetSave.blocksSwipe(changed: true, saving: false))
        var closed = false
        shell.close(changed: false) { closed = true }
        XCTAssertTrue(closed, "no change: it closes at once")
        XCTAssertFalse(shell.asking)
        closed = false
        shell.close(changed: true) { closed = true }
        XCTAssertFalse(closed)
        XCTAssertTrue(shell.asking, "a change asks Discard? first")
    }

    func testAFailedSaveKeepsTheSheetOpenWithTheReason() async {
        let shell = EditSheetSave()
        var closed = false
        let saved = await shell.save {
            try Self.refuse()
            closed = true
        }
        XCTAssertFalse(saved)
        XCTAssertFalse(closed, "nothing after the refusal ran: the sheet stays")
        XCTAssertEqual(shell.reason, "Keep it kind.")
        XCTAssertEqual(shell.failures, 1, "the check shakes once")
        XCTAssertFalse(shell.saving, "the check comes back to try again")
        let again = await shell.save {}
        XCTAssertTrue(again)
        XCTAssertNil(shell.reason)
    }

    private static func refuse() throws { throw EditSheetRefused(reason: "Keep it kind.") }

    /// Every sheet asks in New post's own words.
    func testDiscardIsNewPostsQuestion() {
        XCTAssertEqual(EditSheetDiscard.post.title, NewPostCopy.discard)
        XCTAssertEqual(EditSheetDiscard.changes.why, PostEditCopy.discardWhy)
    }
}
