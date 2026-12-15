//
//  AppearancePreference.swift
//  Block Party — which appearance the neighbour asked for.
//
//  Dark mode landed app-wide when every `Hue` token became dynamic and `RootView`
//  stopped pinning `.light`. That left the app following the phone with no way to
//  disagree. This is the disagreement: three states, persisted, applied at the root.
//
//  THREE STATES, AND `.system` IS NOT `.light`. `.system` means "follow the phone"
//  and maps to `nil` — the absence of a request. `.light` and `.dark` are requests.
//  Collapsing the two would silently pin the app to light for everyone who never
//  opened the menu, which is exactly the bug the dark-mode work just removed.
//
//  APPLIED WITH `.preferredColorScheme`, NEVER `.environment(\.colorScheme, …)`.
//  The environment key FORCES a value down the view tree and does not reach UIKit —
//  the glass surfaces (tab bar, map sheet) and any presented sheet would keep
//  resolving the device's appearance while everything drawn on them flipped. The
//  preference REQUESTS a scheme of the enclosing presentation, which is what turns
//  the hosting window's interface style over and takes the whole tree with it.
//  See the note at the old call site in `RootView`.
//

import SwiftUI
import UIKit
import Combine

/// System / Light / Dark, as stored and as spoken.
///
/// `nonisolated` (the module defaults to MainActor): a preference value is not
/// main-actor state, and `AppearanceStore` reads `stored(_:)` from its own init.
nonisolated enum AppearanceChoice: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }

    /// The neighbour-facing word. Plain, not clever — an appearance switch is not
    /// the place for voice.
    var label: String {
        switch self {
        case .system: return "System"
        case .light:  return "Light"
        case .dark:   return "Dark"
        }
    }

    /// What `.preferredColorScheme` is handed. `nil` IS the system case: no request,
    /// so the phone decides and keeps deciding as it changes.
    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light:  return .light
        case .dark:   return .dark
        }
    }

    /// The UIKit spelling, for the one surface SwiftUI's preference cannot reach:
    /// `ShareCenter`'s own `UIWindow`, which is not inside the root presentation.
    var interfaceStyle: UIUserInterfaceStyle {
        switch self {
        case .system: return .unspecified
        case .light:  return .light
        case .dark:   return .dark
        }
    }

    /// Decode a persisted value. Anything unrecognised — a key from a future build,
    /// a hand-edited plist, nothing at all — is `.system`, because "follow the
    /// phone" is the only safe thing to guess on someone's behalf.
    static func stored(_ raw: String?) -> AppearanceChoice {
        guard let raw, let choice = AppearanceChoice(rawValue: raw) else { return .system }
        return choice
    }
}

/// The one owner of the appearance choice: publishes it for the root to apply and
/// mirrors it to `UserDefaults` on every change, so it survives a relaunch.
///
/// A local mirror — `@Published` for the live view
/// update, an injectable `UserDefaults` so a test can run over a throwaway suite and
/// build a SECOND store over the same suite to prove a relaunch reads real bytes.
/// There is no server leg: an appearance is a property of this phone, not of the
/// account, so there is nothing to sync.
@MainActor
final class AppearanceStore: ObservableObject {
    /// The app's store. Views hold this rather than an injected environment object
    /// so a DEBUG preview root or a detached window can reach the same instance.
    static let shared = AppearanceStore()

    /// The `bp.*` namespace is required — see the rename section of CLAUDE.md.
    /// Never a `hygge.*` key.
    static let defaultsKey = "bp.appearance"

    @Published var choice: AppearanceChoice {
        didSet {
            guard choice != oldValue else { return }
            defaults.set(choice.rawValue, forKey: Self.defaultsKey)
        }
    }

    /// The phone's own light or dark. Read off the SCREEN: the scene and its
    /// windows carry the scheme the root requested (measured 2026-09-27: phone light,
    /// scene and window still dark), the screen does not, so `.system` keeps
    /// following the phone after the root has started asking for a scheme.
    @Published private(set) var phoneScheme: ColorScheme = AppearanceStore.scheme(of: UITraitCollection.current)
    private var phoneWatch: AnyCancellable?

