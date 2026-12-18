//
//  PhotoCredit.swift
//  Block Party — the ONE photo credit treatment, shared by every place a credited
//  photo is rendered (the feed hero, the Event page, business and group pages).
//
//  It lives in one file on purpose: the credit is an obligation, not decoration, so
//  it must never fork into a second, weaker treatment. It previously had — a 9pt
//  white-on-40%-black chip shipped on the feed hero while this component was being
//  rewritten to abandon exactly that chip as illegible; promoting it here closes that
//  gap so there is only one credit in the app.
//
//  On a page (the Event page, a business's, a group's) a saved place photo's credit is also
//  where Report photo lives: a tap opens Apple's menu with it (BP app place-photos 06, Jesse,
//  2026-10-19), and the neighbour's own mail app opens on an email to Block Party.
//

import SwiftUI

/// The photo credit, sized to be READ rather than merely
/// present. It has to survive the smallest photo box in the app — the 232x132
/// "Happening this week" shelf card — where the previous 9pt white-on-40%-black
/// chip scanned as a smudge in the corner.
///
/// What makes it deliberate at that size: 10pt medium (the smallest weight/size pair
/// in the type scale that still holds a serif-free name), a hair of tracking, a
/// darker and slightly taller capsule so it reads as a caption chip instead of a
/// stray mark, and a soft drop shadow so it separates from a busy photograph rather
/// than dissolving into one. It is never suppressed — a credited photo carries its
/// credit wherever the image appears, so there is no "too small to bother"
/// case; if the photo is on screen, so is its credit. Callers must therefore only
/// place it over a photo that is actually shown (a `.success` phase), never over a
/// loading/failed placeholder.
struct PhotoCredit: View {
    let names: [String]
    /// A saved place photo's report: the chip opens Apple's menu with Report photo.
    var report: PhotoReport? = nil
    /// Whether VoiceOver reads the credit here. A carousel of two or more already says it
    /// with the photo's number, and the credit is read once.
    var spoken = true

    @Environment(\.openURL) private var openURL

    /// Type + chip metrics, kept together so the credit stays one considered object.
    private static let fontSize: CGFloat = 10
    private static let tracking: CGFloat = 0.2
    private static let insetH: CGFloat = 5
    private static let insetV: CGFloat = 2.5
    /// How far the credit's chip sits in from the photo's edge. The event page lines its
    /// counter up against it.
    static let edgeInset: CGFloat = 9
    private static let scrimOpacity: Double = 0.46

    private var credit: String { names.joined(separator: ", ") }

    var body: some View {
        if names.isEmpty {
            EmptyView()
        } else if let report {
            Menu {
                Section(credit.contains(" · ") ? "Photo by \(credit)" : "Photo from \(credit)") {
                    Button(role: .destructive) { openURL(report.mail) } label: {
                        Label("Report photo", systemImage: "exclamationmark.bubble")
                    }
                }
            } label: {
                // 44 pt tall to the touch; the overlays pin it bottom left, so the chip stays put.
                chip.frame(minHeight: 44, alignment: .bottomLeading).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Report photo")
            .accessibilityValue(spoken ? "Photo by \(credit)" : "")
            .accessibilityInputLabels([Text("Report photo"), Text(credit)])
        } else {
            chip
                .allowsHitTesting(false)
                .accessibilityLabel("Photo by \(credit)")
                .accessibilityHidden(!spoken)
        }
    }

    /// The chip, with the edge inset round it (which a report's tap takes in too).
    private var chip: some View {
        Text(credit)
            .lineLimit(1)
            .creditChip()
            .padding(Self.edgeInset)
    }

    /// The chip's look, which Apple's Weather mark shares on a photo Event page (inside-cards 42).
    fileprivate struct Chip: ViewModifier {
        func body(content: Content) -> some View {
            content
                .font(.sansMedium(PhotoCredit.fontSize))
                .tracking(PhotoCredit.tracking)
                .foregroundStyle(.white)
                .padding(.horizontal, PhotoCredit.insetH)
                .padding(.vertical, PhotoCredit.insetV)
                .background(.black.opacity(PhotoCredit.scrimOpacity), in: Capsule())
                .shadow(color: .black.opacity(0.25), radius: 4, y: 1)
        }
    }
}

extension View {
    /// The photo credit's chip: white SF Medium 10 on black 46% in a capsule.
    func creditChip() -> some View { modifier(PhotoCredit.Chip()) }
}

/// The Terms and Privacy Policy on the website (launch-ready 02), opened from the Welcome and Settings. `.html`:
/// the site has no clean URLs, and neither path is one of the app's own links.
enum Legal {
    static let terms = URL(string: "https://blockpartymn.com/terms.html")!
    static let privacy = URL(string: "https://blockpartymn.com/privacy.html")!
    /// Who took each outside photo the app ships, as its licence asks (launch-ready 08).
    static let credits = URL(string: "https://blockpartymn.com/credits.html")!
    static let contact = URL(string: "mailto:\(PhotoReport.address)")!
}

/// A saved place photo someone wants taken down (BP app place-photos 06): an owner asking for
/// their photo, or a neighbour who spots the wrong place's. Email, not a table (Jesse,
/// 2026-10-18): it names the place and the exact photo, and the place-photos skill's retire
/// step takes it from there.
struct PhotoReport: Hashable {
    let place: String?
    let photo: URL

    /// The app's one contact address, Jesse's (launch-ready 02).
    static let address = "blockparty.mn.app@gmail.com"

    /// The draft the neighbour's own mail app opens, Gmail included.
    var mail: URL {
        Self.mail(subject: place.map { "Photo of \($0)" } ?? "A photo on BlockParty",
                  body: "Please take this photo off BlockParty:\n\(photo.absoluteString)")
    }

    /// A place's ••• "Report a wrong detail" (BP app place-pages 11): the same email, naming the place, for the
    /// neighbour to say what's wrong.
    static func wrongDetail(place: String) -> URL {
        mail(subject: "Wrong detail on \(place)", body: "What's wrong on \(place)'s page:\n")
    }

    /// A claimed place's ••• "Report the owner" (BP app business-accounts 04): the same email, for whoever says the
    /// page's owner isn't who runs it.
    static func wrongOwner(place: String) -> URL {
        mail(subject: "Wrong owner on \(place)", body: "The person running \(place)'s page isn't its owner:\n")
    }

    static func mail(subject: String, body: String) -> URL {
        // "&" "=" "+" stay legal in a query, so a place called "Flour & Flower" would split
        // its subject: encode them too.
        let allowed = CharacterSet.urlQueryAllowed.subtracting(CharacterSet(charactersIn: "&=+?#"))
        var parts = URLComponents()
        parts.scheme = "mailto"
        parts.path = address
        parts.percentEncodedQueryItems = [("subject", subject), ("body", body)]
            .map { URLQueryItem(name: $0, value: $1.addingPercentEncoding(withAllowedCharacters: allowed)) }
        // ponytail: no mail app at all (Mail deleted, no default) and the tap does nothing;
        // copy the address as a fallback if anyone hits it.
        return parts.url ?? URL(string: "mailto:\(address)")!
    }
}
