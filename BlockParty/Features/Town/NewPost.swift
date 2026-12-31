//
//  NewPost.swift
//  Block Party — New post, from the Town bar's + (BP app references/post-screen, town-feed 29; Jesse
//  2026-11-01: draft 1, Facebook's, "yes to all and start"). A neighbour's own words, up to 10 photos in the
//  order picked (town-feed 46), a Place and the friends they're with, Public or only their Friends. Post saves it pending and
//  the sheet closes; the instant check (`moderate-post` `submit`) answers on Town, where it waits faded
//  until it's up. The Event chip makes it town-plus's New event instead: a name, a day and time and a
//  Place, shared as an Event, the sheet waiting for the check.
//

import PhotosUI
import SwiftUI

// MARK: - What an Event sends

/// New post's Event (the Event chip) as Post reads it, town-plus's New event. Pure, so a test reads what goes out without a network.
nonisolated struct NewEventDraft: Equatable {
    /// A name is a line on a card; a place, a line under it.
    static let nameLimit = 100
    static let placeLimit = 120
    /// Places in all, the first one's included (BP app town-feed 54; Jesse: "yes" to 5).
    static let placesLimit = 5

    var name = ""
    var when: Date
    var place = ""
    /// The places after the first, in the order picked (BP app town-feed 54): `club_events.more_places`.
    var morePlaces: [String] = []
    /// New post's words, as its description.
    var about = ""
    /// Filter (BP app town-feed 52): who it's for, by gender and age. Nothing picked is everyone.
    var gender: EventGender?
    var ages = EventAges()
    /// New event's chip (BP app backlog 93): Public, or only your Friends.
    var friendsOnly = false
    /// End time's switch; on, `end` is two hours after the start until it's changed (PICKED: the mock's 6 to 8 PM).
    var ends = false { didSet { if ends, !oldValue { end = when.addingTimeInterval(Self.endAfter) } } }
    /// The end's clock: only its hour and minute count (`endsAt`).
    var end: Date
    static let endAfter: TimeInterval = 2 * 60 * 60
    /// Repeat (BP app backlog 100): each date goes out as its own Event.
    var repeats = EventRepeat.never
    /// End repeat's day as picked; nil until it's changed, which is 3 months after the first date (`repeatUntil`).
    var repeatEnd: Date?
    /// A series runs at most 3 months past its first date (Jesse, 2026-12-22).
    static let repeatMonths = 3

    init(now: Date = Date()) {
        when = Self.defaultWhen(now: now)
        end = when.addingTimeInterval(Self.endAfter)
    }

    /// When it ends: `end`'s clock on the start's day, or the next day when that isn't after the start (a 10 PM to
    /// 1 AM party). nil while End time is off.
    var endsAt: Date? {
        guard ends else { return nil }
        let clock = Town.gregorian.dateComponents([.hour, .minute], from: end)
        guard let same = Town.gregorian.date(bySettingHour: clock.hour ?? 0, minute: clock.minute ?? 0, second: 0, of: when)
        else { return nil }
        return same > when ? same : Town.gregorian.date(byAdding: .day, value: 1, to: same)
    }

    /// The latest End repeat takes: 3 months after the first date.
    var lastRepeatDay: Date { Town.gregorian.date(byAdding: .month, value: Self.repeatMonths, to: when) ?? when }

    /// End repeat as it goes out: the day picked, kept between the first date and `lastRepeatDay`.
    var repeatUntil: Date { min(max(repeatEnd ?? lastRepeatDay, when), lastRepeatDay) }

    /// Every date it happens, at the first date's clock in the town: the first to End repeat's day, both counted. Every
    /// month keeps the day number and skips a month without it (the 31st skips 30-day months), as Apple Calendar does.
    var dates: [Date] {
        let step: (Calendar.Component, Int)
        switch repeats {
        case .never: return [when]
        case .daily: step = (.day, 1)
        case .weekly: step = (.day, 7)
        case .biweekly: step = (.day, 14)
        case .monthly: step = (.month, 1)
        }
        let calendar = Town.gregorian
        let dayNumber = calendar.component(.day, from: when)
        var out: [Date] = []
        // 100 steps: more than 3 months of every day, 93 dates at most.
        for n in 0..<100 {
            guard let date = calendar.date(byAdding: step.0, value: n * step.1, to: when),
                  calendar.compare(date, to: repeatUntil, toGranularity: .day) != .orderedDescending else { break }
            if repeats == .monthly, calendar.component(.day, from: date) != dayNumber { continue }
            out.append(date)
        }
        return out
    }

    var title: String { String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(Self.nameLimit)) }
    var location: String { String(place.trimmingCharacters(in: .whitespacesAndNewlines).prefix(Self.placeLimit)) }
    var ready: Bool { !title.isEmpty && !location.isEmpty }
    /// The places after the first as they go out: trimmed, each once (the first place's name included), at most 4.
    var extraPlaces: [String] { Self.extra(after: location, morePlaces) }

    static func extra(after first: String, _ more: [String]) -> [String] {
        var seen: Set<String> = [first.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()]
        var out: [String] = []
        for name in more {
            let name = String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(placeLimit))
            guard !name.isEmpty, seen.insert(name.lowercased()).inserted else { continue }
            out.append(name)
        }
        return Array(out.prefix(placesLimit - 1))
    }

    /// Tonight at 7 in the town, or tomorrow at 7 once that's past. PICKED: when most
    /// neighbours' evenings start.
    static func defaultWhen(now: Date) -> Date {
        let seven = Town.gregorian.date(bySettingHour: 19, minute: 0, second: 0, of: now) ?? now
        return seven > now ? seven : Town.gregorian.date(byAdding: .day, value: 1, to: seven) ?? seven
    }

    /// A day picked on a Group page's week (start-a-group 13): 7 that evening, or the time above once that's past.
    static func defaultWhen(on day: Date, now: Date) -> Date {
        let seven = Town.gregorian.date(bySettingHour: 19, minute: 0, second: 0, of: day) ?? day
        return seven > now ? seven : defaultWhen(now: now)
    }

    /// Your Event turned down in Review, as it went out (BP app break-it 03): its day and time while still to come.
    mutating func again(_ posted: HelloItem.Posted, now: Date = Date()) {
        name = posted.title
        place = posted.location
        let day = posted.eventDate.split(separator: "-").compactMap { Int($0) }
        let clock = posted.startTime.split(separator: ":").compactMap { Int($0) }
        if day.count == 3, clock.count >= 2,
           let at = Town.gregorian.date(from: DateComponents(year: day[0], month: day[1], day: day[2],
                                                               hour: clock[0], minute: clock[1])), at > now {
            when = at
        }
    }

    /// "19:00", the Town's clock. The feed reads 24-hour time; Apple's "7:00 PM" carries a narrow
    /// no-break space its reader doesn't take (`start_minutes`, migration 20261026182034).
    static func clock(_ date: Date) -> String {
        let c = Town.gregorian.dateComponents([.hour, .minute], from: date)
        return String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0)
    }

    /// One date of it as it goes out: `at` is one of `dates` (the first when nil), its end as far after it as the
    /// first's, and `series` the link every date of a repeating Event shares (backlog 100).
    func input(id: String, imageURL: String?, at date: Date? = nil, series: String? = nil) -> NewEventInput {
        let about = about.trimmingCharacters(in: .whitespacesAndNewlines)
        let start = date ?? when
        let end = endsAt.map { start.addingTimeInterval($0.timeIntervalSince(when)) }
        return NewEventInput(id: id, title: title, eventDate: Town.day(start), startTime: Self.clock(start),
                             location: location, description: about.isEmpty ? nil : String(about.prefix(NewPostDraft.wordsLimit)),
                             imageUrl: imageURL, forGender: gender?.rawValue, ages: ages.words, morePlaces: extraPlaces,
                             endAt: end.map { ISO8601DateFormatter().string(from: $0) }, friendsOnly: friendsOnly, series: series)
    }
}

/// New event's Repeat (BP app backlog 100; Jesse, 2026-12-22): its choices, in his words.
nonisolated enum EventRepeat: CaseIterable, Hashable {
    case never, daily, weekly, biweekly, monthly

    var words: String {
        switch self {
        case .never: "Does not repeat"
        case .daily: "Every day"
        case .weekly: "Every week"
        case .biweekly: "Every 2 weeks"
        case .monthly: "Every month"
        }
    }
}

/// The instant check's answer on a new Event.
nonisolated enum NewEventCheck: Equatable {
    case live
    /// No, and why, in words the poster can act on.
    case declined(String)
    /// It couldn't answer (the day's 10 used, the model down, no network): the Event waits for
    /// Jesse's Review, and goes up once it's checked.
    case waiting
}

enum NewEventCopy {
    static let title = "New event"
    static let when = "Day and time"
    static let place = "Place"
    static let addPlace = "Add"
    static let anotherPlace = "Add another place"
    static let offline = "Couldn't share. Check your connection and try again."
    static let live = "Your event is live"
    static let waiting = "Shared. It goes up once it's checked."
    /// Turned down in Review (BP app break-it 03), as a post's "didn't go up".
    static let notLive = "Your event didn't go up"
    /// The day's 10 used (BP app feed-learns 17; Jesse, 2026-12-02: "Try again later", as the limit runs 24 hours).
    static let dayLimit = "You've posted \(CommunityAPI.dayLimit) times today. Try again later."
}

/// Place's list (Jesse, 2026-11-01: "Parks and places to eat or drink, then the rest"): Search's
/// parks, food, coffee and businesses, the likely ones first, A–Z inside each.
enum NewEventPlaces {
    static func ordered(_ items: [SearchItem]) -> [SearchItem] {
        items.filter { [.business, .restaurant, .coffee, .park].contains($0.kind) }
            .sorted { a, b in
                let (ea, eb) = (likely(a), likely(b))
                return ea != eb ? ea : a.name.localizedStandardCompare(b.name) == .orderedAscending
            }
    }

    /// A park, somewhere to eat, coffee, or a business whose kind holds a drink place's word (`FollowSuggestions.drinkKinds`:
    /// bar, brewery, pub, winery, distillery). Its keywords say its kind in words ("wine bar", "irish pub").
    // ponytail: drink places are read off Google's kinds; one typed otherwise sorts with the rest.
    static func likely(_ item: SearchItem) -> Bool {
        item.kind != .business
            || item.keywords.contains { !FollowSuggestions.drinkKinds.isDisjoint(with: $0.split(separator: " ").map(String.init)) }
    }
}

// MARK: - The Event's model

@MainActor @Observable
final class NewEventModel {
    var draft = NewEventDraft()
    var photo: UIImage?
    private(set) var sharing = false
    /// The check's no, or why it couldn't send, under Share.
    var problem: String?
    /// Each failed Share: Share shakes once for each (buttons-and-pills.md, 2026-09-27).
    private(set) var failures = 0

    /// Something to lose: a swipe down or the X asks first.
    var edited: Bool { photo != nil || !draft.title.isEmpty || !draft.location.isEmpty || !draft.about.isEmpty }

