//
//  ProfileView.swift
//  Block Party — your Profile (five-tabs 03), pushed on the shell's stack from the round button at the top right of
//  Town and Search (you-tab 17; it was the You tab until then), the profile page (`ProfilePage`, BP app
//  references/profile-simple, you-tab 15): Instagram's head, then four tabs, Going (your full Calendar
//  and Agenda, `YouPage`), Posts (backlog 71), Groups and Liked (`LikedList`); only you see them. Back at the top left; at the top right
//  ☰ in a flat white circle (and an Owner's paper plane): your settings push from it, as an Event page does. Under
//  your bio, Edit profile and Share profile.
//
//  Motion: press-scale on every control.
//

import SwiftUI

/// Your Profile on the shell's stack (you-tab 17): `Opener.Target.profile`.
struct ProfileRoute: Hashable {}

struct ProfileView: View {
    /// Your name, photo and switches, kept in the shell (`AppSession`) so coming back to You
    /// shows them at once while they read again.
    let model: ProfileModel
    /// What you hearted, the Liked tab's read (`AppSession.likes`).
    let likes: YouModel
    @EnvironmentObject private var auth: AuthStore
    /// Where a tap goes: the shell's stack, and the map as the Town bar's yellow disc opens it.
    @Environment(Opener.self) private var opener
    @Environment(FriendsBook.self) private var friendsBook
    /// Your three weeks of Going, the You tab's (`RootView`), and the Town's Groups, for yours.
    @Environment(YouModel.self) private var you
    @Environment(GroupsModel.self) private var groups
    @Environment(OwnerModel.self) private var owner
    @Environment(SearchModel.self) private var search
    @Environment(\.dismiss) private var dismiss

    @State private var editing = ProfileView.debugEdit()
    @State private var showingCode = false
    /// Start a group's sheet, from the last row of your Groups (BP app start-a-group 02).
    @State private var startingGroup = false
    /// Switch, from a tap on your name (business-accounts 09).
    @State private var switching = false
    /// Connect LinkedIn, from Add your LinkedIn's Add (onboarding-fixes 08).
    @State private var addingLinkedIn = false
    /// Your posts, the Posts tab (backlog 71), read each time it opens.
    @State private var posts = PostsRead(of: try? Supabase.app.userID) { try await CommunityAPI(.app).personPosts() }
    /// Add your LinkedIn's ✕ was tapped for this account: the row never comes back.
    @State private var linkedInHidden = LinkedIn.hidden(AuthStore.shared.userId)

    /// DEBUG-only: force the edit sheet open on launch so it can be screenshotted
    /// headlessly. No effect in release.
    private static func debugEdit() -> Bool {
        LaunchFlags.has(.profileEdit)
    }

