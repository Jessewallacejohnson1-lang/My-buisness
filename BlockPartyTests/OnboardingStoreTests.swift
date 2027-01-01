//
//  OnboardingStoreTests.swift
//  BlockPartyTests — onboarding's place in the flow (BP app onboarding 16): the steps' order,
//  resuming on relaunch, finishing for good, and the server's stamp only taken on the Welcome.
//

import XCTest
@testable import BlockParty

@MainActor
final class OnboardingStoreTests: XCTestCase {
    private var defaults: UserDefaults!

    override func setUp() {
        defaults = UserDefaults(suiteName: "OnboardingStoreTests")!
        defaults.removePersistentDomain(forName: "OnboardingStoreTests")
    }

    func testStartsOnWelcomeAndWalksTheStepsWithDashesFromInterests() {
        let store = OnboardingStore(defaults: defaults)
        XCTAssertEqual(store.step, .welcome)
        XCTAssertEqual(store.barIndex, 0)
        var indexes: [Int] = []
        while store.step != .alerts { store.next(); indexes.append(store.barIndex) }
        XCTAssertEqual(indexes, [0, 0, 0, 0, 0, 0, 0, 0, 1, 2, 3, 4, 5, 6],
                       "the typed pages, the kids page (75) and Photo have no dashes (onboarding 73)")
        XCTAssertEqual(store.barTotal, 6, "Phone and Code wait for phone sign-in (onboarding 24); the dashes start at Interests (73); Schools after Follow 3 (61); the alerts ask last (notifications 05)")
        XCTAssertEqual(store.step, .alerts)
        XCTAssertFalse(store.finished)
        store.answeredAlerts()
        XCTAssertTrue(store.finished)
    }

    /// Next takes no tap while a step slides in, so a fast double tap answers one step only (BP app break-it 17).
    func testTheSlideLockIsShutForTheSlideAndOpensWhenItEnds() {
        var lock = SlideLock()
        let tap = Date(timeIntervalSinceReferenceDate: 1_000)
        XCTAssertTrue(lock.open(at: tap), "shut before any step moved")
        lock.shut(from: tap)
        XCTAssertFalse(lock.open(at: tap), "the same tap's twin got through")
        // A slow phone starts the slide late: still shut past the slide's own length till it says it ended.
        XCTAssertFalse(lock.open(at: tap.addingTimeInterval(0.6)), "a slow phone's second tap got through")
        lock.ended(tap, length: 0.34)
        XCTAssertFalse(lock.open(at: tap.addingTimeInterval(0.3)), "a double tap's second tap got through")
        XCTAssertTrue(lock.open(at: tap.addingTimeInterval(0.34)), "still shut once the slide has ended")
        // A later move shuts it again, and the first slide's end doesn't open it.
        let later = tap.addingTimeInterval(1)
        lock.shut(from: later)
        lock.ended(tap, length: 0.34)
        XCTAssertFalse(lock.open(at: later.addingTimeInterval(0.6)), "an older slide's end opened it")
        XCTAssertTrue(lock.open(at: later.addingTimeInterval(SlideLock.limit)), "shut for good when no end came")
    }

    func testBackGoesToThePreviousStepAndStopsAtTheFirstQuestion() {
        let store = OnboardingStore(defaults: defaults)
        for _ in 0..<4 { store.next() }   // Welcome, the typed welcome, name, color
        XCTAssertEqual(store.step, .event)
        store.back()
        XCTAssertEqual(store.step, .color)
        XCTAssertFalse(store.forward)
        store.back()
        XCTAssertEqual(store.step, .name)
        XCTAssertEqual(store.firstQuestion, .name, "the typed welcome asks nothing (onboarding 73)")
        store.back()
        XCTAssertEqual(store.step, .name, "the first question's back is the flow's sign-out, not a step, so nobody goes back to the typed welcome (launch-ready 25, onboarding 73)")
    }

    func testRelaunchResumesOnTheSameStep() {
        let store = OnboardingStore(defaults: defaults)
        for _ in 0..<6 { store.next() }   // Welcome, the typed welcome, name, color, event, gender
        XCTAssertEqual(OnboardingStore(defaults: defaults).step, .birthday)
    }

    func testFinishedStaysFinished() {
        let store = OnboardingStore(defaults: defaults)
        while store.step != .friends { store.next() }
        store.skipFriends()
        store.answeredAlerts()
        XCTAssertTrue(store.finishedHere, "finished through the flow: the Done island's")
        let again = OnboardingStore(defaults: defaults)
        XCTAssertTrue(again.finished)
        XCTAssertFalse(again.finishedHere, "a relaunch has no Done to show")
    }

    func testAnInstallThatOpenedTheTabsBeforeIsAlreadyIn() {
        // Onboarding 24 switched the flow on: a phone that had the app before never gets it.
        XCTAssertFalse(OnboardingStore(defaults: defaults).finished, "a new install starts the flow")
        defaults.set(Date().timeIntervalSince1970, forKey: HelloDrop.lastSeenKey)
        let old = OnboardingStore(defaults: defaults)
        XCTAssertTrue(old.finished)
        XCTAssertTrue(old.arrivedBefore, "nothing of theirs to stamp")
        old.finish()
        XCTAssertFalse(OnboardingStore(defaults: defaults).arrivedBefore, "finished through the flow once: not an old install")
    }

    func testServerStampOnlyCountsOnTheWelcome() {
        let midway = OnboardingStore(defaults: defaults)
        midway.next()
        midway.serverSaysFinished()
        XCTAssertFalse(midway.finished, "a late read must not pull someone out halfway")
        midway.reset()
        midway.serverSaysFinished()
        XCTAssertTrue(midway.finished)
        XCTAssertFalse(midway.finishedHere, "the server's stamp gets no Done island")
    }

    // MARK: Forgot password (onboarding 40)

    func testForgotPasswordStepsBackThroughItselfToLogIn() {
        let store = OnboardingStore(defaults: defaults)
        store.open(.logIn)
        store.open(.forgot)
        store.open(.code)
        store.accountBack()
        XCTAssertEqual(store.account, .forgot)
        XCTAssertFalse(store.forward, "back slides in from the left")
        store.accountBack()
        XCTAssertEqual(store.account, .logIn)
        store.accountBack()
        XCTAssertNil(store.account, "Log in goes back to the Welcome")
        XCTAssertEqual(OnboardingAccount.newPassword.back, .logIn)
    }

    func testANewAccountsCodeGoesBackWhereItCameFrom() {
        let store = OnboardingStore(defaults: defaults)
        store.open(.logIn)
        store.open(.confirm)
        store.accountBack(to: .logIn)
        XCTAssertEqual(store.account, .logIn)
        store.open(.create)
        store.open(.confirm)
        store.accountBack(to: .create)
        XCTAssertEqual(store.account, .create)
        XCTAssertFalse(store.forward)
    }

    func testBackingOutOfANewPasswordLandsOnLogInAfterTheSignOut() {
        let store = OnboardingStore(defaults: defaults)
        store.open(.logIn)
        store.open(.forgot)
        store.open(.code)
        store.open(.newPassword)
        store.accountBack()
        store.reset()   // RootView's, as the code's sign-in ends
        XCTAssertEqual(store.account, .logIn)
        XCTAssertEqual(store.step, .welcome)
        store.open(.create)
        store.reset()
        XCTAssertNil(store.account, "any other screen goes back to the Welcome")
    }

    func testTheServerStampWaitsForTheNewPassword() {
        let store = OnboardingStore(defaults: defaults)
        store.open(.newPassword)
        store.serverSaysFinished()
        XCTAssertFalse(store.finished, "the code's sign-in must not skip the new password")
        store.loggedIn(onboarded: true)
        XCTAssertTrue(store.finished, "its Log in goes in")
        XCTAssertNil(store.account)
    }

    // MARK: Log in and Create account (onboarding 27)

    func testCreateAccountGoesOnToTheFirstQuestion() {
        let store = OnboardingStore(defaults: defaults)
        store.open(.create)
        XCTAssertEqual(store.account, .create)
        XCTAssertEqual(store.step, .welcome, "a relaunch opens on the Welcome")
        store.open(nil)
        XCTAssertNil(store.account, "Back goes to the Welcome")
        store.open(.create)
        store.created()
        XCTAssertNil(store.account)
        XCTAssertEqual(store.step, .greeting, "the typed welcome comes first (onboarding 73)")
    }

    func testLogInGoesStraightInOnlyWhenOnboardingWasFinished() {
        let done = OnboardingStore(defaults: defaults)
        done.open(.logIn)
        done.loggedIn(onboarded: true)
        XCTAssertTrue(done.finished)
        XCTAssertFalse(done.finishedHere, "no Done island for an account that finished before")
        done.reset()
        done.open(.logIn)
        done.loggedIn(onboarded: false)
        XCTAssertFalse(done.finished)
        XCTAssertEqual(done.step, .greeting, "an unfinished account picks up at the typed welcome")
    }

    // MARK: No account found (BP app onboarding 68)

    func testLogInWithAppleOrGoogleAndNoFinishedAccountAsksFirst() {
        let store = OnboardingStore(defaults: defaults)
        store.open(.logIn)
        store.loggedIn(onboarded: false, name: "Sam Rivera", way: .google)
        XCTAssertEqual(store.noAccount, .init(way: .google, name: "Sam Rivera"), "Log in promised an old account")
        XCTAssertEqual(store.account, .logIn, "Log in stays under the sheet")
        XCTAssertEqual(store.step, .welcome, "not onboarding's first question yet")
        store.createAnyway()
        XCTAssertNil(store.noAccount)
        XCTAssertNil(store.account)
        XCTAssertEqual(store.step, .greeting, "Create account goes on with the account just made")
        XCTAssertEqual(store.name, "Sam Rivera", "Google's name still fills the one line")
        XCTAssertEqual(store.first, "Sam")
        XCTAssertEqual(store.last, "Rivera")
    }

    func testLogInAnotherWayLeavesLogInUp() {
        let store = OnboardingStore(defaults: defaults)
        store.open(.logIn)
        store.loggedIn(onboarded: false, way: .apple)
        store.noAccountClosed()
        XCTAssertNil(store.noAccount)
        XCTAssertEqual(store.account, .logIn)
        XCTAssertEqual(store.step, .welcome)
    }

    func testOnlyLogInAsksAndAFinishedAccountGoesIn() {
        let welcome = OnboardingStore(defaults: defaults)
        welcome.loggedIn(onboarded: false, way: .apple)
        XCTAssertNil(welcome.noAccount, "the Welcome's Continue makes an account at once")
        XCTAssertEqual(welcome.step, .greeting)
        welcome.reset()
        welcome.open(.logIn)
        welcome.loggedIn(onboarded: true, way: .apple)
        XCTAssertNil(welcome.noAccount)
        XCTAssertTrue(welcome.finished, "a finished account goes straight in")
        welcome.reset()
        welcome.open(.logIn)
        welcome.loggedIn(onboarded: false)
        XCTAssertNil(welcome.noAccount, "an email Log in picks up where it stopped, as before")
    }

    func testTheWordsNameTheOtherWays() {
        XCTAssertEqual(NoAccountSheet.words(for: .apple),
                       "This Apple ID has no BlockParty account. Made yours with email or Google? Log in that way.")
        XCTAssertEqual(NoAccountSheet.words(for: .google),
                       "This Google account has no BlockParty account. Made yours with email or Apple? Log in that way.")
    }