    /// The pages on screen holding the clock black: the Town feed (and onboarding's own pages).
    /// Their photos scroll under the clock, and with no scheme requested iOS 26 inks the
    /// clock to match them: white over every dark photo (recorded 2026-09-27; Instagram's
    /// stays black). An event page's hero photo still gets the white clock it had.
    /// A set, not a Bool: a tab switch can run the new tab's appear before the old tab's
    /// disappear (2026-10-01), and the old tab's release must not drop the new tab's hold.
    /// Only `holdsClock` is published, and only when it flips: a tab switch moves the hold from
    /// one page to the other, which redrew the root twice for no change on screen.
    private var clockHolders: Set<String> = [] {
        didSet { if holdsClock == clockHolders.isEmpty { holdsClock = !clockHolders.isEmpty } }
    }
    @Published private(set) var holdsClock = false

    func holdClock(_ holder: String, _ hold: Bool) {
        if hold { clockHolders.insert(holder) } else { clockHolders.remove(holder) }
    }

    /// Onboarding's Interests holds the clock white over its blue day sky (BP app onboarding 67): with no request
    /// iOS 26 inked it black over the sky. Under System it asks for dark; Light and Dark keep their own.
    @Published private(set) var whiteClock = false

    func holdWhiteClock(_ hold: Bool) { if whiteClock != hold { whiteClock = hold } }

    /// A school's page lets every hold go (its clock goes white over the school's colour);
    /// the pages take it back when they show again.
    func releaseClock() { clockHolders.removeAll() }

    /// What the root asks for. `.light` / `.dark` ask for themselves. `.system`
    /// asks for nothing, so the app follows the phone — except while the feed
    /// holds the clock, when it asks for the phone's own scheme: the same look,
    /// but a request, and a request is what pins the clock's ink.
    var requestedScheme: ColorScheme? {
        choice.colorScheme ?? (whiteClock ? .dark : holdsClock ? phoneScheme : nil)
    }

    /// Follows the phone's appearance: read now, and again every time the app
    /// becomes active — which switching it in Control Center or Settings does.
    /// UIScreen offers no trait-change callback.
    /// ponytail: a scheduled light/dark switch while the app stays open waits for
    /// the next activation; poll the screen if that ever matters.
    func followPhone(on screen: UIScreen) {
        phoneScheme = Self.scheme(of: screen.traitCollection)
        phoneWatch = NotificationCenter.default
            .publisher(for: UIApplication.didBecomeActiveNotification)
            .sink { [weak self, weak screen] _ in
                guard let self, let screen else { return }
                let scheme = Self.scheme(of: screen.traitCollection)
                if scheme != self.phoneScheme { self.phoneScheme = scheme }
            }
    }

    nonisolated static func scheme(of traits: UITraitCollection) -> ColorScheme {
        traits.userInterfaceStyle == .dark ? .dark : .light
    }

    private let defaults: UserDefaults

    /// `UserDefaults.standard` is nonisolated, so it is safe as a default argument
    /// even though this type is `@MainActor` — the CLAUDE.md default-argument
    /// gotcha is about main-actor-isolated defaults, which this is not.
    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        // Read before the first frame: the app must never flash the phone's
        // appearance on launch and then correct itself.
        self.choice = AppearanceChoice.stored(defaults.string(forKey: Self.defaultsKey))
    }
}

#if DEBUG
extension AppearanceStore {
    /// The town-menu control cannot be TAPPED here — this setup has no gesture
    /// automation (see CLAUDE.md) — so two flags stand in for the finger. Both go
    /// through the real `choice` setter, so they exercise the production write.
    ///
    /// * `-appearance system|light|dark` makes exactly the write a tap makes. A
    ///   FOLLOWING launch without the flag then proves the choice was persisted.
    /// * `-appearance-demo` walks the three states on a timer, so the live
    ///   repaint — whole app, no relaunch — can be recorded.
    ///
    /// Compiles out of Release entirely.
    func applyDebugLaunchArguments() {
        if let requested = LaunchFlags.value(.appearance).flatMap({ AppearanceChoice(rawValue: $0) }) {
            choice = requested
        }

        guard LaunchFlags.has(.appearanceDemo) else { return }
        for (step, next) in [AppearanceChoice.dark, .light, .system].enumerated() {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.8 + 1.6 * Double(step)) {
                self.choice = next
            }
        }
    }
}
#endif
