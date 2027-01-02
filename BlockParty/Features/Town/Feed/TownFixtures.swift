//
//  TownFixtures.swift
//  Block Party — invented content for the Town feed while there is no backend.
//
//  INVENTED, not real. Names, captions and events here are made up; only the town
//  is real (St. Joseph, Minnesota — Millstream Park, Saint Ben's, Saint John's
//  Abbey, the Lake Wobegon Trail), so string lengths and place names wrap the way
//  the shipped feed will.
//
//  The spread is the point. Every row below is chosen to break a different piece of
//  layout: a caption that runs past two lines, a caption of one word, none at all;
//  a missing avatar; a missing photo; counts at 0, at 4 and at 312 so the monospaced
//  tally changes width; events from tonight to next month, and one already over.
//

#if DEBUG
import CoreLocation
import Foundation

enum TownFixtures {
    /// Everything: the postings, then the events still on.
    static func all(now: Date = Date()) -> [TownFeedItem] {
        postings(now: now).map { .posting($0) } + events(now: now)
    }

    // MARK: - Postings

    static func postings(now: Date = Date()) -> [PostingItem] {
        [
            posting(
                id: "p1", author: "Marlene Ostendorf", avatar: true,
                hoursAgo: 2, photo: true,
                caption: "Somebody left a very good dog tied up outside the co-op for about twenty minutes this morning and I want everyone to know he handled it with more grace than I would have.",
                likes: 41, comments: 12, followed: true, now: now
            ),
            posting(
                id: "p2", author: "Dale Brunner", avatar: true,
                hoursAgo: 5, photo: true,
                caption: "Ice out on the pond.",
                likes: 312, comments: 48, followed: false, now: now
            ),
            posting(
                id: "p3", author: "Kesia Vue", avatar: false,
                hoursAgo: 1, photo: true,
                caption: "",
                likes: 0, comments: 0, followed: false, now: now
            ),
            posting(
                id: "p4", author: "Fr. Thomas Ryan", avatar: true,
                hoursAgo: 9, photo: false,
                caption: "Bells are back. The tower crew finished Thursday and you can hear them from the trailhead again.",
                likes: 88, comments: 7, followed: true, now: now
            ),
            posting(
                id: "p5", author: "Annika Sørensen", avatar: true,
                hoursAgo: 26, photo: true,
                caption: "Three years in St. Joe today. Thank you for the casseroles, the jumper cables, the plow at 6am, and for telling me which road floods.",
                likes: 156, comments: 31, followed: true, now: now
            ),
            posting(
                id: "p6", author: "Marcus Whitefeather", avatar: false,
                hoursAgo: 4, photo: true,
                caption: "Anybody know whose gray cat keeps sitting on the hood of my truck? He is welcome. I would just like to know his name.",
                likes: 4, comments: 2, followed: false, now: now
            ),
            posting(
                id: "p7", author: "Bea Lindgren", avatar: true,
                hoursAgo: 73, photo: true,
                caption: "Rhubarb.",
                likes: 22, comments: 5, followed: true, now: now
            ),
            posting(
                id: "p8", author: "Owen Delacroix-Martinez", avatar: true,
                hoursAgo: 14, photo: false,
                caption: "Reminder that the county recycling trailer is at the fairgrounds lot until Sunday and they take paint, batteries, and the bin of electronics you have been carrying between apartments since 2019.",
                likes: 63, comments: 9, followed: false, now: now
            ),
            posting(
                id: "p9", author: "Junie Okonkwo", avatar: true,
                hoursAgo: 0, photo: true,
                caption: "first tomato",
                likes: 7, comments: 1, followed: true, now: now
            ),
            posting(
                id: "p10", author: "Hal Pedersen", avatar: false,
                hoursAgo: 190, photo: true,
                caption: "Found a wallet on the Wobegon between the trestle and the gravel crossing. Describe it and it is yours.",
                likes: 94, comments: 16, followed: false, now: now
            ),
        ]
    }

    // MARK: - Events

    /// The sample events still on, as feed items (`-town-feed-preview`).
    static func events(now: Date = Date()) -> [TownFeedItem] {
        townEntries(now: now).filter { $0.leavesAt > now }.compactMap { $0.card.map(TownFeedItem.event) }
    }

    /// The sample events as the Town feed gets them (`-town-samples`): `feedRows`, read through `get_town_feed`'s own
    /// decoder and mapping.
    static func townEntries(now: Date = Date()) -> [TownFeedEntry] { entries(feedRows(now: now)) }

    /// The sample answer to `get_town_feed` (BP app codebase-health-3 24): its rows as the server sends them, soonest
    /// first, each Event leaving two hours after it starts, as one with no end time does. Built from `now` at each read.
    static func feedRows(now: Date = Date()) -> [[String: Any]] {
        if LaunchFlags.has(.storeShots), LaunchFlags.has(.townPosts) {
            return postRows(now: now) + newsRows(now: now).prefix(1) + eventRows(now: now)
        }
        let games = LaunchFlags.has(.townGames) ? gameRows(now: now) : []
        var events = followedToday(games + eventRows(now: now), now: now)
        // `-town-posts`: two neighbours' posts among the events (town-feed 29), a photo one second.
        if LaunchFlags.has(.townPosts) { events.insert(contentsOf: postRows(now: now), at: min(1, events.count)) }
        if LaunchFlags.has(.townNewsFlyer) { return [flyerRow(now: now)] + events }
        if LaunchFlags.has(.townNewsTitle) { return titleRows(now: now) + events }
        guard LaunchFlags.has(.townNews) else { return events }
        // `-town-news`: tonight's social watch posts as the feed places them (town-feed 35): one that
        // shares your interests among the events, the rest after the last one. Logos read from Storage.
        let news = newsRows(now: now)
        return Array(events.prefix(2)) + news.prefix(1) + events.dropFirst(2) + news.dropFirst()
    }

    /// Rows as the Town feed reads them: through `get_town_feed`'s decoder and mapping. A row that doesn't decode is
    /// left out, as the feed leaves it out (`SampleAnswersTests` fails on one).
    static func entries(_ rows: [[String: Any]]) -> [TownFeedEntry] {
        guard let data = try? JSONSerialization.data(withJSONObject: rows),
              let lines = try? CommunityAPI.townFeedLines(from: data) else { return [] }
        return lines.map(TownFeed.entry)
    }