    /// One id for every try at one Event, so a retry finishes it rather than starting another;
    /// a new one after a no, since a declined Event stays declined.
    private(set) var id = UUID().uuidString.lowercased()
    /// Where its photo went, once sent.
    private(set) var photoURL: String?
    /// The Group putting it on (start-a-group 05): New event from a Group page's Calendar.
    var clubId: String?
    /// Posted as your Place (business-accounts 09): its Event; nil, yours.
    var asPlace: PostingAs?
    private var posted = false
    /// A repeating Event's link and its other dates' ids (backlog 100), made at the first Share and kept, as `id` is.
    private var series: (id: String, others: [(id: String, at: Date)])?

    /// Posts it once, then asks the check. nil while it couldn't send at all.
    func share(api: CommunityAPI) async -> NewEventCheck? {
        guard draft.ready, !sharing else { return nil }
        sharing = true
        problem = nil
        defer { sharing = false }
        if !posted, await api.usedDay(asPlace: asPlace) {
            fail(NewEventCopy.dayLimit)
            return nil
        }
        // Made again when the dates changed since a Share that couldn't send, so the old dates never go out.
        let later = Array(draft.dates.dropFirst())
        if !posted, series?.others.map(\.at) ?? [] != later {
            series = later.isEmpty ? nil
                : (id: UUID().uuidString.lowercased(), others: later.map { (id: UUID().uuidString.lowercased(), at: $0) })
        }
        do {
            if !posted {
                if let photo, photoURL == nil {
                    guard let data = ProfileModel.coverJPEG(photo) else { throw CocoaError(.fileReadCorruptFile) }
                    photoURL = try await Self.once { try await api.uploadEventPhoto(data, id: id) }?.absoluteString
                        ?? api.eventPhotoURL(id: id)?.absoluteString
                }
                let others = try await copies(api: api)
                let first = draft.input(id: id, imageURL: photoURL, series: series?.id)
                try await Self.once { try await api.addEvents([first] + others, clubId: clubId, asPlace: asPlace) }
                posted = true
            }
        } catch {
            fail(NewEventCopy.offline)
            return nil
        }
        let check = await api.checkNewEvent(id)
        switch check {
        case .declined(let reason):
            fail(reason)
            if let series { await api.dropSeries(series.id, photoIds: photoURL == nil ? [] : series.others.map(\.id)) }
            id = UUID().uuidString.lowercased()
            photoURL = nil
            posted = false
            series = nil
        case .live:
            // The first date is live: the others go through the same check, each its own Event, after the sheet closes.
            if let others = series?.others.map(\.id) { Task { await Self.check(others, api: api) } }
        case .waiting:
            // The first waits for Review, and its other dates with it, unchecked.
            break
        }
        return check
    }

    /// The other dates' rows, each with its own copy of the photo (`copyEventPhoto`), a few copies at a time.
    private func copies(api: CommunityAPI) async throws -> [NewEventInput] {
        guard let series else { return [] }
        var links = [URL?](repeating: nil, count: series.others.count)
        if photoURL != nil {
            let first = id
            try await withThrowingTaskGroup(of: (Int, URL?).self) { group in
                for (n, other) in series.others.enumerated() {
                    if n >= Self.atOnce, let (k, link) = try await group.next() { links[k] = link }
                    group.addTask { (n, try await Self.once { try await api.copyEventPhoto(from: first, to: other.id) }) }
                }
                for try await (k, link) in group { links[k] = link }
            }
        }
        return series.others.enumerated().map { n, other in
            // A copy already there (a retry) answers nothing: it is where it would be.
            let photo = photoURL == nil ? nil : (links[n] ?? api.eventPhotoURL(id: other.id))?.absoluteString
            return draft.input(id: other.id, imageURL: photo, at: other.at, series: series.id)
        }
    }

    /// The instant check on each of `ids`, a few at a time, with the extra time iOS gives once the app leaves the screen.
    /// An answer lost, or a check iOS stops, leaves that date waiting for Review.
    private static func check(_ ids: [String], api: CommunityAPI) async {
        let time = UIApplication.shared.beginBackgroundTask(withName: "Repeat's dates")
        defer { if time != .invalid { UIApplication.shared.endBackgroundTask(time) } }
        await withTaskGroup(of: Void.self) { group in
            for (n, id) in ids.enumerated() {
                if n >= atOnce { await group.next() }
                group.addTask { _ = await api.checkNewEvent(id) }
            }
        }
    }

    /// Calls at once for a series' photo copies and checks.
    nonisolated static let atOnce = 6

    /// A send that may already have landed: an answer lost on the way back leaves the photo or
    /// the Event saved, and the retry is told it already exists. That counts as sent; nil then.
    static func once<T>(_ send: () async throws -> T) async throws -> T? {
        do { return try await send() } catch let error as SupabaseError where error.alreadyThere { return nil }
    }

    private func fail(_ words: String) {
        problem = words
        failures += 1
        Haptics.error()
        AccessibilityNotification.Announcement(words).post()
    }

    /// What the pill and the bell keep of it.
    func posted(live: Bool) -> HelloItem.Posted {
        HelloItem.Posted(eventId: id, title: draft.title, photo: photoURL.flatMap(URL.init(string:)), live: live,
                         eventDate: Town.day(draft.when), startTime: NewEventDraft.clock(draft.when), location: draft.location)
    }

    /// A new photo: the one already sent belonged to the last.
    func pick(_ image: UIImage?) {
        photo = image
        if !posted { photoURL = nil }
    }

    /// Add photo's pick (BP app backlog 93), shrunk to what goes up before it's kept. One that won't load changes nothing.
    func load(_ item: PhotosPickerItem?) async {
        guard let item, let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) else { return }
        let k = min(1, Self.upload / max(image.size.width * image.scale, 1))
        let size = CGSize(width: image.size.width * image.scale * k, height: image.size.height * image.scale * k)
        pick(await image.byPreparingThumbnail(ofSize: size) ?? image)
    }

    /// `ProfileModel.coverJPEG`'s width, in pixels.
    nonisolated static let upload: CGFloat = 1290
}


// MARK: - What Post sends

/// New post's words, who sees it, who it's with and where, as Post reads them (BP app town-feed 29).
/// Pure, so a test reads what goes out without a network.
struct NewPostDraft: Equatable {
    /// As much as the check reads (claim_submit's 2,000).
    nonisolated static let wordsLimit = 2000
    /// Facebook's big words: while short, with no photo.
    static let bigUntil = 85
    /// claim_submit keeps 20.
    static let tagLimit = 20
    /// Photos a post takes, Apple's picker stopping there by itself (town-feed 46; Jesse at Check-in 1: "yes" to 10).
    static let photoLimit = 10

    var words = ""
    var friendsOnly = false
    /// A poll from the Poll tile (BP app backlog 95): the words are its question. nil: a plain post.
    var poll: PollDraft? = nil
    var tagged: [Neighbor] = []
    /// The friends and places picked from the `@` row, in the order picked (town-feed 60).
    var atNames: [AtName] = []
    /// A new first place that was one of the others takes that one's row away (the review).
    var place = "" { didSet { morePlaces = NewEventDraft.extra(after: place, morePlaces) } }
    /// An Event's places after the first (BP app town-feed 54); a post keeps one place.
    var morePlaces: [String] = []
    /// The rows under Place: none until a first place is picked, the others kept for when one is.
    var shownMorePlaces: [String] { location == nil ? [] : morePlaces }

    /// The round + after Place: a first place is picked and there's room for another.
    var canAddPlace: Bool {
        location != nil && NewEventDraft.extra(after: location ?? "", morePlaces).count < NewEventDraft.placesLimit - 1
    }

    /// Another place picked after the + (the same Place list): a new name lands last, one already there doesn't.
    mutating func addPlace(_ name: String) {
        guard canAddPlace else { return }
        let next = NewEventDraft.extra(after: location ?? "", morePlaces + [name])
        morePlaces = next
    }

    var text: String { String(words.trimmingCharacters(in: .whitespacesAndNewlines).prefix(Self.wordsLimit)) }
    var location: String? {
        let place = String(place.trimmingCharacters(in: .whitespacesAndNewlines).prefix(NewEventDraft.placeLimit))
        return place.isEmpty ? nil : place
    }

    /// Words or a photo: Post lights up. A poll: a question and two choices (Nextdoor's).
    func ready(photo: Bool) -> Bool {
        if let poll { return !text.isEmpty && poll.kept.count >= TownPoll.fewest }
        return photo || !text.isEmpty
    }

    /// A pick from the `@` row (town-feed 60): "@Name " in place of what was typed from the `@`, and the name kept
    /// once. Returns where the cursor goes, just after it.
    mutating func pick(_ name: AtName, replacing range: Range<String.Index>) -> String.Index {
        let typed = name.typed + " "
        let start = words.distance(from: words.startIndex, to: range.lowerBound)
        words.replaceSubrange(range, with: typed)
        if !atNames.contains(where: { $0.kind == name.kind && $0.id == name.id }) { atNames.append(name) }
        return words.index(words.startIndex, offsetBy: min(start + typed.count, words.count))
    }

    /// The picked names still in the words, as Post sends them.
    var keptNames: [AtName] { atNames.filter { text.contains($0.typed) } }

    /// 24 pt while short with no photo, 17 once longer or with one (round 2).
    func big(photo: Bool) -> Bool { !photo && words.count <= Self.bigUntil }

    /// The name line, Facebook's: "Jesse is with Sam Lee at Sal's."
    func line(name: String) -> String { TownPost.line(name: name, with: tagged.map(\.displayName), at: location) }

    /// The first photo's address goes as the post's photo, the rest after it in the order picked (town-feed 46).
    func input(id: String, photos: [String], aspect: Double?) -> NewPostInput {
        // A poll goes without the place and friends picked on New post, which its page doesn't show (backlog 158).
        NewPostInput(id: id, words: text, imageURL: photos.first, aspect: photos.isEmpty ? nil : aspect,
                     morePhotos: Array(photos.dropFirst()), place: poll == nil ? location : nil,
                     friendsOnly: friendsOnly, tagged: poll == nil ? tagged.map(\.userId) : [], atNames: keptNames)
    }

    /// A photo's shape inside Instagram's limits: 4:5 tall to 1.91:1 wide.
    nonisolated static func aspect(_ size: CGSize) -> Double {
        guard size.width > 0, size.height > 0 else { return 1 }
        return min(max(Double(size.width / size.height), 4.0 / 5.0), 1.91)
    }

    /// The part of a photo inside those limits, cut from its middle, as the card will show it.
    nonisolated static func cropRect(_ size: CGSize) -> CGRect {
        let aspect = CGFloat(aspect(size))
        guard size.width > 0, size.height > 0 else { return CGRect(origin: .zero, size: size) }
        if size.width / size.height > aspect {
            let width = (size.height * aspect).rounded(.down)
            return CGRect(x: ((size.width - width) / 2).rounded(.down), y: 0, width: width, height: size.height)
        }
        let height = (size.width / aspect).rounded(.down)
        return CGRect(x: 0, y: ((size.height - height) / 2).rounded(.down), width: size.width, height: height)
    }
}

