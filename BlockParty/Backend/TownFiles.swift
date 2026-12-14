//
//  TownFiles.swift
//  BlockParty
//
//  The reads that are the same for everyone, as files on Supabase's CDN (BP app launch-ready 32: the 25-person load
//  test ran the database out of room). The town-files edge function sends each read in its requests.json once every
//  5 minutes as someone signed out, keeps each answer as a file, and names them in files.json. A read files.json names
//  exactly (method, path, query and body) is answered from its file when files.json is under 15 minutes old and the
//  reader is signed out, or the read answers everyone the same (`everyone`). Anything else, or a file that can't be
//  read, goes to the database as before: the rules stay the database's, a file is only what it answered.
//

import Foundation

final class TownFiles {
    static let shared = TownFiles()

    /// One read files.json names, and its file.
    nonisolated struct Entry {
        let file: String
        let method: String
        let path: String
        let query: String?
        let body: NSObject?
        let everyone: Bool
    }

    /// A files.json older than this is a job that stopped: every read goes to the database.
    nonisolated static let maxAge: TimeInterval = 15 * 60
    /// files.json is read again after this, never once per read.
    nonisolated static let reread: TimeInterval = 60

    private var entries: [Entry] = []
    private var builtAt: Date?
    private var readAt: Date?
    private var reading: Task<Void, Never>?

    /// Where the town's file `name` is read: Storage's public link, which the CDN answers.
    nonisolated static func link(_ name: String) -> URL {
        SupabaseConfig.storageURL.appendingPathComponent("object/public/town-files/\(Town.slug)/\(name)")
    }

    /// The file answering `request`, when files.json names it and it may answer this reader; nil sends it to the
    /// database.
    func answer(_ request: URLRequest, signedIn: Bool, send: Supabase.Send, now: Date = .now) async -> Data? {
        guard let key = Self.key(request) else { return nil }
        await read(send: send, now: now)
        guard fresh(now), let entry = entries.first(where: { Self.matches($0, key) }), entry.everyone || !signedIn
        else { return nil }
        return await fetch(entry.file, send: send)
    }

    /// The file `name` itself, when files.json is fresh and names it (the calendar's, under a signed-in reader's own
    /// parts: `CommunityAPI.mergedCalendar`).
    func file(_ name: String, send: Supabase.Send, now: Date = .now) async -> Data? {
        await read(send: send, now: now)
        guard fresh(now), entries.contains(where: { $0.file == name }) else { return nil }
        return await fetch(name, send: send)
    }

    /// A test's clean start.
    func forget() {
        entries = []
        builtAt = nil
        readAt = nil
        reading = nil
    }

    private func fresh(_ now: Date) -> Bool {
        builtAt.map { now.timeIntervalSince($0) < Self.maxAge } ?? false
    }

    /// files.json, at most once a minute however many reads ask at once. One that can't be read waits its minute too,
    /// and leaves every read to the database.
    private func read(send: Supabase.Send, now: Date) async {
        if let readAt, now.timeIntervalSince(readAt) < Self.reread { return }
        if let reading { return await reading.value }
        let task = Task {
            let data = await fetch("files.json", send: send)
            let manifest = data.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] }
            entries = (manifest?["files"] as? [[String: Any]] ?? []).compactMap(Self.entry)
            builtAt = (manifest?["built_at"] as? String).flatMap(DateHelpers.timestamp)
            readAt = now
            reading = nil
        }
        reading = task
        await task.value
    }

    private func fetch(_ name: String, send: Supabase.Send) async -> Data? {
        guard let (data, response) = try? await send.run(URLRequest(url: Self.link(name))),
              response.statusCode == 200 else { return nil }
        return data
    }

    nonisolated private static func entry(_ row: [String: Any]) -> Entry? {
        guard let file = row["file"] as? String, let method = row["method"] as? String,
              let path = row["path"] as? String else { return nil }
        return Entry(file: file, method: method, path: path, query: row["query"] as? String,
                     body: row["body"] as? NSObject, everyone: row["everyone"] as? Bool ?? false)
    }

    /// What tells one read from another: its method, its path after `/rest/v1/`, its encoded query, and its body as
    /// JSON (two bodies match whatever order their keys were written in). nil for anything but a PostgREST read.
    nonisolated static func key(_ request: URLRequest) -> (method: String, path: String, query: String?, body: NSObject?)? {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let start = parts.path.range(of: "/rest/v1/") else { return nil }
        let body = request.httpBody.flatMap { try? JSONSerialization.jsonObject(with: $0) as? NSObject }
        return (request.httpMethod ?? "GET", String(parts.path[start.upperBound...]), parts.percentEncodedQuery, body)
    }

    nonisolated static func matches(_ entry: Entry, _ key: (method: String, path: String, query: String?, body: NSObject?)) -> Bool {
        guard entry.method == key.method, entry.path == key.path, entry.query == key.query else { return false }
        switch (entry.body, key.body) {
        case (nil, nil): return true
        case let (a?, b?): return a.isEqual(b)
        default: return false
        }
    }
}