    func testSignedOutTheNextAccountStartsFromTheWelcome() {
        // The tabs were open: the hello pill's last look is kept.
        defaults.set(Date().timeIntervalSince1970, forKey: HelloDrop.lastSeenKey)
        let store = OnboardingStore(defaults: defaults)
        store.finish()
        store.reset()
        XCTAssertFalse(store.finished)
        XCTAssertFalse(store.welcoming, "no Done pill left over for the next account")
        XCTAssertEqual(store.step, .welcome)
        let next = OnboardingStore(defaults: defaults)
        XCTAssertFalse(next.finished, "not taken for an install from before onboarding")
        XCTAssertFalse(next.arrivedBefore)
    }

    // MARK: The typed pages, then the photo (onboarding 73)

    func testTheTypedPagesComeFirstThenThePhoto() {
        let store = OnboardingStore(defaults: defaults)
        var steps: [OnboardingStep] = []
        for _ in 0..<9 { store.next(); steps.append(store.step) }
        XCTAssertEqual(steps, [.greeting, .name, .color, .event, .gender, .birthday, .kids, .photo, .interests])
        XCTAssertEqual(OnboardingStep.name.question, "What should we call you?", "Jesse's words (onboarding 73)")
        for step in steps.prefix(7) {
            XCTAssertTrue(step.typed)
            XCTAssertFalse(step.dashed, "no dashes on a typed page")
            XCTAssertFalse(OnboardingScreen.step(step).white, "black, not white")
            XCTAssertNil(step.tint, "the lilac left Birthday")
        }
        XCTAssertEqual(OnboardingStep.photo.question, "Add a profile pic so friends can find you.",
                       "Jesse's words (onboarding 76)")
        XCTAssertTrue(OnboardingStep.photo.typed, "typed on black, as the pages before it (onboarding 76)")
        XCTAssertFalse(OnboardingStep.photo.dashed)
        XCTAssertFalse(OnboardingScreen.step(.photo).white)
        XCTAssertEqual(store.barIndex, 1, "the dashes start at Interests")
        XCTAssertTrue(OnboardingScreen.business.dashes, "the business page has its dash (onboarding 76)")
    }

    func testAFlowSavedOnAnOldNameStepResumesOnTheNamePage() {
        for saved in ["name", "profile", "called"] {
            defaults.set(saved, forKey: "onboarding.step")
            XCTAssertEqual(OnboardingStore(defaults: defaults).step, .name, saved)
        }
    }

    func testTheOneNameIsShownAndSplitsIntoFirstAndLast() {
        let store = OnboardingStore(defaults: defaults)
        store.name = " Avery "
        XCTAssertEqual(store.displayName, "Avery")
        XCTAssertEqual(store.first, "Avery")
        XCTAssertNil(store.last, "one word has no last name")
        store.name = "Mary Jo  Lund"
        XCTAssertEqual(store.first, "Mary", "split as Google's name is: the first word, then the rest")
        XCTAssertEqual(store.last, "Jo  Lund")
    }

    func testApplesOrGooglesNamesAreSavedWhateverIsTyped() {
        let store = OnboardingStore(defaults: defaults)
        store.loggedIn(onboarded: false, name: "Samantha Rivera")
        XCTAssertEqual(store.name, "Samantha Rivera")
        store.name = "Sam"
        XCTAssertEqual(store.displayName, "Sam")
        XCTAssertEqual(store.first, "Samantha")
        XCTAssertEqual(store.last, "Rivera")
    }

    /// Break-it 37: the name shown stops at 80 letters, as the first and last names do.
    func testTheNameShownStopsAt80Letters() {
        let store = OnboardingStore(defaults: defaults)
        store.name = "Mary Elizabeth Schwartzberg"
        XCTAssertEqual(store.displayName, "Mary Elizabeth Schwartzberg")
        store.name = String(repeating: "a", count: 81)
        XCTAssertEqual(store.displayName, String(repeating: "a", count: 80))
    }

    func testAFlowSavedOnThePhotoStepResumesThereWithItsPhoto() {
        defaults.set("photo", forKey: "onboarding.step")
        defaults.set("Avery", forKey: "onboarding.name")
        defaults.set(Data([4, 2]), forKey: "onboarding.photo")
        XCTAssertEqual(OnboardingStore(defaults: defaults).step, .name,
                       "saved there before Birthday came first: with no birthday it would skip the under-13 check (onboarding 73)")
        defaults.set("2001-10-24", forKey: "onboarding.birthday")
        let store = OnboardingStore(defaults: defaults)
        XCTAssertEqual(store.step, .photo, "the Photo step is back (onboarding 55)")
        XCTAssertEqual(store.name, "Avery")
        XCTAssertEqual(store.photo, Data([4, 2]))
    }

    func testTheNamePageNeedsANameAndTheBioIsOptional() {
        let store = OnboardingStore(defaults: defaults)
        store.next(); store.next()
        XCTAssertEqual(store.step, .name)
        XCTAssertFalse(store.nextBar(form: AccountForm(), suggestions: nil).allowed, "nothing typed")
        store.bio = "Coffee and lakes."
        store.photo = Data([1])
        XCTAssertFalse(store.nextBar(form: AccountForm(), suggestions: nil).allowed, "a bio and a photo don't make a name")
        store.name = "   "
        XCTAssertFalse(store.nextBar(form: AccountForm(), suggestions: nil).allowed, "spaces aren't a name")
        store.name = " Avery Lund "
        XCTAssertTrue(store.nextBar(form: AccountForm(), suggestions: nil).allowed)
        XCTAssertEqual(store.displayName, "Avery Lund")
        store.lastName = String(repeating: "L", count: 90)
        XCTAssertEqual(store.last?.count, 80, "the server keeps 80: a longer name would refuse the whole save")
    }

    func testNameBioAndPhotoSurviveARelaunch() {
        let store = OnboardingStore(defaults: defaults)
        store.next()
        store.firstName = "Avery"
        store.lastName = "Lund"
        store.name = "Avery Lund"
        store.bio = "Coffee and lakes."
        store.photo = Data([1, 2, 3])
        let again = OnboardingStore(defaults: defaults)
        XCTAssertEqual(again.step, .greeting)
        XCTAssertEqual(again.first, "Avery")
        XCTAssertEqual(again.last, "Lund")
        XCTAssertEqual(again.name, "Avery Lund")
        XCTAssertEqual(again.bio, "Coffee and lakes.")
        XCTAssertEqual(again.photo, Data([1, 2, 3]))
        XCTAssertTrue(again.answersPending)
    }

    func testAnswersSaveOnceAndWaitAfterAFailure() async {
        let store = OnboardingStore(defaults: defaults)
        var calls: [(String?, String?, Data?)] = []
        await store.saveAnswers { calls.append(($0, $1, $2)) }
        XCTAssertTrue(calls.isEmpty, "nothing answered, nothing sent")

        store.name = "Avery"
        store.bio = "  Coffee and lakes. "
        store.photo = Data([9])
        await store.saveAnswers { _, _, _ in throw URLError(.notConnectedToInternet) }
        XCTAssertTrue(OnboardingStore(defaults: defaults).answersPending, "a failed save keeps them waiting")

        await store.saveAnswers { calls.append(($0, $1, $2)) }
        XCTAssertEqual(calls.count, 1)
        XCTAssertEqual(calls.first?.0, "Avery")
        XCTAssertEqual(calls.first?.1, "Coffee and lakes.")
        XCTAssertEqual(calls.first?.2, Data([9]))
        XCTAssertFalse(OnboardingStore(defaults: defaults).answersPending)

        await store.saveAnswers { calls.append(($0, $1, $2)) }
        XCTAssertEqual(calls.count, 1, "saved answers aren't sent again")
    }

    func testInterestPicksWaitToBeSaved() {
        let store = OnboardingStore(defaults: defaults)
        XCTAssertFalse(store.answersPending)
        store.interests = ["coffee", "campus", "faith"]
        let again = OnboardingStore(defaults: defaults)
        XCTAssertTrue(again.answersPending, "picks wait for the account")
        XCTAssertEqual(again.interests, ["coffee", "campus", "faith"], "a relaunch resumes on them")
        XCTAssertEqual(Interests.get(defaults), [], "Your profile takes them when the flow is done")
    }

    /// A flow begun before the picks had a key of their own kept them in the phone's copy.
    func testPicksFromBeforeTheUpdateComeBack() {
        defaults.set(["coffee"], forKey: Interests.interestsKey)
        XCTAssertEqual(OnboardingStore(defaults: defaults).interests, ["coffee"])
    }

    func testTwoSavesAtOnceSendOnce() async {
        let store = OnboardingStore(defaults: defaults)
        store.photo = Data([7])
        var calls = 0
        async let first: Void = store.saveAnswers { _, _, _ in calls += 1; try await Task.sleep(for: .milliseconds(50)) }
        async let second: Void = store.saveAnswers { _, _, _ in calls += 1 }
        _ = await (first, second)
        XCTAssertEqual(calls, 1)
    }

    // Ticket 19: the birthday and under 13.

    private func day(_ s: String) -> Date { try! OnboardingAge.day.parse(s) }

    func testAgeCountsWholeYearsInTownTime() {
        XCTAssertEqual(OnboardingAge.years(from: day("2012-10-25"), to: day("2025-10-24")), 12)
        XCTAssertEqual(OnboardingAge.years(from: day("2012-10-25"), to: day("2025-10-25")), 13)
        XCTAssertEqual(OnboardingAge.years(from: day("2012-02-29"), to: day("2025-03-01")), 13)
        XCTAssertEqual(OnboardingAge.years(from: day("2026-10-25"), to: day("2026-10-25")), 0)
    }

    private func onBirthday() -> OnboardingStore {
        let store = OnboardingStore(defaults: defaults)
        while store.step != .birthday { store.next() }
        return store
    }

    func testUnder13StaysOnTheBirthdayWithComeBackUp() {
        let store = onBirthday()
        store.birthday = day("2013-10-26")
        store.next(now: day("2026-10-25"))
        XCTAssertEqual(store.step, .birthday)
        XCTAssertTrue(store.tooYoung)
        // It arrives as a step forward and Back leaves it as a step back (onboarding 47).
        XCTAssertTrue(store.forward)
        store.notTooYoung()
        XCTAssertFalse(store.tooYoung)
        XCTAssertFalse(store.forward)
    }

    func testThirteenTodayGoesOnToThePhoto() {
        let store = onBirthday()
        store.birthday = day("2013-10-25")
        store.next(now: day("2026-10-25"))
        XCTAssertFalse(store.askingBusiness, "the business page asks 18 and up (BP app launch-ready 27)")
        XCTAssertEqual(store.step, .photo)
        XCTAssertFalse(store.tooYoung)
    }

    // MARK: The event answer picks Interests (BP app onboarding 74)

    /// On the birthday page with "Joetown Rocks" typed, the server's read faked: it answers `ids` and keeps each send.
    private func eventStore(_ ids: [String], sent: @escaping (String) -> Void = { _ in }) -> OnboardingStore {
        let store = OnboardingStore(defaults: defaults)
        store.readEvent = { sent($0); return ids }
        while store.step != .event { store.next() }
        store.eventAnswer = "  Joetown Rocks "
        while store.step != .birthday { store.next() }
        return store
    }

