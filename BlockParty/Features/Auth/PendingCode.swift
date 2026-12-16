//
//  PendingCode.swift
//  Block Party — the emailed code a new account or Forgot password is waiting on, kept on the phone for the code's hour
//  so a relaunch opens Enter the code again with its email (BP app onboarding-fixes 01). Going to Mail for the code can
//  be enough for iOS to close the app.
//

import Foundation

struct PendingCode: Codable, Equatable {
    /// The code screen: `.confirm` (a new account's code) or `.code` (Forgot password's).
    let way: OnboardingAccount
    /// Create account or Log in, for a new account's code: where its Back goes, and whether the code saves a password.
    let codeFor: OnboardingAccount?
    let email: String
    let sentAt: Date

    /// The code works for an hour (Supabase's `mailer_otp_exp`, 3600 s, read 2026-12-15); after it, the Welcome.
    static let life: TimeInterval = 3600

    /// Not under `onboarding.`: the Welcome's reset at a launch with no account clears those keys.
    static let key = "account.pendingCode"
    /// Create account's password, in the Keychain: after the code the app sets it again (`AccountForm.saveNewPassword`).
    static let passwordAccount = "bp.pendingPassword"

    /// The code still waiting, nil (and forgotten) once its hour is up.
    static func load(_ defaults: UserDefaults = .standard, now: Date = .now) -> PendingCode? {
        // A password left in the Keychain, which outlives a delete of the app, goes with no code to wait for.
        guard let data = defaults.data(forKey: key), let kept = try? JSONDecoder().decode(PendingCode.self, from: data)
        else { clear(defaults); return nil }
        guard kept.way.takesCode, now.timeIntervalSince(kept.sentAt) < life, now >= kept.sentAt else {
            clear(defaults)
            return nil
        }
        return kept
    }

    /// Kept with Create account's password, or with none (a Log in's or Forgot password's code saves no password).
    func save(password: String?, _ defaults: UserDefaults = .standard) {
        guard way.takesCode, let data = try? JSONEncoder().encode(self) else { return }
        defaults.set(data, forKey: Self.key)
        if codeFor == .create, let password, !password.isEmpty {
            Keychain.save(Data(password.utf8), as: Self.passwordAccount, thisDeviceOnly: true)
        } else {
            Keychain.clear(Self.passwordAccount)
        }
    }

    static func password() -> String? {
        Keychain.data(Self.passwordAccount).flatMap { String(data: $0, encoding: .utf8) }
    }

    static func clear(_ defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: key)
        Keychain.clear(passwordAccount)
    }
}
