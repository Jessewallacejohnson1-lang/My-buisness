//
//  SupabaseHTTP.swift
//  Block Party — low-level HTTP against GoTrue (/auth), PostgREST (/rest), Storage and
//  edge functions.
//
//  Hand-rolled over URLSession: no SDK, no SwiftPM dependency, full control of
//  the exact queries.
//

import Foundation

struct SupabaseError: LocalizedError {
    let message: String
    let status: Int?
    /// GoTrue's `error_code` (`invalid_credentials`, `user_already_exists`…), on auth calls only:
    /// what the Log in screen's words are matched on, never the server's English.
    var code: String? = nil
    var errorDescription: String? { message }

    /// No session to send a call with: the one line for it, so it can't drift (BP app backlog 08).
    static let sessionEnded = SupabaseError(message: "Your session ended. Log in again.", status: 401)

    /// The row or file is already there: a retry of a send whose answer was lost. PostgREST
    /// answers 409; Storage answers 400 with "already exists" (BP app town-plus).
    var alreadyThere: Bool {
        status == 409 || message.localizedCaseInsensitiveContains("already exists")
            || message.localizedCaseInsensitiveContains("duplicate")
    }
}

enum SupabaseHTTP {
    // MARK: - Auth (GoTrue)

    /// POST/GET against /auth/v1. `path` may include a query string, e.g.
    /// "token?grant_type=password" — split it so the "?" stays a real query
    /// separator (appendingPathComponent would percent-encode it into the path).
    /// Its 401s never reach `TokenProviding.handleUnauthorized`: the sign-in and
    /// refresh flows handle them inline. With no `bearer`, the publishable key goes alone.
    static func auth(_ path: String, method: String = "POST",
                     body: [String: Any]? = nil, bearer: String? = nil,
                     send: Supabase.Send? = nil) async throws -> Data {
        let parts = path.split(separator: "?", maxSplits: 1, omittingEmptySubsequences: false)
        var comps = URLComponents(url: SupabaseConfig.authURL.appendingPathComponent(String(parts[0])),
                                  resolvingAgainstBaseURL: false)!
        if parts.count > 1 { comps.percentEncodedQuery = String(parts[1]) }
        var req = URLRequest(url: comps.url!)
        req.httpMethod = method
        req.setValue(SupabaseConfig.publishableKey, forHTTPHeaderField: "apikey")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let bearer { req.setValue("Bearer \(bearer)", forHTTPHeaderField: "Authorization") }
        var body = body
        // The hidden robot check's pass (BP app feed-learns 22). A test's fake server needs none.
        if send == nil, Captcha.guards(path), let pass = await Captcha.pass() {
            body?["gotrue_meta_security"] = ["captcha_token": pass]
        }
        if let body { req.httpBody = try JSONSerialization.data(withJSONObject: body) }

        let (data, resp) = try await (send ?? .live).run(req)
        let code = resp.statusCode
        if !(200..<300).contains(code) {
            if send == nil, Captcha.guards(path) { Captcha.warm() }  // the next try's pass
            let errorCode = (try? JSONSerialization.jsonObject(with: data) as? [String: Any])?["error_code"] as? String
            throw SupabaseError(message: parseAuthError(data) ?? "The account request didn't go through. Check your connection and try again. (Code \(code))", status: code, code: errorCode)
        }
        return data
    }

    // MARK: - What an error means

    /// True when the server never really answered, so the caller keeps what it has and tries
    /// again: the phone is offline or timed out, the token had expired (the server's 401
    /// refreshes it, see `TokenProviding.handleUnauthorized`; the app's own no-session 401 is
    /// let go when the account changes), or the server is busy (408, 429) or down (5xx).
    /// Anything else is the server's no.
    nonisolated static func noAnswer(_ error: Error) -> Bool {
        if error is URLError { return true }
        guard let status = (error as? SupabaseError)?.status else { return false }
        return status == 0 || status == 401 || status == 408 || status == 429 || status >= 500
    }

    /// True only when the phone itself has no connection (BP app town-feed 68). A timeout, a
    /// host that won't answer or any status from the server is not this: the server may be at
    /// fault, and "You're offline." would be wrong.
    nonisolated static func noSignal(_ error: Error) -> Bool {
        guard let code = (error as? URLError)?.code else { return false }
        return [.notConnectedToInternet, .networkConnectionLost, .dataNotAllowed,
                .internationalRoamingOff, .callIsActive].contains(code)
    }