    /// `-hello-follows game|place` (BP app hello-drop 09): the first game (its first team followed), or the park concert with no friends
    /// Going, two hours from now today and of something you follow, for the morning pill's lines 4 and 5.
    private static func followedToday(_ rows: [[String: Any]], now: Date) -> [[String: Any]] {
        guard let pick = LaunchFlags.value(.helloFollows) else { return rows }
        let start = now.addingTimeInterval(2 * 3600)
        let first = (rows.first?["card"] as? [String: Any])?["id"] as? String
        return rows.map { row in
            guard var card = row["card"] as? [String: Any], let id = card["id"] as? String else { return row }
            let game = card["game"] as? [String: Any]
            guard pick == "game" ? game != nil && id == first : id == "e1" else { return row }
            card["event_date"] = townClock("yyyy-MM-dd", start)
            card["start_time"] = townClock("h:00 a", start)
            card["friends_going"] = []
            var row = row
            row["card"] = card
            row["reason"] = "follow"
            row["reason_name"] = ((game?["teams"] as? [[String: Any]])?.first?["short"] as? String) ?? (card["club_name"] as? String)
            row["leaves_at"] = stamp(start.addingTimeInterval(3 * 3600))
            return row
        }
    }

    /// Two invented neighbours' posts (town-feed 29): a photo with words, and words alone, tagged. The Block
    /// Party tab's Following samples take them too (daily-tab 23). Marlene's names Sam and Bad Habit Brewing (its
    /// real place id) with `@` and tags #JoeTownNights (town-feed 60).
    static func postSamples(now: Date, posted: TimeInterval = 2 * 3600) -> [TownFeedEntry] {
        entries(postRows(now: now, posted: posted))
    }

    /// `postSamples`' rows, as `get_town_feed` sends a post.
    static func postRows(now: Date, posted: TimeInterval = 2 * 3600) -> [[String: Any]] {
        if LaunchFlags.has(.storeShots) { return [storePost(now: now)] }
        // Marlene's night in four photos (town-feed 46): it swipes, with "1/4" and the dots.
        // Three comments, so the row shows a count beside the bubble (post-card 01).
        let more = ["farmers-market", "rocktoberfest", "millstream-arts-festival"].compactMap(bundled)
        // `-town-posts-place <name>`: Marlene's is posted as that Place, as `post_poster` sends one (break-it 26).
        var marlene: [String: Any] = ["id": "sample:Marlene Ostendorf", "name": "Marlene Ostendorf"]
        if let name = LaunchFlags.value(.townPostsPlace) {
            let id = "3f3c5259-67f9-491e-9af5-5c4b21a80b58"
            marlene = ["id": id, "name": name, "host": ["target_type": "place", "target_id": id, "name": name]]
        }
        return [
            ["id": "sample-post-1", "kind": "post", "created_at": stamp(now.addingTimeInterval(-posted)),
             "leaves_at": stamp(now.addingTimeInterval(5 * 86_400)), "heart_count": 12,
             "title": "Downtown was packed tonight with @Sam Rivera. Thanks @Bad Habit Brewing for the pints! #JoeTownNights",
             "image_url": bundled("downtown") ?? NSNull(),
             "poster": marlene.merging([
                "photo": avatarURL("p1")?.absoluteString ?? NSNull(), "aspect": 4.0 / 3.0, "more_photos": more,
                "comments": 3,
                "at_names": [["kind": "user", "id": "sample:Sam Rivera", "name": "Sam Rivera"],
                             ["kind": "place", "id": "3f3c5259-67f9-491e-9af5-5c4b21a80b58",
                              "name": "Bad Habit Brewing"]],
             ]) { _, new in new }],
            ["id": "sample-post-2", "kind": "post", "created_at": stamp(now.addingTimeInterval(-40 * 60)),
             "leaves_at": stamp(now.addingTimeInterval(6 * 86_400)), "location": "Millstream Park",
             "title": "Anyone up for #sledding after school? The big hill by the river is packed down and fast after last night. Bring a sled, a thermos and dry socks. We will be there from 3:30 until it gets dark, and the porch on Minnesota Street is open for hot chocolate after. Kids of all ages welcome, parents too. Text me if you need a ride.",
             "poster": ["id": "sample:Sam Rivera", "name": "Sam Rivera", "friends_only": true,
                        "tagged": [["id": "sample:Ana Nguyen", "name": "Ana Nguyen"]]] as [String: Any]],
        ]
    }

    /// `-store-shots <folder>`: a picture in that folder ("me", "post", a sample neighbour's first name), so no circle
    /// stands empty and a friend's own photo goes in with no new build (BP app launch-ready 19).
    static func storePicture(_ name: String) -> Any {
        LaunchFlags.value(.storeShots).map { "\($0)/\(name.lowercased()).jpg" as Any } ?? NSNull()
    }

    /// `<folder>/rows.json`, when `-store-shots`' folder holds one: the samples' answer to a read, by its path
    /// (`rpc/get_town_feed`), so a new App Store picture needs no build. `{folder}` in it is the folder, `{now-2h}` two
    /// hours ago.
    static func storeAnswer(_ path: String, now: Date) -> Any? {
        guard let folder = LaunchFlags.value(.storeShots), let url = URL(string: folder + "/rows.json"),
              let text = try? String(contentsOf: url, encoding: .utf8) else { return nil }
        let filled = text.replacing("{folder}", with: folder)
            .replacing(/\{now([+-][0-9.]+)h\}/) { stamp(now.addingTimeInterval((Double($0.1) ?? 0) * 3600)) }
        return (try? JSONSerialization.jsonObject(with: Data(filled.utf8)) as? [String: Any])?[path]
    }

    /// The App Store page's neighbour's post: hearts, yours among them, and `storeComments`.
    private static func storePost(now: Date) -> [String: Any] {
        ["id": "sample-post-1", "kind": "post", "created_at": stamp(now.addingTimeInterval(-2 * 3600)),
         "leaves_at": stamp(now.addingTimeInterval(5 * 86_400)), "heart_count": 128, "hearted": true,
         "title": "Best table in town. These two made friends with everybody.",
         "image_url": storePicture("post"),
         "poster": ["id": "sample:Marlene Ostendorf", "name": "Marlene Ostendorf", "photo": storePicture("Marlene"),
                    "aspect": 0.8, "comments": storeComments.count] as [String: Any]]
    }

    private static let storeComments: [(String, String, Double)] = [
        ("Sam Rivera", "The golden stole my fries and I'm not even mad", 95),
        ("Ana Nguyen", "Tell them I said hi!", 82),
        ("Dale Brunner", "We'll be there Saturday with ours", 61),
        ("Kim Thao", "Okay now I want a dog", 44),
        ("Joe Brandt", "Best patio in St. Joe", 27),
        ("Mae Olson", "Can they come to the bike ride too?", 12),
    ]

