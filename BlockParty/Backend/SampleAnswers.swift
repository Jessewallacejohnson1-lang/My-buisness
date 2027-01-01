//
//  SampleAnswers.swift
//  Block Party — what the one client answers while it shows samples (BP app codebase-health-3 24, 26).
//

#if DEBUG
import CoreLocation
import Foundation

/// Each read the client answers on the phone while not live, as the server would answer it, in the server's own
/// shape: a sample screen runs the real decoders and mapping, and nothing leaves the phone.
/// - Reads with samples of their own are built from now, at each read, with the launch's flags: the Town feed's
///   (`TownFixtures.feedRows`), You's (`YouCalendar.goingRows`, `likedRows`), the sample neighbours' (`Neighbor.samples`),
///   the Town's two pages.
/// - Every other read open to everyone answers as the live server did on the day the answers were saved
///   (`Resources/Fixtures/sample-answers.json`), each date in it moved on by the days since; a few the samples have
///   nothing for answer that nothing was found.
/// A request with none is nil: the client keeps a write on the phone and fails a read open to everyone.
/// Saving them again: run the sample screens with `SIMCTL_CHILD_BP_SAVE_SAMPLES=1`; each read open to everyone with
/// no answer then goes out and lands in the app's Documents/sample-answers.json, to copy over the bundled one.
enum SampleAnswers {
    /// `you`: the id the client reads as (`Supabase.userID`), so `get_profile` tells your page from a neighbour's.
    static func answer(_ request: URLRequest, you: String? = nil, now: Date = Date()) throws -> Data? {
        guard let path = request.url?.path.replacing("/rest/v1/", with: "") else { return nil }
        if let given = TownFixtures.storeAnswer(path, now: now) { return try? JSONSerialization.data(withJSONObject: given) }
        let args = request.httpBody.flatMap { try? JSONSerialization.jsonObject(with: $0) } as? [String: Any] ?? [:]
        if let claim = try SampleClaim.answer(path, args, query: request.url?.query ?? "") { return claim }
        let query = request.url?.query ?? ""
        let user = args["p_user"] as? String
        let built: Any? = switch path {
        case "rpc/get_town_feed":
            args["p_later"] as? Bool == true ? TownFixtures.laterRows(now: now) : TownFixtures.feedRows(now: now)
        // The mix (town-feed 92): every Event the phone holds, each round turned on by three, so rounds differ, and
        // with `-town-news` an ad after the seventh (town-feed 108).
        case "rpc/get_town_more":
            mixRound(args["p_shown"] as? [String] ?? [], last: args["p_last"] as? [String] ?? [],
                     round: args["p_round"] as? Int ?? 0)
        case "rpc/get_my_going": LaunchFlags.has(.youEmpty) ? [] : YouCalendar.goingRows(now: now)
        case "rpc/get_my_likes": LaunchFlags.has(.youEmpty) ? [] : YouCalendar.likedRows(now: now)
        // Community stories (friends 23): the sample News, newest first as the Town feed's samples hold them.
        case "rpc/get_community_stories" where LaunchFlags.has(.storeShots):
            TownFixtures.newsRows(now: now).prefix(1).map { row in
                ["news": row.merging(["hearted": true, "description": "Fresh tees, sweatshirts, caps and hats."]) { $1 }]
                    as [String: Any]
            }
        case "rpc/get_community_stories":
            (TownFixtures.warningRows(now: now).prefix(Int(LaunchFlags.value(.townWarnings) ?? "") ?? 0)
                + TownFixtures.newsRows(now: now)).map { ["news": $0] as [String: Any] }
        // Marlene's sample post picked as a Community story (friends 24), with `-town-posts`, and read by its id.
        case "community_stories":
            LaunchFlags.has(.townPosts) ? [["post_id": "sample-post-1"]] : [[String: Any]]()
        case "rpc/get_post": TownFixtures.postRows(now: now).filter { $0["id"] as? String == args["p_id"] as? String }
        case "rpc/get_tag_posts": tagPosts(args["p_tag"] as? String ?? "", now: now)
        // The three comments Marlene's sample post counts, one tagging #JoeTownNights (break-it 27).
        case "rpc/get_post_comments" where args["p_post"] as? String == "sample-post-1": TownFixtures.commentRows(now: now)
        // The three the merch News's pill counts, Kim's tagging #JoetownMerch, which no post carries (break-it 61).
        case "rpc/get_post_comments" where args["p_post"] as? String == "n1": TownFixtures.newsCommentRows(now: now)
        case "club_events" where query.contains("no_place"): spotRows(request)
        // Search's Event calendar is the sample plans, none of them yours; a place's page shows its first six.
        case "rpc/get_town_calendar": calendarRows(now: now)
        case "club_events" where query.contains("place_entry_id"):
            calendarRows(now: now).prefix(6).map { ["id": ($0["card"] as? [String: Any])?["id"] ?? ""] }
        // No sample Place is a Newsroom.
        case "board_items" where query.contains("newsroom"): [[String: Any]]()
        case "rpc/get_friends":
            LaunchFlags.has(.friendsNone) ? [] : FriendsBook.samplePage().map { row($0.neighbor, ["kind": $0.kind]) }
        case "rpc/get_blocked": Neighbor.samples.filter { $0.relation == .blocked }.map { row($0) }
        case "rpc/friends_dot": true
        case "rpc/get_people_you_may_know": Neighbor.sampleSuggestions.map { row($0) }
        case "rpc/search_neighbors": NeighborSearch.samples(matching: args["p_words"] as? String ?? "").map { row($0) }
        case "rpc/get_neighbor": Neighbor.samples.filter { $0.id == user }.map { row($0) }
        case "rpc/my_followers": Neighbor.samples.prefix(3).map { row($0) }
        case "rpc/match_contacts":
            OnboardingFlow.sampleMatches(args["p_phones"] as? [String] ?? []).map { row($0.neighbor, ["code": $0.code]) }
        case "rpc/get_event_going": whoIsGoing(args["p_event"] as? String ?? "", now: now)
        case "rpc/my_follows": FollowingPage.sampleRows
        case "rpc/follow_card": [followCard(type: args["p_type"] as? String, id: args["p_id"] as? String)]
        case "rpc/get_profile": [profile(user, you: you)]
        case "rpc/get_person_posts": personPosts(user, you: you, now: now)
        // Your own row, only to carry a birthday, so the invite's words can be seen for each age (friends 27), or a
        // color, so your glass wears it (backlog 133), or your name, bio and links (you-tab 19).
        case "town_profiles" where LaunchFlags.has(.storeShots):
            [["user_id": you ?? "", "interests": [] as [Any], "avatar_url": TownFixtures.storePicture("me")]]
        case "town_profiles" where LaunchFlags.value(.birthday) != nil || LaunchFlags.value(.glassColor) != nil
            || LaunchFlags.value(.profileLinks) != nil:
            [["user_id": you ?? "", "interests": [] as [Any],
              "birthday": LaunchFlags.value(.birthday).map { $0 as Any } ?? NSNull(),
              "color": LaunchFlags.value(.glassColor).map { $0 as Any } ?? NSNull()]
                .merging(linked(LaunchFlags.value(.profileLinks))) { $1 }]
        // Your Going to Business & networking Events, two of them, so Add your LinkedIn is offered (onboarding-fixes 08).
        case "event_rsvps" where query.contains("club_events"): [["event_id": "you-sample-6"], ["event_id": "you-sample-7"]]
        case "rpc/town_page": TownPageModel.sampleRow(args["p_slug"] as? String == "city" ? .city : .town, now: now)
        // The sample Organizer page (business-accounts 08), drawn as a Place page, asking "Is this your page?".
        case "rpc/town_page_by_id" where args["p_id"] as? String == SampleClaim.festival: TownPageModel.sampleOrganizer
        case "rpc/board_meetings":
            (TownPageModel.sampleRow(.city, now: now)["events"] as? [[String: Any]] ?? [])
                .filter { ($0["title"] as? String)?.hasPrefix("City Council") == true }
        // The friend taps answer where the two of you now stand; `-friends-fail` and `-friends-limit` refuse them.
        case "rpc/send_friend_request": try friendTap(.add)
        case "rpc/cancel_friend_request": try friendTap(.cancel)
        case "rpc/confirm_friend_request": try friendTap(.confirm)
        case "rpc/delete_friend_request": try friendTap(.delete)
        case "rpc/unfriend": try friendTap(.unfriend)
        case "rpc/block_neighbor": try friendTap(.block)
        case "rpc/unblock_neighbor": try friendTap(.unblock)
        case "rpc/hide_suggestion": try failing(NSNull())
        case "rpc/mark_friends_seen": NSNull()
        case "rpc/send_chat_message": try chatSent(args, now: now)
        case "rpc/get_groups": groupsWithFaces(now: now)
        default: nil
        }
        if let built { return try? JSONSerialization.data(withJSONObject: built, options: .fragmentsAllowed) }
        if let answer = saved.answers[key(request)] { return moved(answer, days: Town.days(from: saved.day, to: now)) }
        // Reads open to everyone that find nothing for a sample: its Event's parts, places and player lines, its
        // place's name, a post's comments, a Group's Calendar, a school's Events.
        return switch path {
        case "rpc/get_event_parts", "rpc/get_post_comments", "rpc/get_group_events": Data("[]".utf8)
        case "rpc/school_feed": Data(#"{"coming": [], "past": []}"#.utf8)
        case "club_events" where query.contains("more_places") || query.contains("player_stats"): Data("[]".utf8)
        case "rpc/event_place_name", "rpc/get_group_calendar": Data("null".utf8)
        default: nil
        }
    }

    /// A #tag's page as `get_tag_posts` answers it: the sample posts whose words carry the tag (break-it 27), and
    /// Marlene's when one of its sample comments does (break-it 53), each once.
    private static func tagPosts(_ tag: String, now: Date) -> [[String: Any]] {
        let carries = { (words: Any?) in (words as? String ?? "").localizedCaseInsensitiveContains("#\(tag)") }
        let commented = TownFixtures.commentRows(now: now).contains { carries($0["body"]) }
        return TownFixtures.postRows(now: now).filter {
            carries($0["title"]) || (commented && $0["id"] as? String == "sample-post-1")
        }
    }

    /// A round of the mix as `get_town_more` sends it, with none of its weights: `ids` turned on by three a round, and
    /// the last of `last` (20, or half the round when smaller) kept out of its first spots of that size, as the server
    /// keeps them. The samples' ad ("ad1") comes after 7 Events, as the server's first does.
    static func mixRound(_ shown: [String], last: [String], round: Int) -> [[String: Any]] {
        let ids = shown.filter { !$0.hasPrefix("ad") }, ads = shown.filter { $0.hasPrefix("ad") }
        let seam = min(20, ids.count / 2)
        let held = Set(last.suffix(seam))
        let turn = ids.isEmpty ? 0 : round * 3 % ids.count
        let turned = Array(ids[turn...] + ids[..<turn])
        let first = turned.filter { !held.contains($0) }.prefix(seam)
        var rows = (first + turned.filter { !first.contains($0) }).map { ["kind": "again", "id": $0] as [String: Any] }
        rows.insert(contentsOf: ads.map { ["kind": "news", "id": $0] }, at: min(7, rows.count))
        return rows
    }

    /// The run's Going taps by Event, which the client keeps on the phone: who's Going shows everyone once you are.
    private static var going: [String: Bool] = [:]

    /// A write the client kept on the phone, for what later answers say.
    static func kept(_ request: URLRequest) {
        guard request.url?.path.hasSuffix("/event_rsvps") == true else { return }
        if request.httpMethod == "POST",
           let id = (request.httpBody.flatMap { try? JSONSerialization.jsonObject(with: $0) } as? [String: Any])?["event_id"] as? String {
            going[id] = true
        } else if request.httpMethod == "DELETE", let id = value("event_id", in: request)?.trimmingPrefix("eq.") {
            going[String(id)] = false
        }
    }

    /// INVENTED, for `-town-samples`: the Town's real Groups as saved, five of them with the friends 16 mock's members
    /// and sample faces (friends 17): the sample friends first, then sample neighbours, one with no photo.
    private static func groupsWithFaces(now: Date) -> [[String: Any]]? {
        guard let answer = saved.answers["POST /rest/v1/rpc/get_groups {}"],
              let data = moved(answer, days: Town.days(from: saved.day, to: now)),
              let groups = (try? JSONSerialization.jsonObject(with: data)) as? [[String: Any]] else { return nil }
        let people = Neighbor.samples + Neighbor.sampleSuggestions
        func face(_ name: String) -> [String: Any]? {
            people.first { $0.displayName == name }.map { row($0, ["friend": $0.relation == .friends]) }
        }
        let members: [String: (count: Int, faces: [String])] = [
            "St. Joseph Lions Club": (18, ["Dale Brunner", "Marlene Ostendorf", "Ana Samuels"]),
            "St. Joe Rod and Gun Club": (9, ["Ana Samuels", "Kim Thao", "Hal Pedersen"]),
            "The Yarnovers": (12, ["Sam Rivera", "Joe Brandt", "Liv Norberg"]),
            "American Legion Post 328": (24, ["Kim Thao", "Ana Samuels"]),
            "Parish Quilt Group": (14, ["Marlene Ostendorf", "Joe Brandt"]),
        ]
        return groups.map { group in
            guard let name = group["name"] as? String, let these = members[name] else { return group }
            return group.merging(["member_count": these.count, "faces": these.faces.compactMap(face)]) { _, new in new }
        }
    }

    /// A neighbour as the server's people reads send one, with `extra` columns beside.
    private static func row(_ neighbor: Neighbor, _ extra: [String: Any] = [:]) -> [String: Any] {
        let encoder = JSONEncoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        let row = (try? encoder.encode(neighbor)).flatMap { try? JSONSerialization.jsonObject(with: $0) } as? [String: Any]
        return (row ?? [:]).merging(extra) { _, new in new }
    }

    /// The sample plans as `get_town_calendar` sends them: every one, none of them yours.
    private static func calendarRows(now: Date) -> [[String: Any]] {
        YouCalendar.goingRows(now: now).map { row in
            var card = row["card"] as? [String: Any] ?? [:]
            card["going"] = false
            return ["card": card] as [String: Any]
        }
    }

    /// `get_event_going` for a sample Event: the card's friends Going, then sample neighbours, four at most until you're
    /// Going too.
    private static func whoIsGoing(_ event: String, now: Date) -> [[String: Any]] {
        let cards = (TownFixtures.feedRows(now: now) + YouCalendar.goingRows(now: now)).compactMap { $0["card"] as? [String: Any] }
        let card = cards.first { $0["id"] as? String == event }
        let names = Set((card?["friends_going"] as? [[String: Any]] ?? []).compactMap { $0["name"] as? String })
        let friends = Neighbor.samples.filter { $0.relation == .friends && names.contains($0.firstName) }
        let neighbors = Neighbor.samples.filter { $0.relation == .stranger } + Neighbor.sampleSuggestions.prefix(5).suffix(2)
        let yours = going[event] ?? (card?["going"] as? Bool ?? false)
        return (friends + neighbors).prefix(yours ? 500 : GoingWords.most).map { row($0) }
    }

    /// `follow_card`: a Place's, page's or board's numbers off the Check-in 1 mock (128 followers, Sam and two more
    /// friends); a person's with no count, friends following each other.
    private static func followCard(type: String?, id: String?) -> [String: Any] {
        guard let type, ["place", "page", "board"].contains(type) else {
            let friend = Neighbor.samples.contains { $0.id == id && $0.relation == .friends }
            return ["following": friend, "followers": NSNull(), "friends": [] as [Any], "friends_count": 0]
        }
        let friends = Neighbor.samples.filter { $0.relation == .friends }.prefix(3)
            .map { ["name": $0.displayName, "avatar_url": $0.avatarUrl ?? NSNull()] as [String: Any] }
        return ["following": false, "followers": 128, "friends": Array(friends), "friends_count": friends.count]
    }

    /// `get_profile`. Yours: 24 friends, 9 following, 3 followers, no bio. Any neighbour's has every part showing:
    /// a bio, counts, the Town's first two groups and, for a sample friend, two of the sample plans you're both Going
    /// to (the choir concert and the market).
    private static func profile(_ user: String?, you: String?) -> [String: Any] {
        if user == you {
            return ["friends": 24, "group_ids": [] as [Any], "both_going": [] as [Any], "following": 9, "followers": 3]
        }
        let neighbor = (Neighbor.samples + Neighbor.sampleSuggestions).first { $0.id == user }
        let groups = (saved.answers["POST /rest/v1/rpc/get_groups {}"].flatMap { try? JSONSerialization.jsonObject(with: Data($0.utf8)) }
            as? [[String: Any]] ?? []).prefix(2).compactMap { $0["id"] }
        return ["bio": "Dad of two. Coach at the rink in winter.", "friends": 12, "group_ids": groups,
                "both_going": neighbor?.relation == .friends ? ["you-sample-6", "you-sample-7"] : [],
                "following": 6, "followers": 4, "instagram_url": "https://www.instagram.com/sample.neighbor/",
                "facebook_url": "https://www.facebook.com/sample.neighbor/",
                "linkedin_url": "https://www.linkedin.com/in/sample-neighbor/",
                "color": LaunchFlags.value(.glassColor) == nil ? NSNull() as Any : "pink"]
    }

    /// `-profile-links`: a name and a bio, and no link, Instagram's alone or all three.
    private static func linked(_ which: String?) -> [String: Any] {
        guard let which else { return [:] }
        var row: [String: Any] = ["display_name": "Avery Lund", "bio": "I made this!"]
        if which != "none" { row["instagram_url"] = "https://www.instagram.com/averylund/" }
        if which == "all" {
            row["facebook_url"] = "https://www.facebook.com/avery.lund/"
            row["linkedin_url"] = "https://www.linkedin.com/in/avery-lund/"
        }
        return row
    }

    /// A Profile's posts (backlog 71), under `-town-posts`: the two sample posts as that person's own, yours as Jesse's
    /// (the posting card's sample name); without it none, so the empty states show.
    private static func personPosts(_ user: String?, you: String?, now: Date) -> [[String: Any]] {
        guard LaunchFlags.has(.townPosts) else { return [] }
        let neighbor = (Neighbor.samples + Neighbor.sampleSuggestions).first { $0.id == user }
        let who: [String: Any] = neighbor.map { ["id": $0.id, "name": $0.displayName, "photo": $0.avatarUrl ?? NSNull()] }
            ?? ["id": user ?? you ?? "", "name": "Jesse", "photo": NSNull()]
        return TownFixtures.postRows(now: now).map { row in
            var row = row
            row["id"] = "\(row["id"] ?? "")-\(user ?? "you")"
            row["poster"] = (row["poster"] as? [String: Any] ?? [:]).merging(who) { _, new in new }
            return row
        }
    }

    /// A friend tap's answer: where the two of you now stand.
    private static func friendTap(_ action: FriendsBook.Action) throws -> Any {
        if LaunchFlags.has(.friendsLimit), action == .add { throw SupabaseError(message: "friend_limit", status: 400) }
        return try failing(FriendsBook.answer(to: action).rawValue)
    }

    /// A chat message the samples keep, as the server answers it: into its chat, or a new one with that friend. Under
    /// `-town-refuse` it is turned back, so Send to's failed send can be photographed (backlog 48).
    private static func chatSent(_ args: [String: Any], now: Date) throws -> [[String: Any]] {
        if LaunchFlags.has(.townRefuse) { throw SupabaseError(message: "refused (-town-refuse)", status: 403) }
        let chat = args["p_chat"] as? String ?? "sample-chat-\(args["p_to"] as? String ?? "new")"
        return [["chat_id": chat, "id": UUID().uuidString.lowercased(), "created_at": ISO8601DateFormatter().string(from: now)]]
    }

    /// `answer`, unless `-friends-fail` makes every friend tap fail as with no signal.
    private static func failing(_ answer: Any) throws -> Any {
        if LaunchFlags.has(.friendsFail) { throw URLError(.notConnectedToInternet) }
        return answer
    }

    /// The map's `CommunityAPI.eventSpots` for the sample Events it asks about: each at its place in `TownFixtures.spots`.
    private static func spotRows(_ request: URLRequest) -> [[String: Any]] {
        let ids = value("id", in: request)?.trimmingPrefix("in.(").dropLast().split(separator: ",").map(String.init) ?? []
        return ids.compactMap { id -> [String: Any]? in
            switch TownFixtures.spots[id] {
            case .at(let spot)?: ["id": id, "lat": spot.latitude, "lng": spot.longitude]
            case .noPlace?: ["id": id, "no_place": true]
            case nil: nil
            }
        }
    }

    /// A query value of `request`'s, by its key.
    private static func value(_ key: String, in request: URLRequest) -> String? {
        request.url.flatMap { URLComponents(url: $0, resolvingAgainstBaseURL: false) }?.queryItems?.first { $0.name == key }?.value
    }

    /// Whether reads with no answer go out and are saved (`BP_SAVE_SAMPLES`).
    static let saving = ProcessInfo.processInfo.environment["BP_SAVE_SAMPLES"] == "1"

    /// Keeps the live answer to `request` with the others in Documents/sample-answers.json.
    static func save(_ request: URLRequest, _ data: Data, now: Date = Date()) {
        guard let answer = String(data: data, encoding: .utf8) else { return }
        newlySaved[key(request)] = answer
        let file = URL.documentsDirectory.appending(path: "sample-answers.json")
        let all: [String: Any] = ["day": Town.day(now), "answers": newlySaved]
        try? JSONSerialization.data(withJSONObject: all, options: [.sortedKeys]).write(to: file)
    }

    /// What earlier launches saved, so each launch adds to the file.
    private static var newlySaved: [String: String] = {
        let file = URL.documentsDirectory.appending(path: "sample-answers.json")
        let all = (try? Data(contentsOf: file)).flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] }
        return all?["answers"] as? [String: String] ?? [:]
    }()

    /// The bundled answers, read once: each the server's bytes as text, by request.
    private static let saved: (day: Date, answers: [String: String]) = {
        guard let url = Bundle.main.url(forResource: "sample-answers", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let all = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let day = (all["day"] as? String).flatMap(Town.midnight),
              let answers = all["answers"] as? [String: String] else { return (Date(), [:]) }
        return (day, answers)
    }()

    /// A request as its answer is filed: its method, path, query and arguments. None saved carries a date; one that
    /// does would need its dates filed as days from today to be found tomorrow.
    static func key(_ request: URLRequest) -> String {
        let body = request.httpBody.flatMap { try? JSONSerialization.jsonObject(with: $0) }
            .flatMap { try? JSONSerialization.data(withJSONObject: $0, options: [.sortedKeys]) }
            .flatMap { String(data: $0, encoding: .utf8) } ?? ""
        let url = request.url.map { $0.path + ($0.query.map { "?" + $0 } ?? "") } ?? ""
        return "\(request.httpMethod ?? "GET") \(url) \(body)"
    }

    /// A saved answer with each date and time in it `days` later: a date as a whole string, "2026-12-05", or the start
    /// of a time, "2026-12-05T18:00:00+00:00".
    static func moved(_ answer: String, days: Int) -> Data? {
        let text = days == 0 ? answer : answer.replacing(/"(\d{4}-\d{2}-\d{2})(T[^"]*)?"/) { match in
            let whole = String(match.output.0)
            if match.output.2 != nil {
                guard let time = DateHelpers.timestamp(String(whole.dropFirst().dropLast())),
                      let later = Town.gregorian.date(byAdding: .day, value: days, to: time) else { return whole }
                return "\"\(DateHelpers.timestampString(later))\""
            }
            guard let day = Town.midnight(String(match.output.1)),
                  let later = Town.gregorian.date(byAdding: .day, value: days, to: day) else { return whole }
            return "\"\(Town.day(later))\""
        }
        return text.data(using: .utf8)
    }
}
#endif
