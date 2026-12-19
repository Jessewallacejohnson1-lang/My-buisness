//
//  ClaimsReview.swift
//  Block Party — Claims in Jesse's Review (BP app docs/plans/business-accounts, ticket 04; the Check-in 1 mock,
//  references/claims-in-review/). Every Claim no email code proved waits at the top of the Review queue: the Place,
//  who wants to run it, which proof failed and what they typed, the Minnesota filing search, the number the Place lists
//  (one tap calls it), Approve and ×. The CLAIMS line carries the counts, and its tap opens Linked: every owner, with
//  Instagram's grey Remove (references/claims-in-review/ref/linked-instagram-remove.jpg). The server reads and decides
//  (`review_claims`, `decide_claim`, migrations `*_claims_in_review.sql` and `*_place_claims.sql`).
//

import SwiftUI

/// One waiting or linked Claim as Review reads it (`review_claims`).
struct ReviewClaim: Identifiable, Hashable, Decodable {
    let id: String
    /// "waiting" or "linked".
    let state: String
    /// "place", or "page" for an Organizer's.
    var kind = "place"
    let target: String
    /// The Place's or page's name and logo.
    let place: String?
    var logo: String? = nil
    /// The Place's listed number, its last ten digits; nil when it lists none, and on a linked Claim.
    var phone: String? = nil
    /// The full name given at sign-up (Jesse only), else the name they go by.
    let who: String?
    /// The name they typed in Find your business.
    var typed: String? = nil
    /// Which proof failed (`review_claims`): skipped, no_site, ran_out, tries, live.
    var rung: String? = nil
    /// Where the code went, when one did.
    var codeEmail: String? = nil
    /// How a link was proven: email, jesse, made.
    var proof: String? = nil
    var createdAt: String? = nil
    var decidedAt: String? = nil

    var placeName: String { place ?? "A Place" }
    var person: String { who.flatMap { $0.isEmpty ? nil : $0 } ?? "Someone" }
    var logoURL: URL? { logo.flatMap(URL.init(string:)) }

    /// "Sam Rivera wants to run it".
    var title: String { "\(person) wants to run it" }

    /// What failed, then what they typed: "Skipped the email code · typed “cedar street”", "Code to dana@… ran out".
    var proofLine: String {
        let failed: String? = switch rung {
        case "skipped": "Skipped the email code"
        case "no_site": "No email of its own"
        case "ran_out": codeEmail.map { "Code to \($0) ran out" } ?? "The code ran out"
        case "tries": codeEmail.map { "Code to \($0): 5 wrong tries" } ?? "5 wrong tries"
        case "live": codeEmail.map { "Code sent to \($0)" } ?? "A code is out"
        default: nil
        }
        let said = typed.flatMap { $0.trimmingCharacters(in: .whitespaces).isEmpty ? nil : "typed \(ReviewRow.quoted($0))" }
        return [failed, said].compactMap { $0 }.joined(separator: " · ")
    }

    /// "(320) 363-0200"; nil without ten digits.
    var phoneWords: String? {
        guard let phone, phone.count == 10, phone.allSatisfy(\.isNumber) else { return nil }
        let d = Array(phone)
        return "(\(String(d[0..<3]))) \(String(d[3..<6]))-\(String(d[6..<10]))"
    }

    var call: URL? { phoneWords == nil ? nil : phone.flatMap { URL(string: "tel:\($0)") } }

    /// The Minnesota Secretary of State's search for its name, active filings: Jesse matches the owner's name to it.
    var filing: URL? {
        var parts = URLComponents(string: "https://mblsportal.sos.mn.gov/Business/BusinessSearch")
        parts?.queryItems = [.init(name: "BusinessName", value: placeName), .init(name: "Status", value: "Active"),
                             .init(name: "Type", value: "Contains")]
        return parts?.url
    }

    /// Linked's line: "Alex Moore · email code · Dec 3".
    func linkedLine(now: Date = Date()) -> String {
        let how: String? = switch proof {
        case "email": "email code"
        case "jesse": "you approved"
        case "made": "added the page"
        default: nil
        }
        let when = DateHelpers.timestamp(decidedAt).map { ClaimsWords.day($0, now: now) }
        return [person, how, when].compactMap { $0 }.joined(separator: " · ")
    }

    /// Remove's question and what it means.
    var removeTitle: String { "Remove \(person) from \(placeName)?" }
    var removeMessage: String {
        "\(placeName) can be claimed again, but not by \(person.split(separator: " ").first.map(String.init) ?? person)."
    }
}

