//
//  LinkedIn.swift
//  Block Party — a neighbour's LinkedIn profile link (BP app friends 10). LinkedIn gives new apps no
//  profile link, so the link is pasted: Open LinkedIn opens your own page there, you copy its link,
//  and Apple's Paste button brings it back. Only neighbours who also picked Business & networking see
//  it (`get_profile`). Never asked in a pop-up: your Profile offers it in a row (BP app onboarding-fixes 08).
//

import Foundation

enum LinkedIn {
    /// The Interest that offers it and shows it (`Interests.swift`).
    static let interest = "networking"
    /// Your own page in LinkedIn's app, or its site when the app isn't on the phone.
    static let ownPage = URL(string: "https://www.linkedin.com/in/me/")!

    /// A profile link out of whatever was pasted ("Check out my profile https://ca.linkedin.com/in/ana?utm=…"),
    /// in the one shape the server keeps: `https://www.linkedin.com/in/<name>/`. Nil for anything else: a
    /// company page, another site, or `/in/me/`, which opens whoever taps it on their own page.
    static func profileLink(_ pasted: String) -> URL? {
        let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue)
        let range = NSRange(pasted.startIndex..., in: pasted)
        let found = (detector?.matches(in: pasted, range: range) ?? []).compactMap(\.url)
        for url in found + [URL(string: "https://" + pasted.trimmingCharacters(in: .whitespacesAndNewlines))].compactMap({ $0 }) {
            guard let host = url.host()?.lowercased(),
                  host == "linkedin.com" || host.hasSuffix(".linkedin.com") else { continue }
            let parts = url.pathComponents.filter { $0 != "/" }
            guard parts.count >= 2, parts[0].lowercased() == "in" else { continue }
            // Percent-encoded as the server's check reads it (a non-Latin name comes decoded from `pathComponents`).
            guard let name = parts[1].addingPercentEncoding(withAllowedCharacters: allowed),
                  name.count >= 3, name.count <= 900, name.lowercased() != "me" else { continue }
            return URL(string: "https://www.linkedin.com/in/\(name)/")
        }
        return nil
    }

    private static let allowed = CharacterSet(charactersIn:
        "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_-")

    // MARK: Add your LinkedIn, on your own Profile

    /// Going to this many Business & networking Events, past or coming, offers it as the pick does (Jesse,
    /// 2026-12-16: "yes" to 2).
    static let eventsToOffer = 2

    /// Whether LinkedIn is yours to add: you picked Business & networking, or went to `eventsToOffer` of its Events
    /// (BP app onboarding-fixes 08). Your Profile's row and Edit profile's both follow it.
    static func offered(picked: [String], networkingGoing: Int) -> Bool {
        picked.contains(interest) || networkingGoing >= eventsToOffer
    }

    /// Your Profile's Add your LinkedIn row: a real account it is offered to, with no link, that never tapped its ✕.
    static func showsRow(offered: Bool, link: String?, realAccount: Bool, hidden: Bool) -> Bool {
        realAccount && offered && link == nil && !hidden
    }

    /// The row's ✕ was tapped for this account on this phone: it never comes back.
    static func hidden(_ user: String?, _ phone: UserDefaults = .standard) -> Bool {
        phone.bool(forKey: key(user))
    }

    static func hide(_ user: String?, _ phone: UserDefaults = .standard) {
        phone.set(true, forKey: key(user))
    }

    private static func key(_ user: String?) -> String { "linkedinRowHidden.\(user?.lowercased() ?? "none")" }
}
