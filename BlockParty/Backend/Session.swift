//
//  Session.swift
//  Block Party — the auth session (GoTrue) + Keychain persistence.
//

import Foundation
import Security

struct AuthUser: Codable, Equatable {
    let id: String
    let email: String?
    /// The number a texted code checked, as GoTrue keeps it: the country code and digits, no plus (BP app
    /// onboarding 17). Absent from sessions stored before 2026-11-23, and empty for an account with none.
    var phone: String? = nil
    /// GoTrue's `is_anonymous`: the quiet account every install gets before sign-in
    /// exists. Absent from sessions stored before 2026-10-09, which read as real.
    var isAnonymous: Bool? = nil
    /// GoTrue's `app_metadata`, which only the service key writes: `admin` marks the one admin
    /// account (BP app loopholes 20). Absent from sessions stored before 2026-11-07, which read as
    /// not admin until the next refresh.
    var appMetadata: AppMetadata? = nil

    struct AppMetadata: Codable, Equatable {
        var admin: Bool? = nil

        /// Anything but a JSON true or false reads as no flag, as `is_admin()` reads it, rather than
        /// failing the whole session's decode and signing that account out.
        init(from decoder: Decoder) throws {
            admin = try? decoder.container(keyedBy: CodingKeys.self).decode(Bool.self, forKey: .admin)
        }
        init(admin: Bool? = nil) { self.admin = admin }
    }

    /// GoTrue's `identities`: each way this account signs in. Absent from sessions stored before 2026-12-06, which
    /// refresh once at launch to get it (BP app onboarding 59).
    var identities: [Identity]? = nil

    struct Identity: Codable, Equatable {
        var provider: String? = nil
        /// The sign-in's own id for this person: for Apple, the user id Apple's sheet answers.
        var id: String? = nil
        /// GoTrue's own id for this way in: what unlinking it names (BP app friends 14).
        var identityID: String? = nil

        enum CodingKeys: String, CodingKey { case provider, id, identityID = "identity_id" }

        /// A field that isn't a string reads as missing, rather than failing the session's decode and signing out.
        init(from decoder: Decoder) throws {
            let fields = try? decoder.container(keyedBy: CodingKeys.self)
            provider = try? fields?.decode(String.self, forKey: .provider)
            id = try? fields?.decode(String.self, forKey: .id)
            identityID = try? fields?.decode(String.self, forKey: .identityID)
        }
    }

    /// Apple's user id for this person, when the account signs in with Apple.
    var appleID: String? { identities?.first { $0.provider == "apple" }?.id }
    /// Facebook, when it is one of this account's ways in (signed up with it, or connected it: friends 09, 14).
    var facebook: Identity? { identities?.first { $0.provider == "facebook" } }

    enum CodingKeys: String, CodingKey {
        case id, email, phone, identities
        case isAnonymous = "is_anonymous"
        case appMetadata = "app_metadata"
    }
}

/// A GoTrue session. `expiresAt` is an absolute epoch time (seconds).
struct Session: Codable, Equatable {
    let accessToken: String
    let refreshToken: String
    let expiresAt: Double
    let user: AuthUser

    enum CodingKeys: String, CodingKey {
        case accessToken = "access_token"
        case refreshToken = "refresh_token"
        case expiresAt = "expires_at"
        case user
    }

    /// Treat a token within 60s of expiry as stale so we refresh proactively.
    var isExpired: Bool { Date().timeIntervalSince1970 >= expiresAt - 60 }
}

/// Minimal Keychain blob store, keyed by a string. Tokens belong here, not
/// UserDefaults. The session is one blob; Enter the code's waiting password another (`PendingCode`).
enum Keychain {
    private static let account = "bp.session"

    #if targetEnvironment(simulator)
    /// Simulator builds made without signing (bp-build's `xc.sh`) carry no keychain
    /// entitlement, so every save failed (-34018) and each launch made a new anonymous
    /// account on the live project. There, and only there, each blob lives in
    /// UserDefaults instead: it survives relaunches, not an uninstall.
    private static func simulatorKey(_ account: String) -> String {
        account == Self.account ? "bp.session.simulator" : "\(account).simulator"
    }
    #endif

    static func save(_ session: Session) {
        guard let data = try? JSONEncoder().encode(session) else { return }
        save(data, as: account)
    }

    static func load() -> Session? {
        data(account).flatMap { try? JSONDecoder().decode(Session.self, from: $0) }
    }

    static func clear() { clear(account) }

    /// Updates the stored blob in place, adding it when there is none. Never
    /// deletes first: an anonymous account lost between a delete and an add can't be
    /// signed back into. `thisDeviceOnly`: never in a backup, and only while the phone is unlocked.
    static func save(_ data: Data, as account: String, thisDeviceOnly: Bool = false) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: account,
        ]
        var status = SecItemUpdate(query as CFDictionary, [kSecValueData as String: data] as CFDictionary)
        if status == errSecItemNotFound {
            var add = query
            add[kSecValueData as String] = data
            add[kSecAttrAccessible as String] = thisDeviceOnly
                ? kSecAttrAccessibleWhenUnlockedThisDeviceOnly : kSecAttrAccessibleAfterFirstUnlock
            status = SecItemAdd(add as CFDictionary, nil)
        }
        #if targetEnvironment(simulator)
        if status == errSecMissingEntitlement {
            UserDefaults.standard.set(data, forKey: simulatorKey(account))
            return
        }
        #endif
        if status != errSecSuccess { Log.network("Keychain: \(account) not saved (\(status))") }
    }

    static func data(_ account: String) -> Data? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var item: CFTypeRef?
        var data: Data?
        if SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess { data = item as? Data }
        #if targetEnvironment(simulator)
        data = data ?? UserDefaults.standard.data(forKey: simulatorKey(account))
        #endif
        return data
    }

    static func clear(_ account: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: account,
        ]
        SecItemDelete(query as CFDictionary)
        #if targetEnvironment(simulator)
        UserDefaults.standard.removeObject(forKey: simulatorKey(account))
        #endif
    }
}
