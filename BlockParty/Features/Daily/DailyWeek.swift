//
//  DailyWeek.swift
//  Block Party — the week at the top of Daily: the Event calendar's button, then today and the six days after it,
//  each its weekday over the Event calendar's photo circle, with the friends going each day under them. Tap a day and
//  the page turns to it (BP app docs/plans/daily-tab, ticket 16); the button opens the Event calendar on it (five-tabs
//  13, the mock Jesse approved: https://claude.ai/artifact/Aa9Yef1yeZnR79iU9GNj9C, option C, round 4).
//

import SwiftUI

/// One day of Daily's week, in the Town's time.
nonisolated struct DailyWeekDay: Identifiable, Equatable {
    /// "2026-10-21", the Town day as `club_events.event_date` stores it.
    let id: String
    /// "Wed".
    let weekday: String
    /// "Wednesday", for VoiceOver.
    let spokenWeekday: String
    /// "21".
    let number: String
    /// Midnight that day in the Town: a read for the day asks from there.
    let start: Date
}

enum DailyWeek {
    nonisolated static let length = 7

    /// Today and the six days after it, in the Town's time, whatever the phone's time zone.
    nonisolated static func days(from now: Date) -> [DailyWeekDay] {
        var calendar = Town.gregorian
        calendar.locale = Locale(identifier: "en_US")
        let today = calendar.startOfDay(for: now)
        return (0..<length).compactMap { offset in
            // By calendar day, not 24 hours, so the days stay midnights across a clock change.
            guard let start = calendar.date(byAdding: .day, value: offset, to: today) else { return nil }
            let weekday = calendar.component(.weekday, from: start) - 1
            return DailyWeekDay(id: Town.day(start), weekday: calendar.shortWeekdaySymbols[weekday],
                                spokenWeekday: calendar.weekdaySymbols[weekday],
                                number: String(calendar.component(.day, from: start)), start: start)
        }
    }

    /// The day the page shows: the one picked, else today; a picked day that has gone by (the
    /// week moves on at midnight) gives today too.
    nonisolated static func shown(picked: String?, today: String) -> String {
        guard let picked, picked > today else { return today }
        return picked
    }

    /// The friends going each day, from the Town feed's cards: each face once a day, in the
    /// feed's order, so the first faces belong to the cards the feed puts first.
    static func friendsGoing(in cards: [FeedCardItem]) -> [String: [FeedFriend]] {
        var days: [String: [FeedFriend]] = [:]
        for card in cards {
            guard let day = card.eventDate else { continue }
            for friend in card.friendsGoing where days[day]?.contains(friend) != true {
                days[day, default: []].append(friend)
            }
        }
        return days
    }

    /// Each day's Events from the Event calendar's read (`SearchModel.calendarDays`), the one whose photo its circle
    /// shows first: the day's first Event with a photo no day before it shows, so the week repeats a photo only on a
    /// day with no other (Jesse, five-tabs 13: "only repeat if thats the only option"). Every Event stays, for the
    /// count. Nil until the read lands.
    static func photoFirst(_ days: [DailyWeekDay], in calendar: [Date: [DailyEvent]]?) -> [String: [DailyEvent]]? {
        guard let calendar else { return nil }
        let picked = photoFirst(days.map(\.start), in: calendar)
        return Dictionary(uniqueKeysWithValues: days.map { ($0.id, picked[$0.start] ?? []) })
    }

    /// The same rule over any days, walked in the order given: the week's, and each month of the Event calendar's
    /// (`EventCalendar.photoFirst`, five-tabs 15).
    static func photoFirst(_ days: [Date], in calendar: [Date: [DailyEvent]]) -> [Date: [DailyEvent]] {
        var shown = Set<String>()
        var picked: [Date: [DailyEvent]] = [:]
        for day in days {
            var events = calendar[day] ?? []
            if let fresh = events.firstIndex(where: { $0.photo.map { !shown.contains(photoKey($0)) } ?? false }) {
                events.insert(events.remove(at: fresh), at: 0)
            }
            if let photo = events.lazy.compactMap(\.photo).first { shown.insert(photoKey(photo)) }
            picked[day] = events
        }
        return picked
    }

