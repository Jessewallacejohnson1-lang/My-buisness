//
//  NeighborSearch.swift
//  Block Party — finding a neighbour by name (BP app docs/plans/friends, ticket 02). The
//  Friends page's search and Search's People section each hold one. Only a real account
//  asks the server (`search_neighbors`); an Anonymous one is asked to log in instead.
//

import SwiftUI

/// A neighbour as search and their page show them: never Anonymous, always named. Encodable so
/// the hello pill's memory keeps one (hello-drop 05).
struct Neighbor: Identifiable, Hashable, Codable {
    /// Where the two of you stand, as the server last said (ticket 03). `blocked` is only ever
    /// yours on them (ticket 04): theirs on you reads as nobody at all.
    enum Relation: String, Codable, Hashable {
        case stranger = "none", sent, received, friends, blocked
    }

    let userId: String
    let displayName: String
    let avatarUrl: String?
    /// When they became a neighbour, as the server stores it.
    let since: String?
    var relation: Relation
    var mutualFriends: Int
    /// When you became friends, as the server stores it; nil when you aren't (ticket 04).
    var friendsSince: String? = nil
    /// An approved group you're both in, on a People you may know card (daily-tab 22).
    var sharedGroup: String? = nil
    /// True when the only reason for a People you may know card is that they joined lately (BP app first-look 03).
    var newNeighbor: Bool? = nil
    /// True when you both keep Going to the same kind of Event (BP app town-feed 91). Never says which.
    var similarEvents: Bool? = nil
    var id: String { userId }

    /// "Sam" of "Sam Rivera", for the friend sheet's words.
    var firstName: String { displayName.split(separator: " ").first.map(String.init) ?? displayName }

    /// "Neighbor since October 2026", as the neighbour's own Profile says it.
    var sinceLine: String? { ProfileModel.since(from: since).map { "Neighbor since \($0)" } }

    /// `suggest-reason`: "1 mutual friend", "4 mutual friends", nothing at none.
    var mutualLine: String? {
        mutualFriends == 0 ? nil : mutualFriends == 1 ? "1 mutual friend" : "\(mutualFriends) mutual friends"
    }

    /// A suggestion's reason (`suggest-reason`): the friends you share, else the group you're both
    /// in, else "Similar interests" for an adult who keeps Going to the same kind of Event (BP app
    /// town-feed 91; never which Events), else "New in St. Joseph" for a neighbour who joined lately
    /// (BP app first-look 03), else Instagram's "Suggested for you" (`suggest-header`) for someone who
    /// follows you, which is never said.
    var suggestLine: String {
        mutualLine ?? sharedGroup.map { "Both in \($0)" }
            ?? (similarEvents == true ? "Similar interests" : nil)
            ?? (newNeighbor == true ? "New in \(Town.everyday)" : "Suggested for you")
    }

    /// Search's people (search-helpful 08): your friends first, then the most friends you share, else the server's
    /// order (A to Z), as Instagram leads with the people you know.
    static func friendsFirst(_ people: [Neighbor]) -> [Neighbor] {
        people.enumerated().sorted { a, b in
            let rank = { (n: Neighbor) in n.relation == .friends ? 0 : 1 }
            return (rank(a.element), -a.element.mutualFriends, a.offset) < (rank(b.element), -b.element.mutualFriends, b.offset)
        }.map(\.element)
    }
}

@MainActor @Observable
final class NeighborSearch {
    enum State: Equatable {
        /// Nothing typed.
        case idle
        /// Asking, with nothing found yet for these words.
        case loading
        case found([Neighbor])
        case none
        /// The ask failed (offline); the next keystroke asks again.
        case failed

        /// Something to list: people, or the line saying the ask failed.
        var hasRows: Bool {
            switch self {
            case .found, .failed: true
            default: false
            }
        }
    }

    private(set) var state = State.idle

    /// How long typing pauses before the server is asked. (guessed)
    static let pause: Duration = .milliseconds(250)

    private let find: (String) async throws -> [Neighbor]
    private let hasAccount: () -> Bool
    @ObservationIgnored private var asking: Task<Void, Never>?

    init(find: @escaping (String) async throws -> [Neighbor], hasAccount: @escaping () -> Bool) {
        self.find = find
        self.hasAccount = hasAccount
    }

    /// Asks Supabase through the app's one client; under DEBUG `-town-samples` the sample neighbours answer
    /// instead, and under `-town-offline` every ask fails, as the client says.
    /// A view's stored property makes one, so `.app` is read here and not as a default argument, which Swift reads
    /// off the main actor.
    convenience init() { self.init(supabase: .app) }