    func testLeavingTheBirthdayAt13SendsTheAnswerOnceAndItsInterestsComeBackPicked() async {
        var sends: [String] = []
        let store = eventStore(["live_music", "festivals"]) { sends.append($0) }
        XCTAssertEqual(sends, [], "nothing leaves the phone before the birthday page is left")
        store.birthday = day("2013-10-25")
        store.next(now: day("2026-10-25"))
        await store.eventRead?.value
        XCTAssertEqual(sends, ["Joetown Rocks"], "trimmed, as the page keeps it")
        XCTAssertEqual(store.interests, ["live_music", "festivals"])
        XCTAssertEqual(Interests.circlesPicked(store.interests), 2, "Arts & music and Fun & games already picked")

        // Back to the birthday and on again with the same words: not sent again, so a pick taken off stays off.
        store.interests.removeAll { $0 == "festivals" }
        store.back()
        store.next(now: day("2026-10-25"))
        await store.eventRead?.value
        XCTAssertEqual(sends, ["Joetown Rocks"])
        XCTAssertEqual(store.interests, ["live_music"])
        XCTAssertEqual(OnboardingStore(defaults: defaults).interests, ["live_music"], "a relaunch doesn't send it again either")
    }

    func testUnder13SendsNothing() async {
        var sends: [String] = []
        let store = eventStore(["live_music"]) { sends.append($0) }
        store.birthday = day("2013-10-26")
        store.next(now: day("2026-10-25"))
        XCTAssertTrue(store.tooYoung)
        await store.eventRead?.value
        XCTAssertNil(store.eventRead)
        XCTAssertEqual(sends, [])
        XCTAssertEqual(store.interests, [])
    }

    func testNewWordsGoAgainAndNoWordsGoNowhere() async {
        var sends: [String] = []
        let store = eventStore(["live_music"]) { sends.append($0) }
        store.birthday = day("1990-05-01")
        store.next()
        await store.eventRead?.value
        while store.step != .event { store.back() }
        store.eventAnswer = "Trivia at Bad Habit"
        while store.step != .birthday { store.next() }
        store.next()
        await store.eventRead?.value
        XCTAssertEqual(sends, ["Joetown Rocks", "Trivia at Bad Habit"])

        let blank = OnboardingStore(defaults: UserDefaults(suiteName: "OnboardingStoreTests.blank")!)
        defer { UserDefaults().removePersistentDomain(forName: "OnboardingStoreTests.blank") }
        blank.readEvent = { sends.append($0); return ["games"] }
        while blank.step != .birthday { blank.next() }
        blank.birthday = day("1990-05-01")
        blank.next()
        XCTAssertNil(blank.eventRead, "a skipped event page sends nothing")
        XCTAssertEqual(sends.count, 2)
    }

    func testAReadPicksOnlyWhatTheCirclesShowAndNothingOnceInterestsIsUp() async {
        // Unknown ids, a school age no circle shows, an old id mapped over; an under-18 gets no bars.
        let teen = eventStore(["concerts", "high_school", "trails_hiking", "bars", "games"])
        teen.birthday = Calendar.current.date(byAdding: .year, value: -15, to: .now)
        teen.next()
        await teen.eventRead?.value
        XCTAssertEqual(teen.interests, ["outdoors", "games"])

        // A slow read that lands once Interests is up picks nothing: nothing changes under the neighbour's eyes.
        defaults.removePersistentDomain(forName: "OnboardingStoreTests")
        var answer: CheckedContinuation<[String], Never>?
        let slow = OnboardingStore(defaults: defaults)
        slow.readEvent = { _ in await withCheckedContinuation { answer = $0 } }
        while slow.step != .event { slow.next() }
        slow.eventAnswer = "Joetown Rocks"
        while slow.step != .birthday { slow.next() }
        slow.birthday = day("1990-05-01")
        slow.next()
        slow.interests = ["coffee", "faith", "outdoors"]
        while slow.step != .interests { slow.next() }
        while answer == nil { await Task.yield() }
        answer?.resume(returning: ["live_music"])
        await slow.eventRead?.value
        XCTAssertEqual(slow.interests, ["coffee", "faith", "outdoors"])
    }

    func testAReadWithNoAnswerLetsTheSameWordsGoAgain() async {
        var sends: [String] = []
        var answers: [[String]?] = [nil, ["live_music"]]
        let store = eventStore([])
        store.readEvent = { sends.append($0); return answers.removeFirst() }
        store.birthday = day("1990-05-01")
        store.next()
        await store.eventRead?.value
        XCTAssertEqual(store.interests, [])
        store.back()
        store.next()
        await store.eventRead?.value
        XCTAssertEqual(sends, ["Joetown Rocks", "Joetown Rocks"], "no signal the first time: the words go again")
        XCTAssertEqual(store.interests, ["live_music"])
    }

    // MARK: The kids page (BP app onboarding 75)

    /// On the kids page, as an adult who has just turned the wheel.
    private func onKids(_ birthday: String = "1990-05-01") -> OnboardingStore {
        let store = onBirthday()
        store.birthday = day(birthday)
        store.next()
        XCTAssertEqual(store.step, .kids)
        return store
    }

    private func yearsAgo(_ years: Int, days: Int = 0) -> Date? {
        Calendar.current.date(byAdding: DateComponents(year: -years, day: days), to: .now)
    }

    func testSeventeenGoesPastTheKidsPageAndEighteenMeetsIt() {
        let teen = onBirthday()
        teen.birthday = yearsAgo(18, days: 2)   // 17, two days short of 18
        teen.next()
        XCTAssertFalse(teen.askingBusiness)
        XCTAssertEqual(teen.step, .photo, "under 18 goes past the kids page")
        teen.back()
        XCTAssertEqual(teen.step, .birthday, "and Back from Photo goes past it too")

        defaults.removePersistentDomain(forName: "OnboardingStoreTests")
        let adult = onBirthday()
        adult.birthday = yearsAgo(18, days: -2)
        adult.next()
        XCTAssertEqual(adult.step, .kids)
        XCTAssertFalse(adult.askingBusiness, "the business page waits till after the kids page")
        XCTAssertTrue(adult.screen.typed)
        XCTAssertFalse(adult.screen.dashes)
        XCTAssertEqual(OnboardingStep.kids.question, "Do you have kids?", "Jesse's words")
        XCTAssertEqual(TypedGenderPills.yesNo.map(\.label), ["Yes", "No"])
    }

    func testYesPicksFamiliesAndKidsAndLeavingYesTakesItOff() {
        let store = onKids()
        store.interests = ["coffee"]
        let form = AccountForm()
        XCTAssertEqual(store.nextBar(form: form, suggestions: nil).title, "Skip")
        store.kids = true
        XCTAssertEqual(store.interests, ["coffee", "families_kids"])
        XCTAssertEqual(store.nextBar(form: form, suggestions: nil).title, "Next")
        XCTAssertEqual(OnboardingStore(defaults: defaults).kids, true, "kept on the phone")
        store.kids = false
        XCTAssertEqual(store.interests, ["coffee"], "No takes it off")
        XCTAssertEqual(OnboardingStore(defaults: defaults).kids, false)
        store.kids = true
        store.kids = nil   // a second tap on Yes
        XCTAssertEqual(store.interests, ["coffee"])
        XCTAssertNil(OnboardingStore(defaults: defaults).kids)
        XCTAssertEqual(store.nextBar(form: form, suggestions: nil).title, "Skip")
    }

    func testYesIsOneOfInterestsThreePicks() {
        let store = onKids()
        store.kids = true
        store.next()
        store.next()
        XCTAssertEqual(store.step, .interests)
        XCTAssertEqual(store.nextBar(form: AccountForm(), suggestions: nil),
                       OnboardingNext(title: "Pick 2 more", allowed: false, count: 2, action: .burst))
    }

    func testTakenOffOnInterestsItStaysOffTillYesIsTappedAgain() throws {
        let store = onKids()
        store.kids = true
        let families = try XCTUnwrap(Interests.circles.first { $0.label == "Families & kids" })
        store.interests = Interests.toggled(families, in: store.interests)
        XCTAssertEqual(store.interests, [])
        let relaunched = OnboardingStore(defaults: defaults)
        XCTAssertEqual(relaunched.kids, true, "Yes still shows on the kids page")
        XCTAssertEqual(relaunched.interests, [], "and picks nothing again by itself")
        store.kids = nil
        XCTAssertEqual(store.interests, [])
        store.kids = true
        XCTAssertEqual(store.interests, ["families_kids"], "a new Yes picks it again")
    }

    func testABirthdayTurnedUnder18DropsTheAnswerAndItsPick() {
        let store = onKids()
        store.interests = ["coffee"]
        store.kids = true
        store.birthday = yearsAgo(15)
        XCTAssertNil(store.kids)
        XCTAssertEqual(store.interests, ["coffee"])
        XCTAssertNil(OnboardingStore(defaults: defaults).kids)
    }

    func testResetDropsTheKidsAnswer() {
        let store = onKids()
        store.kids = true
        store.reset()
        XCTAssertNil(store.kids)
        XCTAssertEqual(store.interests, [])
        XCTAssertNil(OnboardingStore(defaults: defaults).kids)
    }

    func testBackFromPhotoIsTheKidsPageAndTheBusinessPageWaitsForSchools() {
        let store = onKids()
        store.next()
        XCTAssertEqual(store.screen, .step(.photo), "the business page moved after Schools (onboarding 76)")
        store.back()
        XCTAssertEqual(store.step, .kids)
        store.back()
        XCTAssertEqual(store.step, .birthday)
    }

    /// Saved on the kids page with no birthday kept, it goes back to the name page, as Photo does: past the birthday
    /// would skip the under-13 check.
    func testTheKidsPageWithNoBirthdayResumesOnTheName() {
        defaults.set("kids", forKey: "onboarding.step")
        XCTAssertEqual(OnboardingStore(defaults: defaults).step, .name)
    }

    /// Under 18, Fun & games hands on no bars; a birthday put right gives them back (BP app backlog 20).
    func testUnder18KeepsNoBars() throws {
        let fun = try XCTUnwrap(Interests.circles.first { $0.label == "Fun & games" })
        let store = onBirthday()
        store.interests = Interests.toggled(fun, in: [])
        store.birthday = Calendar.current.date(byAdding: .year, value: -15, to: .now)
        XCTAssertEqual(store.picks, ["games", "festivals"])
        store.birthday = Calendar.current.date(byAdding: .year, value: -30, to: .now)
        XCTAssertEqual(store.picks, ["games", "festivals", "bars"])
    }

    func testBirthdaySurvivesRelaunch() {
        let store = onBirthday()
        store.birthday = day("2001-10-24")
        let again = OnboardingStore(defaults: defaults)
        XCTAssertEqual(again.birthday.map { OnboardingAge.day.format($0) }, "2001-10-24")
        XCTAssertEqual(again.step, .birthday)
    }

    func testGenderSurvivesRelaunchAndGoesOnClose() {
        // Onboarding 31: the Birthday step's optional pick is kept on the phone as the birthday is.
        let store = onBirthday()
        store.gender = "female"
        XCTAssertEqual(OnboardingStore(defaults: defaults).gender, "female")
        store.gender = nil   // a second tap on the picked one
        XCTAssertNil(OnboardingStore(defaults: defaults).gender)
        store.gender = "male"
        store.reset()
        XCTAssertNil(store.gender)
        XCTAssertNil(OnboardingStore(defaults: defaults).gender)
    }