    // MARK: - Error parsing

    private static func parseAuthError(_ data: Data) -> String? {
        guard let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        return (obj["error_description"] as? String)
            ?? (obj["msg"] as? String)
            ?? (obj["message"] as? String)
            ?? (obj["error"] as? String)
    }

    /// PostgREST's, Storage's and an edge function's own words for a refusal.
    static func parseRestError(_ data: Data) -> String? {
        guard let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        return (obj["message"] as? String) ?? (obj["hint"] as? String) ?? (obj["details"] as? String)
    }
}

/// The one client for what the app asks Supabase's database, Storage and edge functions
/// (BP app codebase-health 16). It holds what every call shares: the keys and the token, the
/// signed-in check, the decoder, the encoding of every query value, and the 401 hook. It sends
/// through `send`, the network unless a test hands it a fake. It alone knows whether the launch
/// is live, offline or showing samples (`mode`, BP app codebase-health-3 07).
struct Supabase {
    let auth: any TokenProviding
    var send: Send = .live
    var mode: Mode = .live
    /// Reads the town's shared files can answer are answered from them (`TownFiles`, BP app launch-ready 32): the
    /// app's own client, never a test's unless it asks.
    var files = false

    /// How the DEBUG launch flags stage the network (`LaunchFlags.mode`); a Release build is always live.
    nonisolated enum Mode: Equatable, Sendable {
        case live
        /// `-town-samples` (and `-daily-samples`): each screen shows its samples and nothing leaves the phone. Each
        /// read is answered in the server's shape (`SampleAnswers`); each write is accepted, or refused when `refuse`
        /// (`-town-refuse`).
        case samples(refuse: Bool)
        /// `-town-offline`: every call fails as with no signal, or as the server's 500 when `fault`
        /// (`-town-server-fault`), until `back` (`-town-offline-for`); then it is the samples. `kept`: the
        /// screens keep their samples, as from a last visit; a first launch (`-town-offline-for`) has none.
        case offline(back: Date, fault: Bool, kept: Bool)

        /// Showing samples, not offline.
        var samples: Bool { if case .samples = self { true } else { false } }
        /// Offline with the samples kept from a last visit, not a first launch.
        var keepsSamples: Bool { if case .offline(_, _, true) = self { true } else { false } }
    }

    /// A sample's made-up id, in a live run: the database's are uuids and refuse any other, so nothing is asked.
    func madeUp(_ id: String) -> Bool { mode == .live && UUID(uuidString: id) == nil }

    /// A write this run keeps on the phone, as `perform` answers every write while not live: refused under
    /// `-town-refuse`, failing while offline, else accepted.
    private func keptWrite() throws {
        try stillOffline()
        if case .samples(refuse: true) = mode { throw SupabaseError(message: "refused (-town-refuse)", status: 403) }
    }

    /// Offline and not back yet: its failure. Live or showing samples, nothing.
    func stillOffline() throws {
        guard case .offline(let back, let fault, _) = mode, Date() < back else { return }
        throw fault ? SupabaseError(message: "server fault", status: 500) : URLError(.notConnectedToInternet)
    }

    /// Where a request goes and what came back.
    struct Send {
        let run: (URLRequest) async throws -> (Data, HTTPURLResponse)

        static let live = Send { request in
            let (data, response) = try await Send.session.data(for: request)
            guard let http = response as? HTTPURLResponse else {
                throw SupabaseError(message: "The server couldn't complete this request. Check your connection and try again.", status: 0)
            }
            return (data, http)
        }

        private static let session = URLSession(configuration: .default)
    }

    /// A query's keys and values, in order and unencoded: `[("id", "eq.\(id)")]`.
    typealias Query = [(String, String)]

    /// The signed-in account's id. A call that writes as someone throws the app's own 401
    /// without one, before anything is sent. Not live, nothing is sent, so a stand-in will do.
    var userID: String {
        get throws {
            guard let id = auth.userId else {
                if mode != .live { return "00000000-0000-0000-0000-000000000000" }
                throw SupabaseError.sessionEnded
            }
            return id
        }
    }