    convenience init(supabase: Supabase) {
        // No session is no account either: offline at first launch, or a failed one. Not live, nothing needs one.
        self.init(find: { try await CommunityAPI(supabase).searchNeighbors($0) },
                  hasAccount: { supabase.mode != .live || supabase.auth.hasAccount })
    }

    /// The words typed so far. Results for older words never land over newer ones.
    func search(_ words: String) {
        asking?.cancel()
        // Only a real account finds anyone: a DEBUG run with none asks nothing.
        guard hasAccount() else { state = .idle; return }
        let words = words.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !words.isEmpty else { state = .idle; return }
        // What was found, or that nothing was, stays up while the next words are asked
        // about, as iOS search does, so it doesn't blink on every letter.
        switch state {
        case .found, .none: break
        default: state = .loading
        }
        asking = Task { [find] in
            try? await Task.sleep(for: Self.pause)
            guard !Task.isCancelled else { return }
            do {
                let people = try await find(words)
                guard !Task.isCancelled else { return }
                state = people.isEmpty ? .none : .found(people)
            } catch {
                if !Task.isCancelled { state = .failed }
            }
        }
    }

    #if DEBUG
    /// The sample neighbours (`Neighbor.samples`), matched as `search_neighbors` matches: the
    /// name, or a later word, starts with the words (`SampleAnswers`).
    static func samples(matching words: String) -> [Neighbor] {
        let words = words.lowercased()
        return Neighbor.samples.filter { n in
            guard n.relation != .blocked else { return false }
            let name = n.displayName.lowercased()
            return name.hasPrefix(words) || name.split(separator: " ").contains { $0.hasPrefix(words) }
        }
    }
    #endif
}

extension Neighbor {
    #if DEBUG
    /// INVENTED, for `-town-samples`: neighbours on bundled town photos (one without a photo),
    /// two asking you, three friends, one you asked, two you blocked.
    static let samples: [Neighbor] = [
        ("Sam Rivera", "centennial-park", Relation.friends, 1), ("Sarah Lindgren", "farmers-market", .received, 2),
        ("Ana Samuels", "saint-bens", .stranger, 1), ("Marlene Ostendorf", "memorial-park", .friends, 3),
        ("Hal Pedersen", nil, .stranger, 2), ("Heidi Vue", "sju-arboretum-trail", .sent, 0),
        ("Junie Okonkwo", "millstream-arts-festival", .received, 0), ("Dale Brunner", "wobegon-trail", .friends, 0),
        ("Hank Feldner", "downtown", .blocked, 0), ("Tess Marrow", "rocktoberfest", .blocked, 0),
    ].map { name, photo, relation, mutual in
        Neighbor(userId: "sample:\(name)", displayName: name,
                 avatarUrl: photo.flatMap { Bundle.main.url(forResource: $0, withExtension: "jpg")?.absoluteString },
                 since: "2026-03-02T10:00:00Z", relation: relation, mutualFriends: mutual,
                 friendsSince: relation == .friends ? "2026-08-14T18:00:00Z" : nil)
    }

    /// INVENTED, for `-town-samples`: People you may know, strongest first, as the server orders
    /// them: shared friends, then a group, then someone who follows you (no photo), then someone who keeps
    /// Going to the same kind of Event (town-feed 91).
    static let sampleSuggestions: [Neighbor] = [
        ("Kim Thao", "farmers-market", 4, nil, false), ("Hal Pedersen", "memorial-park", 2, nil, false),
        ("Ana Samuels", "saint-bens", 1, nil, false), ("Joe Brandt", "downtown", 0, "Lions Club", false),
        ("Liv Norberg", nil, 0, nil, false), ("Mae Olson", "millstream-arts-festival", 0, nil, true),
    ].map { name, photo, mutual, group, similar in
        Neighbor(userId: "sample:suggest:\(name)", displayName: name,
                 avatarUrl: photo.flatMap { Bundle.main.url(forResource: $0, withExtension: "jpg")?.absoluteString },
                 since: "2026-05-11T10:00:00Z", relation: .stranger, mutualFriends: mutual, sharedGroup: group,
                 similarEvents: similar ? true : nil)
    }
    #else
    static let samples: [Neighbor] = []
    static let sampleSuggestions: [Neighbor] = []
    #endif
}
