//
//  LinkedIn.swift
//  Block Party — a neighbour's LinkedIn profile link (BP app friends 10). LinkedIn gives new apps no
//  profile link, so the link is pasted: Open LinkedIn opens your own page there, you copy its link,
//  and Apple's Paste button brings it back. Only neighbours who also picked Business & networking see
//  it (`get_profile`).
//

import Foundation

enum LinkedIn {
    /// The Interest that asks for it and shows it (`Interests.swift`).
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

    // MARK: Asked once

    /// The card has shown for this account on this phone: it never comes back by itself.
    static func asked(_ user: String?, _ phone: UserDefaults = .standard) -> Bool {
        phone.bool(forKey: key(user))
    }

    static func markAsked(_ user: String?, _ phone: UserDefaults = .standard) {
        phone.set(true, forKey: key(user))
    }

    private static func key(_ user: String?) -> String { "linkedinAsked.\(user?.lowercased() ?? "none")" }

    /// Whether the card comes up: a real account that picked the Interest, has no link and was never asked.
    static func shouldAsk(picked: [String], link: String?, realAccount: Bool, asked: Bool) -> Bool {
        realAccount && picked.contains(interest) && link == nil && !asked
    }
}
