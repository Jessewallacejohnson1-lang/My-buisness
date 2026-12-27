//
//  PageNoteTests.swift
//  BlockPartyTests — a page that did not load, or has nothing, at its interface (BP app codebase-health-5 08):
//  nothing kept is loading; failed with nothing kept is Couldn't load, and Try again runs the read; empty is the
//  empty words; failed over a kept list keeps the list; reading again by itself backs off on a fake clock.
//

import XCTest
@testable import BlockParty

@MainActor
final class PageNoteTests: XCTestCase {
    func testNothingKeptIsLoading() {
        XCTAssertEqual(ReadShow.of(kept: nil, failed: false), .loading)
    }

    func testFailedWithNothingKeptIsCouldNotLoadAndTryAgainReads() async {
        XCTAssertEqual(ReadShow.of(kept: nil, failed: true), .failed)
        var reads = 0
        let note = PageNote.failed { reads += 1 }
        XCTAssertEqual(note.title, "Couldn’t load")
        XCTAssertEqual(note.line, "Check your connection and try again.")
        XCTAssertEqual(note.button, "Try again")
        await note.action?()
        XCTAssertEqual(reads, 1)
    }

    func testEmptyIsTheEmptyWords() {
        XCTAssertEqual(ReadShow.of(kept: false, failed: false), .empty)
        // A failed read over a page already read empty: nothing is kept, so it says it did not load.
        XCTAssertEqual(ReadShow.of(kept: false, failed: true), .failed)
        XCTAssertEqual(PageNoteCopy.noResults(" zzqxv "), "No results for “zzqxv”")
        XCTAssertEqual(PageNoteCopy.nothingPlanned, "Nothing planned")
    }

    func testFailedOverAKeptListKeepsTheList() {
        XCTAssertEqual(ReadShow.of(kept: true, failed: true), .shown)
        XCTAssertEqual(ReadShow.of(kept: true, failed: false), .shown)
    }

    func testReadingAgainBacksOffOnAFakeClock() async {
        var waits: [Duration] = []
        var reads = 0
        await ReadRetry.run(tries: 6, read: { reads += 1 }, sleep: { waits.append($0) })
        XCTAssertEqual(waits, [2, 4, 8, 15, 15, 15].map { .seconds($0) })
        XCTAssertEqual(reads, 6)
    }

    func testReadingAgainGoesOnFromTheReadsAlreadyMade() async {
        var waits: [Duration] = []
        await ReadRetry.run(tries: 2, from: 2, read: {}, sleep: { waits.append($0) })
        XCTAssertEqual(waits, [8, 15].map { .seconds($0) })
    }

    func testReadingAgainStopsWhenThePageLeaves() async {
        var reads = 0
        var sleeps = 0
        await ReadRetry.run(read: { reads += 1 }, sleep: { _ in
            sleeps += 1
            if sleeps == 3 { throw CancellationError() }
        })
        XCTAssertEqual(reads, 2)
    }
}
