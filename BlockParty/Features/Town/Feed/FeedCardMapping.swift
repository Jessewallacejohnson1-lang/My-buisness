import Foundation

extension FeedCardItem {
    /// An event read as `UpcomingEvent` (the Town feed's rows, Notifications) as a card
    /// item, so every list opens the one Event page. Same image cascade as a posting (`imageSource`), so an event without
    /// its own photo still falls back to a venue lookup. Its description is the page's
    /// About. `.other` is the fallback for a null category column, so it maps to no
    /// category at all.
    init(_ event: UpcomingEvent) {
        let time = Self.nonempty(event.startTime)
        let location = Self.nonempty(event.location)
        let place = event.placePicture.map(FeedCardImageSource.init)
        let image = Self.imageSource(imageUrl: event.imageUrl, title: event.title, place: place)

        self.init(
            id: event.id,
            title: event.title,
            dateChip: Self.dateChip(from: event.eventDate),
            metaLine: [time, location].compactMap { $0 }.joined(separator: " · "),
            image: image,
            recurrence: event.recurrence,
            hostName: Self.nonempty(event.clubName) ?? Self.nonempty(event.sourceName) ?? "",
            hostPicture: event.hostPicture,
            collabs: event.collabs,
            host: event.host,
            goingCount: event.goingCount,
            goingAvatars: [],
            friendsGoing: event.friendsGoing,
            likeCount: event.heartCount,
            isLiked: event.hearted,
            isJoined: event.rsvpd,
            eventDate: event.eventDate,
            startTime: time,
            endAt: event.endAt,
            allDay: event.isAllDay,
            location: location,
            description: event.description,
            price: event.price,
            ages: event.ages,
            signupBy: event.signupBy,
            spot: event.spot,
            category: event.category == .other ? nil : event.category,
            cancelled: event.cancelled,
            place: place,
            placeMore: event.placePicture?.more.map(FeedCardImageSource.init) ?? [],
            placeCover: event.placePicture?.cover == true,
            placeLogo: event.placePicture?.logo?.url,
            whole: event.placePicture?.whole == true && image == place,
            pieces: image == place ? event.placePicture?.pieces.map(FeedCardImageSource.init) ?? [] : [],
            flyer: image == place ? event.placePicture?.flyer?.url : nil,
            flyerAspect: image == place ? event.placePicture?.flyer?.aspect : nil,
            flyerCredit: image == place ? event.placePicture?.flyer?.creditLine : nil,
            lineup: event.placePicture?.lineup == true,
            scene: event.placePicture?.scene == true && image == place,
            game: event.game,
            what: Self.nonempty(event.what),
            liveKind: event.liveKind,
            createdAt: DateHelpers.timestamp(event.createdAt),
            found: Self.nonempty(event.sourceName) != nil,
            sourceURL: event.sourceURL,
            part: event.part
        )
        interest = event.interest
        friendsOnly = event.friendsOnly
        oneActivity = event.oneActivity
        teams = event.teams
    }

    private static func nonempty(_ value: String?) -> String? {
        guard let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines),
              !trimmed.isEmpty
        else { return nil }
        return trimmed
    }

    static func dateChip(from value: String?) -> String {
        guard let value else { return "" }
        let parts = value.split(separator: "-", omittingEmptySubsequences: false)
        guard parts.count == 3,
              let year = Int(parts[0]),
              let month = Int(parts[1]),
              let day = Int(parts[2])
        else { return "" }

        guard let date = chipCalendar.date(from: DateComponents(year: year, month: month, day: day))
        else { return "" }
        return chipFormat.string(from: date).uppercased()
    }

    /// Made once: a formatter made per row took a third of the Event calendar's 300 ms read of its year on the
    /// main thread (BP app tab-lag 02, Jesse's iPhone).
    private static let chipCalendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        return calendar
    }()

    private static let chipFormat: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = chipCalendar
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = .current
        formatter.dateFormat = "EEE MMM d"
        return formatter
    }()

    /// An organizer's own photo, then a bundled, human-verified `KnownLocalPhoto` for its
    /// title, then the place's saved photo or logo (`place`), then flat ink. Nothing here
    /// asks Google: venue photos come from our own store (MEMORY.md, 2026-11-01).
    ///
    /// The bundled tier stays because it is exactly the set of human-vetted photos for
    /// events by name (Millstream Arts Festival), and bundled photos carry no credit, so
    /// they ride `.eventPhoto` like an organizer's photo.
    private static func imageSource(
        imageUrl: String?,
        title: String,
        place: FeedCardImageSource?
    ) -> FeedCardImageSource {
        if let raw = nonempty(imageUrl), let url = URL(string: raw) {
            return .eventPhoto(url)
        }

        if let title = nonempty(title),
           let slug = KnownLocalPhoto.name(forTitle: title),
           let url = Bundle.main.url(forResource: slug, withExtension: "jpg") {
            return .eventPhoto(url)
        }

        return place ?? .fallback
    }

}
