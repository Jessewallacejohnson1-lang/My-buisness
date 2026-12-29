//
//  SampleClaim.swift
//  Block Party — the business setup's calls answered on the phone under `-town-samples` (business-accounts 03), in
//  the server's shape, so the recordings need no live Claim: an email code only reaches a Place's own inbox.
//

#if DEBUG
import Foundation

enum SampleClaim {
    /// The sample account's Claim: `-claim waiting|linked|turned_down` on Bad Habit Brewing, then whatever the setup
    /// does. Linked or turned down, Jesse decided it two minutes before the launch (business-accounts 04).
    static var mine: (target: String, state: String, kind: String)? =
        LaunchFlags.value(.claim).flatMap { flag in
            switch flag {
            case "asked": nil
            // `-claim page`: you run the sample Organizer page, linked (business-accounts 14).
            case "page": (festival, "linked", "page")
            case "waiting", "linked", "turned_down", "taken": ("bad-habit-brewing", flag, "place")
            // `-claim <entry>`: you run that Place, linked; one with no logo shows its initials circle (town-feed 103).
            default: (flag, "linked", "place")
            }
        }
    /// `-claim asked`: no Claim, but an Add your business request the AI check left open for an agent, Jesse's own
    /// example's (business-accounts 19), so You shows it and a second Send is refused.
    private static let asking = LaunchFlags.value(.claim) == "asked"
    private static let decidedAt = ISO8601DateFormatter().string(from: Date().addingTimeInterval(-120))
    private static let badHabitLogo =
        "https://lxdgwhvqjqmqliobwjpi.supabase.co/storage/v1/object/public/places/st-joseph/ChIJIQh2uc9ZtFIRmCpM-CN5dTw/pin-129ddbe9.png"

    /// The Places the samples know with an email of their own.
    static let domains = ["bad-habit-brewing": "badhabitbeer.com", festival: "millstreamartsfestival.org"]
    /// The one sample Organizer page (business-accounts 08), with its live logo for its picture (`page_mark`, the one
    /// rule; codebase-health-4 01).
    static let festival = "00000000-0000-0000-0000-00000000f357"
    private static let festivalLogo =
        "https://lxdgwhvqjqmqliobwjpi.supabase.co/storage/v1/object/public/places/st-joseph/millstream-arts-festival/logo-e2b853848b.webp"
    static let code = "123456"
    /// The last "Add your business" Send's arguments.
    private static var asked: [String: Any] = [:]