/// A photo picked for a post (town-feed 46): cut into Instagram's limits and saved as the JPEG that goes up, so New
/// post shows it from its file through the card's own photo view, exactly as neighbours will see it.
nonisolated struct PickedPhoto: Equatable, Identifiable, Sendable {
    /// The picker's item it came from, else a new one.
    let id: String
    let file: URL
    /// Width over height, inside 4:5 to 1.91:1.
    let aspect: Double
    /// The photo as picked, before any cut, which Adjust cuts again (backlog 32); nil when it couldn't be kept.
    var source: URL? = nil
    /// The source's own shape inside those limits: what Adjust's shape button turns back to.
    var own: Double = 1
    /// Where Adjust left it, a part of the source from 0 to 1; nil for its middle.
    var crop: CGRect? = nil

    /// The photo cut to its card's shape (or `aspect`, a square post's) and saved, beside it as picked; nil when it
    /// can't be written.
    static func make(_ image: UIImage, id: String = UUID().uuidString, aspect: Double? = nil) -> PickedPhoto? {
        let cut = aspect.map { PhotoCrop.cut(image, to: PhotoCrop.middle(of: image.size, aspect: $0)) } ?? Self.cut(image)
        guard let file = ProfileModel.coverJPEG(cut).flatMap(Self.save) else { return nil }
        let source = image.jpegData(compressionQuality: 0.9).flatMap(Self.save)
        return PickedPhoto(id: id, file: file, aspect: NewPostDraft.aspect(cut.size), source: source,
                           own: NewPostDraft.aspect(image.size))
    }

    /// Cut again from the photo as picked, where Adjust left it (backlog 32); nil when that can't be read or written.
    /// The old cut stays on disk until the new list is kept (the review: a trash tap mid-cut).
    func recut(_ crop: CGRect) -> PickedPhoto? {
        guard let source, let image = UIImage(contentsOfFile: source.path) else { return nil }
        let cut = PhotoCrop.cut(image, to: crop)
        guard let file = ProfileModel.coverJPEG(cut).flatMap(Self.save) else { return nil }
        return PickedPhoto(id: id, file: file, aspect: NewPostDraft.aspect(cut.size), source: source, own: own, crop: crop)
    }

    /// The cut and the source both go once the post is up or thrown away.
    func removeFiles() {
        try? FileManager.default.removeItem(at: file)
        if let source { try? FileManager.default.removeItem(at: source) }
    }

    private static func save(_ jpeg: Data) -> URL? {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("post-photos", isDirectory: true)
        let file = folder.appendingPathComponent(UUID().uuidString + ".jpg")
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try jpeg.write(to: file)
        } catch { return nil }
        return file
    }

    /// The photo cut to its card's shape, so what goes up is what the card shows.
    static func cut(_ image: UIImage) -> UIImage {
        let rect = NewPostDraft.cropRect(image.size)
        guard rect.size != image.size else { return image }
        let format = UIGraphicsImageRendererFormat()
        format.scale = image.scale
        return UIGraphicsImageRenderer(size: rect.size, format: format).image { _ in
            image.draw(at: CGPoint(x: -rect.minX, y: -rect.minY))
        }
    }
}

// MARK: - New post's model

@MainActor @Observable
final class NewPostModel {
    var draft = NewPostDraft()
    /// The photos, in the order picked, each cut to its card's shape and saved (town-feed 46).
    private(set) var photos: [PickedPhoto] = []
    /// What Apple's picker holds, numbered in the order tapped: reopened, it shows them numbered still.
    var picks: [PhotosPickerItem] = []
    /// Picks still loading (from iCloud, a few seconds each): their place shows grey meanwhile, and Post waits.
    private(set) var loading = 0
    /// Posting as your Place (BP app business-accounts 09): its Event or its News, Public, nobody tagged. nil: as you.
    var asPlace: PostingAs? {
        didSet {
            eventModel.asPlace = asPlace
            // A Place's Event is the Town's too: a Friends picked before the switch doesn't go out with it.
            if asPlace != nil { draft.friendsOnly = false; draft.tagged = []; eventModel.draft.friendsOnly = false }
        }
    }
    /// The Event tile's New event (BP app backlog 93): its own photo, name, Place, day and time, About.
    let eventModel = NewEventModel()
    private(set) var saving = false
    /// Why it couldn't send, over Post.
    var problem: String?
    private(set) var failures = 0

    /// One id for every try at one post, so a retry finishes it rather than posting it twice.
    private(set) var id = UUID().uuidString.lowercased()
    /// What the last failed try sent: its row may be saved all the same, its answer lost or its poll refused.
    private var tried: (id: String, draft: NewPostDraft, asPlace: PostingAs?, photos: [URL])?

    /// The poll as you left its page, by its x or a swipe back: the Poll tile brings it back (backlog 158).
    private var setAside: (poll: PollDraft, friendsOnly: Bool)?

    func openPoll() {
        guard draft.poll == nil else { return }
        draft.poll = setAside?.poll ?? PollDraft()
        draft.friendsOnly = asPlace == nil && setAside?.friendsOnly == true
    }

    /// New post without the poll: a plain post, always Public (Jesse, 2026-12-20).
    func closePoll() {
        guard let poll = draft.poll else { return }
        setAside = (poll, draft.friendsOnly)
        draft.poll = nil
        draft.friendsOnly = false
    }

    /// What was picked on New post and a poll goes without, said on its page; nil when nothing was.
    var pollLeavesOff: String? {
        guard draft.poll != nil else { return nil }
        return switch (photos.isEmpty, draft.location == nil) {
        case (true, true): nil
        case (false, true): NewPollCopy.noPhotos
        case (true, false): NewPollCopy.noPlace
        case (false, false): NewPollCopy.noPhotosOrPlace
        }
    }

    /// Your own post being edited (town-feed 44): its words and Place change, nothing else. nil for a new post.
    private(set) var editing: TownPost?
    /// The edit the check last said no to: Done stays grey until the words or the Place change again, so a second tap
    /// doesn't pay for the same no.
    private var refused: PostEditInput?

    /// Something to lose: the X asks first, a poll set aside included. Editing, a change to the words or the Place.
    var edited: Bool {
        if let editing { return draft.changed(from: editing) }
        return !photos.isEmpty || !draft.text.isEmpty || !draft.tagged.isEmpty || draft.location != nil
            || (draft.poll ?? setAside?.poll)?.kept.isEmpty == false || eventModel.edited
    }

    /// Post (or Done) lights. Editing: a change, and still words or the post's photo.
    var ready: Bool {
        if let editing {
            return draft.ready(photo: editing.photo != nil) && draft.changed(from: editing) && draft.edit(of: editing) != refused
        }
        guard loading == 0 else { return false }
        return draft.ready(photo: !photos.isEmpty)
    }

    /// A photo goes with it: one picked, or the post's own when editing.
    var hasPhoto: Bool { !photos.isEmpty || loading > 0 || editing?.photo != nil }
    /// The post's shape: the first photo's, which every photo takes (Instagram's, town-feed 46).
    var aspect: Double { photos.first?.aspect ?? 4.0 / 5.0 }
    /// Square, from Adjust's shape button: every photo, and every pick after it (backlog 32).
    private(set) var square = false

    /// Adjust's Done (backlog 32): each photo cut again where it was left, all at one shape, by id. A photo whose
    /// source is gone stays as it was.
    func adjust(_ crops: [String: CGRect], square: Bool) async {
        let before = photos
        self.square = square
        // Post and the photo's tap wait while the photos are cut again, as for a pick still loading.
        loading += 1
        let next = await Self.recut(before, crops)
        loading = max(loading - 1, 0)
        let old = Set(before.map(\.file)), new = Set(next.map(\.file))
        guard photos == before else {
            // Changed meanwhile (the trash): the new cuts go, the photos stay as they are.
            for file in new.subtracting(old) { try? FileManager.default.removeItem(at: file) }
            return
        }
        set(next)
        for file in old.subtracting(new) { try? FileManager.default.removeItem(at: file) }
    }

    @concurrent
    private nonisolated static func recut(_ photos: [PickedPhoto], _ crops: [String: CGRect]) async -> [PickedPhoto] {
        photos.map { photo in crops[photo.id].flatMap { photo.recut($0) } ?? photo }
    }

    /// Edit on your own post: New post on its words, Place and `@` names (town-feed 44).
    func startEditing(_ post: TownPost) {
        editing = post
        draft = NewPostDraft(editing: post)
    }

    /// Done on an edit: the check reads it in the sheet, as an Event's Share does (Jesse at Check-in 1, 2026-11-13).
    /// A yes hands back what went up; anything else says why over Done, shakes it, and changes nothing.
    func saveEdit(api: CommunityAPI) async -> PostEditInput? {
        guard let editing, ready, !saving else { return nil }
        saving = true
        problem = nil
        defer { saving = false }
        let input = draft.edit(of: editing)
        let answer = await api.editPost(input)
        guard let why = answer.problem else {
            Haptics.success()
            return input
        }
        if case .refused = answer { refused = input }
        fail(why)
        return nil
    }

    var busy: Bool { saving || eventModel.sharing }

    /// The picker's picks as photos, in its order. A photo kept from before isn't loaded again; a new one is shrunk to
    /// what goes up before it's cut, off the main thread, so a 48 MP photo never sits whole in memory. One that won't
    /// load is left out. A newer pick while these load wins.
    func load() async {
        let items = picks
        let kept = Dictionary(photos.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        // Only new picks show grey: taking one out reloads nothing.
        loading = items.filter { kept[$0.itemIdentifier ?? ""] == nil }.count
        // Three at a time, as they go up (the review): each holds its whole original while it's shrunk.
        var loaded: [PickedPhoto] = []
        for start in stride(from: 0, to: items.count, by: 3) {
            let batch = items[start..<min(start + 3, items.count)].map { item in
                let key = item.itemIdentifier ?? UUID().uuidString
                if let photo = kept[key] { return Task<PickedPhoto?, Never> { photo } }
                let square = square
                return Task { await Self.photo(item, id: key, aspect: square ? 1 : nil) }
            }
            for task in batch { if let photo = await task.value { loaded.append(photo) } }
        }
        guard items == picks else { return }
        loading = 0
        set(loaded)
    }

    /// Bundled photos as if picked (`-new-event-photo`): AXe can't reach Apple's picker.
    func use(_ images: [UIImage]) {
        set(images.prefix(NewPostDraft.photoLimit).compactMap { PickedPhoto.make($0) })
    }

    /// The trash on a photo: it leaves the post and the picker's picks.
    func remove(at index: Int) {
        guard photos.indices.contains(index) else { return }
        let gone = photos[index].id
        var next = photos
        next.remove(at: index)
        set(next)
        picks.removeAll { $0.itemIdentifier == gone }
    }

    private func set(_ next: [PickedPhoto]) {
        guard next != photos else { return }
        photos = next
        // New photos make a new post: a retry can't reuse files a failed save sent under the old id.
        id = UUID().uuidString.lowercased()
        problem = nil
    }

    @concurrent
    private nonisolated static func photo(_ item: PhotosPickerItem, id: String, aspect: Double?) async -> PickedPhoto? {
        guard let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) else { return nil }
        let k = min(1, NewEventModel.upload / max(image.size.width * image.scale, 1))
        let size = CGSize(width: image.size.width * image.scale * k, height: image.size.height * image.scale * k)
        return PickedPhoto.make(await image.byPreparingThumbnail(ofSize: size) ?? image, id: id, aspect: aspect)
    }