    /// A photo's own name, the hash our storage ends each file with, so one photo copied into an Event's folder counts
    /// once: Mass's "events/event-cdd9893be1.webp" is the church's "photo-cdd9893be1.webp" (Tuesday and Wednesday showed
    /// the church twice, the run's first frames).
    nonisolated static func photoKey(_ url: URL) -> String {
        url.deletingPathExtension().lastPathComponent.split(separator: "-").last.map(String.init) ?? url.absoluteString
    }

    #if DEBUG
    /// INVENTED: friends going on four of the days, faces with no photos, for `-daily-samples`.
    static func sampleFriends(from now: Date) -> [String: [FeedFriend]] {
        let days = days(from: now)
        func friends(_ names: [String]) -> [FeedFriend] { names.map { FeedFriend(name: $0, photo: nil) } }
        return [days[1].id: friends(["Sam"]),
                days[2].id: friends(["Marlene", "Dale"]),
                days[3].id: friends(["Sam", "Ana", "Kim", "Tom"]),
                days[6].id: friends(["Joe"])]
    }
    #endif
}

/// Event of the day for the week's other days (daily-tab 16). No morning picks are written
/// ahead, so `get_event_of_the_day` asked for a day's midnight gives the Town's top pick there.
/// Kept across tab switches, and read again at most every `EventOfTheDay.rereadAfter`.
@MainActor @Observable
final class DailyDayPicks {
    /// Each day's picks once read; a day not read yet is missing, and shows nothing below the week.
    private(set) var picks: [String: [DailyEvent]] = [:]
    @ObservationIgnored private var readAt: [String: Date] = [:]
    @ObservationIgnored private let read: (DailyWeekDay) async throws -> [DailyEvent]

    init(read: @escaping (DailyWeekDay) async throws -> [DailyEvent]) {
        self.read = read
    }

    /// The live read through `supabase`, the session's one client (`AppSession`), or under DEBUG
    /// `-daily-samples` that day's three samples.
    convenience init(supabase: Supabase) {
        #if DEBUG
        if DailySamples.on {
            self.init(read: { DailyEvent.samples(on: $0.start) })
            return
        }
        #endif
        self.init(read: {
            try await CommunityAPI(supabase).getEventOfTheDay(at: $0.start).compactMap(DailyEvent.init(row:))
        })
    }

    /// `force`: a pull to refresh reads the day again even inside `rereadAfter`.
    func refresh(_ day: DailyWeekDay, now: Date = Date(), force: Bool = false) async {
        if !force, let at = readAt[day.id], now.timeIntervalSince(at) < EventOfTheDay.rereadAfter { return }
        // Marked first, so a second tap on the day while this read is out doesn't send another.
        readAt[day.id] = now
        do {
            picks[day.id] = try await read(day)
        } catch {
            readAt[day.id] = nil
            // Called off (Daily left mid-read): no answer, so the day still reads as loading.
            guard !Task.isCancelled else { return }
            // A failed read keeps what the day had, or shows nothing for it, and tries again next time.
            if picks[day.id] == nil { picks[day.id] = [] }
        }
    }

    /// A new account gets its own picks: each day reads again when it's next shown.
    func accountChanged() {
        readAt = [:]
    }
}

