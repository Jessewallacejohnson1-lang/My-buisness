//
//  BlockPartyApp.swift
//  Block Party — a hyper-local community app for St. Joseph, MN.
//
//  Native SwiftUI build, ported from the Expo / React Native app.
//

import AuthenticationServices
import SwiftUI
import MapboxMaps

@main
struct BlockPartyApp: App {
    @StateObject private var auth = AuthStore.shared
    /// Push's token and alert taps (BP app notifications 02).
    @UIApplicationDelegateAdaptor(PushDelegate.self) private var push

    init() {
        registerBlockPartyFonts()
        MapboxOptions.accessToken = MAPBOX_ACCESS_TOKEN
        // Mapbox's usage reports off at every launch (launch-ready 02, Jesse 2026-12-05): the switch its ⓘ menu flips,
        // read by the SDK's `EventsManager` when the first map loads.
        UserDefaults.standard.set(false, forKey: "MGLMapboxMetricsEnabled")
    }

    var body: some Scene {
        WindowGroup {
            // The launch plays over the app on every fresh start (Jesse, 2026-11-01, reversing
            // 2026-09-18's no splash): BlockParty. stands on the yellow, then the yellow draws in to
            // a circle that carries it, clicked into Bp!, into the tab bar, as Cash App's opening does. The app loads underneath from the first
            // frame and never waits on it (`LaunchHost`).
            LaunchHost {
                RootView()
                    .environmentObject(auth)
                    .task { await auth.restore(); await auth.checkApple() }
                    // Back from the phone's Settings, where Sign in with Apple may have been turned off (BP app onboarding 59).
                    .onReceive(NotificationCenter.default.publisher(for: UIApplication.willEnterForegroundNotification)) { _ in
                        Task { await auth.checkApple() }
                    }
                    .onReceive(NotificationCenter.default.publisher(for: ASAuthorizationAppleIDProvider.credentialRevokedNotification)) { _ in
                        Task { await auth.checkApple() }
                    }
            }
        }
    }
}