    /// The answer for a Claim call, or nil for any other request.
    static func answer(_ path: String, _ args: [String: Any], query: String = "") throws -> Data? {
        let entry = args["p_entry"] as? String ?? ""
        let value: Any
        switch path {
        case "rpc/match_places": value = matches(args["p_name"] as? String ?? "")
        case "rpc/match_pages": value = pages(args["p_name"] as? String ?? "")
        case "rpc/claim_place": mine = (entry, "waiting", "place"); value = "waiting"
        case "rpc/claim_page": mine = (args["p_page"] as? String ?? "", "waiting", "page"); value = "waiting"
        case "rpc/send_claim_code":
            value = "\((args["p_local"] as? String ?? "").lowercased())@\(mine.flatMap { domains[$0.target] } ?? "")"
        case "rpc/check_claim_code":
            guard args["p_code"] as? String == code, let target = mine?.target else { value = "wrong"; break }
            mine = (target, "linked", mine?.kind ?? "place"); value = "linked"
        case "rpc/unlink_place": mine = nil; value = NSNull()
        case "rpc/propose_place" where asking: throw SupabaseError(message: "proposal_open", status: 400)
        case "rpc/propose_place": asked = args; value = "00000000-0000-0000-0000-000000000005"
        case "place_proposals": value = asking ? [["name": "Joetown Winter Rock Festival"]] : []
        // The AI check's two yeses on the ask (business-accounts 05): its page is live and the owner runs it. The
        // samples have no new page, so it is Bad Habit Brewing's or the festival's.
        case "/functions/v1/moderate-post" where args["ask"] != nil:
            let kind = asked["p_kind"] as? String == "page" ? "page" : "place"
            let target = kind == "page" ? festival : "bad-habit-brewing"
            mine = (target, "linked", kind)
            value = ["ok": true, "reason": "", "target": target]
        case "rpc/place_claim_state": value = [["state": state(entry), "email_domain": null(domains[entry])]]
        // The bell's read of what Jesse decided (`ClaimAPI.decided`), else the account's own Claim (`mine`).
        case "place_claims" where query.contains("turned_down"):
            // `-hello-crowd`: the crowd is the run's only pill.
            value = LaunchFlags.value(.helloCrowd) != nil ? [] : mine.flatMap { m in
                ["linked", "turned_down"].contains(m.state)
                    ? [["id": "sample-claim", "kind": m.kind, "target": m.target, "state": m.state, "decided_at": decidedAt]]
                    : nil
            } ?? []
        case "place_claims":
            value = mine.flatMap { ["waiting", "linked"].contains($0.state) ? [["target": $0.target, "state": $0.state,
                                                                                "kind": $0.kind]] : nil } ?? []
        // Bad Habit Brewing's real Insights, read on Dec 8, 2026 (business-accounts 11), for 7, 30 or 90 days.
        case "rpc/insights": value = insights(days: args["p_days"] as? Int ?? 30) ?? NSNull()
        // The sample Organizer page you run (`-claim page`): its name and mark, as `ClaimAPI.mine` reads them (14).
        case "town_pages" where query.contains(festival):
            value = [["name": "Millstream Arts Festival"]]
        case "rpc/page_mark" where args["p_page"] as? String == festival:
            value = ["url": festivalLogo, "kind": "logo", "hue": 30]
        // Its Town card's mark, as the live `place_mark` answers it: Switch, You and the tab bar show it (14).
        case "rpc/place_mark" where entry == "bad-habit-brewing":
            value = ["url": badHabitLogo, "kind": "logo", "hue": NSNull()]
        // Bad Habit Brewing's phone for its Owner's Edit page (business-accounts 17); the save itself is kept on the phone.
        case "rpc/place_phone" where entry == "bad-habit-brewing": value = "(320) 271-3108"
        case "rpc/my_event_crowds": value = crowds()
        case "rpc/insights_reach": value = (insights(days: 30)?["now"] as? [String: Any])?["people"] ?? NSNull()
        // The bell's decided Claim (`ClaimAPI.decided`): its name here, its picture from `place_mark`.
        case "places" where query.contains("entry_id,name") && query.contains("bad-habit-brewing"):
            value = [["entry_id": "bad-habit-brewing", "name": "Bad Habit Brewing Company"]]
        default: return nil
        }
        return try? JSONSerialization.data(withJSONObject: value, options: .fragmentsAllowed)
    }

    /// `-hello-crowd town|place|plain|all`: Bad Habit Brewing's real Events with made-up Going counts, over 2 hours, 3
    /// days and 5 days ago (business-accounts 28's mock); `all` all three, else that one alone.
    private static func crowds() -> [[String: Any]] {
        let pick = LaunchFlags.value(.helloCrowd) ?? ""
        let items = insights(days: 90)?["items"] as? [[String: Any]] ?? []
        let now = Date()
        let rows: [(record: String, id: String, title: String, what: String, going: Int, ago: TimeInterval)] = [
            ("plain", "7ee19352-bc23-4dfc-a66f-e1519731453b", "Trivia Night", "Trivia night", 64, 5 * 86_400),
            ("place", "4d78be71-3c4e-4023-b5ce-ec8699b3c8c2", "Shop Small Market", "Market", 148, 3 * 86_400),
            ("town", "c35cc74e-aeda-4d8b-806b-c441d07957d1", "Jindo Music Bingo Night", "Bingo", 212, 2 * 3600)]
        return rows.filter { pick == "all" || $0.record == pick }.map { row in
            ["event_id": row.id, "title": row.title, "what": row.what, "going": row.going,
             "ended": ISO8601DateFormatter().string(from: now.addingTimeInterval(-row.ago)), "kind": "place",
             "target": "bad-habit-brewing", "name": "Bad Habit Brewing Company",
             "image": items.first { $0["id"] as? String == row.id }?["image"] ?? NSNull(), "photo": true,
             "record": row.record == "plain" ? NSNull() : row.record]
        }
    }

