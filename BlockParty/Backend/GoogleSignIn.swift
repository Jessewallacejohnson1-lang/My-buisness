//
//  GoogleSignIn.swift
//  Block Party — Continue with Google (BP app onboarding 39): Google's own page in Apple's web sign-in sheet, with
//  the iOS client, PKCE, a state and a nonce. No Google SDK and no secret anywhere. The page answers a code, Google
//  swaps it for an ID token, and Supabase takes the token (`AuthStore.signInWithGoogle`). Nothing of Google's is kept.
//

import AuthenticationServices
import CryptoKit
import Network

/// One ask of Google's page. Its three random values are its own, so nothing else's answer counts.
nonisolated struct GoogleSignIn {
    /// The "Block Party iOS" client: public, as every iOS client's id is.
    static let client = "139911797433-0cfe5rpqgbholt344hn5gegccs6tr198.apps.googleusercontent.com"
    /// Where Google's page comes back to. Only Apple's sheet listens, so it needs no entry in Info.plist.
    static let scheme = "com.googleusercontent.apps.139911797433-0cfe5rpqgbholt344hn5gegccs6tr198"
    static let redirect = scheme + ":/oauth2redirect"

    /// PKCE: only its hash goes to the page, so a code that leaks is no use to anyone else.
    var verifier = random()
    var state = random()
    /// Its hash goes to Google and into the ID token; the server gets this and checks the two agree.
    var nonce = random()

    var url: URL {
        var page = URLComponents(string: "https://accounts.google.com/o/oauth2/v2/auth")!
        page.queryItems = [
            .init(name: "client_id", value: Self.client),
            .init(name: "redirect_uri", value: Self.redirect),
            .init(name: "response_type", value: "code"),
            .init(name: "scope", value: "openid email profile"),
            .init(name: "state", value: state),
            .init(name: "nonce", value: Self.hashed(nonce)),
            .init(name: "code_challenge", value: Self.base64url(Data(SHA256.hash(data: Data(verifier.utf8))))),
            .init(name: "code_challenge_method", value: "S256"),
            .init(name: "prompt", value: "select_account"),
        ]
        return page.url!
    }

    /// The code the page answered; nil when the person cancelled inside it. Throws on any other answer.
    func code(in answer: URL) throws -> String? {
        let items = URLComponents(url: answer, resolvingAgainstBaseURL: false)?.queryItems ?? []
        func value(_ name: String) -> String? { items.first { $0.name == name }?.value }
        guard value("state") == state else { throw SupabaseError(message: "Another ask's answer", status: nil) }
        if value("error") == "access_denied" { return nil }
        guard let code = value("code") else {
            throw SupabaseError(message: "Google's page: \(value("error") ?? "no code")", status: nil)
        }
        return code
    }

    /// The phone has no connection, asked before the page goes up: Apple's sheet would open on an error page, and its
    /// Cancel says nothing about why.
    static func noSignal() async -> Bool {
        for await path in NWPathMonitor() { return path.status == .unsatisfied }
        return false
    }

    /// Swaps the page's code for an ID token.
    func idToken(for code: String, send: Supabase.Send) async throws -> String {
        var request = URLRequest(url: URL(string: "https://oauth2.googleapis.com/token")!)
        request.httpMethod = "POST"
        request.timeoutInterval = 15   // Back and the pills wait on it
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = Supabase.encode([
            ("client_id", Self.client), ("code", code), ("code_verifier", verifier),
            ("grant_type", "authorization_code"), ("redirect_uri", Self.redirect),
        ]).map { Data($0.utf8) }
        let (data, response) = try await send.run(request)
        struct Tokens: Decodable { let id_token: String }
        guard response.statusCode == 200, let tokens = try? JSONDecoder().decode(Tokens.self, from: data) else {
            throw SupabaseError(message: "Google gave no ID token", status: response.statusCode)
        }
        return tokens.id_token
    }

    /// The person's name, read from the token with nothing checked: it only fills the Name box.
    static func name(in token: String) -> String? {
        let parts = token.split(separator: ".")
        guard parts.count == 3 else { return nil }
        var middle = parts[1].replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        middle += String(repeating: "=", count: (4 - middle.count % 4) % 4)
        struct Claims: Decodable { let name: String? }
        guard let data = Data(base64Encoded: middle),
              let name = try? JSONDecoder().decode(Claims.self, from: data).name?.trimmingCharacters(in: .whitespacesAndNewlines),
              !name.isEmpty else { return nil }
        return name
    }

    static func base64url(_ data: Data) -> String {
        data.base64EncodedString().replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "")
    }

    /// A nonce's SHA-256 in hex: what Google's page and Apple's sheet are given (Supabase gets the nonce itself).
    static func hashed(_ nonce: String) -> String {
        SHA256.hash(data: Data(nonce.utf8)).map { String(format: "%02x", $0) }.joined()
    }

    /// 256 random bits, 43 letters: Google's three values and Apple's nonce.
    static func random() -> String {
        base64url(SymmetricKey(size: .bits256).withUnsafeBytes { Data($0) })
    }
}

extension AuthStore {
    /// What came of Continue with Apple or Google.
    nonisolated enum SignInAnswer: Equatable {
        case signedIn(name: String?)
        /// Cancel on Apple's sheet, or in Google's page: nothing to say.
        case cancelled
        case refused(String)
    }

    /// `line(for:)`, with Apple's and Google's own: no token is about a typed email or password. An email that has a
    /// proved account here joins it, GoTrue's own rule (BP app onboarding 60).
    nonisolated static func signInLine(for error: Error) -> String {
        guard let failure = error as? SupabaseError else { return line(for: error) }
        switch failure.code {
        case "validation_failed", "email_address_invalid", "invalid_credentials": return Words.other
        // Connect on the Friends page with a Facebook another account signs in with (friends 14).
        case "identity_already_exists": return Words.facebookTaken
        default: return line(for: failure)
        }
    }
}
