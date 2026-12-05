//
//  AppleSignIn.swift
//  Block Party — Continue with Apple (BP app onboarding 25): Apple's own sheet, asked through SwiftUI's authorization
//  controller, answers an ID token, and Supabase takes it with the nonce whose hash Apple put inside. No web page, no
//  secret, and nothing of Apple's is kept.
//

import AuthenticationServices

/// One ask of Apple's sheet. Its nonce is its own, so no other answer counts.
nonisolated struct AppleSignIn {
    var nonce = GoogleSignIn.random()

    /// The name and email. Only the nonce's hash goes to Apple.
    var request: ASAuthorizationAppleIDRequest {
        let request = ASAuthorizationAppleIDProvider().createRequest()
        request.requestedScopes = [.fullName, .email]
        request.nonce = GoogleSignIn.hashed(nonce)
        return request
    }

    /// The name, as Name's box shows it. Apple sends it only on an Apple ID's first sign-in here.
    static func name(_ parts: PersonNameComponents?) -> String? {
        guard let parts else { return nil }
        let name = PersonNameComponentsFormatter.localizedString(from: parts, style: .default)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? nil : name
    }
}

extension AuthStore {
    /// `open` puts Apple's sheet up with the request and answers the ID token and the name; no token is a no.
    func signInWithApple(_ ask: AppleSignIn = AppleSignIn(),
                         open: (ASAuthorizationAppleIDRequest) async throws -> (token: Data?, name: PersonNameComponents?))
        async -> SignInAnswer {
        do {
            let answer = try await open(ask.request)
            guard let data = answer.token, let token = String(data: data, encoding: .utf8) else {
                throw SupabaseError(message: "Apple gave no ID token", status: nil)
            }
            try await signIn(provider: "apple", token: token, nonce: ask.nonce)
            return .signedIn(name: AppleSignIn.name(answer.name))
        } catch let error as ASAuthorizationError where error.code == .canceled {
            return .cancelled
        } catch {
            return .refused(Self.signInLine(for: error))
        }
    }
}
