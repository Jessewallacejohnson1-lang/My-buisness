//
//  LogoReveal.swift
//  Block Party — Search's logos come in together and still. A logo already read is drawn on its
//  page's first frame, so the Businesses wall slides in whole. Until every logo Search shows has
//  loaded (or `LogoReveal.gateWait` has passed) each waits as a shimmering skeleton, then they
//  fade in together where they stand; one that lands later fades in alone. Nothing moves or grows.
//
//  Jesse, 2026-12-28 (BP app business-page-clean): the elastic pop of 2026-10-21 "doesn't look
//  clean" and was "too exaggerated". Reference: his rule for a Place's page ("I want everything
//  to show at once"), mock https://claude.ai/artifact/NbaT5BfrVg7LyhK8wtmDn8,
//  `BP app/references/business-page-clean/`.
//

import SwiftUI

/// When Search's logos may show.
@MainActor @Observable
final class LogoReveal {
    static let shared = LogoReveal()

    /// Every logo Search shows has loaded, or the wait ran out. Stays open for the app's life.
    private(set) var open = false

    /// The longest the skeletons wait for the slowest logo; later ones fade in on their own.
    static let gateWait: Duration = .seconds(2)
    /// A logo takes its skeleton's place over this, at its spot (the mock's Still).
    static let fade: Animation = .linear(duration: FeedMotion.crossFade)

    /// Opens once every one of `urls` has loaded or failed, or after `gateWait`.
    func open(after urls: [URL]) async {
        let clock = ContinuousClock(), end = clock.now + Self.gateWait
        // ponytail: polls every 50 ms; the cache's publisher if this ever shows in a profile.
        while !open, clock.now < end, !urls.allSatisfy({ POILogoCache.shared.images[$0] != nil || POILogoCache.shared.failed.contains($0) }) {
            try? await Task.sleep(for: .milliseconds(50))
        }
        open = true
    }

    /// Whether a logo's skeleton stands in for it: the gate is shut, or its file is neither in nor
    /// failed. A failed one leaves its spot empty, so its place can still be opened.
    nonisolated static func waits(open: Bool, loaded: Bool, failed: Bool) -> Bool {
        !open || !(loaded || failed)
    }
}
