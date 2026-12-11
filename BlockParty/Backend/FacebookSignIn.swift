//
//  FacebookSignIn.swift
//  Block Party — Continue with Facebook (BP app friends 09): Supabase's own Facebook page in Apple's web sign-in sheet,
//  with PKCE. No Meta SDK, and the app secret stays on the server: Supabase swaps Facebook's code itself and hands
//  back a session carrying Facebook's access token (`provider_token`). That token fills the name, photo, birthday and
//  gender steps, and asks the server which Facebook friends are already here. It lives in memory only.
//

import AuthenticationServices
import CryptoKit
import UIKit

/// One ask of Supabase's Facebook page. Its verifier is its own, so nothing else's answer counts.
nonisolated struct FacebookSignIn {
    /// Meta's review (and business verification) must pass before the public gets friends, birthday and gender; until
    /// then it shows only under DEBUG `-facebook-sign-in`, for the Meta app's testers (Jesse, 2026-12-11, friends 09
    /// Check-in 1). Flip to true once Meta approves.
    private static let metaApproved = false
    static var isOn: Bool { metaApproved || LaunchFlags.has(.facebookSignIn) }

    /// Where Supabase sends the sheet back to. Only Apple's sheet listens, so it needs no entry in Info.plist.
    static let scheme = "blockparty"
    static let redirect = scheme + "://auth-callback"
    /// What the steps fill in, and the friends list.
    static let scopes = "email user_friends user_birthday user_gender"

    var verifier = GoogleSignIn.random()

    private var challenge: String { GoogleSignIn.base64url(Data(SHA256.hash(data: Data(verifier.utf8)))) }

    private var query: [URLQueryItem] {
        [.init(name: "provider", value: "facebook"), .init(name: "redirect_to", value: Self.redirect),
         .init(name: "code_challenge", value: challenge), .init(name: "code_challenge_method", value: "s256"),
         .init(name: "scopes", value: Self.scopes)]
    }

    /// Sign in or sign up: Supabase's page, which goes on to Facebook's.
    var url: URL {
        var page = URLComponents(url: SupabaseConfig.authURL.appendingPathComponent("authorize"), resolvingAgainstBaseURL: false)!
        page.queryItems = query
        return page.url!
    }

    /// Adding Facebook to the account that is signed in: GoTrue answers the page to open (`skip_http_redirect`).
    var linkPath: String {
        var page = URLComponents()
        page.queryItems = query.filter { $0.name != "provider" } + [.init(name: "provider", value: "facebook"),
                                                                     .init(name: "skip_http_redirect", value: "true")]
        return "user/identities/authorize?" + (page.percentEncodedQuery ?? "")
    }

    /// The code the page answered; nil when the person said no or cancelled inside it. Throws on any other answer.
    func code(in answer: URL) throws -> String? {
        let items = URLComponents(url: answer, resolvingAgainstBaseURL: false)?.queryItems ?? []
        func value(_ name: String) -> String? { items.first { $0.name == name }?.value }
        if let code = value("code") { return code }
        if value("error") == "access_denied" || value("error_code") == "access_denied" { return nil }
        throw SupabaseError(message: "Facebook's page: \(value("error_description") ?? value("error") ?? "no code")", status: nil,
                            code: value("error_code"))
    }
}