    /// Your post turned down in Review (BP app break-it 55): its words, and its photos read back from where they went
    /// up, grey while they load; one that won't load is left out. A new id, as `restore`'s.
    func again(_ post: HelloItem.Post) async {
        draft.words = post.words ?? ""
        draft.poll = post.poll
        draft.friendsOnly = post.poll != nil && post.friendsOnly == true
        let urls = post.photos ?? []
        guard !urls.isEmpty else { return }
        loading = urls.count
        var loaded: [PickedPhoto] = []
        for url in urls { if let photo = await Self.photo(url) { loaded.append(photo) } }
        loading = 0
        // Beside any picked while these loaded, not over them.
        set(Array((photos + loaded).prefix(NewPostDraft.photoLimit)))
    }

    @concurrent
    private nonisolated static func photo(_ url: URL) async -> PickedPhoto? {
        guard let (data, _) = try? await URLSession.shared.data(from: url), let image = UIImage(data: data) else { return nil }
        return PickedPhoto.make(image)
    }

    /// A post that didn't go up: its words and photo, and why, with a new id (a declined post
    /// stays declined).
    func restore(_ back: PostOutbox.Back) {
        draft = back.draft
        set(back.photos)
        picks = back.picks
        problem = back.reason
    }

    /// Saves the post: the photo up, the row in, pending. nil while it couldn't (the words stay).
    func save(api: CommunityAPI) async -> NewPostInput? {
        guard ready, !saving else { return nil }
        #if DEBUG
        // `-post-answer yes|no`: nothing goes up; the check answers as told (`PostOutbox.check`).
        if LaunchFlags.has(.postAnswer) { return draft.input(id: id, photos: [], aspect: nil) }
        #endif
        saving = true
        problem = nil
        defer { saving = false }
        if await api.usedDay(asPlace: asPlace) {
            fail(NewEventCopy.dayLimit)
            return nil
        }
        do {
            // Changed since a try that failed: what that one may have saved goes first, or the old words would go up.
            let sending = draft.poll == nil ? photos : []
            if let tried, tried.id != id || tried.draft != draft || tried.asPlace != asPlace || tried.photos != sending.map(\.file) {
                try await api.deletePost(tried.id, photos: tried.photos.count)
                if tried.id == id { id = UUID().uuidString.lowercased() }
                self.tried = nil
            }
            // Three at a time (the debate round): ten one after another kept the sheet up on a slow line.
            var urls: [String] = []
            let id = id
            // A poll goes without photos (Jesse, 2026-12-22: "yes to all 3").
            let photos = sending
            tried = (id, draft, asPlace, photos.map(\.file))
            for start in stride(from: 0, to: photos.count, by: 3) {
                let batch = photos[start..<min(start + 3, photos.count)].enumerated().map { offset, photo in
                    Task { try await Self.upload(photo, n: start + offset + 1, id: id, api: api) }
                }
                for task in batch { urls.append(try await task.value) }
            }
            var input = draft.input(id: id, photos: urls, aspect: photos.first?.aspect)
            input.asPlace = asPlace
            try await NewEventModel.once { try await api.addPost(input) }
            // Its poll while the post waits for its check, which reads the choices too. A lost answer: Post again
            // finds both already there.
            if let poll = draft.poll {
                try await NewEventModel.once { try await api.addPoll(post: id, choices: poll.kept, days: poll.days) }
            }
            return input
        } catch {
            fail(NewEventCopy.offline)
            return nil
        }
    }

    private func fail(_ words: String) {
        problem = words
        failures += 1
        Haptics.error()
        AccessibilityNotification.Announcement(words).post()
    }

    /// Photo `n` up as `<id>-<n>.jpg` (the first `<id>.jpg`). Told it's already there, it was sent: its own address.
    private static func upload(_ photo: PickedPhoto, n: Int, id: String, api: CommunityAPI) async throws -> String {
        let data = try Data(contentsOf: photo.file)
        guard let url = try await NewEventModel.once({ try await api.uploadEventPhoto(data, id: id, n: n) })?.absoluteString
                ?? api.eventPhotoURL(id: id, n: n)?.absoluteString else { throw CocoaError(.fileReadCorruptFile) }
        return url
    }
}

// MARK: - Posting…

/// A post on its way (round 2, step 9): saved, waiting on the instant check, faded at the top of Town.
/// A yes and it's the feed's own card; a no turns it "This post didn't go up", and a tap reopens New post
/// with the words kept and why; no answer (the day's 10, the check down) leaves it "Waiting for review". Nothing
/// pops up (taste.md: updates never pop up).
@MainActor @Observable
final class PostOutbox {
    static let shared: PostOutbox = {
        let outbox = PostOutbox()
        #if DEBUG
        // `-new-post-state <state>`: the faded card on Town.
        if let state = LaunchFlags.value(.newPostState) { outbox.sample(state) }
        #endif
        return outbox
    }()

    enum State: Equatable { case posting, notPosted(String), waiting }

    struct Sent: Identifiable, Equatable {
        let id: String
        let draft: NewPostDraft
        let photos: [PickedPhoto]
        /// The picker's picks, so a post that didn't go up reopens with them numbered.
        var picks: [PhotosPickerItem] = []
        let name: String
        let picture: URL?
        /// Posted as your Place: its card's mark (`PostingAs.mark`), else its initial, not a person.
        var asPlace = false
        var mark: PlacePicture? = nil
        /// That Place's or page's id: its own firsts and milestones (backlog 72).
        var placeID: String? = nil
        var state = State.posting
        /// Its first photo as it went up: the pill's picture (backlog 64).
        var photoURL: URL? = nil
        /// Photos 2 to 10 as they went up, kept with the first while Review decides (BP app break-it 55).
        var morePhotos: [URL] = []
        var photoURLs: [URL] { (photoURL.map { [$0] } ?? []) + morePhotos }
        /// How New post drew it as Post was tapped: what falls into the Post button (backlog 64).
        var fall: PostFall? = nil
    }

    /// What a tapped "This post didn't go up" hands back to New post.
    struct Back {
        let draft: NewPostDraft
        let photos: [PickedPhoto]
        let picks: [PhotosPickerItem]
        let reason: String
    }

    private(set) var sent: Sent?
    /// Your post the check just let up: it stays on top of Town for the session, where its faded card was,
    /// instead of landing a card or two down out of sight (the review, 2026-11-02; Facebook's own).
    private(set) var justPosted: String?
    /// Picked up by New post as it opens.
    var back: Back?
    /// Your post Review turned down, for the New post the bell's row opens to take as it opens (BP app break-it 55),
    /// as `back` is taken: a value handed to the sheet itself could reach it a frame late, and it opened empty.
    var again: HelloItem.Post?

    /// Your post on its way, faded on top of Town: until the check's yes puts the post itself there in one step (a feed
    /// read that lands first moves nothing), or until Review let it up while it waited. One you deleted never comes
    /// back as its faded card.
    func onItsWay(in feed: TownFeed) -> Sent? {
        guard let sent, !feed.hides.hiddenIDs.contains(sent.id) else { return nil }
        return sent.state == .posting || feed.post(sent.id) == nil ? sent : nil
    }

    /// The check on a saved post (`ask`), and its answer on the Post button and the pill (backlog 64): a yes turns the +
    /// into its check, then the pill says the post's own line and offers to send it (backlog 72); a no shakes the +,
    /// and the pill says it didn't go up. `live`: the Town reads again, and the faded card goes once it has. `lines`
    /// start reading with the check, so the line never holds it up. The task is a test's to wait on.
    @discardableResult
    func check(_ sent: Sent, button: PostReveal, inbox: HelloInbox? = nil, lines: PostLines.Reads? = nil,
               ask: @escaping () async -> (check: NewEventCheck, kind: String?),
               live: @escaping () async -> Void) -> Task<Void, Never> {
        self.sent = sent
        let inbox = inbox ?? .shared
        // Made here, not as the default: its main-actor closures in a default argument are a warning, and GitHub's
        // build fails on one (docs/rules/swift-traps.md).
        let lines = lines ?? PostLines.Reads()
        let found = PostLines.Found(lines, post: sent.id)
        #if DEBUG
        // `-post-answer yes|no|yes:<kind>`: the answer without asking, for a proof with no live data.
        let told = LaunchFlags.value(.postAnswer)
        let asked: () async -> (check: NewEventCheck, kind: String?) = told == nil ? ask : {
            told == "no" ? (.declined("Keep it kind."), nil) : (.live, told?.split(separator: ":").dropFirst().first.map(String.init))
        }
        #else
        let asked = ask
        #endif
        return Task {
            let (answer, kind) = await asked()
            // A second post sent before this one's answer took the faded card, but this one still gets its check and
            // its pill (BP app backlog 20); only the card's own state waits for its own post.
            switch answer {
            case .live:
                Task {
                    await live()
                    if self.sent?.id == sent.id {
                        self.justPosted = sent.id
                        self.sent = nil
                    }
                    // Up and read back from the feed: its picked photos' tmp files are done with (backlog 20).
                    for photo in sent.photos { photo.removeFiles() }
                }
                await button.answer(true) {
                    let context = PostLines.Context(now: lines.now(), photos: sent.photos.count,
                                                    poll: sent.draft.poll != nil,
                                                    place: sent.placeID.map { ($0, sent.name) }, name: lines.name(),
                                                    own: found.own, weather: found.weather,
                                                    read: PostLines.Kind(read: kind))
                    inbox.add(.post(HelloItem.Post(sent, up: true, line: PostLines.pick(context, phone: lines.phone))))
                }
            case .declined(let reason):
                // The card, the shake and the pill say it at once, never while the post still falls; VoiceOver hears
                // the pill's own words as it drops.
                await button.answer(false) {
                    if self.sent?.id == sent.id { self.sent?.state = .notPosted(reason) }
                    inbox.add(.post(HelloItem.Post(sent, up: false)))
                }
            case .waiting:
                if self.sent?.id == sent.id { self.sent?.state = .waiting }
                // Kept, unsaid, so Review's answer can be asked and a no said on the bell (BP app break-it 55).
                inbox.add(.post(HelloItem.Post(sent, up: false, waiting: true)))
            }
        }
    }