/// The week's sizes, from the mock Jesse approved (five-tabs 13, round 4), drawn at his iPhone 16 Pro's 402 pt: the
/// calendar button and the seven days in eight columns 6 pt apart inside the page's 15 pt margin, 41.25 pt each there.
private nonisolated enum DailyWeekMetric {
    static let side: CGFloat = 15
    /// The mock's week starts 2 pt under the old bubbles' top; the topics under it stay where they were.
    static let top: CGFloat = 2
    static let gap: CGFloat = 6
    /// A day's circle and number, the Event calendar's day at a place page's size; smaller only where a column is
    /// narrower (a 375 pt iPhone).
    static let day: CGFloat = 40
    static let number: CGFloat = 16
    static let weekday: CGFloat = 12
    /// From the weekday to its circle.
    static let weekdayGap: CGFloat = 6
    /// The calendar button: white, rounder than the old bubbles (Jesse: "slighlty more round"), centred on the
    /// weekdays and circles beside it.
    static let buttonHeight: CGFloat = 52
    static let buttonRadius: CGFloat = 21
    /// The calendar glyph, as big as the mock's.
    static let glyph: CGFloat = 17
    /// From the circles to the faces: the row stays the old bubbles' 88 pt, so the topics under it don't move, and
    /// today's dot (the Event calendar's, 3 to 7 pt under its circle) clears them.
    static let facesTop: CGFloat = 8
    /// The faces under a day: 18pt circles overlapping by 7, at most two and a count, so they fit the narrower day.
    static let face: CGFloat = 18
    static let faceOverlap: CGFloat = 7
    static let faceRing: CGFloat = 1.5
    static let faces = 2
}

/// The week: the calendar button, then the days. A day with Events is its photo circle and their count, one with none
/// its number alone; the black ring is on the day the page shows and travels to the day you tap, as on the Event
/// calendar. The faces sit in their own row under the days, column for column.
struct DailyWeekRow: View {
    let days: [DailyWeekDay]
    /// The day the page shows.
    let shown: String
    let friends: [String: [FeedFriend]]
    /// Each day's Events, the one whose photo it shows first (`DailyWeek.photoFirst`); nil until the read lands.
    let events: [String: [DailyEvent]]?
    let pick: (DailyWeekDay) -> Void
    let openCalendar: () -> Void
    @Namespace private var ring
    /// The row's width, for a column narrower than a day's circle.
    @State private var width: CGFloat?

    var body: some View {
        let columns = CGFloat(days.count + 1)
        let column = width.map { ($0 - DailyWeekMetric.gap * (columns - 1)) / columns }
        let side = min(DailyWeekMetric.day, column ?? DailyWeekMetric.day)
        VStack(spacing: DailyWeekMetric.facesTop) {
            HStack(spacing: DailyWeekMetric.gap) {
                calendarButton
                ForEach(Array(days.enumerated()), id: \.element.id) { index, day in
                    DailyWeekDayButton(day: day, isToday: index == 0, isShown: day.id == shown,
                                       events: events?[day.id], friends: friends[day.id] ?? [], side: side,
                                       ring: ring) { pick(day) }
                }
            }
            HStack(spacing: DailyWeekMetric.gap) {
                Color.clear.frame(maxWidth: .infinity, maxHeight: 0)
                ForEach(days) { day in
                    DailyWeekFaces(friends: friends[day.id] ?? []).frame(maxWidth: .infinity)
                }
            }
        }
        // The width offered, whatever the days ask for, so a narrow phone's circles shrink to fit.
        .frame(minWidth: 0, maxWidth: .infinity)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .padding(.horizontal, DailyWeekMetric.side)
        .padding(.top, DailyWeekMetric.top)
    }

    private var calendarButton: some View {
        let shape = RoundedRectangle(cornerRadius: DailyWeekMetric.buttonRadius, style: .continuous)
        return Button(action: openCalendar) {
            Image(systemName: "calendar")
                .font(.glyph(DailyWeekMetric.glyph))
                .foregroundStyle(Hue.ink)
                .frame(maxWidth: .infinity)
                .frame(height: DailyWeekMetric.buttonHeight)
                .background {
                    shape.fill(Hue.surface)
                        .overlay { shape.strokeBorder(Hue.hairline, lineWidth: 0.5) }
                        .modifier(CardShadow())
                }
                // Into half of each gap, so the finger gets Apple's 44 pt.
                .contentShape(Rectangle().inset(by: -DailyWeekMetric.gap / 2))
        }
        .buttonStyle(.press(.squish, haptic: true))
        .accessibilityLabel("Event calendar")
    }
}