    func testCloseClearsEverythingTheDeviceKeptAndStartsOver() {
        let store = onBirthday()
        store.interests = ["coffee", "campus", "faith"]   // picked, then back to the birthday
        store.birthday = day("2015-01-01")
        defaults.set("Avery", forKey: "onboarding.name")   // another step's answer
        defaults.set("keep", forKey: "other.setting")
        store.next(now: day("2026-10-25"))
        store.reset()
        XCTAssertEqual(store.step, .welcome)
        XCTAssertNil(store.birthday)
        XCTAssertEqual(store.interests, [])
        XCTAssertFalse(store.answersPending)
        XCTAssertFalse(store.tooYoung)
        XCTAssertTrue(defaults.dictionaryRepresentation().keys.filter { $0.hasPrefix("onboarding.") }.isEmpty)
        XCTAssertEqual(defaults.string(forKey: "other.setting"), "keep")
        let again = OnboardingStore(defaults: defaults)
        XCTAssertEqual(again.step, .welcome)
        XCTAssertNil(again.birthday)
        XCTAssertEqual(again.interests, [], "a kid's picks don't stay behind")
    }

    // MARK: Follow 3 (onboarding 22)

    private func poi(_ id: String, _ name: String, _ type: String, entry: String? = nil) -> POI {
        POI(id: id, placeId: nil, name: name, lat: 0, lon: 0, family: .business, primaryType: type, types: [],
            address: nil, logoUrl: nil, entryId: entry)
    }

    private var town: [FollowSuggestion] {
        FollowSuggestions.build(
            places: [poi("p1", "The Local Blend", "coffee_shop"), poi("p2", "The Middy", "bar", entry: "middy"),
                     poi("p3", "Bad Habit", "brewery"), poi("p4", "Coborn's", "grocery_store"),
                     poi("p5", "Little Saints", "day_care_center")],
            schools: [LocalSchool(id: "kennedy", uuid: "k1", name: "Kennedy", schoolName: nil, logoUrl: nil)],
            pages: [TownPageRow(id: "c1", slug: "city", name: "City", kind: "City government", sourceName: "City",
                                picture: nil, pictureKind: nil)],
            events: [UpcomingTags(interests: ["games"], place: "middy"), UpcomingTags(interests: ["games"], place: "middy"),
                     UpcomingTags(interests: ["watch_sports"], teams: ["kennedy"]),
                     UpcomingTags(interests: ["live_music"], teams: ["kennedy"]),
                     UpcomingTags(interests: ["town_meetings"], source: "City")])
    }

    func testFollowThreeShowsWhatFitsThePickedInterestsFirstBusiestFirst() {
        let names = { (picked: [String]) in FollowSuggestions.ordered(self.town, picked: picked).map(\.name) }
        XCTAssertEqual(names(["coffee"]).first, "The Local Blend")
        XCTAssertEqual(Array(names(["bars"]).prefix(2)), ["The Middy", "Bad Habit"], "busiest first within what fits")
        // A place's Events add what its kind doesn't say: trivia makes The Middy a Games place.
        XCTAssertEqual(names(["games"]).first, "The Middy")
        // A school's concert doesn't make it a Live music place, so what fits comes first though
        // the school is busier (onboarding 28).
        XCTAssertEqual(names(["live_music", "coffee"]).first, "The Local Blend")
        XCTAssertFalse(names(["coffee"]).contains("Kennedy"), "schools have a step of their own (onboarding 61)")
        XCTAssertEqual(names(["town_meetings"]).first, "City")
        // Popular first (onboarding 26): whatever fits, busiest first, then A to Z.
        XCTAssertEqual(Array(names(["coffee", "families_kids", "bars"]).prefix(4)),
                       ["The Middy", "Bad Habit", "Little Saints", "The Local Blend"])
        XCTAssertEqual(names(["coffee"])[1], "The Middy", "then the rest, busiest first")
        XCTAssertNotEqual(names(["coffee"]), names(["bars"]))
    }

    /// The places with a spot (`places.follow_spot`, onboarding 50) lead in that order whatever is picked; then what
    /// fits the picks, as before. A school isn't among them (onboarding 61).
    func testPlacesWithASpotLeadFollowThree() {
        var last = poi("p9", "Sal's", "bar_and_grill")
        last.followSpot = FollowSpot(spot: 2, photo: nil)
        var first = poi("p8", "Flour & Flower", "bakery", entry: "flour")
        first.followSpot = FollowSpot(spot: 1, photo: URL(string: "https://x.co/b.webp"))
        let live = ["a", "b"].map { PlacePicture(url: URL(string: "https://x.co/\($0).webp")!, kind: .photo) }
        let all = FollowSuggestions.build(
            places: [poi("p1", "The Middy", "bar", entry: "middy"), last, first], photos: ["flour": live],
            schools: [LocalSchool(id: "apollo", uuid: "a1", name: "Apollo", schoolName: nil, logoUrl: nil)], pages: [],
            events: [UpcomingTags(interests: ["bars"], place: "middy")])
        XCTAssertEqual(FollowSuggestions.ordered(all, picked: ["bars"]).map(\.name),
                       ["Flour & Flower", "Sal's", "The Middy"])
        XCTAssertEqual(all.first { $0.name == "Flour & Flower" }?.photo, live[1].url, "the one picked, not the cover")
        XCTAssertEqual(FollowSuggestions.photo(of: first, live: [live[0]]), live[0].url,
                       "taken down, it shows here no more: a place with no logo shows another")
        first.followSpot = FollowSpot(spot: 1)
        XCTAssertEqual(FollowSuggestions.photo(of: first, live: live), live[0].url, "no photo picked and no logo: its cover")
    }

    /// The line (community-value 04): a place that fits a pick stands at its `fit`, one with only a `fit` is in line
    /// for who picked it alone, and a page stands in it too.
    private func line(_ name: String, _ type: String = "storage", spot: Int?, fit: Int? = nil, group: String? = nil,
                      late: Bool = false) -> POI {
        var poi = poi(name, name, type)
        poi.followSpot = FollowSpot(spot: spot, fit: fit, group: group, late: late)
        return poi
    }

    private func order(_ places: [POI], pages: [TownPageRow] = [], picked: [String] = [], under18: Bool = false) -> [String] {
        FollowSuggestions.ordered(FollowSuggestions.build(places: places, schools: [], pages: pages, events: []),
                                  picked: picked, under18: under18).map(\.name)
    }

    func testAPickLiftsAPlaceToItsFit() {
        let places = [line("A", spot: 1, fit: 1), line("B", spot: 4, fit: 2), line("Cafe", "coffee_shop", spot: 6, fit: 3),
                      line("D", "coffee_shop", spot: nil, fit: 7), line("C", spot: 8, fit: 5), poi("e", "E", "coffee_shop")]
        let city = TownPageRow(id: "c", slug: "city", name: "City", kind: "City government", sourceName: nil, picture: nil,
                               pictureKind: nil, followSpot: FollowSpot(spot: 9, fit: 2))
        XCTAssertEqual(order(places, pages: [city]), ["A", "B", "Cafe", "C", "City", "D", "E"])
        XCTAssertEqual(order(places, pages: [city], picked: ["coffee"]), ["A", "Cafe", "B", "D", "C", "City", "E"],
                       "D joins the line at its fit; E, in no line, stays after it")
        XCTAssertEqual(order(places, pages: [city], picked: ["town_meetings"]).prefix(3), ["A", "City", "B"])
    }

    func testTheFirstTwelveHoldTheMixAndFiveFood() {
        var places = (1...9).map { (n: Int) in line("Food \(n)", spot: n, fit: n, group: "food") }
        places += (10...20).map { (n: Int) in line("Other \(n)", spot: n, fit: n) }
        places += [line("Late", spot: 21, fit: 21, group: "learn", late: true), line("Shelf", spot: 22, fit: 22, group: "help"),
                   line("Park", spot: 23, fit: 23, group: "outdoors"), line("Shop", spot: 24, fit: 24, group: "shop"),
                   line("Library", spot: 25, fit: 25, group: "learn")]
        let names = order(places)
        XCTAssertEqual(Array(names.prefix(12)), (1...5).map { "Food \($0)" } + (10...12).map { "Other \($0)" }
                       + ["Shelf", "Park", "Shop", "Library"])
        XCTAssertEqual(Array(names[12..<14]), ["Food 6", "Food 7"], "what was passed over leads what follows")
        XCTAssertEqual(Set(names).count, places.count, "nobody is hidden")
        // A group with only a late place can't be had, and a line of fewer than 12 shows all it has.
        XCTAssertEqual(order([line("Late", spot: 1, fit: 1, group: "learn", late: true), line("A", spot: 2, fit: 2, group: "food")]),
                       ["A", "Late"])
        // A school is never among them: it has a step of its own (onboarding 61).
        let school = LocalSchool(id: "kennedy", uuid: "k1", name: "Kennedy", schoolName: nil, logoUrl: nil)
        let all = FollowSuggestions.build(places: places, schools: [school], pages: [], events: [])
        XCTAssertEqual(FollowSuggestions.ordered(all, picked: []).map(\.name), names)
    }

    func testUnder18SeesNoBarAnywhere() throws {
        // The row says who is for adults (`places.for_adults`, which the database fills from the kind or the hand flag).
        func adults(_ poi: POI) -> POI { var poi = poi; poi.forAdults = true; return poi }
        let places = [line("Grill", "bar_and_grill", spot: 1, fit: 1), adults(line("Brewery", "brewery", spot: 2, fit: 2)),
                      adults(line("Bar", "bar", spot: 4, fit: 3)), adults(line("Late Grill", "bar_and_grill", spot: 6, fit: 6)),
                      adults(poi("v", "V-Twin Tavern", "bar")), adults(line("Distillery", "distillery", spot: 5, fit: 5)),
                      adults(poi("l", "Off-Sale Liquor", "liquor_store"))]
            + (7...34).map { (n: Int) in line("P\(n)", spot: n, fit: n) }
        XCTAssertEqual(order(places).prefix(3), ["Grill", "Brewery", "Bar"])
        XCTAssertEqual(order(places).count, places.count, "an adult sees every place")
        let teen = order(places, picked: ["bars"], under18: true)
        XCTAssertEqual(teen.first, "Grill", "a bar and grill stays")
        XCTAssertEqual(teen.count, places.count - 6)
        for gone in ["Brewery", "Bar", "Late Grill", "V-Twin Tavern", "Distillery", "Off-Sale Liquor"] {
            XCTAssertFalse(teen.contains(gone), gone)
        }
        // Search and a follow's pull work over the teen's order, so neither brings one back.
        let all = FollowSuggestions.build(places: places, schools: [], pages: [], events: [])
        let grid = FollowSuggestions.ordered(all, picked: [], under18: true), grill = grid[0].target
        XCTAssertEqual(FollowSuggestions.search(grid, "bar").map(\.name), ["Grill"], "a bar and grill by its kind")
        XCTAssertEqual(FollowSuggestions.pull(grid, after: grill, follows: [grill]).moved, [])
        let adults = FollowSuggestions.ordered(all, picked: [])
        XCTAssertTrue(FollowSuggestions.pull(adults, after: grill, follows: [grill]).moved.contains(all.first { $0.name == "V-Twin Tavern" }!.target), "an adult's pull still brings bars")
    }