    /// A call to PostgREST (`/rest/v1/<path>`), answering its bytes. `body` goes as JSON.
    /// `anon` is for a read RLS opens to everyone: sign-in is switched off, so most neighbours
    /// have no session, and they read with the app's public key instead of failing into an
    /// empty screen. Approved events are readable by the anon role; RSVPs are not, so a
    /// signed-out read sees none.
    @discardableResult
    func rest(_ path: String, method: String = "GET", _ query: Query = [], body: Any? = nil,
              prefer: String? = nil, anon: Bool = false) async throws -> Data {
        var comps = URLComponents(url: SupabaseConfig.restURL.appendingPathComponent(path),
                                  resolvingAgainstBaseURL: false)!
        comps.percentEncodedQuery = Self.encode(query)
        var request = URLRequest(url: comps.url!)
        request.httpMethod = method
        if let prefer { request.setValue(prefer, forHTTPHeaderField: "Prefer") }
        if let body { request.httpBody = try JSONSerialization.data(withJSONObject: body) }
        return try await perform(request, type: "application/json", anon: anon)
    }

    /// The most rows Supabase answers in one request.
    nonisolated static let pageMax = 1000

    /// Every row a read finds, `page` at a time (`limit` and `offset`): one request answers at most
    /// `pageMax`. The query needs an order that never changes, or a page can repeat or skip a row.
    func restAll<T: Decodable>(_ path: String, _ query: Query, page: Int = pageMax, anon: Bool = false) async throws -> [T] {
        var rows: [T] = []
        while true {
            let batch: [T] = try Self.decode(await rest(path, query + [("limit", "\(page)"), ("offset", "\(rows.count)")],
                                                       anon: anon))
            rows += batch
            if batch.count < page { return rows }
        }
    }

    /// A database function (`rpc/<function>`) given `args`.
    @discardableResult
    func rpc(_ function: String, _ args: [String: Any] = [:], anon: Bool = false) async throws -> Data {
        try await rest("rpc/\(function)", method: "POST", body: args, anon: anon)
    }

    /// Puts `data` in a public Storage bucket at `path` and answers where it can be read.
    /// A refusal or no answer throws.
    func upload(bucket: String, path: String, _ data: Data, type: String) async throws -> URL {
        var request = URLRequest(url: SupabaseConfig.storageURL.appendingPathComponent("object/\(bucket)/\(path)"))
        request.httpMethod = "POST"
        request.httpBody = data
        try await perform(request, type: type)
        return Self.publicURL(bucket: bucket, path: path)
    }

    /// Where a file in a public bucket can be read: what an upload or a copy answers.
    static func publicURL(bucket: String, path: String) -> URL {
        SupabaseConfig.url.appendingPathComponent("storage/v1/object/public/\(bucket)/\(path)")
    }

    /// Copies a file inside a bucket, in Storage, so its bytes aren't sent again, and answers where the copy can be read.
    /// A refusal (a file already at `to` included) or no answer throws.
    func copy(bucket: String, from: String, to: String) async throws -> URL {
        var request = URLRequest(url: SupabaseConfig.storageURL.appendingPathComponent("object/copy"))
        request.httpMethod = "POST"
        request.httpBody = try JSONSerialization.data(withJSONObject: ["bucketId": bucket, "sourceKey": from, "destinationKey": to])
        try await perform(request, type: "application/json")
        return Self.publicURL(bucket: bucket, path: to)
    }

    /// Links that read files in a private bucket for `expires` seconds, by path: the bucket's read rule
    /// decides, and a path it refuses has none.
    func signedLinks(bucket: String, paths: [String], expires: Int) async throws -> [String: URL] {
        guard !paths.isEmpty else { return [:] }
        struct Row: Decodable {
            let path: String?
            // Storage's own spelling, which the decoder's snake-case rule leaves as it is.
            let signedURL: String?
        }
        var request = URLRequest(url: SupabaseConfig.storageURL.appendingPathComponent("object/sign/\(bucket)"))
        request.httpMethod = "POST"
        request.httpBody = try JSONSerialization.data(withJSONObject: ["expiresIn": expires, "paths": paths])
        let rows: [Row] = try Self.decode(await perform(request, type: "application/json"))
        return Dictionary(rows.compactMap { row in
            guard let path = row.path, let link = row.signedURL else { return nil }
            return URL(string: SupabaseConfig.storageURL.absoluteString + link).map { (path, $0) }
        }, uniquingKeysWith: { first, _ in first })
    }