    var body: some View {
        ProfilePage(face: face, calendar: YouPage(model: you, open: { opener.open(.event($0)) }, openGroup: { opener.open(.group($0)) },
                                                       findEvents: { opener.open(.calendar(opener.firstEventDay(from: $0))) }),
                    liked: LikedList(model: likes), posts: posts, business: business, linkedIn: linkedInRow,
                    canSwitch: owner.linked != nil,
                    // An Owner's tab bar has no Friends tab: the list of every Group in its place. Not before the
                    // Groups are read, so a member is never told "No Groups yet".
                    findGroups: groups.all == nil ? nil : { opener.open(owner.business ? .friends(.groups) : .friendsTab(.groups)) }) {
            HStack(spacing: ProfileMetric.glassBoxGap) {
                // Back, as a neighbour's Profile has it (you-tab 17).
                TopBack { dismiss() }
                Spacer(minLength: 0)
                // A business account's tab bar has no Friends tab: Messages comes here until Switch
                // (Jesse, 2026-12-06, business-accounts 03 and 09).
                if owner.business { MessagesPlane(circled: true) }
                // Instagram's ☰ for Settings (you-tab 15).
                SettingsButton()
            }
        } row: {
            RelationButtons.rowButton("Edit profile", ink: false, label: "Edit profile") {
                Haptics.selection()
                editing = true
            }
            // Your code: only a real account can be found, so the quiet one's would lead nowhere.
            if friendsBook.hasAccount() {
                RelationButtons.rowButton("Share profile", ink: false, label: "Share your profile") {
                    Haptics.selection()
                    showingCode = true
                }
            }
        } edit: {
            Haptics.selection()
            editing = true
        } openEvent: { opener.open(.event($0)) } openGroup: { opener.open(.group($0)) }
        openFriends: { opener.open(.friends(.allFriends)) } openFollowing: { opener.open(.following) }
        openFollowers: { opener.open(.friends(.followers)) }
        startGroup: { startingGroup = true }
        switchName: { Haptics.selection(); switching = true }
        // On every visit, and for another account while it is open (`AppSession` has cleared the last one's).
        .visitTask(id: auth.accountKey) { await model.load() }
        // On your color's glass once you picked one (BP app backlog 133), white with none; the clock goes white over
        // it, as on a neighbour's page (Town takes its black hold back).
        .environment(\.pageGlass, model.color.map { PageGlass.profile.wearing($0) })
        .onChange(of: model.color != nil, initial: true) { _, glass in
            if glass { AppearanceStore.shared.releaseClock() }
        }
        .sheet(isPresented: $editing) { EditProfileView(model: model) }
        .sheet(isPresented: $switching) { OwnerSwitchSheet(me: model, places: search.items) }
        .sheet(isPresented: $startingGroup) {
            StartGroupSheet(groups: groups.all ?? []) { opener.open(.group($0)) }
        }
        // Your code, Apple's sheet (`YourCodeSheet`).
        .sheet(isPresented: $showingCode) { YourCodeSheet { opener.push($0) } }
        .sheet(isPresented: $addingLinkedIn) {
            LinkedInCard { model.linkedin = $0.absoluteString }
        }
        // The row fades in when your Going offers it, and out on ✕ or a saved link, the tabs gliding with it.
        .animation(Motion.smooth, value: showsLinkedInRow)
        .onChange(of: auth.accountKey) { linkedInHidden = LinkedIn.hidden(auth.userId) }
    }

    /// Once your row is read, so a link you saved never flashes the row while it loads.
    private var showsLinkedInRow: Bool {
        let samples = LaunchFlags.has(.linkedinRow)
        return (model.rowRead || samples)
            && LinkedIn.showsRow(offered: model.linkedInOffered, link: model.linkedin,
                                 realAccount: model.canDescribe || samples, hidden: linkedInHidden)
    }

    /// Add your LinkedIn under your buttons: offered by your pick or your Going, with no link yet (onboarding-fixes 08).
    private var linkedInRow: AddLinkedInRow? {
        guard showsLinkedInRow else { return nil }
        return AddLinkedInRow {
            Haptics.selection()
            addingLinkedIn = true
        } hide: {
            Haptics.selection()
            LinkedIn.hide(auth.userId)
            linkedInHidden = true
        }
    }

    /// Your Place under your buttons: your Claim, else your open Add your business request (business-accounts 19).
    private var business: YourBusinessRow? {
        if let mine = owner.mine { return YourBusinessRow(mine: mine) }
        return owner.asked.map { YourBusinessRow(mine: nil, asked: $0) }
    }

    /// Your page: your counts, the groups you're in (this session's joins laid over the read, one just joined from
    /// Groups to join held there on Joined a moment: `GroupsModel.split`, first-look 07), your bio or "+ Add bio".
    private var face: ProfileFace {
        let bio = model.bio.trimmingCharacters(in: .whitespacesAndNewlines)
        let split = groups.split(now: Date())
        return ProfileFace(
            name: model.displayName.isEmpty ? "Add your name" : model.displayName,
            avatarUrl: model.avatarUrl,
            bio: bio.isEmpty ? nil : bio,
            friends: model.extras?.friends,
            following: model.extras?.following,
            followers: model.extras?.followers,
            countsLoading: model.countsLoading,
            groups: split.mine,
            toJoin: Self.toJoin(split),
            addsBio: bio.isEmpty && model.canDescribe,
            // Only while it's offered to you (your pick, or two Business & networking Events): Edit profile changes it.
            linkedin: model.linkedInOffered ? model.linkedin.flatMap(URL.init(string:)) : nil)
    }

    /// Until you're in a Group, the Friends tab's first two Groups to join (its order: invited first, then the soonest
    /// get-together), so a new neighbour's Groups is more than Start a group (BP app first-look 07). None once you're in one.
    static func toJoin(_ split: (mine: [TownGroup], open: [TownGroup])) -> [TownGroup] {
        split.mine.isEmpty ? Array(split.open.prefix(2)) : []
    }
}
