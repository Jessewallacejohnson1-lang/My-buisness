//
//  InterestsSheet.swift
//  Block Party — your Interests, from Settings (BP app settings-appearance 01; Edit profile's until then): onboarding's
//  rows in the app's one kind of edit sheet, keeping at least one thing picked or followed.
//

import SwiftUI

struct InterestsSheet: View {
    let model: ProfileModel
    @Environment(\.dismiss) private var dismiss
    @Environment(RealLifeActions.self) private var actions

    @State private var picked: [String]
    /// What Schools can show: nil while reading, empty when the read failed.
    @State private var schools: [FollowSuggestion]?
    /// Follows tapped here, sent with the check as the picks are, so the X leaves both as they were.
    @State private var heldFollows: [FollowTarget: Bool] = [:]
    @State private var saveProblem: ProfileModel.SaveProblem?

    init(model: ProfileModel) {
        self.model = model
        // Picks no longer on the rows go when you come to change them.
        _picked = State(initialValue: Interests.onRows(model.interestIds))
    }

    private var count: Int {
        Interests.count(picked) + FollowSuggestions.schoolTargets(in: schools ?? []).filter { isFollowing($0) }.count
    }

    /// Anything the check would send. A pick taken off and put back is no change, whatever its place in the list.
    private var changed: Bool {
        Set(picked) != Set(Interests.onRows(model.interestIds))
            || heldFollows.contains { actions.follow($0.key).isFollowing != $0.value }
    }

    var body: some View {
        NavigationStack {
            // Onboarding's white card on the app's white (BP app backlog 44), one look for both (Jesse, 2026-11-09).
            InterestRows(picked: $picked, schools: schools, retrySchools: { schools = nil; await loadSchools() },
                         isFollowing: { isFollowing($0) }, toggleFollow: { toggleFollow($0) },
                         schoolsOpened: { readSchools() }, bottomInset: 40) {
                EmptyView()
            }
            // With the last pick off, the check is grey: the line says why.
            .safeAreaInset(edge: .top, spacing: 0) {
                SaveProblemLine(line: changed && count == 0 ? "Pick 1" : saveProblem?.line)
                    .animation(.easeOut(duration: 0.2), value: count == 0)
            }
            .background(Hue.paper.ignoresSafeArea())
            .editSheet("Interests", changed: changed, canSave: changed && count > 0) { try await save() }
        }
        .presentationDetents([.large])
        .task { if schools == nil { await loadSchools() } }
        // Opened before your row landed: its Interests come in then, unless you've changed them (break-it 02).
        .onChange(of: model.interestIds) { old, new in
            if picked == Interests.onRows(old) { picked = Interests.onRows(new) }
        }
    }

    private func isFollowing(_ target: FollowTarget) -> Bool {
        heldFollows[target] ?? actions.follow(target).isFollowing
    }

    private func toggleFollow(_ target: FollowTarget) {
        heldFollows[target] = !isFollowing(target)
        let college = FollowSuggestions.collegeTargets(in: schools ?? [])
        // Following under the college picks Campus life; an unfollow leaves it to take off (onboarding 48).
        guard college.contains(target), isFollowing(target) else { return }
        picked = Interests.withCollege(picked)
    }

    /// Which schools you follow, then their tiles, so a tile never says Follow on one you do. Without the follows
    /// it's a failed read: nothing could say which you follow.
    private func loadSchools() async {
        guard let follows = try? await CommunityAPI(.app).myFollows() else {
            schools = []
            return
        }
        actions.read(following: follows.map(\.target))
        schools = (try? await FollowSuggestions.loadSchools()) ?? []
    }

    /// Schools opened with nothing read (no signal back then): read again.
    private func readSchools() {
        guard schools?.isEmpty == true else { return }
        schools = nil
        Task { await loadSchools() }
    }

    /// The picks, then the schools: a follow goes only once the row's write went through. A no keeps the sheet open.
    private func save() async throws {
        saveProblem = nil
        if let problem = await model.save(interests: picked) {
            withAnimation(.easeOut(duration: 0.2)) { saveProblem = problem }
            throw EditSheetRefused(reason: problem.line)
        }
        for (target, follow) in heldFollows where actions.follow(target).isFollowing != follow {
            actions.toggleFollow(target)
        }
        Haptics.success()
        dismiss()
    }
}