    /// The three comments Marlene's sample post counts, as `get_post_comments` sends them (BP app break-it 27): Sam's
    /// tags #JoeTownNights, so a tag's tap in a comment can be seen to open its page, and Ana's #LiveMusic, a tag no
    /// post's own words carry, whose page still shows Marlene's post (break-it 53). Under `-town-posts-yours` the post
    /// is yours, so each can be deleted, as the server lets you on your own post (break-it 42).
    static func commentRows(now: Date) -> [[String: Any]] {
        if LaunchFlags.has(.storeShots) {
            return storeComments.enumerated().map { n, comment in
                ["id": "sample-comment-\(n + 1)", "body": comment.1,
                 "created_at": stamp(now.addingTimeInterval(-comment.2 * 60)),
                 "author": ["id": "sample:\(comment.0)", "name": comment.0,
                            "photo": storePicture(String(comment.0.prefix { $0 != " " }))] as [String: Any]]
            }
        }
        return [("Sam Rivera", "What a night. See you at the next one #JoeTownNights", 95.0),
                ("Ana Nguyen", "The band was so good #LiveMusic", 60.0),
                ("Dale Brunner", "Saved us a table by the window, thanks Marlene", 20.0)].enumerated().map { n, comment in
            ["id": "sample-comment-\(n + 1)", "body": comment.1,
             "created_at": stamp(now.addingTimeInterval(-comment.2 * 60)),
             "author": ["id": "sample:\(comment.0)", "name": comment.0],
             "can_delete": LaunchFlags.has(.townPostsYours)] as [String: Any]
        }
    }

    /// The merch News's three comments (BP app break-it 61): Kim's #JoetownMerch is on no post, so its page has nothing.
    static func newsCommentRows(now: Date) -> [[String: Any]] {
        [("Kim Thao", "Need the winter cap #JoetownMerch", 50.0), ("Joe Brandt", "Got the hoodie, so warm", 30.0),
         ("Mae Olson", "Do they have kids sizes?", 10.0)].enumerated().map { n, comment in
            ["id": "sample-news-comment-\(n + 1)", "body": comment.1,
             "created_at": stamp(now.addingTimeInterval(-comment.2 * 60)),
             "author": ["id": "sample:\(comment.0)", "name": comment.0]] as [String: Any]
        }
    }

    /// The places' saved logos in Storage, read from the network.
    private static let logos = "https://lxdgwhvqjqmqliobwjpi.supabase.co/storage/v1/object/public/places/st-joseph/"

    /// JoeTown's new merch with its post's own photo, as the photo step saved it (town-feed 53), first, a post card
    /// (post-card 02); Stearns Electric's, a Newsroom's with its photo, last; the rest the white card, The Wandering Cow's
    /// sharing your interests.
    static func newsSamples(now: Date) -> [TownFeedEntry] { entries(newsRows(now: now)) }

    /// `newsSamples`' rows, as `get_town_feed` sends a story.
    /// Two live warnings as `get_community_stories` sends them (BP app friends 35), the Weather Service's own words: the
    /// fog ends on the hour, two to three hours from now, so it is still on whenever the frames are shot.
    static func warningRows(now: Date) -> [[String: Any]] {
        let calendar = Calendar.current
        let hour = calendar.dateInterval(of: .hour, for: now)!.start
        let friday = calendar.nextDate(after: now, matching: DateComponents(weekday: 6), matchingPolicy: .nextTime)!
        let page = "https://forecast.weather.gov/showsigwx.php?warnzone=MNZ049&warncounty=MNC145"
        return [
            ("w1", "Dense fog advisory", "Visibility one quarter mile or less in dense fog. If driving, slow down, use your headlights, and leave plenty of distance ahead of you.",
             calendar.date(byAdding: .hour, value: 3, to: hour)!),
            ("w2", "Wind chill warning", "Dangerously cold wind chills as low as 40 below zero. Avoid going outside.",
             calendar.date(byAdding: .hour, value: 18, to: calendar.startOfDay(for: friday))!),
        ].map { id, title, words, ends in
            ["id": id, "kind": "news", "source_name": "National Weather Service", "title": title, "description": words,
             "source_url": page, "created_at": stamp(now.addingTimeInterval(-3600)), "leaves_at": stamp(ends),
             "heart_count": 0, "hearted": false, "poster": ["town": "Stearns County"],
             "warning": ["area": "Stearns County", "ends_at": stamp(ends)]] as [String: Any]
        }
    }

    static func newsRows(now: Date) -> [[String: Any]] {
        let samples: [(String, String, String, String, String?)] = [
            ("JoeTown", "New Joetown merch",
             "Fresh Joetown tees, sweatshirts, winter caps and baseball hats are for sale at Minnesota Street Market and The House Food & Tap.",
             "https://www.instagram.com/p/Dfde7-gjf99/", nil),
            ("The Wandering Cow", "Flight Friday", "Four scoops for $5 at Wandering Cow on Fridays.",
             "https://www.instagram.com/p/Deki5CwgiQG/", "ChIJFfdMxRVZtFIR77H-NqLzUTc/logo-7eb4a887.webp"),
            ("City of St. Joseph", "Life Saving Awards", "St. Joseph police, fire and Mayo Ambulance members received Life Saving Awards at the Oct 19 council meeting.",
             "https://www.facebook.com/CityofStJosephMN/", "city-of-st-joseph/logo-009e4537f4.webp"),
            ("White Peony Boutique", "Layer Up drop tonight", "White Peony's Layer Up collection of fall jackets and layers goes on sale tonight at 7 PM, in store and online.",
             "https://www.instagram.com/p/DezQTPEjSr0/", "stjoe-white-peony-boutique/logo-05769d37.webp"),
            ("Neighbors Route 75", "Taco Tuesday", "Taco Tuesday at Neighbors Route 75: $2 tacos all night with a drink purchase, dine in only. Ground beef, chicken or pork carnitas, with chips and salsa on the side. Trivia starts at 7.",
             "https://www.facebook.com/NeighborsEateryandSaloon/", "ChIJz-W_cL1ZtFIRnuug5NtJwqA/logo-970b072d.webp"),
            ("Stearns Electric Association", "Stearns Electric 2027 budget", "The co-op's board set its 2027 budget and rates.",
             "https://www.facebook.com/StearnsElectric/", nil),
            // Two Area news from the saved week of 2026-12-22 (BP app area-news 04): their cards say their town.
            ("WJON", "Storm Timing Shifts But Snow And Ice Still On The Way", "Storm Timing Shifts But Snow And Ice Still On The Way",
             "https://wjon.com/storm-timing-shifts-but-snow-and-ice-still-on-the-way/", nil),
            ("Newsleaders of St. Joseph and Sartell-St. Stephen", "Many stunned, saddened by Perkins closure",
             "Many stunned, saddened by Perkins closure", "https://thenewsleaders.com/many-stunned-saddened-by-perkins-closure/",
             "stjoe-the-newsleaders/pin-d2973b7c.png"),
        ]
        return samples.enumerated().map { i, s in
            var row: [String: Any] = [
                "id": "n\(i + 1)", "kind": "news", "source_name": s.0, "title": s.1, "description": s.2, "source_url": s.3,
                "leaves_at": stamp(now.addingTimeInterval(7 * 86_400)),
                "created_at": stamp(now.addingTimeInterval(-Double(i * 22 + 2) * 3600)),
                // You hearted The Wandering Cow's (inside-cards 22): red on its card and in Liked.
                "hearted": i == 1, "heart_count": i == 1 ? 1 : 0,
            ]
            if let logo = s.4 { row["place_picture"] = ["url": logos + logo, "kind": "logo"] }
            if i == 1 { row["reason"] = "interest"; row["reason_name"] = "dining" }
            if i == 0 {
                row["image_url"] = logos + "news/news-866b1517a3.webp"
                row["poster"] = ["aspect": 720.0 / 960.0, "comments": 3]  // its pill says 3 (BP app news 03)
                if LaunchFlags.has(.storeShots) { row["heart_count"] = 86 }
            }
            // A Newsroom's News with its own photo keeps the News card (BP app post-card 02); JoeTown's is a post.
            // The City's has no photo: a Newsroom's keeps the small card; the rest with none are posts (post-card 03).
            if s.0 == "City of St. Joseph" { row["poster"] = ["newsroom": true] }
            if s.0 == "WJON" { row["poster"] = ["newsroom": true, "town": "Central Minnesota"] }
            if s.0.hasPrefix("Newsleaders") {
                row["image_url"] = "https://thenewsleaders.com/wp-content/uploads/2026/12/sartell-perkins-shuts-doors-after-20-years-sends-diners-to-st-cloud.webp"
                row["poster"] = ["aspect": 760.0 / 442.0, "newsroom": true, "town": "Sartell"] as [String: Any]
            }
            if s.0 == "Stearns Electric Association" {
                row["image_url"] = logos + "news/news-ae45913a2e.webp"
                row["poster"] = ["aspect": 1568.0 / 1045.0, "newsroom": true]
            }
            return row
        }
    }

