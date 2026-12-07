//
//  SampleClaim.swift
//  Block Party — the business setup's calls answered on the phone under `-town-samples` (business-accounts 03), in
//  the server's shape, so the recordings need no live Claim: an email code only reaches a Place's own inbox.
//

#if DEBUG
import Foundation

enum SampleClaim {
    /// The sample account's Claim: `-claim waiting|linked` on Bad Habit Brewing, then whatever the setup does.
    static var mine: (target: String, state: String, kind: String)? =
        LaunchFlags.value(.claim).map { ("bad-habit-brewing", $0, "place") }

    /// The Places the samples know with an email of their own.
    static let domains = ["bad-habit-brewing": "badhabitbeer.com", festival: "millstreamartsfestival.org"]
    /// The one sample Organizer page (business-accounts 08), with its live photo for its picture.
    static let festival = "00000000-0000-0000-0000-00000000f357"
    static let code = "123456"
    /// The last "Add your business" Send's arguments.
    private static var asked: [String: Any] = [:]

    /// The answer for a Claim call, or nil for any other request.
    static func answer(_ path: String, _ args: [String: Any]) -> Data? {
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
        case "rpc/propose_place": asked = args; value = "00000000-0000-0000-0000-000000000005"
        // The AI check's two yeses on the ask (business-accounts 05): its page is live and the owner runs it. The
        // samples have no new page, so it is Bad Habit Brewing's or the festival's.
        case "/functions/v1/moderate-post" where args["ask"] != nil:
            let kind = asked["p_kind"] as? String == "page" ? "page" : "place"
            let target = kind == "page" ? festival : "bad-habit-brewing"
            mine = (target, "linked", kind)
            value = ["ok": true, "reason": "", "target": target]
        case "rpc/place_claim_state": value = [["state": state(entry), "email_domain": null(domains[entry])]]
        case "place_claims": value = mine.map { [["target": $0.target, "state": $0.state, "kind": $0.kind]] } ?? []
        default: return nil
        }
        return try? JSONSerialization.data(withJSONObject: value, options: .fragmentsAllowed)
    }

    /// A sample Place by its registry id, as the match finds it (`-business-setup <entry>`); `-business-setup` alone
    /// is the next argument's flag, so nil.
    static func place(_ entry: String) -> PlaceMatch? {
        guard let row = places()?.first(where: { $0["entry_id"] as? String == entry }) else { return nil }
        return PlaceMatch(entryId: entry, name: row["name"] as? String ?? "", address: row["address"] as? String,
                          logoUrl: nil, emailDomain: domains[entry])
    }

    /// JSON's null for nothing.
    private static func null(_ value: String?) -> Any { value ?? NSNull() }

    private static func state(_ entry: String) -> String {
        guard let mine, mine.target == entry else { return "open" }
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
                 "logo_url": "https://lxdgwhvqjqmqliobwjpi.supabase.co/storage/v1/object/public/places/st-joseph/millstream-arts-festival/photo-f47a61e3ef.webp",
                 "phone_match": false, "page": true]]
    }

    /// The Town's Places as the samples have them (`places?select=*`).
    private static func places() -> [[String: Any]]? {
        guard let url = URL(string: SupabaseConfig.restURL.absoluteString + "/places?select=*") else { return nil }
        return (try? SampleAnswers.answer(URLRequest(url: url))).flatMap { try? JSONSerialization.jsonObject(with: $0) as? [[String: Any]] }
    }
}
#endif
