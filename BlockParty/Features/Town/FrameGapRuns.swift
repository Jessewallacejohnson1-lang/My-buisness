//
//  FrameGapRuns.swift
//  Block Party — the tab-lag timing runs, beside `FrameGapLog` (BP app tab-lag 02, 05; moved out of the shell,
//  codebase-health-4 07): `-tab-cycle` walks the tab bar and `-open-cycle` opens each screen a tap opens, so the
//  phone can be timed with no hand on it. DEBUG only.
//

#if DEBUG
import SwiftUI

@MainActor
enum FrameGapRuns {
    /// A blank page, for the push's own floor (`ShellPages`).
    struct BlankRoute: Hashable {}

    /// Once a launch: the shell's onAppear runs again each time a pushed page goes back.
    private static var started = false

    /// Starts the runs the launch asked for. `switchTab` is the shell's own tab change, so what gets timed is the
    /// real transition.
    static func start(_ session: AppSession, switchTab: @escaping (Tab) -> Void) {
        guard !started else { return }
        started = true
        if LaunchFlags.has(.tabCycle) {
            cycleTabs(session, switchTab: switchTab, from: 1,
                      after: LaunchFlags.value(.tabCycleWait).flatMap(Double.init) ?? 1.4)
        }
        if LaunchFlags.has(.openCycle) { cycleOpens(session, switchTab: switchTab) }
    }

    /// `-tab-cycle`: forward through the bar, one tab every 1.4 s, wrapping at the end, so the bubble travel, the icon
    /// swap and the page slide can be recorded headlessly.
    private static func cycleTabs(_ session: AppSession, switchTab: @escaping (Tab) -> Void, from index: Int,
                                  after wait: Double = 1.4) {
        DispatchQueue.main.asyncAfter(deadline: .now() + wait) {
            if index == 1, FrameGapLog.enabled { print("FrameGapLog: cycle starts, \(FrameGapLog.memoryMB) MB") }
            let all = Tab.bar(business: session.owner.business)
            switchTab(all[index % all.count])
            cycleTabs(session, switchTab: switchTab, from: index + 1)
        }
    }

    /// `-open-cycle` (with `-frame-gap-log`, from Town): once the Town feed is in, each screen a tap opens, in turn 3 s
    /// after the last step, timed as a tap (`FrameGapLog.tapped`), and back 1.5 s later. It writes nothing: an Event
    /// open isn't counted, Messages but no chat.
    private static func cycleOpens(_ session: AppSession, switchTab: @escaping (Tab) -> Void) {
        let townFeed = session.townFeed, friendsBook = session.friendsBook, opener = session.opener
        Task {
            for _ in 0..<120 where townFeed.cards.isEmpty { try? await Task.sleep(for: .milliseconds(250)) }
            guard !townFeed.cards.isEmpty else { return print("FrameGapLog: open cycle found no Town cards") }
            if friendsBook.friends.isEmpty { await friendsBook.refresh(); await friendsBook.refreshSuggestions() }
            if friendsBook.friends.isEmpty, friendsBook.suggested.isEmpty { print("FrameGapLog: open cycle has no person for a Profile") }
            // 3 s after the last step: Town reads its feed again on each return, and that read lands about 1.4 s
            // later with a freeze of its own, which fell on the next open at 1.5 s.
            @MainActor func step(_ name: String, open: () -> Void, back: () -> Void) async {
                try? await Task.sleep(for: .seconds(3))
                FrameGapLog.shared.tapped(name)
                open()
                try? await Task.sleep(for: .seconds(1.5))
                back()
            }
            for round in 0... {
                let cards = townFeed.cards
                let card = cards[round % cards.count]
                // A blank page, then another pushed from it: the push's own floor, from the shell and from a light page.
                await step("blank", open: { opener.push(BlankRoute()) }, back: {})
                await step("blank2", open: { opener.push(BlankRoute()) }, back: { opener.path.removeLast(2) })
                await step("event", open: { opener.reopened = card.id; opener.open(.event(card)) },
                           back: { opener.path.removeLast() })
                await step("bell", open: { opener.open(.notifications) }, back: { opener.path.removeLast() })
                await step("map", open: { opener.open(.townMap) }, back: { opener.showMap = false })
                if let person = friendsBook.friends.first ?? friendsBook.suggested.first {
                    await step("profile", open: { opener.open(.person(person)) }, back: { opener.path.removeLast() })
                }
                if let place = session.searchModel.items.first(where: { $0.kind == .business && $0.opens }) {
                    await step("place", open: { opener.open(.place(place)) }, back: { opener.path.removeLast() })
                }
                await step("messages", open: { opener.open(.chat(.messages)) }, back: { opener.path.removeLast() })
                await step("town-page", open: { opener.open(.townPage(.town)) }, back: { opener.path.removeLast() })
                // ☰ Settings is your Profile's own push.
                await step("you", open: { opener.open(.profile) }, back: {})
                await step("settings", open: { OpenCycle.shared.settings = true }, back: { OpenCycle.shared.settings = false })
                try? await Task.sleep(for: .seconds(1))
                opener.path.removeLast()
            }
        }
    }
}
#endif
