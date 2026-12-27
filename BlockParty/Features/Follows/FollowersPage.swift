//
//  FollowersPage.swift
//  Block Party — the people following you, from your Profile's followers count (BP app backlog 34,
//  references/followers-count).
//
//  The Following page's bar over Search's result rows: a face, the name and mutual friends, and
//  Add friend or Friends under it. A face or name opens their Profile. Newest first. Only your own:
//  a neighbour's followers count opens nothing (Jesse, 2026-11-17).
//

import SwiftUI

struct FollowersPage: View {
    @Environment(\.dismiss) private var dismiss
    @State private var rows: [Neighbor]?
    @State private var failed = false

    var body: some View {
        ScrollView(showsIndicators: false) {
            LazyVStack(alignment: .leading, spacing: 0) {
                PageRead(kept: rows.map { !$0.isEmpty }, failed: failed, retry: load,
                         empty: PageNote(title: "No followers yet")) {
                    LoadingRows()
                } content: {
                    ForEach(rows ?? []) { ResultRow(person: $0) }
                }
            }
            .padding(.top, FriendsMetric.resultsTop)
        }
        .refreshable { await load() }
        .safeAreaInset(edge: .top, spacing: 0) { PageBar(title: "Followers") { dismiss() } }
        .background(Hue.paper.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .task { await load() }
    }

    private func load() async {
        do {
            rows = try await Self.read()
            failed = false
        } catch {
            failed = rows == nil
        }
    }

    /// `my_followers`.
    private static func read() async throws -> [Neighbor] {
        try await CommunityAPI(.app).myFollowers()
    }
}