    func testAnAdultSeesTheMiddyLikeAnyBar() throws {
        let middy = try Supabase.decode(Data(#"""
        {"id": "p", "name": "The Middy", "lat": 0, "lon": 0, "family": "food", "primary_type": "bar", "types": [], "adults_only": true, "for_adults": true}
        """#.utf8), as: POI.self)
        let places = [middy, poi("q", "Blend", "coffee_shop")]
        XCTAssertEqual(order(places), ["Blend", "The Middy"])
        XCTAssertEqual(order(places, under18: true), ["Blend"])
    }

    /// Follow 3 reads only the row (BP app codebase-health-5 07): the app decides nothing from a kind, so a row from
    /// before the database had the field is for everybody. The field went live before this read did.
    func testOnlyTheRowSaysForAdults() throws {
        let old = try Supabase.decode(Data(#"""
        {"id": "p", "name": "Old Bar", "lat": 0, "lon": 0, "family": "food", "primary_type": "bar", "types": [], "adults_only": true}
        """#.utf8), as: POI.self)
        XCTAssertNil(old.forAdults)
        XCTAssertEqual(order([old, poi("q", "Blend", "coffee_shop")], under18: true), ["Blend", "Old Bar"])
    }

    func testUnder18IsReadFromTheBirthday() {
        let store = OnboardingStore(defaults: defaults)
        XCTAssertFalse(store.under18)
        store.birthday = Calendar.current.date(byAdding: .year, value: -15, to: .now)
        XCTAssertTrue(store.under18)
        store.birthday = Calendar.current.date(byAdding: .year, value: -30, to: .now)
        XCTAssertFalse(store.under18)
    }

    /// An odd `follow_spot` can't fail the read of every place: it is in no line.
    func testAnOddSpotNeverFailsTheRead() throws {
        let read = { (json: String) in try JSONDecoder().decode(FollowSpot.self, from: Data(json.utf8)) }
        XCTAssertEqual(try read(#"{"spot": 4, "photo": "https://x.co/a.webp"}"#).spot, 4)
        let full = try read(#"{"spot": 4, "fit": 2, "group": "food", "late": true, "photo": null}"#)
        XCTAssertEqual(full, FollowSpot(spot: 4, fit: 2, group: "food", late: true))
        XCTAssertEqual(try read(#"{"fit": 9}"#), FollowSpot(spot: nil, fit: 9))
        for odd in ["{}", #"{"photo": ""}"#, #"{"spot": 1.5}"#, "[]", "7"] { XCTAssertNil(try read(odd).spot, odd) }
    }

    /// A place with no logo shows its saved photo; one with a logo keeps the logo.
    func testAPlaceWithNoLogoShowsItsPhoto() {
        let photo = PlacePicture(url: URL(string: "https://x.co/p.webp")!, kind: .photo)
        let bare = poi("p1", "Ball Park", "park", entry: "park")
        let logo = POI(id: "p2", placeId: nil, name: "Krewe", lat: 0, lon: 0, family: .food, primaryType: "restaurant",
                       types: [], address: nil, logoUrl: "https://x.co/l.png", entryId: "krewe")
        let all = FollowSuggestions.build(places: [bare, logo], photos: ["park": [photo], "krewe": [photo]],
                                          schools: [], pages: [], events: [])
        XCTAssertEqual(all.first { $0.name == "Ball Park" }?.photo, photo.url)
        XCTAssertNil(all.first { $0.name == "Krewe" }?.photo)
    }

    /// Kennedy is a place and a school: one tile, the school's, which follows both and keeps the place's spot.
    func testASchoolThatIsAPlaceTooIsOneTile() {
        var place = poi("p1", "Kennedy Community School", "school")
        place.followSpot = FollowSpot(spot: 3, photo: nil)
        let all = FollowSuggestions.build(
            places: [place, poi("p2", "St Joseph Meat Market Inc", "butcher_shop")],
            schools: [LocalSchool(id: "kennedy", uuid: "k1", name: "Kennedy", schoolName: "Kennedy Community School", logoUrl: nil)],
            pages: [], events: [UpcomingTags(interests: [], teams: ["kennedy"])])
        XCTAssertEqual(all.map(\.name).sorted(), ["Kennedy Community School", "St Joseph Meat Market"])
        let school = all.first { $0.isSchool }
        XCTAssertEqual(school?.target, .init(type: .team, id: "k1"))
        XCTAssertEqual(school?.twin, .init(type: .place, id: "p1"))
        XCTAssertEqual(school?.line?.spot, 3)
    }

    /// A tile that follows two things counts once toward the 3.
    func testAFollowedTileCountsOnceThoughItFollowsTwo() {
        let school = FollowSuggestion(target: .init(type: .team, id: "k1"), name: "Kennedy", kind: nil, picture: nil,
                                      twin: .init(type: .place, id: "p1"))
        let cafe = FollowSuggestion(target: .init(type: .place, id: "p2"), name: "Blend", kind: nil, picture: nil)
        let store = OnboardingStore(defaults: defaults)
        store.toggleFollow(school.target, with: school.twin)
        store.toggleFollow(cafe.target)
        XCTAssertEqual(store.follows.count, 3)
        XCTAssertEqual(FollowSuggestions.followed([school, cafe], store.follows), 2)
        store.toggleFollow(school.target, with: school.twin)
        XCTAssertEqual(store.follows, [cafe.target])
        store.toggleFollow(school.twin!)
        store.toggleFollow(school.target, with: school.twin)
        XCTAssertEqual(store.follows.count, 3, "its place, already followed, isn't followed twice")
    }

    /// Schools leave Follow 3 for the step after it (onboarding 61): every school there, in the Town's order under
    /// its names, each with its crest; CSB SJU's pages, Campus Events too, stay in Follow 3 (Jesse, 2026-12-07).
    func testSchoolsLeaveFollowThreeForTheirOwnStep() {
        var place = poi("k", "Kennedy Community School", "school")
        place.followSpot = FollowSpot(spot: 1, photo: URL(string: "https://x.co/k.webp"))
        place.searchLogo = SearchLogo.Row(url: URL(string: "https://x.co/place-logo.png")!, hue: 0, chroma: false)
        let page = { (slug: String, name: String) in
            TownPageRow(id: slug, slug: slug, name: name, kind: "College", sourceName: nil, picture: nil, pictureKind: nil)
        }
        let all = FollowSuggestions.build(
            places: [poi("z", "Zed's", "bar", entry: "zed"), place],
            schools: [LocalSchool(id: "sartell", uuid: "s1", name: "Sartell", schoolName: "Sartell High School", logoUrl: nil),
                      LocalSchool(id: "kennedy", uuid: "k1", name: "Kennedy", schoolName: "Kennedy Community School",
                                  logoUrl: "https://x.co/crest.png")],
            pages: [page("csbsju-campus-events", "CSB SJU Campus Events"), page("csb-arts", "Benedicta Arts Center")],
            events: [UpcomingTags(interests: [], teams: ["kennedy"])])
        let follow3 = FollowSuggestions.ordered(all, picked: ["bars"]).map(\.name)
        XCTAssertEqual(follow3.first, "Zed's")
        XCTAssertEqual(Set(follow3), ["Zed's", "CSB SJU Campus Events", "Benedicta Arts Center"])
        let step = FollowSuggestions.schoolsStep(all)
        XCTAssertEqual(step.map(\.name), ["Kennedy", "Sartell"])
        XCTAssertEqual(step.map(\.photo), [nil, nil], "a crest, not its place's photo")
        XCTAssertEqual(step[0].logo?.url.absoluteString, "https://x.co/crest.png",
                       "its own crest, not its place's Search logo (CSB's and SJU's are the same)")
        XCTAssertEqual(step[0].twin, .init(type: .place, id: "k"), "its News still comes with it")

        // Follow 3 counts places alone: a school followed on the step after doesn't take one of its 3.
        let follow = resumed(on: .follow), form = AccountForm()
        let places = ["a", "b", "c"].map(tile)
        follow.toggleFollow(step[1].target)
        XCTAssertEqual(follow.nextBar(form: form, suggestions: places + step).title, "Follow 3 more")
        follow.toggleFollow(step[1].target)
    }

    /// St. Joseph Catholic's navy words vanish on the step's dark glass: there it shows its own white-letter logo, a
    /// file in the app (onboarding 62); its page keeps the colour one everywhere else.
    func testStJosephCatholicShowsItsWhiteLogoOnTheSchoolsStep() {
        let colour = "https://x.co/sjcs-colour.webp"
        let all = FollowSuggestions.build(
            places: [], schools: [],
            pages: [TownPageRow(id: "j", slug: "st-joseph-catholic", name: "St. Joseph Catholic School", kind: "School",
                                sourceName: nil, picture: colour, pictureKind: "logo")],
            events: [])
        XCTAssertEqual(all[0].logo?.url.absoluteString, colour)
        let step = FollowSuggestions.schoolsStep(all)
        XCTAssertEqual(step.map(\.name), ["St. Joseph Catholic"])
        XCTAssertEqual(step[0].logo?.url.lastPathComponent, "st-joseph-catholic-white.webp", "the bundled file")
    }

    /// Schools says Skip till a school or one of a school's activities is followed (onboarding 61).
    func testSchoolsSaysSkipTillASchoolOrAnActivityIsFollowed() {
        let all = FollowSuggestions.build(
            places: [poi("z", "Zed's", "bar")],
            schools: [LocalSchool(id: "sartell", uuid: "s1", name: "Sartell", schoolName: nil, logoUrl: nil)],
            pages: [TownPageRow(id: "e", slug: "csbsju-campus-events", name: "CSB SJU Campus Events", kind: "College",
                                sourceName: nil, picture: nil, pictureKind: nil)],
            events: [])
        let step = FollowSuggestions.schoolsStep(all), form = AccountForm()
        let schools = resumed(on: .schools)
        XCTAssertEqual(schools.nextBar(form: form, suggestions: all), OnboardingNext(title: "Skip", allowed: true))
        schools.toggleFollow(all[0].target)
        XCTAssertEqual(schools.nextBar(form: form, suggestions: all).title, "Skip", "a place isn't a school")
        let events = all.first { $0.key == "csbsju-campus-events" }!
        schools.toggleFollow(events.target)
        XCTAssertEqual(schools.nextBar(form: form, suggestions: all).title, "Skip", "Campus Events is Follow 3's")
        schools.toggleFollow(events.target)
        XCTAssertEqual(step.map(\.name), ["Sartell"])
        schools.toggleFollow(step[0].target)
        XCTAssertEqual(schools.nextBar(form: form, suggestions: all).title, "Next")
        schools.toggleFollow(step[0].target)
        schools.toggleFollow(FollowTarget(type: .activity, id: "girls-soccer"))
        XCTAssertEqual(schools.nextBar(form: form, suggestions: all), OnboardingNext(title: "Next", allowed: true))
        XCTAssertEqual(OnboardingStep.schools.question, "Follow any schools?")
        XCTAssertTrue(OnboardingStep.schools.night, "Follow 3's night")
    }

    /// The Schools step names every school Edit Profile's Schools row does, each once, the Town's own first; Campus
    /// Events, a page of CSB and SJU's events, stays in Follow 3.
    func testTheSchoolsStepNamesEverySchoolOnce() {
        let keys = Town.schoolsStep.map(\.key)
        XCTAssertEqual(Set(keys).count, keys.count)
        XCTAssertEqual(Set(keys), Set(Town.schoolTypes.flatMap { $0.schools.map(\.key) }).subtracting(["csbsju-campus-events"]))
        XCTAssertEqual(Array(keys.prefix(3)), ["kennedy", "st-joseph-catholic", "st-johns-prep"])
    }

    /// North and South Junior High each come right after the high school they feed, Apollo and Tech, and are found on
    /// Search's Schools row too (onboarding 63).
    func testNorthAndSouthJuniorHighFollowTheHighSchoolsTheyFeed() {
        let keys = Town.schoolsStep.map(\.key)
        XCTAssertEqual(keys.firstIndex(of: "north-junior-high"), keys.firstIndex(of: "apollo").map { $0 + 1 })
        XCTAssertEqual(keys.firstIndex(of: "south-junior-high"), keys.firstIndex(of: "tech").map { $0 + 1 })
        XCTAssertTrue(Set(["north-junior-high", "south-junior-high"]).isSubset(of: Town.searchSchools))
        let middle = Town.schoolTypes.first { $0.id == "middle" }?.schools.map(\.key) ?? []
        XCTAssertEqual(middle.prefix(4), ["kennedy", "st-joseph-catholic", "north-junior-high", "south-junior-high"])
    }

    func testSchoolsShowEachKindInTheTownsOrderUnderItsShortNames() {
        let all = FollowSuggestions.build(
            places: [poi("p1", "Sartell Cafe", "cafe")],
            schools: [LocalSchool(id: "sartell", uuid: "s", name: "Sartell", schoolName: "Sartell High School", logoUrl: nil),
                      LocalSchool(id: "apollo", uuid: "a", name: "Apollo", schoolName: "Apollo High School", logoUrl: nil),
                      LocalSchool(id: "cathedral", uuid: "c", name: "Cathedral", schoolName: "Cathedral High School", logoUrl: nil),
                      LocalSchool(id: "apollo-cathedral", uuid: "x", name: "Apollo-Cathedral", schoolName: nil, logoUrl: nil),
                      LocalSchool(id: "saint-johns", uuid: "j", name: "Saint John's", schoolName: "Saint John's University", logoUrl: nil)],
            pages: [TownPageRow(id: "p", slug: "csbsju-campus-events", name: "CSB SJU Campus Events", kind: "College",
                                sourceName: "CSB SJU Campus Events", picture: nil, pictureKind: nil),
                    TownPageRow(id: "j", slug: "st-joseph-catholic", name: "St. Joseph Catholic School", kind: "School",
                                sourceName: "St. Joseph Catholic School", picture: nil, pictureKind: nil)],
            events: [UpcomingTags(interests: ["live_music"], source: "St. Joseph Catholic School")])
        let names = { (id: String) in
            FollowSuggestions.tiles(Town.schoolTypes.first { $0.id == id }!, in: all).map(\.name)
        }
        // Apollo before Cathedral before Sartell whatever the read's order; no row live, no tile.
        XCTAssertEqual(names("high"), ["Apollo", "Cathedral", "Sartell"])
        XCTAssertEqual(names("middle"), ["St. Joseph Catholic", "Cathedral", "Sartell"])
        XCTAssertEqual(names("college"), ["Saint John's", "Campus Events"])
        // A school two kinds show counts once; the co-op no kind names is never a tile.
        XCTAssertEqual(FollowSuggestions.schoolTargets(in: all).count, 6)
        // A school page is a school: no pick fits it, and Follow 3 pulls it up with the others.
        let page = all.first { $0.key == "st-joseph-catholic" }!
        XCTAssertTrue(page.isSchool)
        XCTAssertTrue(page.interests.isEmpty)
        XCTAssertEqual(page.events, 1)
        XCTAssertEqual(FollowSuggestions.collegeTargets(in: all).count, 2)
    }

    func testFollowThreeShowsEveryPlaceAndSearchesEverything() {
        XCTAssertEqual(FollowSuggestions.ordered(town, picked: ["coffee"]).count, 6, "every place and page; the school has a step of its own")
        XCTAssertEqual(FollowSuggestions.search(town, "brew").map(\.name), ["Bad Habit"])
        XCTAssertEqual(FollowSuggestions.search(town, "school").map(\.name), ["Kennedy"], "kinds are searched too")
        XCTAssertTrue(FollowSuggestions.search(town, "zzz").isEmpty)
        // A page's logo shows bare, as a place's; a photo stays a photo.
        let pages = FollowSuggestions.build(places: [], schools: [], pages: [
            TownPageRow(id: "c1", slug: "city", name: "City", kind: "City government", sourceName: nil,
                        picture: "https://example.com/logo.png", pictureKind: "logo"),
            TownPageRow(id: "c2", slug: "campus", name: "Campus", kind: "College", sourceName: nil,
                        picture: "https://example.com/photo.webp", pictureKind: "photo")], events: [])
        XCTAssertEqual(pages.map { $0.logo?.url.absoluteString }, ["https://example.com/logo.png", nil])
    }

    /// Row 0, the 4 rows a phone shows under it, then further down.
    private var pullGrid: [FollowSuggestion] {
        FollowSuggestions.build(
            places: [poi("c1", "Local Blend", "coffee_shop"), poi("r1", "Krewe", "cajun_restaurant"), poi("b1", "Middy", "bar"),
                     // The four rows in sight under its row.
                     poi("k1", "Flour", "bakery"), poi("c0", "Brew Near", "coffee_shop"), poi("v1", "Vet", "veterinary_care"),
                     poi("c2", "Brew Two", "coffee_shop"), poi("g1", "Gym", "gym"), poi("r2", "Kay's", "restaurant")]
                + (1...6).map { poi("f\($0)", "F\($0)", "storage") }
                // Further down.
                + [poi("c3", "Brew Three", "coffee_shop"), poi("k2", "Bakery Two", "bakery"),
                   poi("c5", "Brew Five", "coffee_shop", entry: "five"), poi("c6", "Brew Six", "coffee_shop")]
                + (7...9).map { poi("f\($0)", "F\($0)", "storage") }
                + [poi("r3", "Grill Two", "restaurant"), poi("b2", "Pub", "bar")],
            schools: [LocalSchool(id: "sju", uuid: "s1", name: "SJU", schoolName: nil, logoUrl: nil),
                      LocalSchool(id: "csb", uuid: "s2", name: "CSB", schoolName: nil, logoUrl: nil)],
            pages: [], events: [UpcomingTags(interests: [], place: "five")])
    }

    func testFollowingAPlaceBringsPlacesOfItsKindRightBesideIt() {
        let grid = pullGrid
        let names = { (order: [FollowSuggestion]) in order.map(\.name) }
        let id = { (name: String) in grid.first { $0.name == name }!.target }

        // From below what's in sight: coffee shops first (two in common), the busiest first; 3 at most, right after it.
        let (once, moved) = FollowSuggestions.pull(grid, after: id("Local Blend"), follows: [id("Local Blend")])
        XCTAssertEqual(moved, [id("Brew Five"), id("Brew Three"), id("Brew Six")])
        XCTAssertEqual(Array(names(once).prefix(5)), ["Local Blend", "Brew Five", "Brew Three", "Brew Six", "Krewe"])
        XCTAssertEqual(Array(names(once).dropFirst(4)), names(grid).dropFirst().filter { !["Brew Five", "Brew Three", "Brew Six"].contains($0) },
                       "the rest keep their order, Brew Two in sight too")
        XCTAssertEqual(Set(names(once)), Set(names(grid)), "pulled, never added or lost")

        // A followed one and one in sight stay put; one in common still counts.
        let (twice, again) = FollowSuggestions.pull(grid, after: id("Flour"), follows: [id("Flour"), id("Brew Six")])
        XCTAssertEqual(again, [id("Grill Two")], "Brew Six is followed and Bakery Two in sight: they stay")
        XCTAssertEqual(Array(names(twice)[3...4]), ["Flour", "Grill Two"])

        // Nothing of its kind further down: nothing moves.
        XCTAssertTrue(FollowSuggestions.pull(grid, after: id("Vet"), follows: [id("Vet")]).moved.isEmpty)
        XCTAssertTrue(FollowSuggestions.pull(grid, after: id("SJU"), follows: [id("SJU")]).moved.isEmpty, "CSB is in sight")
    }

    /// BP app onboarding 79: what a follow brings stands right after the tile tapped, taken from out of sight, and
    /// nothing at or above that tile moves. (A circle that makes room takes no tap while it slides: the grid's guard.)
    func testThreeFollowsEachBringPlacesBesideTheTileTapped() {
        var order = pullGrid, follows = Set<FollowTarget>()
        for name in ["Local Blend", "Krewe", "Middy"] {
            let i = order.firstIndex { $0.name == name }!
            follows.insert(order[i].target)
            let (next, moved) = FollowSuggestions.pull(order, after: order[i].target, follows: follows)
            XCTAssertFalse(moved.isEmpty, "\(name) still brings places like it")
            XCTAssertEqual(next.prefix(i + 1).map(\.name), order.prefix(i + 1).map(\.name), "nothing at or above \(name) moves")
            XCTAssertEqual(next.dropFirst(i + 1).prefix(moved.count).map(\.target), moved, "they stand right after \(name)")
            XCTAssertTrue(moved.allSatisfy { m in order.firstIndex { $0.target == m }! >= (i / 3 + 1 + FollowSuggestions.rowsInSight) * 3 },
                          "each from out of sight, so no circle in sight vanishes to grow again")
            order = next
        }
    }

    // MARK: Follow places with something to see (BP app onboarding 79)

    private func pictured(_ id: String, _ name: String, _ type: String, entry: String? = nil) -> POI {
        POI(id: id, placeId: nil, name: name, lat: 0, lon: 0, family: .business, primaryType: type, types: [],
            address: nil, logoUrl: "https://x.co/\(id).png", entryId: entry)
    }

    /// A circle needs a picture and an Event or News in the app, coming or past; the search box still finds the rest.
    func testOnlyAPlaceWithAPictureAndSomethingInTheAppHasACircle() {
        let places = [pictured("p1", "Bakery", "bakery", entry: "bakery"), pictured("p2", "Quiet Shop", "gift_shop", entry: "quiet"),
                      poi("p3", "No Face", "bar", entry: "noface"), pictured("p4", "No Entry", "cafe")]
        let pages = [TownPageRow(id: "g1", slug: "band", name: "The Band", kind: "Organizer", sourceName: "The Band",
                                 picture: nil, pictureKind: nil),
                     TownPageRow(id: "g2", slug: "paper", name: "The Paper", kind: "Organizer", sourceName: "The Paper",
                                 picture: "https://x.co/paper.png", pictureKind: "logo")]
        let items = FollowItems(entries: ["bakery", "noface"], sources: ["The Band", "The Paper"])
        let all = FollowSuggestions.build(places: places, schools: [], pages: pages, events: [], items: items)
        XCTAssertEqual(FollowSuggestions.grid(all, picked: []).map(\.name), ["Bakery", "The Paper"])
        XCTAssertEqual(FollowSuggestions.search(FollowSuggestions.ordered(all, picked: []), "no face").map(\.name), ["No Face"])
        // The items read failed: nobody leaves for it; the ones with no picture still do, so the grid is never empty for it.
        let unread = FollowSuggestions.build(places: places, schools: [], pages: pages, events: [])
        XCTAssertEqual(Set(FollowSuggestions.grid(unread, picked: []).map(\.name)), ["Bakery", "Quiet Shop", "No Entry", "The Paper"])
    }

    /// Jesse, 2026-12-30: "only do logos unless the place doesnt have a logog", and "schools are not on this page".
    func testALogoLeadsAndNoSchoolIsOnThePage() {
        let photo = PlacePicture(url: URL(string: "https://x.co/p.webp")!, kind: .photo)
        var krewe = pictured("p1", "Krewe", "restaurant", entry: "krewe")
        krewe.followSpot = FollowSpot(spot: 1, photo: photo.url)
        let all = FollowSuggestions.build(places: [krewe, poi("p2", "Ball Park", "park", entry: "park"),
                                                   pictured("p3", "District 742", "school_district", entry: "742")],
                                          photos: ["krewe": [photo], "park": [photo]], schools: [], pages: [], events: [])
        XCTAssertNil(all[0].photo, "its logo, though its spot names a photo")
        XCTAssertEqual(all[1].photo, photo.url, "no logo: its photo")
        XCTAssertEqual(FollowSuggestions.grid(all, picked: []).map(\.name), ["Krewe", "Ball Park"])
        XCTAssertTrue(FollowSuggestions.search(FollowSuggestions.ordered(all, picked: []), "742").isEmpty, "nor in its search")
    }

    /// Jesse, 2026-12-30: "have the college first and if they follow that then the sub actagories show".
    func testACollegesPartsComeOutBesideItOnceItIsFollowed() {
        let page = { (id: String, name: String, whole: String?) in
            TownPageRow(id: id, slug: id, name: name, kind: "College", sourceName: name, picture: "https://x.co/\(id).webp",
                        pictureKind: "photo", partOf: whole)
        }
        let all = FollowSuggestions.build(
            places: [pictured("p1", "Bakery", "bakery", entry: "bakery")], schools: [],
            pages: [page("c0", "CSB SJU", nil), page("c1", "Music", "c0"), page("c2", "Libraries", "c0"),
                    page("c3", "Quiet Institute", "c0")],
            events: [UpcomingTags(interests: [], source: "Music"), UpcomingTags(interests: [], source: "Music")],
            items: FollowItems(entries: ["bakery"], sources: ["Music", "Libraries"]))
        let college = FollowTarget(type: .page, id: "c0")
        let grid = FollowSuggestions.grid(all, picked: [])
        XCTAssertEqual(grid.map(\.name), ["CSB SJU", "Bakery"], "one circle for the college, which has what its parts have")
        XCTAssertEqual(grid[0].events, 2)
        let (next, moved) = FollowSuggestions.pull(grid, after: college, follows: [college],
                                                   parts: FollowSuggestions.parts(of: college, in: all))
        XCTAssertEqual(next.map(\.name), ["CSB SJU", "Music", "Libraries", "Bakery"], "every part with a circle, right beside it")
        XCTAssertEqual(moved.count, 2)
        XCTAssertTrue(FollowSuggestions.pull(next, after: college, follows: [college],
                                             parts: FollowSuggestions.parts(of: college, in: all)).moved.isEmpty, "once")
        XCTAssertEqual(FollowSuggestions.grid(all, picked: [], follows: [college]).map(\.name), ["CSB SJU", "Music", "Libraries", "Bakery"],
                       "and they are there when the page comes back")
        XCTAssertEqual(FollowSuggestions.search(FollowSuggestions.ordered(all, picked: []), "quiet").map(\.name), ["Quiet Institute"])
    }

    func testFollowsWaitOnThePhoneUntilTheFlowIsDoneAndAreTakenOnce() {
        let store = OnboardingStore(defaults: defaults)
        let a = FollowTarget(type: .place, id: "p1"), b = FollowTarget(type: .team, id: "k1")
        store.toggleFollow(a); store.toggleFollow(b); store.toggleFollow(a)
        XCTAssertEqual(store.follows, [b])
        XCTAssertEqual(OnboardingStore(defaults: defaults).follows, [b], "kept over a relaunch")
        XCTAssertEqual(OnboardingStore.takeFollows(defaults), [], "nothing goes up mid-flow")
        store.finish()
        XCTAssertEqual(OnboardingStore.takeFollows(defaults), [b])
        XCTAssertEqual(OnboardingStore.takeFollows(defaults), [], "taken once")
    }

    // MARK: Find friends (ticket 23)

    func testRequestsToggleAndOutliveARelaunch() {
        let store = OnboardingStore(defaults: defaults)
        store.toggleRequest("sam")
        store.toggleRequest("maya")
        store.toggleRequest("sam")
        XCTAssertEqual(store.requests, ["maya"])
        XCTAssertEqual(OnboardingStore(defaults: defaults).requests, ["maya"])
    }

    func testRequestsWaitForTheFinishAndTheSavedName() async {
        let store = OnboardingStore(defaults: defaults)
        store.name = "Avery"
        store.toggleRequest("maya")
        var sent: [String] = []
        await store.sendRequests { sent.append($0) }
        XCTAssertEqual(sent, [], "not before the flow is done")
        store.finish()
        await store.sendRequests { sent.append($0) }
        XCTAssertEqual(sent, [], "not before the name is on the account")
        await store.saveAnswers { _, _, _ in }
        await store.sendRequests { sent.append($0) }
        XCTAssertEqual(sent, ["maya"])
        XCTAssertEqual(store.requests, [])
    }

    func testNoSignalKeepsTheRequestsAndARefusalDropsThem() async {
        let store = OnboardingStore(defaults: defaults)
        store.name = "Avery"
        store.toggleRequest("maya")
        store.toggleRequest("sam")
        store.finish()
        await store.saveAnswers { _, _, _ in }
        await store.sendRequests { _ in throw URLError(.notConnectedToInternet) }
        XCTAssertEqual(OnboardingStore(defaults: defaults).requests, ["maya", "sam"], "kept for the next launch")
        await store.sendRequests { id in
            if id == "maya" { throw SupabaseError(message: "friend_limit", status: 400) }
        }
        XCTAssertEqual(store.requests, [], "the server answered both: one refused, one sent")
    }

    // MARK: Contacts' one button (onboarding 37, mock v8)

    /// On Contacts with Profile's name typed, as a real flow gets there.
    private func onContacts() -> OnboardingStore {
        let store = OnboardingStore(defaults: defaults)
        store.name = "Avery"
        while store.step != .contacts { store.next() }
        return store
    }

    func testTheButtonCountsWhoIsTicked() {
        let store = onContacts()
        XCTAssertEqual(store.contactsButton, "Next")
        store.toggleRequest("maya")
        XCTAssertEqual(store.contactsButton, "Add 1 friend")
        store.toggleRequest("sam")
        XCTAssertEqual(store.contactsButton, "Add 2 friends")
        store.toggleRequest("maya")
        XCTAssertEqual(store.contactsButton, "Add 1 friend")
    }

    func testTickingTwoAndPressingTheButtonSendsTwoAndMovesOn() async {
        let store = onContacts()
        store.toggleRequest("maya")
        store.toggleRequest("sam")
        store.next()
        XCTAssertEqual(store.step, .alerts, "the button moves on to the ask")
        store.answeredAlerts()
        XCTAssertTrue(store.finished)
        await store.saveAnswers { _, _, _ in }
        var sent: [String] = []
        await store.sendRequests { sent.append($0) }
        XCTAssertEqual(sent, ["maya", "sam"])
    }

    func testNoneTickedMovesOnWithNoneSent() async {
        let store = onContacts()
        store.next()
        store.answeredAlerts()
        XCTAssertTrue(store.finished)
        await store.saveAnswers { _, _, _ in }
        var sent: [String] = []
        await store.sendRequests { sent.append($0) }
        XCTAssertEqual(sent, [])
    }

    /// Ticked on Contacts, back to Find your friends, then Not now: none go (onboarding 37's review).
    func testNotNowSendsNoneOfTheTickedRequests() async {
        let store = onContacts()
        store.toggleRequest("maya")
        store.toggleRequest("sam")
        store.back()
        XCTAssertEqual(store.step, .friends)
        store.skipFriends()
        store.answeredAlerts()
        XCTAssertTrue(store.finished)
        await store.saveAnswers { _, _, _ in }
        var sent: [String] = []
        await store.sendRequests { sent.append($0) }
        XCTAssertEqual(sent, [])
        XCTAssertEqual(OnboardingStore(defaults: defaults).requests, [], "none wait for a relaunch either")
    }

    /// Refused on Apple's contacts prompt: the flow ends there, as Not now, with nobody sent; allowed
    /// goes on to Contacts. An answer landing once off Find your friends moves nothing.
    func testContactsRefusedEndsTheFlowAndAllowedGoesOnToContacts() async {
        let refused = onContacts()
        refused.toggleRequest("maya")
        refused.back()
        refused.answeredContacts(allowed: false)
        XCTAssertEqual(refused.step, .alerts, "refused goes on to the ask, as Not now")
        refused.answeredAlerts()
        XCTAssertTrue(refused.finished)
        XCTAssertTrue(refused.finishedHere, "the Done island's")
        XCTAssertEqual(refused.requests, [])

        defaults.removePersistentDomain(forName: "OnboardingStoreTests")
        let allowed = onContacts()
        allowed.back()
        allowed.answeredContacts(allowed: true)
        XCTAssertEqual(allowed.step, .contacts)
        allowed.answeredContacts(allowed: false)
        XCTAssertEqual(allowed.step, .contacts, "a second tap's answer doesn't end the flow")
        XCTAssertFalse(allowed.finished)
    }

    /// Contacts allowed, but the phone holds nobody to show: the step is skipped, on and back (BP app onboarding 52).
    func testNoContactToShowSkipsContacts() {
        let store = onContacts()
        store.back()
        store.answeredContacts(allowed: true, toShow: false)
        XCTAssertEqual(store.step, .alerts, "past Contacts, to the ask")
        store.back()
        XCTAssertEqual(store.step, .friends, "and back past it")
        store.answeredContacts(allowed: true, toShow: true)
        XCTAssertEqual(store.step, .contacts, "a contact added since shows the step")
    }

    // MARK: The alerts ask (BP app notifications 05)

    /// Every way to Done passes the ask while this phone hasn't answered Apple: Not now on Find your friends included,
    /// which skips Contacts (most neighbours). Back goes where it came from (BP app backlog 65), and a second answer
    /// moves nothing.
    func testEveryWayToDonePassesTheAskOnce() {
        let notNow = OnboardingStore(defaults: defaults)
        while notNow.step != .friends { notNow.next() }
        notNow.skipFriends()
        XCTAssertEqual(notNow.step, .alerts)
        XCTAssertEqual(notNow.barIndex, notNow.barTotal, "its dash is the last")
        XCTAssertFalse(notNow.finished)
        notNow.back()
        XCTAssertEqual(notNow.step, .friends, "Back from the ask goes to Find your friends, skipping Contacts as it came")
        notNow.skipFriends()
        notNow.answeredAlerts()
        XCTAssertTrue(notNow.finished)
        XCTAssertTrue(notNow.finishedHere)

        defaults.removePersistentDomain(forName: "OnboardingStoreTests")
        let early = onContacts()
        early.answeredAlerts()
        XCTAssertFalse(early.finished, "an answer off the ask moves nothing")
    }

    /// Not now under the ask's Next: Done with Apple's question unasked, for the app to ask later (BP app backlog 65).
    func testNotNowOnTheAskFinishesUnasked() {
        XCTAssertEqual(OnboardingStep.alerts.slot, "Not now")
        let store = onContacts()
        store.next()
        XCTAssertEqual(store.step, .alerts)
        store.skipAlerts()
        XCTAssertTrue(store.finished)
        XCTAssertTrue(store.finishedHere)
        XCTAssertFalse(store.alertsAnswered, "Apple's question is still to come")
    }

    /// Back from the ask returns to Contacts, or to the business page a yes came from, which asks again.
    func testBackFromTheAskGoesWhereItCameFrom() {
        let contacts = onContacts()
        contacts.next()
        contacts.back()
        XCTAssertEqual(contacts.step, .contacts)

        defaults.removePersistentDomain(forName: "OnboardingStoreTests")
        let owner = onBirthday()
        owner.birthday = day("1990-05-01")
        while owner.step != .schools { owner.next() }
        owner.next()   // the business page, after Schools (onboarding 76)
        owner.answerBusiness(true)
        XCTAssertEqual(owner.step, .alerts)
        owner.back()
        XCTAssertEqual(owner.screen, .business, "back on the business page, to answer again")
        XCTAssertFalse(OnboardingStore.takeSetup(defaults), "the yes taken back opens no business setup")
        owner.answerBusiness(false)
        XCTAssertEqual(owner.step, .friends)
    }

    /// The dashes start at Interests: Birthday, the kids page and the Photo step show none. The business page, after
    /// Schools, has its own: seven dashes for 18 and up, six under 18 (BP app onboarding 76).
    func testTheDashesStartAtInterestsAndCountTheBusinessPage() {
        let adult = onBirthday()
        adult.birthday = day("1990-05-01")
        XCTAssertEqual(adult.barIndex, 0)
        adult.next()
        XCTAssertEqual(adult.step, .kids)
        XCTAssertFalse(adult.screen.dashes, "none on the kids page (onboarding 75)")
        adult.next()
        XCTAssertEqual(adult.step, .photo)
        XCTAssertFalse(adult.askingBusiness, "the business page waits for Schools")
        XCTAssertFalse(adult.screen.dashes)
        adult.next()
        XCTAssertEqual(adult.step, .interests)
        XCTAssertEqual(adult.barIndex, 1)
        XCTAssertEqual(adult.barTotal, 7)
        while adult.step != .schools { adult.next() }
        XCTAssertEqual(adult.barIndex, 3)
        adult.next()
        XCTAssertTrue(adult.askingBusiness)
        XCTAssertTrue(adult.screen.dashes, "its dash, after Schools'")
        XCTAssertEqual(adult.barIndex, 4)
        adult.answerBusiness(false)
        XCTAssertEqual(adult.step, .friends)
        XCTAssertEqual(adult.barIndex, 5)

        defaults.removePersistentDomain(forName: "OnboardingStoreTests")
        let teen = onBirthday()
        teen.birthday = day("2011-05-01")
        XCTAssertEqual(teen.barTotal, 6, "no business page under 18, so no dash for it")
        teen.next()
        XCTAssertEqual(teen.barIndex, 0)
        while teen.step != .schools { teen.next() }
        XCTAssertEqual(teen.barIndex, 3)
        teen.next()
        XCTAssertEqual(teen.step, .friends)
        XCTAssertEqual(teen.barIndex, 4)
    }

    /// A phone that has answered Apple's question before (a second account on it) goes straight to Done.
    func testAPhoneThatAnsweredBeforeSkipsTheAsk() {
        let contacts = onContacts()
        contacts.alertsAnswered = true
        contacts.next()
        XCTAssertTrue(contacts.finished)

        defaults.removePersistentDomain(forName: "OnboardingStoreTests")
        let notNow = OnboardingStore(defaults: defaults)
        notNow.alertsAnswered = true
        while notNow.step != .friends { notNow.next() }
        notNow.skipFriends()
        XCTAssertTrue(notNow.finished)
    }

    func testTooYoungForgetsTheRequests() {
        let store = OnboardingStore(defaults: defaults)
        store.toggleRequest("maya")
        store.reset()
        XCTAssertEqual(OnboardingStore(defaults: defaults).requests, [])
    }

    // MARK: Which screen is up, and what Next does on it (BP app codebase-health-3 15)

    /// A store resumed on `step`, as a relaunch would. The kids page and the Photo step come after Birthday, so they
    /// have one.
    private func resumed(on step: OnboardingStep) -> OnboardingStore {
        defaults.set("\(step)", forKey: "onboarding.step")
        if step == .photo || step == .kids { defaults.set("2001-10-24", forKey: "onboarding.birthday") }
        return OnboardingStore(defaults: defaults)
    }

    private func tile(_ id: String) -> FollowSuggestion {
        FollowSuggestion(target: .init(type: .place, id: id), name: id, kind: nil, picture: nil)
    }

    func testEachStepsNextBeforeItsAnswered() {
        let form = AccountForm()
        let expected: [(OnboardingStep, String, Bool, Int, OnboardingNext.Action)] = [
            (.welcome, "Next", true, 0, .next),
            (.greeting, "Next", true, 0, .next),
            (.facebook, "Continue with Facebook", true, 0, .linkFacebook),
            (.name, "Next", false, 0, .next),
            (.color, "Skip", true, 0, .next),
            (.event, "Skip", true, 0, .next),
            (.gender, "Skip", true, 0, .next),
            (.birthday, "Next", false, 0, .next),
            (.kids, "Skip", true, 0, .next),
            (.photo, "Next", false, 0, .next),
            (.interests, "Pick 3 more", false, 3, .burst),
            (.follow, "Next", true, 0, .next),
            (.schools, "Skip", true, 0, .next),
            (.facebookFriends, "Next", true, 0, .next),
            (.friends, "Next", true, 0, .askContacts),
            (.contacts, "Next", true, 0, .next),
            (.alerts, "Next", true, 0, .askAlerts),
        ]
        XCTAssertEqual(expected.map(\.0), OnboardingStep.allCases, "a step with no row here")
        for (step, title, allowed, count, action) in expected {
            defaults.removePersistentDomain(forName: "OnboardingStoreTests")
            let store = resumed(on: step)
            XCTAssertEqual(store.screen, .step(step))
            XCTAssertEqual(store.nextBar(form: form, suggestions: nil),
                           OnboardingNext(title: title, allowed: allowed, count: count, action: action), "\(step)")
        }
    }

    func testEachStepsNextOnceItsAnswered() {
        let form = AccountForm()
        let name = resumed(on: .name)
        name.name = "  "
        XCTAssertFalse(name.nextBar(form: form, suggestions: nil).allowed, "spaces aren't a name")
        name.name = "Avery"
        XCTAssertTrue(name.nextBar(form: form, suggestions: nil).allowed)
        let photo = resumed(on: .photo)
        photo.photo = Data([1])
        XCTAssertTrue(photo.nextBar(form: form, suggestions: nil).allowed)
        let birthday = resumed(on: .birthday)
        birthday.birthday = Date(timeIntervalSince1970: 0)
        XCTAssertTrue(birthday.nextBar(form: form, suggestions: nil).allowed)
        let contacts = resumed(on: .contacts)
        contacts.toggleRequest("maya")
        contacts.toggleRequest("sam")
        XCTAssertEqual(contacts.nextBar(form: form, suggestions: nil),
                       OnboardingNext(title: "Add 2 friends", allowed: true, count: 2))
    }

    /// Pick 3 counts the circles down to Next.
    func testInterestsCountsItsCirclesDownToNext() {
        let store = resumed(on: .interests)
        let circles = Interests.circles
        let form = AccountForm()
        store.interests = circles[0].ids
        XCTAssertEqual(store.nextBar(form: form, suggestions: nil).title, "Pick 2 more")
        store.interests += circles[1].ids
        let one = store.nextBar(form: form, suggestions: nil)
        XCTAssertEqual([one.title, "\(one.count)", "\(one.allowed)"], ["Pick 1 more", "1", "false"])
        store.interests += circles[2].ids
        XCTAssertEqual(store.nextBar(form: form, suggestions: nil),
                       OnboardingNext(title: "Next", allowed: true, count: 0, action: .burst))
    }

    /// Follow 3 asks for 3 only with 3 to show: while the read is out, after it failed and when it found
    /// fewer than 3, Next goes on (SPEC: never block on the network).
    func testFollowThreeNeverBlocksWithFewerThanThreeToShow() {
        let store = resumed(on: .follow)
        let form = AccountForm()
        let free = OnboardingNext(title: "Next", allowed: true)
        XCTAssertEqual(store.nextBar(form: form, suggestions: nil), free, "read still out")
        XCTAssertEqual(store.nextBar(form: form, suggestions: []), free, "read failed")
        XCTAssertEqual(store.nextBar(form: form, suggestions: [tile("a"), tile("b")]), free, "only 2 to show")
        let four = ["a", "b", "c", "d"].map(tile)
        XCTAssertEqual(store.nextBar(form: form, suggestions: four),
                       OnboardingNext(title: "Follow 3 more", allowed: false, count: 3))
        store.toggleFollow(four[0].target)
        store.toggleFollow(four[1].target)
        XCTAssertEqual(store.nextBar(form: form, suggestions: four).title, "Follow 1 more")
        store.toggleFollow(tile("elsewhere").target)
        XCTAssertEqual(store.nextBar(form: form, suggestions: four).title, "Follow 1 more", "only the tiles shown count")
        store.toggleFollow(four[2].target)
        XCTAssertEqual(store.nextBar(form: form, suggestions: four), free)
    }

    /// Under 13 is a screen of its own over Birthday: its grey, no dashes, and Close.
    func testUnderThirteenIsItsOwnScreenWithClose() {
        let store = resumed(on: .birthday)
        store.birthday = Calendar.current.date(byAdding: .year, value: -10, to: .now)
        store.next()
        XCTAssertEqual(store.screen, .tooYoung)
        XCTAssertEqual(store.screen.tint, Hue.bigArtTooYoung)
        XCTAssertFalse(store.screen.dashes)
        XCTAssertEqual(store.nextBar(form: AccountForm(), suggestions: nil),
                       OnboardingNext(title: "Close", allowed: true, action: .close))
        store.notTooYoung()
        XCTAssertEqual(store.screen, .step(.birthday))
        XCTAssertFalse(store.screen.dashes, "the typed pages show no dashes")
    }

    /// Log in, Create account and each Forgot password step are each a screen of their own (VoiceOver's focus moves
    /// on each), with no Big art colour or deep backdrop, and their Next sends the boxes once they're filled in.
    func testAccountScreensEachHaveTheirOwnNext() {
        let store = resumed(on: .welcome)
        let form = AccountForm()
        let ways: [OnboardingAccount] = [.create, .logIn, .forgot, .code, .newPassword]
        var seen: Set<OnboardingScreen> = [.tooYoung]
        OnboardingStep.allCases.forEach { seen.insert(.step($0)) }
        for way in ways {
            store.open(way)
            XCTAssertEqual(store.screen, .account(way))
            XCTAssertTrue(seen.insert(store.screen).inserted, "\(way) shares a screen")
            XCTAssertNil(store.screen.tint)
            XCTAssertFalse(store.screen.deep || store.screen.dashes || store.screen.typed)
            XCTAssertEqual(store.nextBar(form: form, suggestions: nil),
                           OnboardingNext(title: way.button, allowed: false, action: .submit), "\(way)")
        }
        // The email way only: a phone number's "Next" rests on whether texts work on this Mac (`PhoneSignIn.isOn`).
        store.open(.logIn)
        form.email = "avery@example.com"
        form.password = "secret1"
        XCTAssertEqual(store.nextBar(form: form, suggestions: nil),
                       OnboardingNext(title: "Log in", allowed: true, action: .submit))
        store.open(nil)
        XCTAssertEqual(store.screen, .step(.welcome))
    }

    /// The Done pill's words (onboarding 65): the first name and dots, then the welcome in capitals.
    func testTheDonePillSaysTheNameThenTheWelcome() {
        XCTAssertEqual(OnboardingDone(name: "Jesse Johnson", ended: {}).hey, "Jesse…")
        XCTAssertEqual(OnboardingDone(name: nil, ended: {}).hey, "Hey…", "never neighbor")
        XCTAssertEqual(OnboardingDone.welcome, "WELCOME TO BLOCKPARTY!!!!")
    }
}
