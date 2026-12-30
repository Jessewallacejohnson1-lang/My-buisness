//
//  ProfileSite.swift
//  Block Party — the three links a Profile holds (BP app you-tab 19): Instagram, Facebook, LinkedIn, in the order Edit
//  profile and the Profile show them. Typed or pasted, each is kept in its site's own shape, which the database checks
//  too. Anyone who can open the Profile sees them; under 18, only friends (`get_profile`).
//

import Foundation

nonisolated enum ProfileSite: String, CaseIterable, Sendable {
    case instagram, facebook, linkedin

    var word: String {
        switch self {
        case .instagram: "Instagram"
        case .facebook: "Facebook"
        case .linkedin: "LinkedIn"
        }
    }

    /// The site's own logo file, unchanged.
    var logo: String {
        switch self {
        case .instagram: "InstagramGlyph"
        case .facebook: "FacebookLogo"
        case .linkedin: "LinkedInBug"
        }
    }

    var column: String { rawValue + "_url" }

    /// Why a box didn't take what was typed.
    var refusal: String { "That's not \(self == .instagram ? "an" : "a") \(word) profile link." }

    /// The profile link in what was typed or pasted, share words around it and all; nil for anything else, such as a
    /// post, a group or another site.
    func link(_ typed: String) -> URL? {
        switch self {
        case .instagram: Self.instagram(typed)
        case .facebook: Self.addresses(in: typed).lazy.compactMap(Self.facebook).first
        case .linkedin: LinkedIn.profileLink(typed)
        }
    }

    /// Every web address in a text, then the whole text as one, typed without its "https://".
    static func addresses(in typed: String) -> [URL] {
        let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue)
        let found = (detector?.matches(in: typed, range: NSRange(typed.startIndex..., in: typed)) ?? []).compactMap(\.url)
        return found + [URL(string: "https://" + typed.trimmingCharacters(in: .whitespacesAndNewlines))].compactMap { $0 }
    }

    // MARK: Instagram

    /// `https://www.instagram.com/<name>/`, from its link, "@ana.lee" or "ana.lee".
    private static func instagram(_ typed: String) -> URL? {
        let text = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        // A bare website is not a name; with the "@" it is what they mean.
        if text.hasPrefix("@") { return instagram(name: String(text.dropFirst())) }
        let website = text.lowercased().hasPrefix("www.") || [".com", ".org", ".net", ".edu"].contains { text.lowercased().hasSuffix($0) }
        if !website, let link = instagram(name: text) { return link }
        for url in addresses(in: typed) where LinkSite(url)?.app == .instagram {
            let parts = url.pathComponents.filter { $0 != "/" }
            if parts.count == 1, let link = instagram(name: parts[0]) { return link }
        }
        return nil
    }

    private static func instagram(name: String) -> URL? {
        let name = name.lowercased()
        guard name.wholeMatch(of: /[a-z0-9._]{1,30}/) != nil,
              !["p", "reel", "reels", "stories", "explore", "accounts", "direct", "share", "tv"].contains(name) else { return nil }
        return URL(string: "https://www.instagram.com/\(name)/")
    }

    // MARK: Facebook

    /// Facebook's three kinds of profile link: a name, a number for someone who never chose a name, and the short one its
    /// app's Copy link gives.
    private static func facebook(_ url: URL) -> URL? {
        guard LinkSite(url)?.app == .facebook, url.host()?.lowercased().hasSuffix("fb.me") == false else { return nil }
        let parts = url.pathComponents.filter { $0 != "/" }
        guard let first = parts.first else { return nil }
        func numbered(_ id: String?) -> URL? {
            guard let id, id.wholeMatch(of: /[0-9]{5,20}/) != nil else { return nil }
            return URL(string: "https://www.facebook.com/profile.php?id=\(id)")
        }
        switch first.lowercased() {
        case "profile.php":
            return numbered(URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first { $0.name == "id" }?.value)
        case "people":
            return numbered(parts.count >= 3 ? parts[2] : nil)
        case "share":
            // "share/p/…", "share/g/…" are a post and a group.
            guard parts.count == 2, parts[1].wholeMatch(of: /[A-Za-z0-9]{6,40}/) != nil else { return nil }
            return URL(string: "https://www.facebook.com/share/\(parts[1])/")
        case "groups", "events", "pages", "watch", "marketplace", "login", "stories", "reel", "photo", "hashtag", "me",
             "friends", "messages", "home", "notifications", "settings", "search", "gaming", "bookmarks", "help":
            return nil
        default:
            guard parts.count == 1, !first.hasSuffix(".php"), first.wholeMatch(of: /[A-Za-z0-9.\-]{3,100}/) != nil else { return nil }
            return URL(string: "https://www.facebook.com/\(first)/")
        }
    }

    // MARK: Reading

    /// A row's three columns as its links.
    static func links(instagram: String?, facebook: String?, linkedin: String?) -> [ProfileSite: URL] {
        [.instagram: instagram, .facebook: facebook, .linkedin: linkedin].compactMapValues { $0.flatMap(URL.init(string:)) }
    }
}
