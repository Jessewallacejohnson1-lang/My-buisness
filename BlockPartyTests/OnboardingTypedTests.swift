//
//  OnboardingTypedTests.swift
//  BlockPartyTests — onboarding's typed pages (BP app onboarding 73): when each letter shows and ticks, the
//  questions that lead with the name, and the new answers (a color, an event, four genders) kept and dropped.
//

import XCTest
@testable import BlockParty

@MainActor
final class OnboardingTypedTests: XCTestCase {
    private var defaults: UserDefaults!

    override func setUp() {
        defaults = UserDefaults(suiteName: "OnboardingTypedTests")!
        defaults.removePersistentDomain(forName: "OnboardingTypedTests")
    }

    // MARK: The script's timings, measured off the Reference

    func testAQuestionTypesALetterEach34MsAndTheAnswerComes300MsAfterTheLast() {
        let timed = TypedScript.timed(TypedScript.question("What’s your gender?"), lead: TypedScript.pageLead)
        XCTAssertEqual(timed.paragraphs[0].lines[0].start, 0.7, "0.7 s after the tap that left the page before")
        XCTAssertEqual(timed.end, 0.7 + 19 * 0.034, accuracy: 0.0001)
        XCTAssertEqual(timed.answer, timed.end + 0.3, accuracy: 0.0001)
        XCTAssertEqual(timed.ticks.count, 17, "one tick for each letter that is not a space")
        XCTAssertEqual(timed.ticks[0], 0.7, accuracy: 0.0001)
        XCTAssertEqual(timed.ticks[1] - timed.ticks[0], 0.034, accuracy: 0.0001)
        XCTAssertEqual(timed.ticks[6] - timed.ticks[5], 0.068, accuracy: 0.0001, "no tick on the space after What’s")
    }

    func testTheWelcomeBreathesAfterHeyAndPausesBetweenParagraphs() {
        let timed = TypedScript.timed(TypedScript.welcome, lead: TypedScript.lead)
        let hey = timed.paragraphs[0].lines[0], welcome = timed.paragraphs[0].lines[1]
        XCTAssertEqual(hey.start, 0.5, "0.5 s before the first letter")
        XCTAssertEqual(welcome.start, 0.5 + 4 * 0.034 + 0.25, accuracy: 0.0001, "a 0.25 s breath after Hey!")
        XCTAssertEqual(welcome.logoStart, welcome.start + 11 * 0.034, accuracy: 0.0001, "the name after Welcome to and a space")
        let logoEnd = welcome.logoStart + 11 * 0.034
        XCTAssertEqual(timed.paragraphs[0].sourceAt, logoEnd + 0.2, accuracy: 0.0001)
        let need = timed.paragraphs[1].lines[0]
        XCTAssertEqual(need.words, "Connecting socially is a human need.")
        XCTAssertEqual(need.start, logoEnd + 1.35, accuracy: 0.0001, "1.35 s between paragraphs")
        XCTAssertEqual(timed.paragraphs.count, 2, "the study has a page of its own")
        XCTAssertEqual(timed.end, need.start + Double(need.words.count) * 0.034, accuracy: 0.0001)
        let letters = TypedScript.welcome.flatMap(\.lines).reduce(0) { $0 + $1.words.filter { !$0.isWhitespace }.count }
        XCTAssertEqual(timed.ticks.count, letters + 11, "each letter, and the name's 11")
        XCTAssertEqual(timed.ticks, timed.ticks.sorted(), "in the order they fire")
    }

    func testTheStudyTypesAfterTheGreetingHasGoneAndIsTheLastWord() {
        let greeting = TypedScript.timed(TypedScript.welcome, lead: TypedScript.lead, answerAfter: 0)
        XCTAssertEqual(greeting.answer, greeting.end, "the hold counts from the greeting's last letter")
        XCTAssertEqual(TypedScript.hold, 1.4)
        let timed = TypedScript.timed(TypedScript.study, lead: TypedScript.pageLead)
        let fact = timed.paragraphs[0]
        XCTAssertEqual(fact.lines[0].start, 0.7, "0.7 s after the greeting starts to fade")
        XCTAssertEqual(fact.source, "University College London, 2019 · adults 50+")
        XCTAssertEqual(fact.sourceAt, fact.lines[0].start + Double(fact.lines[0].words.count) * 0.034 + 0.2, accuracy: 0.0001)
        XCTAssertEqual(timed.paragraphs.count, 1, "the fact is the last paragraph: no \"Let’s find yours.\"")
        XCTAssertEqual(timed.answer, timed.end + 0.3, accuracy: 0.0001, "then Next")
        XCTAssertTrue(TypedScript.welcomeSpoken.contains("Connecting socially is a human need. Going to a community event"))
    }

    func testALetterFadesInOver100Ms() {
        XCTAssertEqual(TypedScript.strength(letter: 2, start: 1, clock: 1.05), 0, "not its turn yet")
        XCTAssertEqual(TypedScript.strength(letter: 2, start: 1, clock: 1.068 + 0.05), 0.5, accuracy: 0.0001)
        XCTAssertEqual(TypedScript.strength(letter: 2, start: 1, clock: 3), 1)
    }

    func testATickMoreThanOneLetterLateIsSkipped() {
        XCTAssertTrue(TypedScript.ticks(due: 1, now: 1.02))
        XCTAssertFalse(TypedScript.ticks(due: 1, now: 1.2), "back from the background: no burst")
    }

    // MARK: The questions that lead with the name

