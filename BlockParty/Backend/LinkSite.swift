//
//  LinkSite.swift
//  BlockParty
//
//  Which site a link is on: Facebook, Instagram, or a website by its name. The one place the app matches a
//  host (BP app codebase-health-5 06): the News page's line, the post card's last line, the Event page's found
//  link, a Place's links, a photo's credit and Edit place's link rows all ask here.
//

import Foundation

nonisolated struct LinkSite: Sendable {
    /// The apps a post or a page can be on. The raw value is a Place link's kind (`PlaceLink.kind`).
    enum App: String, CaseIterable, Sendable {
        case facebook, instagram

        /// Its name as a line or a button says it.
        var word: String { self == .facebook ? "Facebook" : "Instagram" }

        /// The hosts that are the app, without "www." or "m.", lower case; a host under one of them
        /// ("business.facebook.com") is the app too.
        var hosts: [String] { self == .facebook ? ["facebook.com", "fb.com", "fb.me"] : ["instagram.com"] }
    }

    /// Facebook or Instagram; nil for any other website.
    let app: App?
    /// The host without "www." or "m.", its letters as written: "krewemn.com", "facebook.com". A host that is
    /// only "m." and an ending keeps it ("m.me"), and one that is only "m." or "www." is no site.
    let name: String

    /// The name without its ending, as a photo's credit and a post's last line say it: "krewemn".
    var short: String {
        guard let dot = name.lastIndex(of: "."), dot > name.startIndex else { return name }
        return String(name[..<dot])
    }

    /// nil for a link with no host: mail, a file, a bare word.
    init?(_ url: URL?) {
        var name = Self.bare(url?.host() ?? "")
        if name.lowercased().hasPrefix("m.") {
            let rest = name.dropFirst(2)
            if rest.isEmpty || rest.contains(".") { name = String(rest) }
        }
        guard !name.isEmpty else { return nil }
        let host = name.lowercased()
        app = App.allCases.first { $0.hosts.contains { host == $0 || host.hasSuffix("." + $0) } }
        self.name = name
    }

    /// A host, or an address as someone typed it, without "www." in front.
    static func bare(_ text: String) -> String {
        text.lowercased().hasPrefix("www.") ? String(text.dropFirst(4)) : text
    }
}