    /// The post's first photo, decoded as its card draws it (edge to edge) before the faded card gives way to the card
    /// read back: else that card showed grey while its photo loaded (BP app backlog 20).
    private static func decodePhoto(_ sent: Sent) async {
        guard let url = sent.photoURL, let first = sent.photos.first,
              let screen = (UIApplication.shared.connectedScenes.first { $0 is UIWindowScene } as? UIWindowScene)?.screen
        else { return }
        // The card's shape: the post's own inside 4:5 to 1.91:1, as `TownPost.photoAspect` keeps it.
        let width = screen.bounds.width, aspect = min(max(first.aspect, 4.0 / 5.0), 1.91)
        await FeedCardImageLoader.shared.ready(url, box: CGSize(width: width, height: width / aspect), scale: screen.scale)
    }

    /// `decodePhoto`, for 2 s at most: a stalled download never holds the faded card.
    static func photoReady(_ sent: Sent, within limit: Duration = .seconds(2)) async {
        // Whichever ends first finishes the stream (a second finish does nothing); not a task group, which waits for both.
        let (ended, end) = AsyncStream<Void>.makeStream()
        Task { await decodePhoto(sent); end.finish() }
        Task { try? await Task.sleep(for: limit); end.finish() }
        for await _ in ended {}
    }

    /// "This post didn't go up" tapped, on its card or the pill: back into New post. False once it isn't waiting.
    @discardableResult
    func reopen() -> Bool {
        guard let sent, case .notPosted(let reason) = sent.state else { return false }
        back = Back(draft: sent.draft, photos: sent.photos, picks: sent.picks, reason: reason)
        self.sent = nil
        return true
    }

    #if DEBUG
    /// `-new-post-state posting|notposted|waiting`: the faded card as it is in each, for a screenshot.
    func sample(_ state: String) {
        var draft = NewPostDraft()
        draft.words = "Burger night at Sal's. Who's in?"
        sent = Sent(id: "sample-post", draft: draft, photos: UIImage(named: "rocktoberfest.jpg").flatMap { PickedPhoto.make($0) }.map { [$0] } ?? [],
                    name: "Jesse", picture: nil,
                    state: state == "notposted" ? .notPosted("Keep it kind.") : state == "waiting" ? .waiting : .posting)
    }
    #endif
}

/// The faded card at the top of Town while a post is on its way: Card A's top (picture, name, words,
/// photo) with "Posting…", "This post didn't go up" or "Waiting for review" under the name.
struct PostingPostCard: View {
    let sent: PostOutbox.Sent
    let reopen: () -> Void

    private var notPosted: Bool { if case .notPosted = sent.state { true } else { false } }

    var body: some View {
        Button(action: reopen) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 10) {
                    if sent.asPlace { HostMarkDisc(picture: sent.mark, name: sent.name, size: 40) }
                    else { Avatar(sent.picture, size: 40, blank: .figure) }
                    VStack(alignment: .leading, spacing: 0) {
                        Text(sent.name).font(.sansSemibold(15)).foregroundStyle(Hue.ink)
                        HStack(spacing: 6) {
                            // The one spinner a control may carry: its own action in flight (design.md).
                            if sent.state == .posting { ProgressView().controlSize(.mini) }
                            Text(status)
                                .font(.sans(13))
                                .foregroundStyle(notPosted ? Hue.declined : Hue.inkSecondary)
                        }
                    }
                }
                .padding(.horizontal, 16)
                if !sent.draft.text.isEmpty {
                    Text(sent.draft.text)
                        .font(.sans(16))
                        .lineSpacing(3)
                        .foregroundStyle(Hue.ink)
                        .lineLimit(3)
                        .multilineTextAlignment(.leading)
                        .padding(.horizontal, 16)
                        .padding(.top, 10)
                }
                // A poll on its way shows its choices, greyed with the rest, and takes no vote.
                if let poll = sent.draft.poll {
                    PollChoices(post: sent.id, given: TownPoll(choices: poll.kept, endsAt: .now.addingTimeInterval(Double(poll.days) * 86_400)),
                                votes: false)
                        .padding(.horizontal, 16)
                        .padding(.top, PollChoices.Metric.top)
                }
                // The first of several (town-feed 46).
                if let photo = sent.photos.first {
                    FeedCardURLPhoto(url: photo.file, loadingFill: Hue.fill)
                        .frame(maxWidth: .infinity)
                        .frame(height: 120)
                        .clipped()
                        .padding(.top, 10)
                }
            }
            .opacity(notPosted ? 1 : 0.5)
            .padding(.bottom, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        // A Town card holds still under a finger (town-feed 86).
        .buttonStyle(FeedCardLinkStyle(haptic: notPosted))
        .disabled(!notPosted)
        .accessibilityElement(children: .combine)
        .accessibilityHint(notPosted ? "Opens your post again with why" : "")
    }

    private var status: String {
        switch sent.state {
        case .posting: "Posting…"
        // The words page's `post-refused` (Jesse, 2026-10-12); a tap opens it again with why.
        case .notPosted: "This post didn't go up"
        case .waiting: "Waiting for review"
        }
    }
}

// MARK: - New post

/// New post in Nextdoor's shape (BP app backlog 93, references/new-post-format; Jesse 2026-12-20: "keep ours"): the round X
/// and Post up top, your picture with your name and the Town under it, the words big while short, its photos as the post
/// will show them (town-feed 46), then the @, photo and place round buttons and the Event tile, which opens New event.
/// Post saves it and the sheet closes; the check answers on Town (`PostOutbox`). A plain post is always Public.
struct NewPostSheet: View {
    /// The town's places, from Search's read, for Place.
    let places: [SearchItem]
    /// Your profile: read here, so a New post opened as you sign in fills them once they're in.
    let me: ProfileModel
    /// An Event shared: the shell's pill says it, and Town reads again (town-plus).
    var onShared: (HelloItem.Posted) -> Void = { _ in }
    /// A post saved: the check runs from the shell.
    var onPosted: (PostOutbox.Sent) -> Void = { _ in }
    /// Your own post to edit (town-feed 44): New post opens on it as Edit post.
    var editing: TownPost? = nil
    /// An edit the check let up: every list shows it at once.
    var onEdited: (PostEditInput) -> Void = { _ in }
    /// New event from a Group page's Calendar (start-a-group 05): the Group is its host, and it opens on New event.
    var group: TownGroup? = nil
    /// New event on this day, from a Group page's week or Plan an Event (start-a-group 13); nil keeps the usual time.
    var day: Date? = nil
    /// Opens on New event with this Event's name, day, time and place: yours, turned down in Review, to share it
    /// again (BP app break-it 03).
    var again: HelloItem.Posted? = nil
    /// Opened by the Post button, New post closes the way it came: the shell runs the circle back into the button
    /// (BP app backlog 45), or drops it at once when a swipe has already moved New post off (`slid`). Else it closes as
    /// a sheet does.
    var close: ((_ slid: Bool) -> Void)? = nil

    @State private var model = NewPostModel()
    /// The photo on show of several, which the trash takes out (town-feed 46).
    @State private var photoPage: Int?
    /// Adjust is up (backlog 32), on these photos as picked.
    @State private var adjusting: [(id: String, image: UIImage)] = []
    /// Where the words and the photos sit on the screen: the post falls from there (backlog 64).
    @State private var wordsFrame: CGRect?
    @State private var photoFrame: CGRect?
    /// A finger rests on the photo.
    @State private var photoHeld = false

    /// Who it goes up as: your Place while switched to it (business-accounts 09), an edited Place's post's own, else you.
    private var name: String { asPlace?.name ?? model.editing.flatMap { $0.host == nil ? nil : $0.poster.name } ?? me.displayName }
    private var picture: URL? {
        if let asPlace { return asPlace.mark?.url }
        if let post = model.editing, post.host != nil { return post.posterPhoto }
        return me.avatarUrl.flatMap(URL.init(string:))
    }
    @Environment(OwnerModel.self) private var owner
    /// Switch, from a tap on the name (business-accounts 09).
    @State private var switching = false
    /// Posting as your Place: a new post or Event only, never an edit or a Group's.
    private var asPlace: PostingAs? { model.editing == nil && group == nil ? owner.actingAs : nil }
    /// Your name opens Switch once a Place is yours.
    private var canSwitch: Bool { model.editing == nil && group == nil && owner.canSwitch }
    /// A Group's New event and a turned-down Event shared again open on New event itself.
    private var eventOnly: Bool { group != nil || again != nil }
    @State private var picking = false
    @State private var path: [Step] = []
    /// Swipes from the edge held back by something to lose: each asks "Discard?", as the X does.
    @State private var tries = 0
    @FocusState private var focus: Field?
    /// Where the cursor is in the words: the `@` row reads what's typed before it (town-feed 60).
    @State private var selection: TextSelection?
    @Environment(FriendsBook.self) private var book
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Close New post: back into the Post button when it came from there, else as a sheet.
    private func leave() {
        if let close { close(false) } else { dismiss() }
    }

    enum Step: Hashable { case place, event, eventPlace, poll }
    private enum Field: Hashable { case words }

    var body: some View {
        NavigationStack(path: $path) {
            Group {
                if eventOnly { eventPage } else { postPage }
            }
            .toolbar(.hidden, for: .navigationBar)
            // New event and the Poll hide the bar, which turns the swipe back off (BP app backlog 157).
            .background { SwipeBack(on: !model.busy).frame(width: 0, height: 0) }
            .navigationDestination(for: Step.self) { step in
                switch step {
                case .place: NewEventPlace(places: places, place: $model.draft.place)
                case .event: eventPage.toolbar(.hidden, for: .navigationBar)
                case .eventPlace: NewEventPlace(places: places, place: Bindable(model.eventModel).draft.place)
                // Its own too: a post that comes back opens on the Poll, with the first page never shown.
                case .poll: pollPage.toolbar(.hidden, for: .navigationBar)
                    .background { SwipeBack(on: !model.busy).frame(width: 0, height: 0) }
                }
            }
            // Apple's own picker numbering each pick in the order tapped, up to 10 (town-feed 46; Jesse at Check-in 1).
            .photosPicker(isPresented: $picking, selection: $model.picks, maxSelectionCount: NewPostDraft.photoLimit,
                          selectionBehavior: .ordered, matching: .images, photoLibrary: .shared())
            .fullScreenCover(isPresented: Binding { !adjusting.isEmpty } set: { if !$0 { adjusting = [] } }) { adjust }
        }
        .tint(Hue.ink)
        // From the Post button only: as a sheet it swipes down.
        .swipesAway(when: close != nil, on: path.isEmpty && !model.busy, ask: model.edited ? { tries += 1 } : nil) {
            close?(true)
        }
        .onChange(of: model.picks) { Task { await model.load() } }
        .onChange(of: path) { _, now in if !now.contains(.poll) { model.closePoll() } }
        // A swipe down can't throw away what's typed or picked; the X asks first.
        .interactiveDismissDisabled(model.busy || model.edited)
        .task { if !me.loaded { await me.read() } }
        .onChange(of: asPlace, initial: true) { _, now in model.asPlace = now }
        .sheet(isPresented: $switching) { OwnerSwitchSheet(me: me) }
        // Your friends for the `@` row.
        .task { if !book.loaded { await book.refresh() } }
        .onAppear(perform: start)
    }

