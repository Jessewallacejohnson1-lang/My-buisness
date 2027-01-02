//
//  ShellPages.swift
//  Block Party — every page the shell's one stack shows (BP app codebase-health-3 06). The `Opener` decides what
//  goes on the stack; this is the one table of what each value opens, and every page gets the same shared models
//  here (`ShellPage`), so none can open without one. A new page: a target in `Opener` and a line here.
//

import SwiftUI

struct ShellPages: ViewModifier {
    let session: AppSession

    func body(content: Content) -> some View {
        content
            // Out of the Town card tapped, its picture growing into the page (card-opens-luma 03).
            .navigationDestination(for: FeedCardItem.self) { item in
                ZoomedPage(id: item.id, opener: session.opener) {
                    EventPage(item: item)
                        .timesOpen("event")
                        .onAppear { session.opener.eventPageAppeared(item.id) }
                        .modifier(ShellPage(session: session))
                }
            }
            // Messages and a chat (five-tabs 05).
            .navigationDestination(for: ChatRoute.self) { route in
                Group {
                    switch route {
                    case .messages: MessagesPage().timesOpen("messages")
                    case .requests: RequestsPage()
                    case .chat(let chat): ChatPage(chat: chat).timesOpen("chat")
                    case .person(let person): ChatPage(chat: nil, person: person)
                    case .group(let id, let others, let name):
                        ChatPage(chat: nil, groupID: id, groupOthers: others, groupName: name)
                    case .going(let card, let isHost):
                        ChatPage(chat: nil, event: card, eventHost: isHost)
                    case .groupChat(let group):
                        ChatPage(chat: nil, club: group)
                    case .groupPage(let group):
                        GroupPage(group: group, fromChat: true).timesOpen("group")
                    }
                }
                .modifier(ShellPage(session: session))
            }
            .navigationDestination(for: FriendsRoute.self) { route in
                Group {
                    switch route {
                    case .contacts: FriendsContactsPage()
                    case .allFriends: FriendsAllPage(groups: false)
                    case .groups: FriendsAllPage(groups: true)
                    case .requests: FriendsAllPage(groups: false, requests: true)
                    case .followers: FollowersPage()
                    case .facebook: FriendsFacebookPage()
                    }
                }
                .modifier(ShellPage(session: session))
            }
            // A neighbour's page, from any name or face.
            .navigationDestination(for: Neighbor.self) {
                NeighborPage(neighbor: $0).timesOpen("profile").modifier(ShellPage(session: session))
            }
            // A person's page from a host row or Following (follows 08).
            .navigationDestination(for: FollowedPersonRoute.self) {
                FollowedNeighborPage(row: $0.row).timesOpen("profile").modifier(ShellPage(session: session))
            }
            // A local team's page, from its picture on a game card (hello-drop 03), Search or Following: the team as
            // Search has it, its own logo and colours from the first frame (inside-cards 33), and a town team's one
            // sport, so its page opens with no activities skeleton from anywhere (school-search 13).
            .navigationDestination(for: Game.Team.self) { team in
                TeamPage(team: session.searchModel.asSearchHasIt(team))
                    .timesOpen("team").modifier(ShellPage(session: session))
            }
            // A team's own page, from a starred program's card on the Friends tab (friends 18).
            .navigationDestination(for: TeamSeasonRoute.self) {
                TeamSeasonPage(route: $0).modifier(ShellPage(session: session))
            }
            // A Place's page, from Search, a host row, a mark on a card or your own business row (place-page-open 01).
            .navigationDestination(for: PlaceRoute.self) { BusinessPage(item: $0.item).modifier(ShellPage(session: session)) }
            // A group's page (rsvp-and-groups 05).
            .navigationDestination(for: TownGroup.self) {
                GroupPage(group: $0).timesOpen("group").modifier(ShellPage(session: session))
            }
            // The Town's own page or its City's, and a board's, from its row (follows 04).
            .navigationDestination(for: TownPageKind.self) {
                TownPageView(shown: $0).timesOpen("town-page").modifier(ShellPage(session: session))
            }
            .navigationDestination(for: TownBoardRoute.self) { TownBoardPage(route: $0).modifier(ShellPage(session: session)) }
            // Your Profile, from your picture at the top right of Town, Friends and Search (you-tab 20); switched to your
            // Place, its page (business-accounts 14).
            .navigationDestination(for: ProfileRoute.self) { _ in
                OwnerYou(me: session.profile) { ProfileView(model: session.profile, likes: session.likes) }
                    .timesOpen("you")
                    .modifier(ShellPage(session: session))
            }
            // Settings, from ☰ on your Profile or your Place's page (business-accounts 31), and its Privacy.
            .navigationDestination(for: SettingsRoute.self) { _ in
                SettingsPage(model: session.profile).timesOpen("settings").modifier(ShellPage(session: session))
            }
            .navigationDestination(for: PrivacyRoute.self) { _ in
                PrivacyPage(model: session.profile).modifier(ShellPage(session: session))
            }
            // Settings' Appearance (settings-appearance 01).
            .navigationDestination(for: AppearanceRoute.self) { _ in
                AppearancePage(model: session.profile).modifier(ShellPage(session: session))
            }
            // The Town feed's "Going ›" (town-feed 87).
            .navigationDestination(for: GoingRoute.self) { _ in GoingPage(model: session.you).modifier(ShellPage(session: session)) }
            // The Town feed's "Today / Sunday ›" (town-feed 96).
            .navigationDestination(for: TodayRoute.self) { _ in TodayPage(calendar: session.calendar).modifier(ShellPage(session: session)) }
            // Settings' Following list (follows 02).
            .navigationDestination(for: FollowingRoute.self) { _ in FollowingPage().modifier(ShellPage(session: session)) }
            // The bell's page (school-activities 04), and an Event from it, which isn't counted as a Town feed open.
            .navigationDestination(for: NotificationsRoute.self) { _ in
                NotificationsPage(pill: session.helloPill, profile: session.profile).timesOpen("bell").modifier(ShellPage(session: session))
            }
            // A Search tile's page (backlog 89).
            .navigationDestination(for: SearchChip.self) { SearchTilePage(chip: $0).modifier(ShellPage(session: session)) }
            // The Event calendar from the Friends tab's week (five-tabs 13, 17).
            .navigationDestination(for: CalendarRoute.self) {
                EventCalendarPage(day: $0.day).timesOpen("calendar").modifier(ShellPage(session: session))
            }
            // Insights from the strip on your own page, and one Event's or News story's (business-accounts 11).
            .navigationDestination(for: InsightsRoute.self) { _ in
                InsightsTab(pushed: true).modifier(ShellPage(session: session))
            }
            .navigationDestination(for: InsightsItemRoute.self) {
                InsightsItemPage(item: $0.item).modifier(ShellPage(session: session))
            }
            .navigationDestination(for: NoticeEventRoute.self) { EventPage(item: $0.item).modifier(ShellPage(session: session)) }
            // A post that names you, from the bell (town-feed 60).
            .navigationDestination(for: PostRoute.self) {
                PostPage(post: $0.post, comments: $0.comments).modifier(ShellPage(session: session))
            }
            .navigationDestination(for: TagRoute.self) { TagPage(tag: $0.tag).modifier(ShellPage(session: session)) }
            // A News with its post's own words, from its card or the hello pill (town-feed 65); out of a Newsroom's card
            // it grows as an Event's page does (news 07).
            .navigationDestination(for: NewsRoute.self) { route in
                ZoomedPage(id: route.news.id, opener: session.opener) {
                    NewsPage(news: route.news, comments: route.comments).timesOpen("news").modifier(ShellPage(session: session))
                }
            }
            #if DEBUG
            // Apple's bar hidden, as every real page hides it: shown, it came in on a push from Town alone.
            .navigationDestination(for: FrameGapRuns.BlankRoute.self) { _ in
                Color.red.ignoresSafeArea().toolbar(.hidden, for: .navigationBar).timesOpen("blank")
            }
            #endif
    }
}

/// What every page on the shell's stack is given, beyond what the shell puts over the whole app: the Town feed (an
/// Event's Not interested and Report, the bell's Events, a Town page's Events as the feed has them) and Search's
/// places and Groups (a Place host, a Group's New event). Pages read them as required models.
struct ShellPage: ViewModifier {
    let session: AppSession

    func body(content: Content) -> some View {
        content
            .environment(session.townFeed)
            .environment(session.searchModel)
            .environment(session.calendar)
            // A pushed page's preferences stop at its stack, so the shell's dim never sees its pictures: each page
            // dims for its own (the Picture press, framed-card 04; the Event page's host and map showed no dim).
            .picturePressDim(overToasts: true)
            // A page on the stack from the first frame (`LeftOff`) comes up with no root page ever shown to turn the
            // swipe back on (BP app backlog 157).
            .background { SwipeBack(on: !session.profile.deletingAccount).frame(width: 0, height: 0) }
    }
}