/// What Facebook says of the person, for the steps it fills. Each part is nil when Facebook gave none.
nonisolated struct FacebookProfile: Equatable {
    var first: String?
    var last: String?
    /// Only a full date: Facebook can give a birthday with no year, and the 13+ check never runs on a guess.
    var birthday: Date?
    /// "female" or "male", the Birthday step's two; anything else is left for the person.
    var gender: String?
    /// The profile picture, not Facebook's grey stand-in.
    var picture: URL?

    /// Graph's `/me` answer.
    init(graph data: Data) {
        let me = (try? JSONSerialization.jsonObject(with: data) as? [String: Any]) ?? [:]
        func text(_ key: String) -> String? {
            (me[key] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
        }
        first = text("first_name")
        last = text("last_name")
        birthday = text("birthday").flatMap(Self.fullDate)
        gender = text("gender").flatMap { ["female", "male"].contains($0) ? $0 : nil }
        let picture = (me["picture"] as? [String: Any])?["data"] as? [String: Any]
        if picture?["is_silhouette"] as? Bool != true, let url = picture?["url"] as? String { self.picture = URL(string: url) }
    }

    init(first: String? = nil, last: String? = nil, birthday: Date? = nil, gender: String? = nil, picture: URL? = nil) {
        (self.first, self.last, self.birthday, self.gender, self.picture) = (first, last, birthday, gender, picture)
    }

    /// Facebook's MM/DD/YYYY, at noon so no time zone moves the day; "MM/DD" or "YYYY" alone is nil.
    static func fullDate(_ text: String) -> Date? {
        let parts = text.split(separator: "/").compactMap { Int($0) }
        guard parts.count == 3, parts[2] > 1900 else { return nil }
        var day = DateComponents(year: parts[2], month: parts[0], day: parts[1], hour: 12)
        day.calendar = Calendar(identifier: .gregorian)
        guard day.isValidDate, let date = day.date else { return nil }
        return date
    }

    static let fields = "first_name,last_name,birthday,gender,picture.width(600).height(600){url,is_silhouette}"
}

/// A Facebook friend already on Block Party, as `facebook-friends` answers.
nonisolated struct FacebookFriend: Decodable, Equatable, Identifiable {
    let id: String
    let name: String
    let avatarUrl: String?
    let town: String?

    enum CodingKeys: String, CodingKey { case id, name, town, avatarUrl = "avatar_url" }
}

private extension String {
    var nilIfEmpty: String? { isEmpty ? nil : self }
}

extension AuthStore {
    /// Continue with Facebook on the Welcome or Log in: `open` puts the page up and answers where it came back to.
    func signInWithFacebook(_ ask: FacebookSignIn = FacebookSignIn(), open: (URL) async throws -> URL) async -> SignInAnswer {
        await facebook(ask) { try await open(ask.url) }
    }

    /// The Facebook step after an Apple, Google or email sign-up: adds Facebook to this same account, never a second
    /// one (GoTrue's manual linking).
    func linkFacebook(_ ask: FacebookSignIn = FacebookSignIn(), open: (URL) async throws -> URL) async -> SignInAnswer {
        await facebook(ask) {
            guard let token = session?.accessToken else { throw SupabaseError(message: "Not signed in", status: 401) }
            let data = try await SupabaseHTTP.auth(ask.linkPath, method: "GET", bearer: token, send: facebookSend)
            struct Page: Decodable { let url: URL }
            return try await open(try JSONDecoder().decode(Page.self, from: data).url)
        }
    }

    private func facebook(_ ask: FacebookSignIn, page: () async throws -> URL) async -> SignInAnswer {
        do {
            guard let code = try ask.code(in: await page()) else { return .cancelled }
            let data = try await SupabaseHTTP.auth("token?grant_type=pkce", body: ["auth_code": code, "code_verifier": ask.verifier],
                                                   send: facebookSend)
            try takeFacebookSession(data)
            return .signedIn(name: nil)
        } catch let error as ASWebAuthenticationSessionError where error.code == .canceledLogin {
            return .cancelled
        } catch {
            return .refused(Self.signInLine(for: error))
        }
    }
}

/// Graph, read with the session's Facebook token. Each read gives up quietly: a step Facebook can't fill is asked.
nonisolated enum FacebookGraph {
    static func profile(token: String, send: Supabase.Send = .live) async -> FacebookProfile? {
        var page = URLComponents(string: "https://graph.facebook.com/v21.0/me")!
        page.queryItems = [.init(name: "fields", value: FacebookProfile.fields)]
        guard let data = await get(page.url!, token: token, send: send) else { return nil }
        return FacebookProfile(graph: data)
    }

    /// The picture as the avatar's JPEG, so it uploads as a picked photo does (no link to Facebook kept).
    static func photo(_ url: URL, send: Supabase.Send = .live) async -> Data? {
        guard let data = await get(url, token: nil, send: send), let image = UIImage(data: data) else { return nil }
        return ProfileModel.avatarJPEG(image)
    }

    private static func get(_ url: URL, token: String?, send: Supabase.Send) async -> Data? {
        var request = URLRequest(url: url)
        request.timeoutInterval = 10
        if let token { request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
        guard let (data, response) = try? await send.run(request), response.statusCode == 200 else { return nil }
        return data
    }
}