    private func start() {
        if let editing {
            model.startEditing(editing)
            #if DEBUG
            // `-new-post-words <words>`: typed over the post's words, as AXe can't type on BP Build.
            if let words = LaunchFlags.value(.newPostWords) { model.draft.words = words }
            #endif
            // The cursor at the words' end, once the field holds them and has the focus.
            focus = .words
            Task {
                try? await Task.sleep(for: .milliseconds(400))
                selection = TextSelection(insertionPoint: model.draft.words.endIndex)
            }
            return
        }
        if let group {
            model.eventModel.clubId = group.id
            if let day { model.eventModel.draft.when = NewEventDraft.defaultWhen(on: day, now: .now) }
        } else if let back = PostOutbox.shared.back {
            model.restore(back)
            PostOutbox.shared.back = nil
            if model.draft.poll != nil { path = [.poll] }
        } else if let again {
            model.eventModel.draft.again(again)
        } else if let againPost = PostOutbox.shared.again {
            PostOutbox.shared.again = nil
            Task {
                await model.again(againPost)
                if model.draft.poll != nil { path = [.poll] }
            }
        }
        #if DEBUG
        // `-new-event-photo <file>`: a bundled photo as if picked; AXe can't reach Apple's picker. Several,
        // comma-separated, as if picked in that order (town-feed 46); New event takes the first.
        if let files = LaunchFlags.value(.newEventPhoto) {
            let images = files.split(separator: ",").compactMap { UIImage(named: String($0)) }
            model.use(images)
            model.eventModel.pick(images.first)
        }
        // `-new-post-words <words>`: typed, as AXe can't type on BP Build, the cursor at their end, so words ending "@b"
        // show the `@` row (the keyboard up only then).
        if let words = LaunchFlags.value(.newPostWords) {
            model.draft.words = words
            if words.contains("@") { focus = .words }
            // Once the field holds them and has the focus: a cursor set before lands at its start.
            Task {
                try? await Task.sleep(for: .milliseconds(400))
                selection = TextSelection(insertionPoint: model.draft.words.endIndex)
            }
        }
        // `-new-poll "Question^A^B"`: the Poll open, typed in (backlog 95).
        if let typed = LaunchFlags.value(.newPoll), !eventOnly {
            let parts = typed.split(separator: "^", omittingEmptySubsequences: false).map(String.init)
            model.draft.words = parts.first ?? ""
            var poll = PollDraft()
            if parts.count > 1 { poll.choices = Array(parts.dropFirst().prefix(TownPoll.most)) + (parts.count == 2 ? [""] : []) }
            model.draft.poll = poll
            path = [.poll]
        }
        // `-new-event-places "A|B"`: New event open, named, at the first place.
        if let first = LaunchFlags.value(.newEventPlaces)?.split(separator: "|").first, !eventOnly {
            model.eventModel.draft.name = "Holiday Lights Walk"
            model.eventModel.draft.place = String(first)
            model.eventModel.draft.about = "Hot cocoa at the shelter. Bring a flashlight!"
            path = [.event]
        }
        #endif
        // The keyboard waits for a tap on the words, so the round buttons and the tile show (Jesse's mock).
    }

    // MARK: The post's page

