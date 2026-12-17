//
//  ResendWait.swift
//  Block Party — a minute between code emails to one address (BP app onboarding-fixes 07): Send code again and Business
//  setup's "I didn't get the code" grey out for it after each code, then come back. The server waits the same minute
//  for an account's code (GoTrue's `smtp_max_frequency`, 60 s), so a tap it would refuse never goes, and ten taps in a
//  minute send one email.
//

import Foundation
import Observation

@MainActor @Observable
final class ResendWait {
    /// GoTrue's `smtp_max_frequency`, 60 s (read live 2026-12-15).
    nonisolated static let wait: TimeInterval = 60

    /// When the last code went, nil before the first.
    private(set) var sentAt: Date?
    /// Greyed out: the last code went under a minute ago.
    private(set) var waiting = false
    private var over: Task<Void, Never>?

    /// A code went at `sentAt`: wait out the rest of its minute. One sent longer ago waits for nothing.
    func start(from sentAt: Date = .now) {
        over?.cancel()
        self.sentAt = sentAt
        let left = sentAt.addingTimeInterval(Self.wait).timeIntervalSinceNow
        waiting = left > 0
        guard waiting else { return }
        over = Task { [weak self] in
            try? await Task.sleep(for: .seconds(left))
            if !Task.isCancelled { self?.waiting = false }
        }
    }
}
