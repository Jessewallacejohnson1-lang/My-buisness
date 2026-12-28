//
//  Town.swift
//  Block Party — the one town this app is for: Saint Joseph, Minnesota.
//
//  The app is single-town by design, so "where" and "what time is it there" are
//  constants, not state. Anything that is true of the PLACE rather than of the
//  device belongs here — most importantly the clock: the town's day runs on
//  America/Chicago no matter where the phone is, so town-fixed date math must read `Town.calendar`, never
//  `Calendar.current`.
//
//  nonisolated: immutable place constants (the module defaults to MainActor
//  isolation), so pure `nonisolated` date math can take
//  `Town.calendar` as a DEFAULT ARGUMENT without tripping the "main
//  actor-isolated … cannot be referenced from a nonisolated context" warning —
//  see the CLAUDE.md MainActor-default-arg gotcha.
//

import Foundation

nonisolated enum Town {
    /// Long form, for the places that name the state.
    static let display = "St. Joseph, Minnesota"

    /// How a message to a friend names it: "St. Joseph's events" (friends 05).
    static let everyday = "St. Joseph"

    /// How a written place can name the Town, as a regular expression: "St. Joseph", "St Joseph",
    /// "Saint Joseph". A card's short place cuts it (`FeedCardItem.shortPlace`).
    static let writtenName = #"(?:St\.?|Saint) Joseph"#

    /// What neighbours call it: Daily's first topic is "Best of St. Joe".
    static let nickname = "St. Joe"

    /// The state, as an address writes it: "St. Joseph, MN" on the invite cards.
    static let state = "MN"

    /// What a place search adds to a name so Google looks here ("Krewe St Joseph MN").
    static let searchSuffix = "St Joseph MN"

    /// Schools on the interests step: each kind with its schools, by team id or page slug, as short
    /// as a tile shows them, in town first, then nearest (Jesse, 2026-11-04). One with no live row
    /// stays out.
    nonisolated struct SchoolType: Identifiable {
        let id: String
        let label: String
        let schools: [(key: String, name: String)]
        var isCollege = false
        var isHighSchool = false
    }

    static let schoolTypes = [
        SchoolType(id: "high", label: "High school",
                   schools: [("st-johns-prep", "St. John's Prep"), ("apollo", "Apollo"), ("tech", "Tech"),
                             ("cathedral", "Cathedral"), ("sartell", "Sartell"), ("rocori", "ROCORI"),
                             ("sauk-rapids-rice", "Sauk Rapids-Rice")],
                   isHighSchool: true),
        SchoolType(id: "middle", label: "Middle school",
                   schools: [("kennedy", "Kennedy"), ("st-joseph-catholic", "St. Joseph Catholic"),
                             ("north-junior-high", "North Junior High"), ("south-junior-high", "South Junior High"),
                             ("cathedral", "Cathedral"), ("sartell", "Sartell"), ("sauk-rapids-rice", "Sauk Rapids-Rice")]),
        SchoolType(id: "college", label: "CSB & SJU",
                   schools: [("saint-benedict", "Saint Benedict"), ("saint-johns", "Saint John's"),
                             ("csbsju-campus-events", "Campus Events")],
                   isCollege: true),
    ]

    /// Onboarding's Schools step (BP app onboarding 61), by team id as short as a tile shows them: the Town's own
    /// first, then CSB and SJU, then the nearest (the approved mock v2). Schools alone: Campus Events stays in
    /// Follow 3 (Jesse, 2026-12-07). One with no live row stays out. North and South Junior High (grades 6-8) follow
    /// the high schools they feed, Apollo and Tech (onboarding 63).
    static let schoolsStep: [(key: String, name: String)] = [
        ("kennedy", "Kennedy"), ("st-joseph-catholic", "St. Joseph Catholic"), ("st-johns-prep", "St. John's Prep"),
        ("saint-benedict", "Saint Benedict"), ("saint-johns", "Saint John's"),
        ("apollo", "Apollo"), ("north-junior-high", "North Junior High"), ("tech", "Tech"),
        ("south-junior-high", "South Junior High"), ("cathedral", "Cathedral"), ("sartell", "Sartell"),
        ("rocori", "ROCORI"), ("sauk-rapids-rice", "Sauk Rapids-Rice"),
    ]
    /// A school's own white-letter logo for the Schools step's dark glass, where its usual logo's dark words vanish
    /// (BP app onboarding 62): St. Joseph Catholic's, cut from its Facebook picture, a bundled WebP. Search and Edit
    /// Profile keep the colour one, on their light grounds.
    static let schoolsStepLogos = ["st-joseph-catholic": "st-joseph-catholic-white"]

    /// Search's Schools row by team id: the Town's own school first, then the mock Jesse picked (2026-11-11, BP app
    /// school-search 01). A local team not named here stays off it: the Apollo-Cathedral co-op is a team, not a school.
    /// North and South Junior High join it in the row's order (onboarding 63), so typing "North" finds them.
    static let searchSchools = ["kennedy", "apollo", "cathedral", "north-junior-high", "rocori", "sartell",
                                "sauk-rapids-rice", "south-junior-high", "tech", "saint-benedict", "saint-johns"]

    /// The trails Search lists, with the bundled photo of each.
    static let trails = [("Lake Wobegon Trail", "wobegon-trail"),
                         ("Saint John's Abbey Arboretum", "sju-arboretum-trail"),
                         ("Stella Maris Chapel Trail", "chapel-trail-stella-maris"),
                         ("Boardwalk Loop Trail", "boardwalk-loop-trail")]

    /// The Town's own round logo, top right on Daily: Joetown's for St. Joseph (Jesse's file).
    static let logo = "TownLogo"
    /// `logo` where a picture is a URL: a follow of the Town's own page, whose `picture_kind` is "town" and which has
    /// no picture of its own (added-pill review). `LogoDisc` draws the bundled logo for it; nothing reads it.
    static let logoURL = URL(string: "bundle:TownLogo")!
    /// The Town's own News comes with no picture ("JoeTown", as its Instagram writes it): the Town logo, never a "J".
    static func picture(source: String?) -> PlacePicture? {
        source?.caseInsensitiveCompare(townPage) == .orderedSame ? PlacePicture(url: logoURL, kind: .logo) : nil
    }

    /// The source registry's name for the Town (`sources/<town>.md`, `town_pages.town`).
    static let slug = "st-joseph-mn"

    /// The Town's two public pages, as each calls itself (follows 04): its own, and its City's.
    static let townPage = "Joetown"
    static let cityPage = "City of St. Joseph"

    /// Each page's photo up top (`Resources/Images`) and its credit: Joetown's from its own site, the
    /// City's a free one on Wikimedia Commons (Jesse, 2026-10-27: "just take photos from web").
    static let townPagePhoto = (name: "joetown-page", credit: "joetown")
    static let cityPagePhoto = (name: "city-page", credit: "Skvader · CC BY-SA 4.0")
    /// The line under the Town's name on its own page (BP app backlog 102).
    static let townPageLine = "Trivia nights, church suppers, Saints games and live music. See what your neighbors are up to this week."

    /// The town's civic clock. Fixed: a traveling user still gets the town's day,
    /// not their hotel's.
    static let timeZone = TimeZone(identifier: "America/Chicago")!

    /// `Calendar.current` with ONLY the timezone replaced, built once on first use.
    ///
    /// Deliberately does NOT override `firstWeekday` or `locale`: those belong to
    /// the user. Pinning them here would silently change the user's week for no gain.
    /// Stored, not rebuilt on every read: nothing needs it fresh within one run (a change
    /// to the phone's region or week start reaches it on the next launch).
    static let calendar: Calendar = {
        var cal = Calendar.current
        cal.timeZone = timeZone
        return cal
    }()

    /// Gregorian in the Town's zone, built once: every sum over Town days and hours.
    /// Unlike `calendar` it ignores the phone's own calendar and week start.
    static let gregorian: Calendar = {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        return cal
    }()

    /// What day it is HERE, as the "YYYY-MM-DD" that `club_events.event_date`
    /// stores, anchored to the town rather than the device, so a neighbour reading
    /// this from an airport still gets St. Joseph's date.
    ///
    /// Formatted from components rather than a `DateFormatter` so it cannot pick
    /// up a locale's calendar (a non-Gregorian device calendar would otherwise
    /// produce a year PostgREST does not understand).
    static func day(_ date: Date) -> String {
        let c = gregorian.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    /// Town midnight on a "YYYY-MM-DD" date column; nil when it isn't one.
    static func midnight(_ day: String) -> Date? { DateHelpers.townDay(day) }

    /// Whole Town days from `from`'s day to `to`'s: 1 for any time tomorrow.
    static func days(from: Date, to: Date) -> Int {
        gregorian.dateComponents([.day], from: gregorian.startOfDay(for: from),
                                 to: gregorian.startOfDay(for: to)).day ?? 0
    }

    /// "7 PM", "7:30 PM", "Noon", "Midnight", in the Town's time.
    static func clock(_ date: Date) -> String {
        let c = gregorian.dateComponents([.hour, .minute], from: date)
        return clock(minutes: (c.hour ?? 0) * 60 + (c.minute ?? 0))
    }

    /// The same, from minutes after midnight.
    static func clock(minutes: Int) -> String {
        switch minutes {
        case 0: return "Midnight"
        case 12 * 60: return "Noon"
        default:
            let hour = minutes / 60, minute = minutes % 60
            let hour12 = hour % 12 == 0 ? 12 : hour % 12
            let meridiem = hour < 12 ? "AM" : "PM"
            return minute == 0 ? "\(hour12) \(meridiem)" : String(format: "%d:%02d %@", hour12, minute, meridiem)
        }
    }

    /// `date` written from a date template ("EEE", "MMMd", "EEEEMMMMd"), in English, in the
    /// Town's time.
    static func format(_ date: Date, _ template: String) -> String {
        if let formatter = formatters.object(forKey: template as NSString) { return formatter.string(from: date) }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US")
        formatter.timeZone = timeZone
        formatter.setLocalizedDateFormatFromTemplate(template)
        formatters.setObject(formatter, forKey: template as NSString)
        return formatter.string(from: date)
    }

    /// One formatter per template, kept: the You tab's Calendar writes 49 dates each time it
    /// draws, and building a formatter is the slow part. NSCache is safe from any thread.
    private static let formatters = NSCache<NSString, DateFormatter>()
}