    private var postPage: some View {
        VStack(spacing: 0) {
            header
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    who
                        .padding(.horizontal, NewPostMetric.side)
                        .padding(.top, NewPostMetric.whoTop)
                    words
                        .padding(.horizontal, NewPostMetric.side)
                        .padding(.top, NewPostMetric.wordsTop)
                    if asPlace != nil {
                        // News's rule (GLOSSARY: News), said once under the words.
                        Text(NewPostCopy.newsShows)
                            .font(.sans(14))
                            .foregroundStyle(Hue.inkSecondary)
                            .padding(.horizontal, NewPostMetric.side)
                            .padding(.top, 8)
                    }
                    if model.loading > 0 || !model.photos.isEmpty {
                        photosView
                            .padding(.top, NewPostMetric.photoTop)
                            .transition(.opacity)
                    } else if let post = model.editing, !post.photos.isEmpty {
                        // An edited post's own photos, which can't change: no Change photo, no trash.
                        PostPhotos(urls: post.photos, aspect: post.photoAspect, page: $photoPage,
                                   label: post.photos.count > 1 ? "Your photos" : "Your photo")
                            .padding(.top, NewPostMetric.photoTop)
                    }
                }
                .padding(.bottom, NewPostMetric.side)
                .animation(reduceMotion ? nil : Motion.smooth, value: model.photos)
                .animation(reduceMotion ? nil : Motion.smooth, value: model.loading)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 0) {
                if let typing, case let found = named(typing.query), !found.isEmpty {
                    AtRow(candidates: found) { pickName($0, replacing: typing.range) }
                        // Only the row fades: an animation over the whole change moved the cursor back a
                        // letter while typing (AtNamesUITests, 2026-11-11).
                        .transition(.opacity.animation(reduceMotion ? nil : .easeOut(duration: 0.15)))
                }
                tools
            }
        }
        .background(Hue.paper)
    }

    /// The edit sheets' X and yellow check (codebase-health-5 10), the check grey until there's something to post;
    /// editing, "Edit post" between them. Mid-save the X does nothing: closing would leave a post going up it said was gone.
    private var header: some View {
        EditSheetTop(title: model.editing == nil ? nil : PostEditCopy.title, changed: model.edited, ready: model.ready,
                     saving: model.busy, failures: model.failures,
                     label: model.editing == nil ? NewPostCopy.post : PostEditCopy.done,
                     discard: model.editing == nil ? .post : .changes, tries: tries, leave: leave, save: post)
        .padding(.horizontal, EditSheetMetric.side)
        .padding(.top, NewPostMetric.headerTop - (NewPostMetric.tap - NewPostMetric.round) / 2)
    }

    // MARK: Who

    /// Your picture, or your Place's mark: New post's and the Poll page's.
    private var face: some View {
        Group {
            if let asPlace { HostMarkDisc(picture: asPlace.mark, name: name, size: NewPostMetric.picture, ringColor: Hue.paper) }
            else { Avatar(picture, size: NewPostMetric.picture, blank: .figure) }
        }
        .frame(width: NewPostMetric.picture, height: NewPostMetric.picture)
    }

    /// Your picture, the name line, and the Town it goes to under it.
    private var who: some View {
        HStack(spacing: NewPostMetric.whoGap) {
            face
            VStack(alignment: .leading, spacing: NewPostMetric.townTop) {
                if canSwitch {
                    // Facebook's composer: your name, then a tap switches between you and your Place (business-accounts 09).
                    Button { Haptics.selection(); focus = nil; switching = true } label: {
                        HStack(spacing: 5) {
                            Text(nameLine).foregroundStyle(Hue.ink).multilineTextAlignment(.leading)
                            SwitchArrow(size: 12)
                        }
                        // 44 pt to the finger, the line's own height to the layout.
                        .padding(.vertical, 12)
                        .contentShape(Rectangle())
                        .padding(.vertical, -12)
                    }
                    .buttonStyle(.press(.squish))
                    .accessibilityHint("Switch who this posts as")
                } else if !name.isEmpty {
                    // No line at all while your name is still loading, so the Town sits beside your picture.
                    Text(nameLine)
                        .foregroundStyle(Hue.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Text(underName)
                    .font(.composer(NewPostMetric.town, regular: true))
                    .foregroundStyle(Hue.inkSecondary)
            }
        }
    }

    /// Every post is Public, so the Town it goes to (Jesse, 2026-12-20: "beneath that just say like what city you're
    /// posting to"); an edited Friends post of before still says Friends.
    private var underName: String { model.editing?.friendsOnly == true ? NewPostCopy.friends : Town.everyday }

    /// Who it's with: an edited post's own, which can't change.
    private var taggedNames: [String] { model.editing?.tagged.map(\.name) ?? model.draft.tagged.map(\.displayName) }

    /// "Jesse Johnson is at Kleinfelter Park.": the names in Figtree SemiBold, the words between them Regular.
    private var nameLine: AttributedString {
        var line = AttributedString(TownPost.line(name: name, with: taggedNames, at: model.draft.location))
        line.font = .composer(NewPostMetric.name, regular: true)
        let tagged = taggedNames
        let named = tagged.count > 2 ? [tagged[0], "\(tagged.count - 1) others"] : tagged
        for bold in [name] + named + [model.draft.location ?? ""] where !bold.isEmpty {
            if let range = line.range(of: bold) { line[range].font = .composer(NewPostMetric.name) }
        }
        return line
    }

    // MARK: Words

    /// Big while short (`NewPostDraft.big`).
    private var wordsSize: CGFloat {
        model.draft.big(photo: model.hasPhoto) ? NewPostMetric.bigWords : NewPostMetric.words
    }

    private var words: some View {
        TextField(NewPostCopy.placeholder, text: $model.draft.words, selection: $selection, axis: .vertical)
            .font(.sans(wordsSize))
            // Where the post's fall starts (backlog 64).
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { wordsFrame = $0 }
            .foregroundStyle(Hue.ink)
            .focused($focus, equals: .words)
            .accessibilityIdentifier("new-post-words")
            .onChange(of: model.draft.words) { was, words in
                if words.count > NewPostDraft.wordsLimit { model.draft.words = String(words.prefix(NewPostDraft.wordsLimit)) }
                // An edit clears why it wasn't posted; the words coming back with it don't.
                if !was.isEmpty { model.problem = nil }
            }
            // A tap anywhere under the words raises the keyboard too.
            .frame(maxWidth: .infinity, minHeight: NewPostMetric.wordsHeight, alignment: .topLeading)
            .contentShape(Rectangle())
            .onTapGesture { focus = .words }
    }

    // MARK: @ names (town-feed 60)

    /// The `@` typed before the cursor in the words.
    private var typing: (range: Range<String.Index>, query: String)? {
        guard focus == .words, case .selection(let range)? = selection?.indices, range.isEmpty else { return nil }
        return AtTyping.typed(model.draft.words, cursor: range.upperBound, picked: model.draft.atNames)
    }

    /// Your friends, then the places with a page, matching what's typed.
    private func named(_ query: String) -> [AtCandidate] {
        AtTyping.matches(query, friends: AtCandidate.friends(book.friends), places: AtCandidate.places(places))
    }

    private func pickName(_ candidate: AtCandidate, replacing range: Range<String.Index>) {
        Haptics.light()
        let cursor = model.draft.pick(candidate.name, replacing: range)
        selection = TextSelection(insertionPoint: cursor)
    }

    /// The @ button: an "@" at the cursor (else the words' end), which raises the name row.
    private func typeAt() {
        Haptics.light()
        var cursor = model.draft.words.endIndex
        if case .selection(let range)? = selection?.indices, focus == .words { cursor = range.upperBound }
        let (words, after) = AtTyping.insertAt(model.draft.words, cursor: cursor)
        model.draft.words = words
        focus = .words
        selection = TextSelection(insertionPoint: after)
    }

    // MARK: The round buttons and the tile

    /// @, photo and place, 40 pt and 16 apart, then the Event tile. Editing, the words and the Place alone change.
    private var tools: some View {
        VStack(alignment: .leading, spacing: NewPostMetric.toolsGap) {
            if let problem = model.problem {
                Text(problem)
                    .font(.apple(15))
                    .foregroundStyle(Hue.declined)
                    .fixedSize(horizontal: false, vertical: true)
                    .transition(.opacity)
            }
            HStack(spacing: NewPostMetric.roundGap) {
                RoundGlyphButton(label: NewPostCopy.at, action: typeAt) {
                    Image(systemName: "at").font(.glyph(NewPostMetric.glyph, weight: .medium))
                }
                if model.editing == nil {
                    RoundGlyphButton(label: model.photos.isEmpty ? "Add photos" : NewPostCopy.change,
                                     action: { focus = nil; picking = true }) {
                        Image(systemName: "photo").font(.glyph(NewPostMetric.glyph, weight: .medium))
                    }
                }
                // As your Place, its Event is at the Place: no place button on its News.
                if asPlace == nil {
                    RoundGlyphButton(label: model.draft.location ?? NewEventCopy.place, action: { focus = nil; path.append(.place) }) {
                        MapPinGlyph(size: NewPostMetric.pin)
                    }
                }
            }
            .padding(.horizontal, -(NewPostMetric.tap - NewPostMetric.round) / 2)
            if model.editing == nil {
                tile(word: NewPostCopy.event, action: openEvent) {
                    Image(systemName: "calendar").font(.glyph(NewPostMetric.tileGlyph, weight: .medium))
                }
                    .accessibilityLabel(NewEventCopy.title)
                // Under Event, 9 apart (01-new-post.html), the same size (BP app backlog 95).
                tile(word: NewPollCopy.tile, action: openPoll) { PollGlyph() }
                    .padding(.top, NewPostMetric.tilesGap - NewPostMetric.toolsGap)
            }
        }
        .padding(.horizontal, NewPostMetric.side)
        .padding(.top, NewPostMetric.toolsTop)
        .animation(.easeOut(duration: 0.18), value: model.problem)
        .background(Hue.paper)
    }

    private func tile<Glyph: View>(word: String, action: @escaping () -> Void, @ViewBuilder glyph: () -> Glyph) -> some View {
        Button(action: action) {
            VStack(spacing: NewPostMetric.tileGap) {
                glyph()
                Text(word).font(.displaySemi(16))
            }
            .foregroundStyle(Hue.ink)
            .frame(maxWidth: .infinity)
            .frame(height: NewPostMetric.tile)
            .background(Hue.composerBox, in: RoundedRectangle(cornerRadius: NewPostMetric.tileCorner, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: NewPostMetric.tileCorner, style: .continuous))
        }
        .buttonStyle(.press(.squish))
    }

    private func openPoll() {
        focus = nil
        model.openPoll()
        path.append(.poll)
    }

    // MARK: Poll

    /// The X and Post, your name with Public or Friends, then the poll's card (02-poll.html).
    private var pollPage: some View {
        VStack(spacing: 0) {
            header
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    pollWho
                        .padding(.horizontal, NewPostMetric.side)
                        .padding(.top, NewPostMetric.whoTop)
                    NewPollCard(question: $model.draft.words,
                                poll: Binding { model.draft.poll ?? PollDraft() } set: { model.draft.poll = $0 },
                                remove: { if !model.busy { path.removeAll { $0 == .poll } } })
                        .padding(.horizontal, NewPostMetric.side)
                        .padding(.top, NewPostMetric.pollTop)
                    if let off = model.pollLeavesOff {
                        Text(off)
                            .font(.sans(14))
                            .foregroundStyle(Hue.inkSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, NewPostMetric.side)
                            .padding(.top, 12)
                    }
                    if let problem = model.problem {
                        Text(problem)
                            .font(.apple(15))
                            .foregroundStyle(Hue.declined)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, NewPostMetric.side)
                            .padding(.top, 12)
                    }
                }
                .padding(.bottom, NewPostMetric.side)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .background(Hue.paper)
    }

    /// Your picture and name, and Public or Friends under it: a poll and an Event are the two that ask (Jesse,
    /// 2026-12-20). Your Place's poll is the Town's.
    private var pollWho: some View {
        HStack(spacing: NewPostMetric.whoGap) {
            face
            VStack(alignment: .leading, spacing: 0) {
                Text(name).foregroundStyle(Hue.ink).font(.composer(NewPostMetric.name))
                if asPlace == nil {
                    Menu {
                        Picker(NewPostCopy.who, selection: $model.draft.friendsOnly) {
                            Label(NewPostCopy.everyone, systemImage: "globe.americas").tag(false)
                            Label(NewPostCopy.friends, systemImage: "person.2").tag(true)
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: model.draft.friendsOnly ? "person.2" : "globe.americas")
                                .font(.glyph(NewPostMetric.chipGlyph, weight: .medium))
                            Text(model.draft.friendsOnly ? NewPostCopy.friends : NewPostCopy.everyone)
                                .font(.apple(13, weight: .semibold))
                            Image(systemName: "chevron.down")
                                .font(.glyph(NewPostMetric.chevronDown, weight: .bold))
                                .accessibilityHidden(true)
                        }
                        .foregroundStyle(Hue.ink)
                        .padding(.horizontal, NewPostMetric.chipSide)
                        .frame(height: NewPostMetric.chip)
                        .background(Hue.composerBox, in: Capsule())
                        .padding(.vertical, (NewPostMetric.tap - NewPostMetric.chip) / 2)
                        .contentShape(Rectangle())
                    }
                    .padding(.vertical, -(NewPostMetric.tap - NewPostMetric.chip) / 2)
                    .padding(.top, NewPostMetric.chipTop)
                    .accessibilityLabel(NewPostCopy.who)
                    .accessibilityValue(model.draft.friendsOnly ? NewPostCopy.friends : NewPostCopy.everyone)
                } else {
                    Text(Town.everyday)
                        .font(.composer(NewPostMetric.town, regular: true))
                        .foregroundStyle(Hue.inkSecondary)
                }
            }
        }
    }

    private func openEvent() {
        focus = nil
        // A Place's Event is at the Place (07's screen 7): filled in, and still changeable.
        if let asPlace, asPlace.kind == .place, model.eventModel.draft.location.isEmpty { model.eventModel.draft.place = asPlace.name }
        // What's already typed and picked here carries over, as the Event chip's did: the words as About, the first photo.
        let event = model.eventModel
        if event.draft.about.isEmpty { event.draft.about = model.draft.words.trimmingCharacters(in: .whitespacesAndNewlines) }
        if event.photo == nil, let first = model.photos.first { event.pick(UIImage(contentsOfFile: first.file.path)) }
        path.append(.event)
    }

    // MARK: New event

    private var eventPage: some View {
        NewEventPage(model: model.eventModel, root: eventOnly, tries: tries, group: group, asPlace: asPlace,
                     back: { if eventOnly { leave() } else { path.removeLast() } },
                     pickPlace: { path.append(.eventPlace) },
                     shared: { onShared($0); leave() })
    }

    // MARK: Photo

    /// Edge to edge as the post will show them, the first one's shape for all, with Change photo (Edit, once there are
    /// several) and the trash on the one on show. Grey while picks load: no spinner on content.
    private var photosView: some View {
        let shown = model.photos
        return Group {
            // Grey only while the first picks load: photos already there stay while more come in.
            if shown.isEmpty {
                SkeletonBlock(cornerRadius: 0)
                    .shimmering()
                    .aspectRatio(CGFloat(model.aspect), contentMode: .fit)
                    .frame(maxWidth: .infinity)
                    .accessibilityLabel("Loading your photos")
            } else {
                // How many you picked, where the trash isn't.
                PostPhotos(urls: shown.map(\.file), aspect: model.aspect, page: $photoPage, counterAt: .bottomTrailing,
                           label: shown.count > 1 ? "Your photos" : "Your photo", held: photoHeld)
                    // A tap moves and zooms them (backlog 32): Adjust, on the one on show.
                    // Alongside the pager's and the page's scrolls, so it never waits on them (with the keyboard up a
                    // plain tap lost to them about half the time).
                    .contentShape(Rectangle())
                    .gesture(TouchWatch { photoHeld = $0 })
                    .simultaneousGesture(TapGesture().onEnded { openAdjust(shown) })
                    .accessibilityAction(named: NewPostCopy.adjust) { openAdjust(shown) }
            }
        }
            .overlay(alignment: .topLeading) {
                Button { picking = true } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "photo.on.rectangle").font(.glyph(14, weight: .semibold))
                        Text(shown.count > 1 ? NewPostCopy.editPhotos : NewPostCopy.change).font(.displaySemi(15))
                    }
                    .foregroundStyle(.white)
                    .padding(.leading, 9)
                    .padding(.trailing, 11)
                    .frame(height: NewPostMetric.onPhoto)
                    .background(.black.opacity(0.62), in: RoundedRectangle(cornerRadius: Radius.searchField - 1, style: .continuous))
                    .frame(minHeight: NewPostMetric.tap)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.press(.squish))
                .padding(NewPostMetric.onPhotoInset - (NewPostMetric.tap - NewPostMetric.onPhoto) / 2)
            }
            .overlay(alignment: .topTrailing) {
                Button {
                    let on = min(photoPage ?? 0, max(model.photos.count - 1, 0))
                    // The pager stays where it is: the next photo slides into the one taken out's place.
                    withAnimation(reduceMotion ? nil : Motion.smooth) { model.remove(at: on) }
                } label: {
                    Image(systemName: "trash")
                        .font(.glyph(17, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: NewPostMetric.onPhoto, height: NewPostMetric.onPhoto)
                        .background(.black.opacity(0.62), in: Circle())
                        .frame(width: NewPostMetric.tap, height: NewPostMetric.tap)
                        .contentShape(Circle())
                }
                .buttonStyle(.press(.squish))
                .accessibilityLabel(shown.count > 1 ? "Remove this photo" : "Remove photo")
                .disabled(model.loading > 0)
                .padding(NewPostMetric.onPhotoInset - (NewPostMetric.tap - NewPostMetric.onPhoto) / 2)
            }
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { photoFrame = $0 }
    }

    /// Adjust over New post (backlog 32) on the photos as picked, starting on the one on show.
    private func openAdjust(_ shown: [PickedPhoto]) {
        guard model.loading == 0 else { return }
        let pairs = shown.compactMap { photo in photo.source.flatMap { UIImage(contentsOfFile: $0.path) }.map { (id: photo.id, image: $0) } }
        guard !pairs.isEmpty else { return }
        Haptics.light()
        adjusting = pairs
    }

    @ViewBuilder private var adjust: some View {
        let pairs = adjusting
        let byId = Dictionary(model.photos.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let on = min(photoPage ?? 0, max(pairs.count - 1, 0))
        PhotoAdjustView(images: pairs.map(\.image), shape: .post(own: CGFloat(model.photos.first?.own ?? model.aspect)),
                        crops: pairs.map { byId[$0.id]?.crop }, square: model.square, start: on) { crops, square in
            let byPhoto = Dictionary(zip(pairs.map(\.id), crops), uniquingKeysWith: { first, _ in first })
            Task { await model.adjust(byPhoto, square: square) }
        }
    }

    // MARK: Post

    /// The post as drawn now, for its fall into the Post button (backlog 64): the words, and the photo on show.
    private var fall: PostFall {
        let words = model.draft.words
        let shown = model.photos.isEmpty ? nil : model.photos[min(photoPage ?? 0, model.photos.count - 1)]
        return PostFall(words: words, wordsSize: wordsSize, wordsFrame: words.isEmpty ? nil : wordsFrame,
                        photo: shown.flatMap { UIImage(contentsOfFile: $0.file.path) }, photoFrame: shown == nil ? nil : photoFrame)
    }

    private func post() {
        let api = CommunityAPI(.app)
        Task {
            if model.editing != nil {
                if let edit = await model.saveEdit(api: api) {
                    onEdited(edit)
                    leave()
                }
            } else if let input = await model.save(api: api) {
                onPosted(PostOutbox.Sent(id: input.id, draft: model.draft, photos: model.draft.poll == nil ? model.photos : [],
                                         picks: model.draft.poll == nil ? model.picks : [],
                                         name: name, picture: picture, asPlace: asPlace != nil, mark: asPlace?.mark,
                                         placeID: asPlace?.id,
                                         photoURL: input.imageURL.flatMap(URL.init(string:)),
                                         morePhotos: input.morePhotos.compactMap(URL.init(string:)), fall: fall))
                leave()
            }
        }
    }
}