    /// Bo-Diddley's ad past "You're all caught up" (town-feed 108), as `get_town_feed` sent it on 2026-12-29.
    private static func adRow(now: Date) -> [String: Any] {
        ["id": "ad1", "kind": "news", "source_name": "Bo-Diddley's", "title": "Online pickup ordering open",
         "description": "Order ahead and skip the line.", "source_url": "https://orders.cake.net/11158111",
         "leaves_at": stamp(now.addingTimeInterval(7 * 86_400)), "created_at": stamp(now.addingTimeInterval(-10 * 3600)),
         "place_picture": ["url": logos + "ChIJxSjlws9ZtFIR91vPZw-Cw2s/logo-09b361dc.webp", "kind": "logo"]]
    }

    /// `-town-news-flyer`: WELL & Company's Black Friday post as the photo step saved it (town-feed 77): its own
    /// graphic first, so the card drops our headline, and the post's three pictures for the News page to swipe.
    static func flyerRow(now: Date) -> [String: Any] {
        let photos = ["news-91cf0d0cee", "news-4695f4af96", "news-8c2eb4fbf2"].map { logos + "news/\($0).webp" }
        var row: [String: Any] = ["id": "a99d06e1-abe6-4bec-a1f4-2a45f18a9f55", "kind": "news", "source_name": "WELL & Company",
                "description": "Filler and Sculptra with a free facial, and 20% off skincare, Nov. 27 to 30.",
                "source_url": "https://www.facebook.com/wellandcompanymn/", "title": "Black Friday Glow Offers",
                "leaves_at": stamp(now.addingTimeInterval(7 * 86_400)), "created_at": stamp(now.addingTimeInterval(-22 * 3600)),
                "image_url": photos[0], "poster": ["aspect": 1080.0 / 1350.0, "flyer": true, "photos": photos] as [String: Any]]
        // `-town-news-plain`: the same post with no pictures, the no-photo News (post-card 12).
        if LaunchFlags.has(.townNewsPlain) { row["image_url"] = nil; row["poster"] = nil }
        return row
    }

    /// `-town-news-title`: two live News with no photo and no words of their own, as the feed sent them on 2026-12-28
    /// (BP app backlog 169): Kennedy's, whose line is only a day, and the Meat Market's, whose line says its title.
    static func titleRows(now: Date) -> [[String: Any]] {
        [("t1", "Kennedy Community School", "Out Early", "Wednesday, Dec 23", "https://wjon.com/weather-announcements-2/",
          "kennedy-community-school/logo-134f1f56.webp"),
         ("t2", "Saint Joseph Meat Market", "Holiday Hours: closed Jan 1", "Holiday Hours: closed January 1st.",
          "https://www.facebook.com/St.JosephMeatMarket/", "ChIJoSTgPNBZtFIR8Uaf5spTM9U/logo-a2cfc9bf.webp")].map {
            ["id": $0.0, "kind": "news", "source_name": $0.1, "title": $0.2, "description": $0.3, "source_url": $0.4,
             "leaves_at": stamp(now.addingTimeInterval(7 * 86_400)), "created_at": stamp(now.addingTimeInterval(-8 * 86_400)),
             "place_picture": ["url": logos + $0.5, "kind": "logo"]] as [String: Any]
        }
    }

