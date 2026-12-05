//
//  SampleAnswers.swift
//  Block Party — what the one client answers while it shows samples (BP app codebase-health-3 24).
//

#if DEBUG
import CoreLocation
import Foundation

/// Each read the client answers on the phone while not live, as the server would answer it, in the server's own
/// shape: a sample screen runs the real decoders and mapping, and nothing leaves the phone.
/// - The Town feed's (`TownFixtures.feedRows`) and You's (`YouCalendar.goingRows`, `likedRows`) are built from now,
///   at each read, with the launch's flags.
/// - Every other read open to everyone answers as the live server did on the day the answers were saved
///   (`Resources/Fixtures/sample-answers.json`), each date in it moved on by the days since.
/// A request with none is nil: the client keeps a write on the phone and fails a read open to everyone.
/// Saving them again: run the sample screens with `SIMCTL_CHILD_BP_SAVE_SAMPLES=1`; each read open to everyone with
/// no answer then goes out and lands in the app's Documents/sample-answers.json, to copy over the bundled one.
enum SampleAnswers {
    static func answer(_ request: URLRequest, now: Date = Date()) -> Data? {
        guard let path = request.url?.path.replacing("/rest/v1/", with: "") else { return nil }
        let args = request.httpBody.flatMap { try? JSONSerialization.jsonObject(with: $0) } as? [String: Any] ?? [:]
        let rows: [[String: Any]]? = switch path {
        case "rpc/get_town_feed": args["p_later"] as? Bool == true ? [] : TownFixtures.feedRows(now: now)
        case "rpc/get_my_going": YouCalendar.goingRows(now: now)
        case "rpc/get_my_likes": YouCalendar.likedRows(now: now)
        case "club_events" where request.url?.query?.contains("no_place") == true: spotRows(request)
        default: nil
        }
        if let rows { return try? JSONSerialization.data(withJSONObject: rows) }
        return saved.answers[key(request)].flatMap { moved($0, days: Town.days(from: saved.day, to: now)) }
    }

    /// The map's `CommunityAPI.eventSpots` for the sample Events it asks about: each at its place in `TownFixtures.spots`.
    private static func spotRows(_ request: URLRequest) -> [[String: Any]] {
        let ids = request.url.flatMap { URLComponents(url: $0, resolvingAgainstBaseURL: false) }?.queryItems?
            .first { $0.name == "id" }?.value?.trimmingPrefix("in.(").dropLast().split(separator: ",").map(String.init) ?? []
        return ids.compactMap { id -> [String: Any]? in
            switch TownFixtures.spots[id] {
            case .at(let spot)?: ["id": id, "lat": spot.latitude, "lng": spot.longitude]
            case .noPlace?: ["id": id, "no_place": true]
            case nil: nil
            }
        }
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
