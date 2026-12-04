//
//  FakeTokenProvider.swift
//  BlockPartyTests — stand-ins for AuthStore and the network, so the API layer and Models can be
//  tested with no live Supabase session and nothing sent: `CommunityAPI(Supabase(auth: FakeTokenProvider(),
//  send: FakeServer().send))` needs no Keychain, no network, no auth.
//

import Foundation
@testable import BlockParty

@MainActor
final class FakeTokenProvider: TokenProviding {
    var token = "test-access-token"
    var userId: String?
    var email: String?
    var isAnonymous = false
    var isAdmin = false
    var isSignedIn: Bool { userId != nil }
    var throwOnToken = false
    /// How many 401s the client reported.
    var unauthorized = 0

    init(userId: String? = "test-user", email: String? = "test@example.com") {
        self.userId = userId
        self.email = email
    }

    func validAccessToken() async throws -> String {
        if throwOnToken { throw SupabaseError(message: "Not signed in", status: 401) }
        return token
    }

    func handleUnauthorized() async { unauthorized += 1 }
}

/// Supabase as a test sees it: every request kept in order, each answered from `answers` by the
/// longest key its path after the version starts with (`rpc/town_page_by_id` before
/// `rpc/town_page`, `object/avatars` for any avatar), else 200 with `[]`. `failure` makes every
/// request throw instead, as with no signal.
@MainActor
final class FakeServer {
    struct Answer { var status = 200; var body = "[]" }

    private(set) var requests: [URLRequest] = []
    var answers: [String: Answer] = [:]
    var failure: Error?

    var send: Supabase.Send {
        Supabase.Send { @MainActor [self] request in
            requests.append(request)
            if let failure { throw failure }
            let path = request.url!.path.components(separatedBy: "/v1/").last ?? ""
            let answer = answers.filter { path.hasPrefix($0.key) }.max { $0.key.count < $1.key.count }?.value ?? Answer()
            let response = HTTPURLResponse(url: request.url!, statusCode: answer.status, httpVersion: nil, headerFields: nil)!
            return (Data(answer.body.utf8), response)
        }
    }

    /// The last request's body as JSON.
    var lastBody: Any? {
        requests.last?.httpBody.flatMap { try? JSONSerialization.jsonObject(with: $0) }
    }
}

extension FakeServer.Answer {
    /// `get_groups`' answer for these Groups, as the server sends them.
    static func groups(_ groups: [TownGroup]) -> Self {
        let rows: [[String: Any]] = groups.map { g in
            var row: [String: Any] = ["id": g.id, "name": g.name, "member_count": g.memberCount, "joined": g.joined,
                                      "status": g.status.rawValue, "private": g.isPrivate, "asked": g.asked]
            if let kind = g.kind { row["kind"] = kind }
            if let about = g.about { row["about"] = about }
            if let schedule = g.schedule { row["schedule"] = schedule }
            if let location = g.location { row["location"] = location }
            if let who = g.invitedBy { row["invited_by"] = who }
            if let requests = g.requests { row["requests"] = requests }
            return row
        }
        let data = (try? JSONSerialization.data(withJSONObject: rows)) ?? Data("[]".utf8)
        return Self(body: String(decoding: data, as: UTF8.self))
    }
}