/// New post's and New event's 40 pt round buttons in Nextdoor's grey (BP app backlog 93): the X, @, photo, place and
/// New event's back. 44 pt to the finger.
struct RoundGlyphButton<Glyph: View>: View {
    let label: String
    let action: () -> Void
    @ViewBuilder let glyph: () -> Glyph

    init(label: String, action: @escaping () -> Void, @ViewBuilder glyph: @escaping () -> Glyph) {
        self.label = label
        self.action = action
        self.glyph = glyph
    }

    var body: some View {
        Button(action: action) {
            glyph()
                .foregroundStyle(Hue.ink)
                .frame(width: NewPostMetric.round, height: NewPostMetric.round)
                .background(Hue.composerBox, in: Circle())
                .frame(width: NewPostMetric.tap, height: NewPostMetric.tap)
                .contentShape(Circle())
        }
        .buttonStyle(.press(.squish))
        .accessibilityLabel(label)
    }
}

extension RoundGlyphButton where Glyph == AnyView {
    /// A symbol at the X's size: the X, and New event's back.
    init(systemName: String, label: String, action: @escaping () -> Void) {
        self.init(label: label, action: action) {
            AnyView(Image(systemName: systemName).font(.glyph(NewPostMetric.xGlyph, weight: .semibold)))
        }
    }
}

enum NewPostCopy {
    static let title = "New post"

    /// New post; Edit post; New event when a Group page's Calendar opened it (start-a-group 05).
    static func title(editing: Bool, group: Bool) -> String {
        editing ? PostEditCopy.title : group ? NewEventCopy.title : title
    }
    static let placeholder = "What's on your mind?"
    static let about = "Say something about it…"
    static let eventName = "Name your event"
    static let who = "Who can see this"
    static let everyone = "Public"
    static let friends = "Friends"
    /// The @ button.
    static let at = "Name a friend or place"
    static let event = "Event"
    /// As your Place (business-accounts 09): its News, which shows 7 days as a post does.
    static let news = "News"
    static let newsShows = "News shows for 7 days."
    static let change = "Change photo"
    static let post = "Post"
    /// The pill after Post (backlog 64; Jesse: "top pill falls and says you posted"), and after a no.
    static let posted = "You posted"
    static let notPosted = "Your post didn't go up"
    /// The same pill after your post's line (backlog 72): Instagram's "Done posting. Want to send it directly to friends?"
    /// and Meta AI's "Send it to friends across apps", shortened, since the pill already said it's up.
    static let ask = "Send it to friends?"
    static let send = "Send"
    /// On the photos once there are several: the picker reopens to add, drop or reorder (town-feed 46).
    static let editPhotos = "Edit"
    /// A tap on the photo: move and zoom it (backlog 32).
    static let adjust = "Adjust"
    static let discard = "Discard post?"
    static let discardWhy = "If you leave now, you'll lose this post."
    static let discardButton = "Discard"
    static let keepEditing = "Keep editing"
}

/// The mock's measurements (BP app references/new-post-format/01-new-post.html, measured off Nextdoor's composer), at
/// 1 CSS px = 1 pt, from the top of the safe area.
nonisolated enum NewPostMetric {
    static let side: CGFloat = 24
    /// The header's top.
    static let headerTop: CGFloat = 24
    /// The round buttons, and their symbols.
    static let round: CGFloat = 40
    static let xGlyph: CGFloat = 15
    static let glyph: CGFloat = 19
    static let pin: CGFloat = 18
    static let roundGap: CGFloat = 16
    /// Apple's tap target.
    static let tap: CGFloat = 44
    /// Under the header to your picture.
    static let whoTop: CGFloat = 11
    static let picture: CGFloat = 40
    static let whoGap: CGFloat = 12
    static let name: CGFloat = 17
    static let town: CGFloat = 15
    static let townTop: CGFloat = 2
    /// "Edit post" and "New event".
    static let title: CGFloat = 18
    static let wordsTop: CGFloat = 23
    static let wordsHeight: CGFloat = 120
    static let bigWords: CGFloat = 24
    static let words: CGFloat = 17
    static let photoTop: CGFloat = 14
    static let onPhoto: CGFloat = 32
    static let onPhotoInset: CGFloat = 12
    /// The round buttons over the tile, and the tile.
    static let toolsTop: CGFloat = 8
    static let toolsGap: CGFloat = 16
    static let tile: CGFloat = 82
    static let tileCorner: CGFloat = 14
    static let tileGap: CGFloat = 7
    static let tileGlyph: CGFloat = 22
    /// Event over Poll, 9 apart (01-new-post.html).
    static let tilesGap: CGFloat = 9
    /// The Poll page's Public or Friends chip, 3 under your name, and the card 16 under your picture (02-poll.html).
    static let chip: CGFloat = 26
    static let chipSide: CGFloat = 9
    static let chipGlyph: CGFloat = 12
    static let chevronDown: CGFloat = 9
    static let chipTop: CGFloat = 3
    static let pollTop: CGFloat = 16
}

struct NewEventPlace: View {
    let places: [SearchItem]
    @Binding var place: String
    /// None first, to take the Place off.
    var offersNone = false
    @State private var words = ""
    @Environment(\.dismiss) private var dismiss

    private var typed: String { words.trimmingCharacters(in: .whitespacesAndNewlines) }

    private var matches: [SearchItem] {
        guard !typed.isEmpty else { return places }
        // Its name, its line, or what else finds it in Search: a place with its own word keeps today's word there
        // ("salon" still finds a "Hairdresser", search-helpful 09).
        return places.filter { item in
            ([item.name, item.sub ?? ""] + item.alsoFinds).contains { $0.localizedStandardContains(typed) }
        }
    }

    var body: some View {
        // The list is the page's scroll, under the bar; the field rides on top of it. As a plain
        // view above the list, the bar lost its title and its back button went dark (recorded).
        list
            .safeAreaInset(edge: .top, spacing: 0) {
                FriendsSearchField(words: $words)
                    .padding(.horizontal, NewEventMetric.side)
                    .padding(.vertical, NewEventMetric.searchPad)
                    .background(Hue.surface)
            }
            .navigationTitle(NewEventCopy.place)
        .navigationBarTitleDisplayMode(.inline)
    }

    private var list: some View {
        List {
            if offersNone, typed.isEmpty {
                Button { choose("") } label: {
                    placeRow(name: "None", sub: nil) { tile(glyph: "xmark") }
                }
                .listRowInsets(NewEventMetric.placeInsets)
            }
            if !typed.isEmpty, !places.contains(where: { $0.name.localizedCaseInsensitiveCompare(typed) == .orderedSame }) {
                Button { choose(typed) } label: {
                    placeRow(name: typed, sub: "Use this name") { tile(glyph: "plus") }
                }
                .listRowInsets(NewEventMetric.placeInsets)
            }
            ForEach(matches) { item in
                Button { choose(item.name) } label: {
                    placeRow(name: item.name, sub: item.sub) {
                        if let logo = item.logo {
                            CastLogo(logo: logo, side: NewEventMetric.placeMark)
                        } else if item.opens {
                            InitialsCircle(name: item.name, size: NewEventMetric.placeMark)
                        } else {
                            tile(glyph: item.glyph)
                        }
                    }
                }
                .listRowInsets(NewEventMetric.placeInsets)
            }
        }
        .listStyle(.plain)
        .scrollDismissesKeyboard(.immediately)
    }

    private func choose(_ name: String) {
        place = String(name.prefix(NewEventDraft.placeLimit))
        dismiss()
    }

    private func placeRow<Mark: View>(name: String, sub: String?, @ViewBuilder mark: () -> Mark) -> some View {
        HStack(spacing: NewEventMetric.iconGap) {
            mark().frame(width: NewEventMetric.placeMark, height: NewEventMetric.placeMark)
            VStack(alignment: .leading, spacing: 1) {
                Text(name).font(.apple(16, weight: .medium)).foregroundStyle(Hue.ink).lineLimit(1)
                if let sub { Text(sub).font(.apple(14)).foregroundStyle(Hue.inkSecondary).lineLimit(1) }
            }
            Spacer(minLength: 0)
        }
        .frame(minHeight: NewEventMetric.placeRow)
        .contentShape(Rectangle())
    }

    private func tile(glyph: String) -> some View {
        Circle().fill(Hue.fill)
            .overlay { Image(systemName: glyph).font(.glyph(17)).foregroundStyle(Hue.inkSecondary) }
            .accessibilityHidden(true)
    }
}

/// Facebook's Add location rows for Place (town-plus).
private nonisolated enum NewEventMetric {
    static let side: CGFloat = 16
    static let iconGap: CGFloat = 12
    static let placeMark: CGFloat = 40
    static let placeRow: CGFloat = 56
    static let searchPad: CGFloat = 8
    /// Facebook's Add location rows: 16 pt in, the list's own dividers between.
    static let placeInsets = EdgeInsets(top: 4, leading: 16, bottom: 4, trailing: 16)
}
