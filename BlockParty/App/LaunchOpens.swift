//
//  LaunchOpens.swift
//  Block Party — what a screenshot run's flags open (BP app codebase-health-4 07). Each `-open-*` flag is an
//  Opener target, opened as a link is: once the Splash screen is over and onboarding's Welcome is gone
//  (`Opener.openWaiting`). The preview flags show a screen past the account gate (`LaunchPreview`). The shell
//  only passes the flags on. DEBUG only.
//

#if DEBUG
import SwiftUI

extension Opener {
    /// The tab a screenshot run starts on: `-open-friends`, then `-open-tab <tab>`; nil for Town. Your Profile is a
    /// page over Town since you-tab 17: `-open-profile` and `-open-tab you` open it (`launchOpens`).
    static func launchTab(_ flags: [String] = LaunchFlags.passed) -> Tab? {
        if flags.contains(LaunchFlags.Flag.openFriends.rawValue) { return .friends }
        switch LaunchFlags.values(.openTab, in: flags).first {
        case "town": return .town
        case "insights": return .insights
        case "friends": return .friends
        case "search": return .search
        default: return nil
        }
    }

    /// The pages a screenshot run's flags open, in order, once the Splash screen is over. The map comes last: an
    /// Event's link lets the map go down.
    static func launchOpens(_ flags: [String] = LaunchFlags.passed) -> [Target] {
        let value = { (flag: LaunchFlags.Flag) in LaunchFlags.values(flag, in: flags).first }
        var opens: [Target] = []
        // `-open-profile` or `-open-tab you`: your Profile over Town, as its round button opens it (you-tab 17).
        // `-profile-settings` has put it on the stack already, with Settings over it (`MainTabsView`).
        if flags.contains(LaunchFlags.Flag.openProfile.rawValue) || LaunchFlags.values(.openTab, in: flags).first == "you",
           !flags.contains(LaunchFlags.Flag.profileSettings.rawValue), !flags.contains(LaunchFlags.Flag.profileBottom.rawValue) {
            opens.append(.profile)
        }
        // `-open-notifications`: the bell's screen, whose only real way in is a tap.
        if flags.contains(LaunchFlags.Flag.openNotifications.rawValue) { opens.append(.notifications) }
        // `-open-team <uuid>`: that local school's page (school-activities 02).
        if let id = value(.openTeam),
           let team = try? JSONDecoder().decode(Game.Team.self, from: Data(#"{"name":"","id":"\#(id)","local":true}"#.utf8)) {
            opens.append(.team(team))
        }
        // `-open-page town|city|<page uuid>` (follows 04; any other by its id, business-accounts 08).
        if let page = value(.openPage).flatMap({ slug in TownPageKind(slug: slug) ?? UUID(uuidString: slug).map { _ in .page(id: slug, name: "") } }) {
            opens.append(.townPage(page))
        }
        // `-group-admin <state>`: a sample Group's page, yours to run or not (start-a-group 04). With `-start-group`,
        // its sheet opens it instead.
        if let state = value(.groupAdmin), value(.startGroup) == nil { opens.append(.group(TownGroup.sample(admin: state))) }
        // `-open-event <id>`: its page as its link opens it, once the Town feed has it (`e1` to `e7` under
        // `-town-samples`, or a live id).
        if let id = value(.openEvent) { opens.append(.eventLink(id.lowercased())) }
        // `-open-map`: the map, whose real ways in are taps.
        if flags.contains(LaunchFlags.Flag.openMap.rawValue) { opens.append(.townMap) }
        return opens
    }
}

/// A screenshot run's whole screen past the account gate, without the shell: the feed-card states, the Town feed
/// over fixtures, the admin Review queue or the loading skeletons. The shell sets its own actions; these get theirs.
struct LaunchPreview: View {
    static let flags: [LaunchFlags.Flag] = [.feedCardGallery, .townFeedPreview, .reviewQueuePreview, .showSkeletons]
    static var asked: Bool { flags.contains(where: LaunchFlags.has) }
    /// What a waiting Group's page reads beside the actions, when the Review queue opens it (BP app break-it 16).
    @State private var groups = GroupsModel(supabase: .app)
    @State private var search = SearchModel(supabase: .app)
    @State private var profile = ProfileModel()

    var body: some View {
        Group {
            if LaunchFlags.has(.feedCardGallery) {
                FeedCardGallery()
            } else if LaunchFlags.has(.townFeedPreview) {
                // Both card shapes and the ranked order, without auth or network.
                TownFeedPreview()
            } else if LaunchFlags.has(.reviewQueuePreview) {
                // Over made-up and real items: its only real entry is the admin's profile, which a clean simulator
                // can't reach. `-review-queue-fail` makes every decision fail, so a row's shake can be recorded.
                ModerationView(preview: true)
            } else {
                SkeletonGalleryPreview()
            }
        }
        .environment(RealLifeActions.preview)
        .environment(groups)
        .environment(search)
        .environment(profile)
    }
}
#endif