    func testTheColorAndEventQuestionsLeadWithTheFirstWordOfTheName() {
        let store = OnboardingStore(defaults: defaults)
        store.name = "Avery Lund"
        XCTAssertEqual(store.typedQuestion(.color), "Hey Avery, pick a color.")
        XCTAssertEqual(store.typedQuestion(.event), "Avery, what’s an event you love going to?")
        XCTAssertEqual(store.typedQuestion(.gender), "What’s your gender?")
        store.name = "Bartholomew-James Lund"
        XCTAssertEqual(store.typedQuestion(.event), "What’s an event you love going to?", "a first word past 14 letters is left out")
        store.name = ""
        XCTAssertEqual(store.typedQuestion(.color), "Pick a color.")
    }

    // MARK: The new answers

    func testColorEventAndGenderSaySkipTillAnswered() {
        let store = OnboardingStore(defaults: defaults)
        func bar() -> OnboardingNext { store.nextBar(form: AccountForm(), suggestions: nil) }
        while store.step != .color { store.next() }
        XCTAssertEqual(bar().title, "Skip")
        XCTAssertTrue(bar().allowed)
        store.color = "teal"
        XCTAssertEqual(bar().title, "Next")
        store.next()
        XCTAssertEqual(bar().title, "Skip")
        store.eventAnswer = "  "
        XCTAssertEqual(bar().title, "Skip", "spaces aren't an answer")
        store.eventAnswer = "Joetown Rocks"
        XCTAssertEqual(bar().title, "Next")
        store.next()
        XCTAssertEqual(bar().title, "Skip")
        store.gender = "nonbinary"
        XCTAssertEqual(bar().title, "Next")
        store.next()
        XCTAssertFalse(bar().allowed, "Birthday waits for the wheel to turn")
    }

    func testTheColorTheEventAndTheFourGendersAreKeptAndReset() {
        XCTAssertEqual(TypedGenderPills.genders.map(\.value), ["female", "male", "nonbinary", "other"])
        XCTAssertEqual(OnboardingColor.allCases.map(\.rawValue),
                       ["yellow", "red", "pink", "violet", "blue", "sky", "teal", "green", "silver"])
        let store = OnboardingStore(defaults: defaults)
        for gender in TypedGenderPills.genders.map(\.value) {
            store.gender = gender
            XCTAssertEqual(OnboardingStore(defaults: defaults).gender, gender)
        }
        store.color = "sky"
        store.eventAnswer = "Friday fish fry"
        let again = OnboardingStore(defaults: defaults)
        XCTAssertEqual(again.color, "sky")
        XCTAssertEqual(again.eventAnswer, "Friday fish fry")
        XCTAssertEqual(again.event, "Friday fish fry")
        store.reset()
        let fresh = OnboardingStore(defaults: defaults)
        XCTAssertNil(fresh.color)
        XCTAssertNil(fresh.gender)
        XCTAssertNil(fresh.event, "nothing an under-13 typed stays on the phone")
        XCTAssertNil(defaults.string(forKey: OnboardingStore.eventKey))
    }

    /// The business page sits after Schools (Jesse, 2026-12-25: "move the buisness organiztion to the one right
    /// before add friends"); its Yes goes in past the friends steps (onboarding 76).
    func testABusinessYesAfterSchoolsGoesInPastTheFriendsSteps() {
        let store = OnboardingStore(defaults: defaults)
        store.alertsAnswered = true
        while store.step != .birthday { store.next() }
        store.birthday = OnboardingAge.calendar.date(from: DateComponents(year: 1990, month: 5, day: 1))
        var steps: [OnboardingStep] = []
        while !store.askingBusiness { store.next(); steps.append(store.step) }
        XCTAssertEqual(steps, [.kids, .photo, .interests, .follow, .schools, .schools])
        XCTAssertEqual(store.screen, .business)
        store.answerBusiness(true)
        XCTAssertTrue(store.finished, "no friends steps for a business sign-up")
        XCTAssertEqual(store.step, .schools)
    }

    /// The buttons wear the color picked from "pick a color" on; before it, and with none, BP yellow (onboarding 76).
    func testTheButtonsWearThePickedColorFromTheColorPageOn() {
        XCTAssertFalse(OnboardingScreen.step(.name).colored)
        XCTAssertFalse(OnboardingScreen.account(.create).colored)
        for screen in [OnboardingScreen.step(.color), .step(.photo), .step(.interests), .step(.alerts), .business, .tooYoung] {
            XCTAssertTrue(screen.colored, "\(screen)")
        }
        XCTAssertEqual(OnboardingColor.allCases.filter(\.whiteWords), [.red, .pink, .violet, .blue],
                       "white words on the four deep colors, ink on the rest")
        XCTAssertEqual(OnboardingColor.words(nil), Hue.onBrandDisc)
        XCTAssertEqual(OnboardingColor.words(.blue), .white)
        XCTAssertEqual(OnboardingColor.waiting(nil), Hue.nextButter, "no color: butter until it can go on, as before")
        XCTAssertEqual(OnboardingColor.waiting(.yellow), Hue.nextButter)
        XCTAssertNotEqual(OnboardingColor.waiting(.red), OnboardingColor.red.hue, "the color mixed into white")
    }

    /// Every page from the photo to notifications types its question first; the Facebook steps keep their look.
    func testEveryPageFromThePhotoToNotificationsTypesItsQuestion() {
        for step in [OnboardingStep.photo, .interests, .follow, .schools, .friends, .contacts, .alerts] {
            XCTAssertTrue(OnboardingScreen.step(step).types, "\(step)")
        }
        XCTAssertTrue(OnboardingScreen.business.types)
        XCTAssertFalse(OnboardingScreen.step(.facebook).types)
        XCTAssertFalse(OnboardingScreen.account(.create).types)
        XCTAssertEqual(OnboardingStep.follow.question, "Follow places around town.", "Jesse's words, 2026-12-25")
    }
}