enum ClaimsWords {
    /// "Dec 3", or "Dec 3, 2025" another year, on the Town's clock.
    static func day(_ date: Date, now: Date) -> String {
        var style = Date.FormatStyle(locale: Locale(identifier: "en_US_POSIX"), calendar: Town.gregorian,
                                     timeZone: Town.gregorian.timeZone).month(.abbreviated).day()
        if Town.gregorian.component(.year, from: date) != Town.gregorian.component(.year, from: now) { style = style.year() }
        return date.formatted(style)
    }
}

extension ClaimAPI {
    /// Every waiting and linked Claim, for Jesse's Review (admin only).
    func review() async throws -> [ReviewClaim] {
        try Supabase.decode(await db.rpc("review_claims"))
    }

    /// Jesse's decision: linked (Approve), turned_down (×) or removed (Linked's Remove).
    func decide(_ id: String, _ state: String) async throws {
        try await db.rpc("decide_claim", ["p_claim": id, "p_state": state])
    }

    /// Your own Claims Jesse decided, or a rival's link turned down, in the bell's last 7 days, with each Place's name
    /// and logo: the hello pill says each once (`HelloItem.Claim`). An email code's link is yours already, so none.
    func decided(now: Date = Date()) async throws -> [HelloItem.Claim] {
        struct Row: Decodable { let id: String; let kind: String; let target: String; let state: String; let decidedAt: String? }
        let since = ISO8601DateFormatter().string(from: now.addingTimeInterval(-Double(HelloInbox.days) * 86_400))
        let rows: [Row] = try Supabase.decode(await db.rest("place_claims", [
            ("select", "id,kind,target,state,decided_at"), ("user_id", "eq.\(try db.userID)"),
            ("state", "in.(linked,turned_down)"), ("or", "(proof.is.null,proof.eq.jesse)"), ("decided_at", "gte.\(since)")]))
        guard !rows.isEmpty else { return [] }
        struct Named: Decodable { let entryId: String?; let id: String?; let name: String }
        let places = rows.filter { $0.kind == "place" }.map(\.target)
        let pages = rows.filter { $0.kind == "page" }.map(\.target)
        var names: [String: Named] = [:]
        if !places.isEmpty {
            let read: [Named] = try Supabase.decode(await db.rest("places", [
                ("select", "entry_id,name"), ("entry_id", "in.(\(places.joined(separator: ",")))")]))
            for n in read { if let key = n.entryId { names[key] = n } }
        }
        if !pages.isEmpty {
            let read: [Named] = try Supabase.decode(await db.rest("town_pages", [
                ("select", "id,name"), ("id", "in.(\(pages.joined(separator: ",")))")]))
            for n in read { if let key = n.id { names[key] = n } }
        }
        var claims: [HelloItem.Claim] = []
        for row in rows {
            guard let named = names[row.target] else { continue }
            // Its mark by the one rule, as its Town card shows it, not the map pin (codebase-health-4 01).
            let mark = try? await Self.mark(db, kind: row.kind, target: row.target)
            claims.append(HelloItem.Claim(id: row.id, entry: row.kind == "place" ? row.target : nil, place: named.name,
                                          logo: mark?.url, linked: row.state == "linked",
                                          at: DateHelpers.timestamp(row.decidedAt) ?? now, photo: mark?.kind == .photo))
        }
        return claims
    }
}

extension ClaimAPI {
    /// Your Add your business request, turned down in the bell's last 7 days, with why (business-accounts 21): only
    /// your newest, so one you sent again after it says nothing.
    func turnedDown(now: Date = Date()) async throws -> [HelloItem.Request] {
        struct Row: Decodable { let id: String; let name: String; let state: String; let note: String?; let decidedAt: String? }
        let rows: [Row] = try Supabase.decode(await db.rest("place_proposals", [
            ("select", "id,name,state,note,decided_at"), ("user_id", "eq.\(try db.userID)"),
            ("order", "created_at.desc"), ("limit", "1")]))
        guard let row = rows.first, row.state == "declined", let at = DateHelpers.timestamp(row.decidedAt),
              now.timeIntervalSince(at) < Double(HelloInbox.days) * 86_400 else { return [] }
        return [HelloItem.Request(id: row.id, name: row.name, why: Self.why(row.note), at: at)]
    }

    /// A turn-down's note in the owner's words: the server's own notes (`decide_proposal`, `publish_ask`) as the setup
    /// says them; an agent's or the AI check's as written.
    static func why(_ note: String?) -> String? {
        guard let note = note?.trimmingCharacters(in: .whitespacesAndNewlines), !note.isEmpty else { return nil }
        return switch note {
        case "already here": "It's already in Block Party."
        case "someone runs it": "This business already has an owner."
        case "the owner runs another page": "You already run a business page."
        case "the owner was turned down there": "We couldn't confirm you run it."
        case "the owner has another Claim waiting": "You already have a request waiting."
        default: note
        }
    }
}