    /// Takes the files at `paths` out of a Storage bucket in one call, as supabase-js's `remove` does (a DELETE with
    /// no body is refused with a JSON content type). A refusal or no answer throws.
    func removeFiles(bucket: String, paths: [String]) async throws {
        var request = URLRequest(url: SupabaseConfig.storageURL.appendingPathComponent("object/\(bucket)"))
        request.httpMethod = "DELETE"
        request.httpBody = try JSONSerialization.data(withJSONObject: ["prefixes": paths])
        try await perform(request, type: "application/json")
    }

    /// The town's shared file `name` (`TownFiles`), when the client reads them and files.json is fresh and names it.
    func townFile(_ name: String) async -> Data? {
        guard files, mode == .live else { return nil }
        return await TownFiles.shared.file(name, send: send)
    }

    /// An edge function (`functions/v1/<function>`) given `body`, and its answer.
    @discardableResult
    func invoke(_ function: String, _ body: [String: Any]) async throws -> Data {
        var request = URLRequest(url: SupabaseConfig.url.appendingPathComponent("functions/v1/\(function)"))
        request.httpMethod = "POST"
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        return try await perform(request, type: "application/json")
    }

    /// Every call's one way out. A 401 (a token the server refused though the phone still
    /// thinks it good) tells `auth`, which refreshes it or signs out, without holding up the
    /// caller. A read open to everyone (`anon`) from someone with no login sends the publishable
    /// key alone.
    @discardableResult
    private func perform(_ request: URLRequest, type: String, anon: Bool = false) async throws -> Data {
        // Not live: nothing goes out. A read is answered here as the server would (`SampleAnswers`), and a write kept.
        if mode != .live {
            try stillOffline()
            #if DEBUG
            if let answer = try SampleAnswers.answer(request, you: try? userID) { return answer }
            #endif
            if !anon {
                try keptWrite()
                #if DEBUG
                SampleAnswers.kept(request)
                #endif
                return Data()
            }
            #if DEBUG
            if !SampleAnswers.saving { throw SupabaseError(message: "no sample answer", status: 404) }
            #endif
        }
        let token: String? = mode != .live ? nil
            : anon ? (try? await auth.validAccessToken()) : try await auth.validAccessToken()
        // A read everyone may make, answered from the town's file when it names this read (launch-ready 32).
        if files, anon, let data = await TownFiles.shared.answer(request, signedIn: token != nil, send: send) { return data }
        var request = request
        request.setValue(SupabaseConfig.publishableKey, forHTTPHeaderField: "apikey")
        if let token { request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
        request.setValue(type, forHTTPHeaderField: "Content-Type")
        let (data, response) = try await send.run(request)
        let code = response.statusCode
        guard (200..<300).contains(code) else {
            if code == 401 { Task { await auth.handleUnauthorized() } }
            throw SupabaseError(message: SupabaseHTTP.parseRestError(data) ?? "The server couldn't complete this request. Check your connection and try again. (Code \(code))", status: code)
        }
        #if DEBUG
        if mode != .live { SampleAnswers.save(request, data) }
        #endif
        return data
    }

    /// Every query key and value, percent-encoded here and nowhere else: `&`, `=` and `+` too,
    /// so a value can never end its pair or turn into a space. PostgREST's own marks
    /// (`( ) , . * :`) stay as written. nil for no query, so the URL has no "?".
    nonisolated static func encode(_ query: Query) -> String? {
        guard !query.isEmpty else { return nil }
        func escape(_ s: String) -> String { s.addingPercentEncoding(withAllowedCharacters: queryAllowed) ?? s }
        return query.map { "\(escape($0.0))=\(escape($0.1))" }.joined(separator: "&")
    }

    private nonisolated static let queryAllowed: CharacterSet = {
        var allowed = CharacterSet.urlQueryAllowed
        allowed.remove(charactersIn: "&=+")
        return allowed
    }()

    /// A PostgREST answer as `T`, snake_case keys read as camelCase.
    nonisolated static func decode<T: Decodable>(_ data: Data, as type: T.Type = T.self) throws -> T {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return try decoder.decode(type, from: data)
    }
}

extension Supabase {
    /// The app's one client: the signed-in account's token, over the network, staged as the launch's flags say.
    /// `AppSession` hands it to every model it holds (BP app codebase-health 22), so a test can hand them all a
    /// fake instead; a screen outside them reads through it too, never a client of its own (codebase-health-3 07).
    @MainActor static let app = Supabase(auth: AuthStore.shared, mode: LaunchFlags.mode, files: true)
}