    /// `-town-games`: four games first, as `get_town_feed` sends them (game-card 02): SJU vs
    /// Gustavus to come, the ticket's real finals SJU 33-23 Concordia and Sartell 6-0 Sauk
    /// Rapids-Rice, and Sartell's 2-2 tie with Anoka, with the schools' saved logos and colors
    /// (`Resources/Fixtures/town-games.json`: their colors are data, as the feed's are). With
    /// `-town-volleyball`, CSB vs Carleton's volleyball takes SJU vs Gustavus's place, with `-town-soccer`
    /// SJU vs Augsburg's soccer, with `-town-basketball` CSB vs Loras's basketball, with `-town-hockey` SJU vs St. Olaf's
    /// hockey (game-card 09), with `-town-shootout` Saint Ben's 1-1 Macalester, won 5-4 on penalties (game-card 15), and
    /// with `-town-basketball-final` Saint Ben's 54-61 Simpson, its 61 real scoring plays behind "Show all" (game-card 34).
    static func gameRows(now: Date) -> [[String: Any]] {
        guard let url = Bundle.main.url(forResource: "town-games", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let all = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else { return [] }
        let first = LaunchFlags.has(.townVolleyball) ? "v1" : LaunchFlags.has(.townSoccer) ? "s1"
            : LaunchFlags.has(.townBasketballFinal) ? "f1"
            : LaunchFlags.has(.townBasketball) ? "b1" : LaunchFlags.has(.townHockey) ? "h1" : LaunchFlags.has(.townShootout) ? "p1"
            : LaunchFlags.has(.townLevel) ? "l1" : "g1"
        let samples = all.filter {
            let id = $0["id"] as? String ?? ""
            return !["v1", "s1", "b1", "f1", "h1", "g1", "p1", "l1"].contains(id) || id == first
        }
        // `-town-live`: the first game started an hour ago today; TownFeed plays its score (game-card 03).
        let live = LaunchFlags.has(.townLive)
        return samples.enumerated().map { i, g in
            let started = live && i == 0
            let hours = started ? -1 : g["hoursUntil"] as? Double ?? 0
            var game = g["game"] as? [String: Any] ?? [:]
            // A game replaying starts with no score: `-town-shootout`'s sample is its final.
            if started { game["final"] = nil; game["live"] = nil; game["plays"] = [] }
            if let photo = LaunchFlags.value(.townGamePhoto) {
                game["photo"] = ["url": photo, "kind": "photo", "credit": "Saint John's Athletics"] as [String: Any]
            }
            // `-town-game-no-place`: the first game is away at a town alone (no-one-place 01).
            let nowhere = i == 0 && LaunchFlags.has(.townGameNoPlace)
            let card: [String: Any] = [
                "id": g["id"] ?? "", "title": g["title"] ?? "", "club_name": g["host"] ?? "",
                "location": nowhere ? "St. Peter" : g["place"] ?? "", "no_place": nowhere,
                "event_date": started ? townClock("yyyy-MM-dd", now) : g["day"] as? String ?? "",
                "start_time": (started ? townClock("h:mm a", startedAnHourAgo(now: now)) : g["time"] as? String) ?? NSNull(),
                "going_count": g["went"] ?? 0, "created_at": "", "live_kind": true, "game": game,
                // A ticket price and the game's own ticket page, so the game page's Tickets row shows on fixed data (watch-every-place 51).
                "price": g["price"] ?? NSNull(), "source_url": g["url"] ?? NSNull(),
                // You's Going lists the game on (`liveGameCard`): its card says Going too.
                "going": started && !LaunchFlags.has(.townLiveRow),
            ]
            return ["id": g["id"] ?? "", "card": card, "reason": day(hours),
                    "leaves_at": stamp(now.addingTimeInterval((hours + 2) * 3600))] as [String: Any]
        }
    }

    /// `-town-live`'s game as You's Going read sends it (BP app codebase-health-2 08): the Town feed's
    /// first game, started an hour ago today, with its teams, so its Event page opens from You too.
    static func liveGameCard(now: Date) -> [String: Any]? {
        guard LaunchFlags.has(.townGames), LaunchFlags.has(.townLive) else { return nil }
        return gameRows(now: now).first?["card"] as? [String: Any]
    }

    /// `-agenda-games`' four games as You's Going read sends them (BP app backlog 47): a final, one live with two friends
    /// going, a tied final, and one still to come tonight, all today.
    static func agendaGameCards(now: Date) -> [[String: Any]] {
        guard LaunchFlags.has(.agendaGames), let url = Bundle.main.url(forResource: "town-games", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let all = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else { return [] }
        let midnight = Town.gregorian.startOfDay(for: now)
        let lastMinute = midnight.addingTimeInterval(24 * 3600 - 60)
        let live: [String: Any] = ["score": [2, 1], "period": "2nd half", "clock": "67'", "complete": false, "at": stamp(now)]
        let plays: [(id: String, start: Date, live: [String: Any]?, friends: [(String, String?)])] = [
            ("f1", max(now.addingTimeInterval(-5400), midnight), nil, []),
            ("s1", startedAnHourAgo(now: now), live, [("Sam", "centennial-park"), ("Marlene", "memorial-park")]),
            ("g4", max(now.addingTimeInterval(-5400), midnight), nil, []),
            ("g1", min(now.addingTimeInterval(7200), lastMinute), nil, []),
        ]
        return plays.compactMap { play in
            guard let g = all.first(where: { $0["id"] as? String == play.id }) else { return nil }
            var game = g["game"] as? [String: Any] ?? [:]
            if let live = play.live { game["live"] = live; game["final"] = nil }
            return ["id": "agenda-\(play.id)", "title": g["title"] ?? "", "club_name": g["host"] ?? "",
                    "location": g["place"] ?? "", "event_date": townClock("yyyy-MM-dd", play.start),
                    "start_time": townClock("h:mm a", play.start), "going_count": 3, "created_at": "",
                    "live_kind": true, "game": game, "going": true,
                    "friends_going": play.friends.map { ["name": $0.0, "photo": $0.1.flatMap(bundled) ?? NSNull()] as [String: Any] }]
        }
    }

    /// An hour before `now`, but never before the Town's midnight, so a sample that "started an hour
    /// ago" stays on today: from midnight to 1 AM it starts at 12:00 AM, not last night (agent-guardrails 10).
    static func startedAnHourAgo(now: Date) -> Date {
        max(now.addingTimeInterval(-3600), Town.gregorian.startOfDay(for: now))
    }

    /// A date in St. Joseph's time, as the feed writes it ("2026-10-31", "1:05 PM").
    static func townClock(_ format: String, _ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = Town.timeZone
        f.dateFormat = format
        return f.string(from: date)
    }

    /// A moment as the server writes one.
    static func stamp(_ date: Date) -> String { DateHelpers.timestampString(date) }

    /// Why a sample is in the feed, as `get_town_feed` would say it by default: its day.
    private static func day(_ hoursUntil: Double) -> String {
        hoursUntil < 18 ? "today" : hoursUntil < 42 ? "tomorrow" : "soon"
    }

    /// A bundled town photo's address. Nonisolated, as `compactMap(bundled)` passes it where GitHub's older Xcode
    /// reads it as called off the main actor.
    nonisolated private static func bundled(_ name: String) -> String? {
        Bundle.main.url(forResource: name, withExtension: "jpg")?.absoluteString
    }

    /// The sample Events `e1` to `e7`, soonest first.
    static func eventRows(now: Date) -> [[String: Any]] {
        [
            event(
                id: "e1", title: "Music in Millstream Park",
                host: "St. Joseph Parks & Rec", hostAvatar: true,
                time: "7 PM", place: "Millstream Park",
                photo: true, days: 0, going: 41,
                category: .musicArts,
                // Long on purpose: it runs past the event page's 4-line clamp.
                description: "Bring a blanket or a lawn chair and find a spot on the grass by the river. This week it's a local bluegrass trio playing two sets, with a short break in between so the kids can run around. The lemonade stand will be going, and a food truck or two usually parks by the lot. If it rains, check back here before you head over. Leashed dogs are welcome. Please pack out what you pack in.",
                reason: "interest", reasonName: "live_music",
                // Two of the sample friends (`Neighbor.samples`) Going (town-feed 28).
                friends: [("Sam", "centennial-park"), ("Marlene", "memorial-park")],
                now: now
            ),
            event(
                id: "e2", title: "Farmers Market",
                host: "Resurrection Lutheran", hostAvatar: true,
                time: "8 AM", place: "Resurrection Lutheran",
                photo: true, days: 2, going: 128,
                category: .food,
                description: "Produce, eggs, honey and bread in the church parking lot.",
                friends: [("Dale", nil)],
                // A photo Block Party saved of the place, so its credit and Report photo show
                // on fixed data (BP app backlog 03).
                credit: "Resurrection Lutheran",
                now: now
            ),
            event(
                id: "e3", title: "Trail cleanup morning",
                host: "Wobegon Trail Association", hostAvatar: false,
                time: "9 AM", place: "Lake Wobegon Trailhead",
                photo: false, days: 3, going: 12,
                category: .service,
                description: "Meet at the trailhead. We'll have gloves, bags, grabbers and coffee. Wear shoes you don't mind getting muddy.",
                // The longest age, so the white card's time line shows it whole on fixed data (inside-cards 30).
                ages: "Ages 12 and under",
                // Its sign-up closed yesterday: the no-picture page's "Sign-up closed" (watch-every-place 51).
                signupBy: townClock("yyyy-MM-dd", now.addingTimeInterval(-86400)),
                now: now
            ),
            event(
                id: "e4", title: "Abbey organ recital",
                host: "Saint John's Abbey", hostAvatar: true,
                time: "4 PM", place: "Saint John's Abbey",
                photo: true, days: 27, going: 63,
                category: .musicArts,
                description: "An hour of Bach and a few newer pieces on the Abbey church organ. Open to everyone.",
                // A price, so the Event page's price line shows on fixed data (inside-cards 14).
                price: "Free, donations welcome",
                // A sign-up day, so the Event page's sign-up line shows on fixed data (watch-every-place 51).
                signupBy: townClock("yyyy-MM-dd", now.addingTimeInterval(20 * 86400)),
                // Lifted by what your taps taught (feed-learns 06): its hold menu's grey line.
                reason: "learned", reasonName: "organ music",
                now: now
            ),
            // No description and no category (none fits a council meeting), so the
            // event page's About and category rows hide. Nobody going yet, so its card
            // shows RSVP alone (rsvp-and-groups 01). No photo, only the City's logo: the short
            // white card (BP app references/no-photo-cards), as e3 is with no logo at all.
            event(
                id: "e5", title: "City Council — regular meeting",
                host: "City of St. Joseph", hostAvatar: false,
                time: "6 PM", place: "City Hall",
                photo: false, days: 1, going: 0,
                logo: "city-of-st-joseph/logo-009e4537f4.webp",
                now: now
            ),
            event(
                id: "e6", title: "Saint Ben's spring choral concert",
                host: "College of Saint Benedict", hostAvatar: true,
                time: "7 PM", place: "Sacred Heart Chapel",
                photo: true, days: -2, going: 210,
                category: .musicArts,
                description: "The college choirs sing their spring program in Sacred Heart Chapel.",
                now: now
            ),
            // A long title on purpose: three lines and more at the event page's
            // title size, the way a real listing written out in full wraps.
            event(
                id: "e7", title: "Fire Department pancake breakfast and open house at the St. Joseph fire hall",
                host: "St. Joseph Fire Department", hostAvatar: false,
                time: "7 AM", place: "St. Joseph Fire Hall",
                photo: true, days: 3, going: 57,
                category: .food,
                description: "Pancakes, sausage and coffee, then a look inside the trucks. Free will offering.",
                now: now
            ),
        ].sorted { ($0["leaves_at"] as? String ?? "") < ($1["leaves_at"] as? String ?? "") }
    }

    /// The sample answer to `get_town_feed`'s later Events (`p_later`, town-feed 92): two to four weeks out, not yet at
    /// their show-from day, which the mix past "You're all caught up" draws with the list's. With the list's six still on
    /// they make 13, so the mix goes round after round, as a town of 12 or more does. With `-town-news`, an ad of a
    /// place you don't follow comes with them (town-feed 108).
    static func laterRows(now: Date) -> [[String: Any]] {
        (LaunchFlags.has(.townNews) ? [adRow(now: now)] : []) + [
            event(id: "e8", title: "Holiday lights walk", host: "St. Joseph Parks & Rec", hostAvatar: true,
                  time: "6 PM", place: "Millstream Park", photo: true, days: 12, going: 18,
                  category: .families, now: now),
            event(id: "e9", title: "Advent lessons and carols", host: "Saint John's Abbey", hostAvatar: true,
                  time: "7 PM", place: "Saint John's Abbey", photo: true, days: 18, going: 9,
                  category: .musicArts, now: now),
            event(id: "e10", title: "Winter book swap", host: "Great River Regional Library", hostAvatar: false,
                  time: "10 AM", place: "St. Joseph Library", photo: true, days: 25, going: 4,
                  category: .books, now: now),
            event(id: "e11", title: "Christmas cookie walk", host: "Resurrection Lutheran", hostAvatar: true,
                  time: "9 AM", place: "Resurrection Lutheran", photo: true, days: 14, going: 36,
                  category: .food, now: now),
            event(id: "e12", title: "Planning Commission meeting", host: "City of St. Joseph", hostAvatar: false,
                  time: "6 PM", place: "City Hall", photo: false, days: 15, going: 0,
                  logo: "city-of-st-joseph/logo-009e4537f4.webp", now: now),
            event(id: "e13", title: "Christmas concert", host: "College of Saint Benedict", hostAvatar: true,
                  time: "7 PM", place: "Sacred Heart Chapel", photo: true, days: 16, going: 74,
                  category: .musicArts, now: now),
            event(id: "e14", title: "Snowshoe walk on the trail", host: "Wobegon Trail Association", hostAvatar: false,
                  time: "10 AM", place: "Lake Wobegon Trailhead", photo: true, days: 21, going: 11,
                  category: .outdoors, now: now),
        ]
    }

    /// `-town-spots`: where the samples are on the map (inside-cards 19), off the places table: the park concert today,
    /// the market in two days, the organ recital next week, the trail cleanup at Sauk Centre's trailhead 50 km out, the
    /// choral concert that's over; the council meeting Online, at no one place; the pancake breakfast with no spot yet.
    static let spots: [String: EventSpot] = [
        "e1": .at(CLLocationCoordinate2D(latitude: 45.57007, longitude: -94.32874)),   // Millstream Park
        "e2": .at(CLLocationCoordinate2D(latitude: 45.57133, longitude: -94.31736)),   // Resurrection Lutheran
        "e3": .at(CLLocationCoordinate2D(latitude: 45.73690, longitude: -94.95190)),   // Lake Wobegon Trail, Sauk Centre
        "e4": .at(CLLocationCoordinate2D(latitude: 45.58003, longitude: -94.39229)),   // Saint John's Abbey
        "e5": .noPlace,
        "e6": .at(CLLocationCoordinate2D(latitude: 45.56060, longitude: -94.31950)),   // Sacred Heart Chapel
    ]

    // MARK: - Builders

    private static func posting(
        id: String, author: String, avatar: Bool, hoursAgo: Double, photo: Bool,
        caption: String, likes: Int, comments: Int,
        followed: Bool, now: Date
    ) -> PostingItem {
        PostingItem(
            id: id,
            authorName: author,
            authorAvatar: avatar ? Self.avatarURL(id) : nil,
            createdAt: now.addingTimeInterval(-hoursAgo * 3600),
            image: photo ? Self.photoURL(id) : .fallback,
            caption: caption,
            likeCount: likes,
            commentCount: comments,
            isLiked: false,
            isFollowed: followed
        )
    }

    /// What each sample is, as the morning tagger writes it (event-card 05). Most titles here already
    /// say it, so only the park concert's and the trail cleanup's cards show theirs.
    private static let whats = ["e1": "Concert", "e2": "Market", "e3": "Volunteer day", "e4": "Recital",
                                "e5": "Council meeting", "e6": "Concert", "e7": "Pancake breakfast"]

    /// `-town-today`'s five, all in the list above the line: half hours after the next half hour, and why each is yours
    /// (town-feed 96). With the park concert, six today: the section shows five.
    private static let todaySamples: [String: (Int, String, String)] = [
        "e2": (1, "interest", "markets"), "e3": (2, "follow", "Wobegon Trail Association"),
        "e4": (3, "learned", "organ music"), "e5": (4, "follow", "City of St. Joseph"), "e7": (5, "friend", "Sam Rivera"),
    ]

    /// A sample Event's row as `get_town_feed` sends it: its card, why it's in the feed, and when it leaves.
    private static func event(
        id: String, title: String, host: String, hostAvatar: Bool,
        time: String, place: String, photo: Bool,
        days: Int, going: Int,
        category: EventCategory? = nil, description: String? = nil, price: String? = nil, ages: String? = nil,
        signupBy: String? = nil, reason: String? = nil, reasonName: String? = nil,
        friends: [(name: String, photo: String?)] = [], credit: String? = nil,
        logo: String? = nil,
        now: Date
    ) -> [String: Any] {
        // At `time`, `days` after today, or after tomorrow from 7 PM on, so the park concert's "7 PM" is never over
        // and the samples keep their order whatever the hour (the finished one, `days` below 0, is over either way).
        let hour = Int(time.prefix(while: \.isNumber)).map { $0 % 12 + (time.hasSuffix("PM") ? 12 : 0) } ?? 12
        let day = Town.gregorian.date(byAdding: .day, value: days, to: now.addingTimeInterval(5 * 3600)) ?? now
        let starts = Town.gregorian.date(bySettingHour: hour, minute: 0, second: 0, of: day) ?? now
        let away = Town.days(from: now, to: starts)
        var card: [String: Any] = [
            "id": id, "title": title, "club_name": host, "event_date": townClock("yyyy-MM-dd", starts),
            "start_time": time, "location": place, "going_count": going, "created_at": "", "live_kind": true,
            "what": whats[id] ?? NSNull(), "category": category?.rawValue ?? NSNull(),
            // `-town-no-about`: no sample has an About, for a short Event page (inside-cards 19's small map, review).
            "description": (LaunchFlags.has(.townNoAbout) ? nil : description) ?? NSNull(),
            "price": price ?? NSNull(), "ages": ages ?? NSNull(), "signup_by": signupBy ?? NSNull(),
            "friends_going": friends.map { ["name": $0.name, "photo": $0.photo.flatMap(bundled) ?? NSNull()] as [String: Any] },
        ]
        // `-whole-flyer` and `-town-photo <url>`: the first card wears that flyer or photo, for one no sample has (BP
        // app town-feed 57; inside-cards 26: the time under the title on Nov 6's pale gallery photo).
        if id == "e1", let flyer = wholeFlyerRow {
            card["place_picture"] = flyer
        } else if id == "e1", let photo = LaunchFlags.value(.townPhoto) {
            card["image_url"] = photo
        } else if photo, let url = photoAddress(id) {
            if let credit { card["place_picture"] = ["url": url, "kind": "photo", "credit": credit] } else { card["image_url"] = url }
        } else if let logo {
            card["place_picture"] = ["url": logos + logo, "kind": "logo", "hue": 35] as [String: Any]
        }
        if hostAvatar, let face = avatarURL(id) { card["host_picture"] = ["url": face.absoluteString, "kind": "photo"] }
        if id == "e1", LaunchFlags.has(.townNeighborEvent) {
            card["club_name"] = "Marlene Ostendorf"
            card["host"] = ["target_type": "profile", "target_id": "sample:Marlene Ostendorf", "name": "Marlene Ostendorf"]
        }
        // `-town-cancelled`: the first card and the photo-less council meeting are called
        // off, for the red Canceled pill on a card and an Event page with a photo and with none.
        card["cancelled"] = ["e1", "e5"].contains(id) && LaunchFlags.has(.townCancelled)
        // `-town-friends-event`: the same two are Friends Events, for the Friends mark on a small card and an Event
        // page with a photo and with none; so are the trail cleanup, whose age gives way to the mark and which starts
        // at 10:30 AM, a time as long as a card says, and the organ recital, the first big card (BP app backlog 113).
        if ["e1", "e3", "e4", "e5"].contains(id), LaunchFlags.has(.townFriendsEvent) {
            card["friends_only"] = true
            if id == "e3" { card["start_time"] = "10:30 AM" }
        }
        // `-town-now`: the same two started an hour ago, so a photo card and a white card both say Now
        // under their titles (BP app inside-cards 26).
        // `-town-soon`: the same two start 20 minutes from launch, so both count down, "In 20 min" (BP app
        // happening-now 01).
        if ["e1", "e5"].contains(id), LaunchFlags.has(.townNow) || LaunchFlags.has(.townSoon) {
            let start = LaunchFlags.has(.townNow) ? startedAnHourAgo(now: now) : now.addingTimeInterval(20 * 60)
            card["event_date"] = townClock("yyyy-MM-dd", start)
            card["start_time"] = townClock("h:mm a", start)
        } else if LaunchFlags.has(.townSpots) {
            // `-town-spots`: each sample on its own day with its place line, the organ recital next week and the
            // council meeting Online, so the map and the Event page's small map show them (inside-cards 19). Their
            // spots: `spots`, on the card as the server's card carries them.
            switch spots[id] {
            case .at(let spot)?: card["lat"] = spot.latitude; card["lng"] = spot.longitude
            case .noPlace?: card["no_place"] = true; card["location"] = "Online"
            case nil: break
            }
            if id == "e4" { card["event_date"] = townClock("yyyy-MM-dd", now.addingTimeInterval(24 * 7 * 3600)) }
        }
        // `-town-part`: the same two hold an artist talk that began 10 minutes ago, so both read "Now · Artist talk"
        // (BP app happening-now 04).
        if ["e1", "e5"].contains(id), LaunchFlags.has(.townPart) {
            card["live_kind"] = false
            card["part"] = ["title": "Artist talk", "starts_at": stamp(now.addingTimeInterval(-600)),
                            "ends_at": stamp(now.addingTimeInterval(3000)), "live": true] as [String: Any]
        }
        // `-town-today`: five more samples start later today, each for a reason about you (town-feed 96).
        var reason = reason, reasonName = reasonName
        if LaunchFlags.has(.townToday), let (step, why, name) = todaySamples[id] {
            let half = (now.timeIntervalSinceReferenceDate / 1800).rounded(.up) * 1800
            let start = Date(timeIntervalSinceReferenceDate: half + Double(step) * 1800)
            card["event_date"] = townClock("yyyy-MM-dd", start)
            card["start_time"] = townClock("h:mm a", start)
            (reason, reasonName) = (why, name)
        }
        var row: [String: Any] = ["id": id, "reason": reason ?? (away == 0 ? "today" : away == 1 ? "tomorrow" : "soon"),
                                  "reason_name": reasonName ?? NSNull(), "leaves_at": stamp(starts.addingTimeInterval(2 * 3600))]
        // `-town-collab`: the first card is The House Food and Tap's, made with Milk & Honey Ciders (town-feed 58), both
        // places' real ids and saved logos, so the card's two marks, its menu and the Event page's two hosts show.
        if id == "e1" && LaunchFlags.has(.townCollab) {
            card["club_name"] = "The House Food and Tap"
            card["host_picture"] = ["url": logos + "ChIJy9h63EtZtFIRYVJtkqYK2zQ/logo-c308512e.webp", "kind": "logo"]
            card["collabs"] = [["id": "796f4577-dd1a-49f6-aac5-49d3f8632ecb", "name": "Milk & Honey Ciders",
                                "picture": ["url": logos + "stjoe-milk-honey-ciders/logo-117182aa.webp", "kind": "logo"]] as [String: Any]]
        }
        // `-town-group`: the first card is the St. Joe Rod and Gun Club's, the real group's id, so
        // its Join and the club's Group page in Search are one (rsvp-and-groups 07).
        if id == "e1" && LaunchFlags.has(.townGroup) {
            card["club_name"] = "St. Joe Rod and Gun Club"
            card["host_picture"] = nil
            row["club_id"] = "2e8db1f0-2090-407d-885f-b9fb7e8e01b4"
        }
        row["card"] = card
        return row
    }

    /// Real bundled photos of the real town, so the fixtures render with no network
    /// at all. The loader downsamples a file URL the same way it does a remote one.
    ///
    /// Assigned by a stable index, NOT `hashValue` — Swift seeds string hashing per
    /// process, so a hash-picked photo would change between launches and every
    /// screenshot comparison would be noise.
    private static let photoNames = [
        "downtown", "wobegon-trail", "sacred-heart-chapel", "saint-johns-abbey",
        "memorial-park", "farmers-market", "saint-bens", "the-local-blend",
        "millstream-arts-festival", "centennial-park", "bad-habit-brewing",
    ]

    /// `-whole-flyer <url>#<width over height>`: the first card wears that flyer whole (BP app town-feed 57), as
    /// the Event of the day samples do; square with no shape after the #.
    static var wholeFlyer: FeedCardImageSource? {
        LaunchFlags.value(.wholeFlyer).flatMap { URL(string: $0) }
            .map { .placePhoto($0, credit: nil, aspect: $0.fragment.flatMap(Double.init)) }
    }

    /// That flyer as a card's `place_picture` sends one.
    static var wholeFlyerRow: [String: Any]? {
        guard let flyer = LaunchFlags.value(.wholeFlyer).flatMap(URL.init(string:)) else { return nil }
        let aspect = flyer.fragment.flatMap(Double.init) ?? 1
        return ["url": flyer.absoluteString, "kind": "photo", "whole": true, "w": Int(1000 * aspect), "h": 1000]
    }

    /// `-town-photo <url>`'s photo, as the Event's own.
    static var townPhoto: FeedCardImageSource? {
        LaunchFlags.value(.townPhoto).flatMap { URL(string: $0) }.map { .eventPhoto($0) }
    }

    /// A posting's bundled photo.
    private static func photoURL(_ seed: String) -> FeedCardImageSource {
        photoAddress(seed).flatMap(URL.init(string:)).map { .eventPhoto($0) } ?? .fallback
    }

    /// A sample's bundled photo's address, as a card's `image_url` sends one. "p7" / "e3" → 7 / 3: stable, readable,
    /// and a missing suffix lands on 0. Events start halfway down the list so a posting and an event never open the
    /// feed showing the same photograph.
    private static func photoAddress(_ seed: String) -> String? {
        let index = (Int(seed.dropFirst()) ?? 0) + (seed.hasPrefix("e") ? 6 : 0)
        return bundled(photoNames[index % photoNames.count])
    }

    /// Reuses the same bundled set for faces. There are no portrait assets in the
    /// app and inventing one is not worth a file — what this has to exercise is the
    /// avatar-present branch versus the glyph fallback, and a photo does that.
    private static func avatarURL(_ seed: String) -> URL? {
        let index = Int(seed.dropFirst()) ?? 0
        return Bundle.main.url(
            forResource: photoNames[(index + 5) % photoNames.count],
            withExtension: "jpg"
        )
    }
}
#endif
