//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import SwiftUI

/// What the signed-in user has asked for, newest first.
struct MyRequestsView: View {

    let viewModel: RequestsViewModel

    @Router
    private var router

    private var requests: SeerrRequestsModel {
        viewModel.myRequests
    }

    private func select(_ row: SeerrRequestRow) {
        let state = row.record.state

        if state == .available || state == .partlyAvailable,
           let itemID = row.record.media.jellyfinMediaId,
           itemID.isNotEmpty
        {
            router.route(to: .item(id: itemID))
        } else if let title = row.title {
            router.route(to: .seerrTitle(title, viewModel: viewModel))
        }
    }

    private func subtitle(_ row: SeerrRequestRow) -> String {
        let seasons = (row.record.seasons ?? []).map(\.seasonNumber).sorted()
        let parts: [String?] = [
            row.record.state.displayTitle,
            seasons.isEmpty ? nil : "\(L10n.seasons) \(seasons.map(String.init).joined(separator: ", "))",
        ]

        return parts.compactMap(\.self).joined(separator: " · ")
    }

    private func button(for row: SeerrRequestRow) -> some View {
        Button {
            select(row)
        } label: {
            HStack(spacing: 30) {
                SeerrPosterImage(title: row.title)
                    .frame(width: 80, height: 120)

                VStack(alignment: .leading, spacing: 6) {
                    Text(row.title?.name ?? L10n.unknown)
                        .font(.callout)
                        .lineLimit(1)

                    Text(subtitle(row))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Spacer()

                if let systemImage = row.record.state.systemImage {
                    Image(systemName: systemImage)
                        .foregroundStyle(row.record.state.tint)
                }
            }
            .padding(12)
        }
        .buttonStyle(.card)
    }

    @ContentBuilder
    private var content: some View {
        if requests.rows.isNotEmpty {
            LazyVStack(spacing: 30) {
                ForEach(requests.rows) { row in
                    button(for: row)
                        .onAppear {
                            guard row.id == requests.rows.last?.id else { return }
                            requests.loadMore()
                        }
                }
            }
            .frame(width: 1200)
        } else if let error = requests.error {
            ErrorView(error: error)
                .refreshable {
                    requests.reload()
                }
                .containerRelativeFrame(.vertical)
        } else if requests.total == 0 {
            ContentUnavailableView(L10n.seerrNoRequests, systemImage: "list.bullet")
                .containerRelativeFrame(.vertical)
        } else {
            ProgressView()
                .containerRelativeFrame(.vertical)
        }
    }

    var body: some View {
        ScrollView {
            content
                .frame(width: 1400)
                .padding(.top, 40)
                .padding(.bottom, 60)
        }
        .scrollClipDisabled()
        .scrollIndicators(.hidden)
        .onAppear {
            requests.reload()
        }
    }
}