/// The CLAIMS line: the label at the left, "2 waiting · 4 linked ›" at the right, which opens Linked.
struct ClaimsLabel: View {
    let waiting: Int
    let linked: Int
    let open: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            ModerationSectionLabel(text: "Claims")
            Spacer(minLength: 0)
            Button(action: open) {
                HStack(spacing: 2) {
                    Text("\(Text("\(waiting)").font(.sansSemibold(15))) waiting · \(Text("\(linked)").font(.sansSemibold(15))) linked")
                        .font(.sans(15)).foregroundStyle(Hue.ink)
                    Image(systemName: "chevron.right").font(.sans(12)).foregroundStyle(Hue.inkSecondary)
                }
                .padding(.horizontal, 6)
                .frame(height: ReviewMetric.tap)
                .contentShape(Rectangle())
            }
            .buttonStyle(.press(.dim))
            .padding(.trailing, 10)
            // The label's own 14 pt top: the counts sit on its line.
            .padding(.top, 14 - (ReviewMetric.tap - 20) / 2)
            .padding(.bottom, -(ReviewMetric.tap - 20) / 2 + 6)
            .accessibilityLabel("\(waiting) waiting, \(linked) linked")
            .accessibilityHint("Opens Linked")
        }
    }
}

/// Every linked owner, newest first: the Friends list's rows (76 pt apart, Instagram's 60 pt picture) and the Follow
/// family's grey 32 pt Remove, which asks once in Apple's dialog.
struct LinkedClaimsPage: View {
    @ObservedObject var model: ModerationModel
    let api: CommunityAPI
    @State private var asking: ReviewClaim?

    var body: some View {
        ScrollView(showsIndicators: false) {
            LazyVStack(spacing: 0) {
                if model.linked.isEmpty {
                    Text("Nobody runs a page yet.").font(.sans(15)).foregroundStyle(Hue.inkSecondary)
                        .frame(maxWidth: .infinity).padding(.top, 60)
                }
                ForEach(model.linked) { claim in
                    row(claim).transition(.move(edge: .leading).combined(with: .opacity))
                }
            }
            .padding(.vertical, 8)
        }
        .background(Hue.paper)
        .navigationTitle("Linked")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func row(_ claim: ReviewClaim) -> some View {
        HStack(spacing: LinkedMetric.gap) {
            LogoDisc(logo: claim.logoURL, initial: String(claim.placeName.prefix(1)), logoSide: LinkedMetric.logo,
                     letter: .display(26))
                .frame(width: LinkedMetric.face, height: LinkedMetric.face)
                .overlay(Circle().strokeBorder(Hue.ink.opacity(0.16), lineWidth: 0.5))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(claim.placeName).font(.sansSemibold(16)).foregroundStyle(Hue.ink).lineLimit(1)
                // Two lines at most, so the date is never cut.
                Text(claim.linkedLine()).font(.sans(14)).foregroundStyle(Hue.inkSecondary).lineLimit(2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            Button { Haptics.light(); asking = claim } label: {
                Text("Remove").font(.displaySemi(14)).foregroundStyle(Hue.ink)
                    .padding(.horizontal, FollowMetric.rowPad)
                    .frame(height: FollowMetric.rowHeight)
                    .background(Hue.fill, in: RoundedRectangle(cornerRadius: LinkedMetric.removeCorner, style: .continuous))
                    .contentShape(TapArea())
            }
            .buttonStyle(.press(.squish))
            .accessibilityLabel("Remove \(claim.person) from \(claim.placeName)")
            // On the button itself, so iOS 26 points the dialog at the row it is about.
            .confirmationDialog(claim.removeTitle, isPresented: Binding(get: { asking == claim },
                                                                        set: { if !$0 { asking = nil } }),
                                titleVisibility: .visible) {
                Button("Remove", role: .destructive) { Task { await model.removeClaim(api, claim) } }
            } message: {
                Text(claim.removeMessage)
            }
        }
        .padding(.horizontal, ReviewMetric.side)
        .frame(height: LinkedMetric.row)
        .turnBackShake(failures: model.rollbacks[claim.id, default: 0], shakes: true)
    }
}

/// Instagram's followers list (references/claims-in-review/ref/linked-instagram-remove.jpg) at the Friends list's
/// spacing; the grey Remove's 8 pt corners as the mock's.
enum LinkedMetric {
    static let row: CGFloat = 76
    static let face: CGFloat = 60
    static let logo: CGFloat = 50
    static let gap: CGFloat = 12
    static let removeCorner: CGFloat = 8
}