    /// A sample Place by its registry id, as the match finds it (`-business-setup <entry>`); `-business-setup` alone
    /// is the next argument's flag, so nil.
    static func place(_ entry: String) -> PlaceMatch? {
        guard let row = places()?.first(where: { $0["entry_id"] as? String == entry }) else { return nil }
        return PlaceMatch(entryId: entry, name: row["name"] as? String ?? "", address: row["address"] as? String,
                          logoUrl: nil, emailDomain: domains[entry])
    }

    /// `Resources/Fixtures/insights-bad-habit.json`, and with `-insights-audience` the Check-in page's made-up 214
    /// followers and their audience.
    private static func insights(days: Int) -> [String: Any]? {
        guard let url = Bundle.main.url(forResource: "insights-bad-habit", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let all = try? JSONSerialization.jsonObject(with: data) as? [String: [String: Any]],
              var read = all["\(days)"] else { return nil }
        guard LaunchFlags.has(.insightsAudience) else { return read }
        let byDay = (read["by_day"] as? [Any])?.count ?? days
        read["followers"] = 214
        if var now = read["now"] as? [String: Any] { now["net_followers"] = 18; read["now"] = now }
        read["audience"] = ["follows": 22, "unfollows": 4, "women": 56, "men": 44,
                            "follows_by_day": (0..<byDay).map { $0 % 3 == 0 ? 1 : 0 },
                            "ages": [4, 31, 22, 17, 12, 9, 5], "active_times": [2, 1, 1, 3, 6, 8, 9, 7],
                            "active_days": [5, 2, 3, 3, 4, 8, 9]]
        return read
    }

    /// JSON's null for nothing.
    private static func null(_ value: String?) -> Any { value ?? NSNull() }

    private static func state(_ entry: String) -> String {
        // Turned down reads as open, as the server's does; `-claim taken`: someone else runs it.
        guard let mine, mine.target == entry, mine.state != "turned_down" else { return "open" }
        return mine.state
    }

    /// The sample Places whose name holds every word typed, as the match would find them, five at most.
    private static func matches(_ typed: String) -> [[String: Any]] {
        let words = typed.lowercased().split(separator: " ")
        guard !words.isEmpty, let rows = places() else { return [] }
        return rows.filter { row in
            let name = (row["name"] as? String ?? "").lowercased()
            return row["closed_at"] is NSNull && words.allSatisfy { name.contains($0) }
        }
        .prefix(5)
        .map { row in
            let entry = row["entry_id"] as? String ?? ""
            return ["entry_id": entry, "name": row["name"] ?? "", "address": row["address"] ?? NSNull(), "logo_url": NSNull(),
                    "email_domain": null(domains[entry]), "phone_match": false]
        }
    }

    /// The sample Organizer page when every word typed is in its name.
    private static func pages(_ typed: String) -> [[String: Any]] {
        let name = "Millstream Arts Festival"
        let words = typed.lowercased().split(separator: " ")
        guard !words.isEmpty, words.allSatisfy({ name.lowercased().contains($0) }) else { return [] }
        return [["entry_id": festival, "name": name, "address": "Arts festival", "email_domain": domains[festival] ?? "",
                 "logo_url": festivalLogo, "picture_kind": "logo",
                 "phone_match": false, "page": true]]
    }

    /// The Town's Places as the samples have them (`places?select=*`).
    private static func places() -> [[String: Any]]? {
        guard let url = URL(string: SupabaseConfig.restURL.absoluteString + "/places?select=*") else { return nil }
        return (try? SampleAnswers.answer(URLRequest(url: url))).flatMap { try? JSONSerialization.jsonObject(with: $0) as? [[String: Any]] }
    }
}
#endif
