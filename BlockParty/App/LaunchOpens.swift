//
//  LaunchOpens.swift
//  Block Party — what a screenshot run's `-open-*` flags open (BP app codebase-health-4 07). Each flag is an
//  Opener target, opened as a link is: once the launch is over (`Opener.openWaiting`). The shell only passes the
//  flags on. DEBUG only.
//

#if DEBUG
import Foundation

extension Opener {
    /// The tab a screenshot run starts on: `-open-friends`, then `-open-profile` (You), then `-open-tab <tab>`; nil
    /// for Town.
    static func launchTab(_ flags: [String] = LaunchFlags.passed) -> Tab? {
        if flags.contains(LaunchFlags.Flag.openFriends.rawValue) { return .friends }
        // Your Profile is the You tab now (five-tabs 03); the old flag still lands there.
        if flags.contains(LaunchFlags.Flag.openProfile.rawValue) { return .you }
        switch LaunchFlags.values(.openTab, in: flags).first {
        case "town": return .town
        case "insights": return .insights
        case "friends": return .friends
        case "search": return .search
        case "you": return .you
        default: return nil
        }
    }

    /// The pages a screenshot run's flags open, in order, once the launch is over. The map comes last: an Event's
    /// link lets the map go down.
    static func launchOpens(_ flags: [String] = LaunchFlags.passed) -> [Target] {
        let value = { (flag: LaunchFlags.Flag) in LaunchFlags.values(flag, in: flags).first }
        var opens: [Target] = []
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

    /// Hands the launch's opens to the opener, to open with what waits; a sample Group is read first, so its page
    /// knows whether you're in it.
    func launch(_ flags: [String] = LaunchFlags.passed) {
        atLaunch = Self.launchOpens(flags)
        for case .group(let group) in atLaunch { actions.read([group]) }
    }
}
#endif