/// One day: its weekday over its circle (`YouDay`), one button that squishes as a piece.
private struct DailyWeekDayButton: View {
    let day: DailyWeekDay
    let isToday: Bool
    let isShown: Bool
    let events: [DailyEvent]?
    let friends: [FeedFriend]
    let side: CGFloat
    let ring: Namespace.ID
    let tap: () -> Void

    var body: some View {
        Button(action: tap) {
            VStack(spacing: DailyWeekMetric.weekdayGap) {
                Text(day.weekday)
                    .font(isShown ? .sansSemibold(DailyWeekMetric.weekday) : .sansMedium(DailyWeekMetric.weekday))
                    .foregroundStyle(isShown ? Hue.ink : Hue.inkSecondary)
                YouDay(date: day.start, month: nil, events: events ?? [], isToday: isToday, isPast: false,
                       isPicked: isShown, ring: ring, disc: true, side: side, number: DailyWeekMetric.number,
                       // Before the read lands, the calendar's plain discs: grey numbers alone said "nothing on all
                       // week" (the run's review).
                       bare: events != nil, marks: .week)
            }
            .frame(maxWidth: .infinity)
            // Into half of each gap, so the finger gets Apple's 44 pt.
            .contentShape(Rectangle().inset(by: -DailyWeekMetric.gap / 2))
        }
        .buttonStyle(.press(.squish))
        .accessibilityLabel(spoken)
        .accessibilityAddTraits(isShown ? .isSelected : [])
    }

    /// The Event calendar's words, then who's going: "Today, Monday, November 30, 8 Events, Sam and Marlene going".
    private var spoken: String {
        var words = [EventCalendar.spoken(day.start, events: events?.count, today: isToday)]
        if !friends.isEmpty {
            let names = friends.map(\.name)
            let who = names.count <= 2 ? names.joined(separator: " and ") : "\(names[0]) and \(names.count - 1) more"
            words.append("\(who) going")
        }
        return words.joined(separator: ", ")
    }
}

/// The friends going that day under its circle: two faces at most, then the count of the rest.
/// The row keeps its height with nobody going, so the page under it doesn't move as faces load.
private struct DailyWeekFaces: View {
    let friends: [FeedFriend]

    var body: some View {
        HStack(spacing: -DailyWeekMetric.faceOverlap) {
            ForEach(Array(friends.prefix(DailyWeekMetric.faces).enumerated()), id: \.offset) { index, friend in
                Avatar(friend.photo, size: DailyWeekMetric.face)
                    .overlay(FaceShape().strokeBorder(Hue.paper, lineWidth: DailyWeekMetric.faceRing))
                    .zIndex(Double(DailyWeekMetric.faces - index))
            }
            if friends.count > DailyWeekMetric.faces {
                Text("+\(friends.count - DailyWeekMetric.faces)")
                    .font(.sansSemibold(11))
                    .monospacedDigit()
                    .minimumScaleFactor(0.6)
                    .foregroundStyle(Hue.inkSecondary)
                    .frame(width: DailyWeekMetric.face, height: DailyWeekMetric.face)
                    .background(FaceShape().fill(Hue.fill))
                    .overlay(FaceShape().strokeBorder(Hue.paper, lineWidth: DailyWeekMetric.faceRing))
                    // Over the faces: at the 7 pt overlap the face before it hid the "+" (the run's frames).
                    .zIndex(Double(DailyWeekMetric.faces + 1))
            }
        }
        .frame(height: DailyWeekMetric.face)
        .accessibilityHidden(true)
    }
}
