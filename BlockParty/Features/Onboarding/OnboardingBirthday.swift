//
//  OnboardingBirthday.swift
//  Block Party — the birthday's shared pieces (BP app docs/plans/onboarding, ticket 19; mock v7's
//  Birthday and Under 13 screens): how ages count, the Going chat's field, Apple's date wheel,
//  and Turo's kind dead end for under 13s. Onboarding asks it on a typed page (`OnboardingTyped`, onboarding 73).
//

import SwiftUI

/// Ages as the field and the under-13 check count them, in Town time.
nonisolated enum OnboardingAge {
    static let calendar = Town.gregorian

    /// Whole years from `birthday` to `now`; a Feb 29 birthday turns on Feb 28 in other years.
    static func years(from birthday: Date, to now: Date) -> Int {
        max(0, calendar.dateComponents([.year], from: birthday, to: now).year ?? 0)
    }

    /// Where the wheel opens before a birthday is picked: Jan 1, 2000 (BP app backlog 65).
    static let wheelStart = calendar.date(from: DateComponents(year: 2000, month: 1, day: 1))!

    /// The day as the device keeps it and `town_profiles.birthday` takes it: "2001-10-24".
    static let day = Date.ISO8601FormatStyle(timeZone: calendar.timeZone).year().month().day()
}

/// The Going chat's birthday ask, on its white sheet: "Birthday · 25 years old" in the small grey label, over the
/// date in Luma's grey box; with no date yet, "Birthday" over a grey "Pick your birthday" (BP app backlog 65).
struct OnboardingBirthdayField: View {
    let date: Date?
    let now: Date

    /// Jesse's drawing (BP app references/birthday-icon), the step's art, as the Going chat's birthday
    /// ask shows it small.
    static let cakeImage = "BirthdayCake"

    var body: some View {
        let label = date.map { "Birthday · \(OnboardingAge.years(from: $0, to: now)) years old" } ?? "Birthday"
        VStack(alignment: .leading, spacing: 0) {
            OnboardingFieldLabel(label, color: Hue.inkSecondary)
            Text(date.map { $0.formatted(Date.FormatStyle(date: .long, time: .omitted, timeZone: OnboardingAge.calendar.timeZone)) }
                 ?? "Pick your birthday")
                .font(.apple(17))
                .monospacedDigit()
                .foregroundStyle(date == nil ? Hue.inkSecondary : Hue.ink)
                .contentTransition(.numericText())
                .padding(.vertical, 12)
                .onboardingField()
        }
        .accessibilityElement(children: .combine)
    }
}

/// Apple's wheel where the keyboard sits, 272 pt with the home indicator's 34 under it. The stock
/// picker ticks under the finger on its own. A phone with no home indicator (the iPhone SE) passes
/// its own 0 as `homeBar` (onboarding 47).
struct OnboardingBirthdayWheel: View {
    @Binding var date: Date
    let now: Date
    /// What it sits on: Luma's grey (the Going chat's ask), or the typed page's dark panel.
    var canvas = Hue.onboardingCanvas
    var homeBar: CGFloat = 34

    static let height: CGFloat = 272

    var body: some View {
        DatePicker("Birthday", selection: $date,
                   in: OnboardingAge.calendar.date(from: DateComponents(year: 1900, month: 1, day: 1))!...now,
                   displayedComponents: .date)
            .datePickerStyle(.wheel)
            .labelsHidden()
            .environment(\.calendar, OnboardingAge.calendar)
            .environment(\.timeZone, OnboardingAge.calendar.timeZone)
            .frame(maxWidth: .infinity)
            .padding(.bottom, homeBar)
            .frame(height: Self.height - 34 + homeBar, alignment: .center)
            .background(canvas)
    }
}

/// "Come back when you're 13" in the Big art look (onboarding 47, mock v2 `young`, Finch's quiet intro
/// screen): Jesse's two traffic cones, one tipped over, the question and its line, centred between the top row and
/// Close. The flow draws the grey, the Back chevron and Close (it clears everything and goes back to the Welcome).
struct OnboardingTooYoung: View {
    @AccessibilityFocusState.Binding var focused: Bool

    /// Jesse's drawing, cut out of its white, and its width (BP app launch-ready 31's mock: "yes two cones"); it is
    /// 1123 x 712.
    static let art = "TooYoungCones"
    static let artWidth: CGFloat = 232
    static let artHeight: CGFloat = artWidth * 712 / 1123

    var body: some View {
        OnboardingBigArt(question: "Come back when you're 13",
                         line: "BlockParty is for neighbors 13 and up. We didn't save anything you entered.",
                         row: Self.artHeight + 4,
                         focused: $focused) {
            Image(decorative: Self.art)
                .resizable()
                .scaledToFit()
                .frame(width: Self.artWidth, height: Self.artHeight)
        }
        .padding(.horizontal, FollowGridMetric.gutter)
        // Between the top row (54 + 44 down) and Close with the slot under it.
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.top, 98)
        .padding(.bottom, OnboardingNextBar.height + 6 + 44)
        .ignoresSafeArea(.container, edges: .top)
    }
}
