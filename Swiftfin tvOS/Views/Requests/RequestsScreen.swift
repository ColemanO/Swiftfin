//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import FactoryKit
import SwiftUI

private enum RequestsEntry: CaseIterable, Identifiable {
    case trending
    case movies
    case shows
    case search
    case myRequests
    case server

    var id: Self {
        self
    }

    var displayTitle: String {
        switch self {
        case .trending: L10n.trending
        case .movies: L10n.movies
        case .shows: L10n.tvShows
        case .search: L10n.search
        case .myRequests: L10n.myRequests
        case .server: L10n.server
        }
    }

    var systemImage: String {
        switch self {
        case .trending: "flame"
        case .movies: "film"
        case .shows: "tv"
        case .search: "magnifyingglass"
        case .myRequests: "list.bullet"
        case .server: "server.rack"
        }
    }
}

/// Browse and ask Seerr for movies and shows, laid out like the Library.
struct RequestsScreen: View {

    @FocusState
    private var focusedEntry: RequestsEntry?

    @State
    private var selection: RequestsEntry = .trending

    @State
    private var viewModel = Container.shared.requestsViewModel()

    private var column: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                ForEach(RequestsEntry.allCases) { entry in
                    Button {
                        selection = entry
                    } label: {
                        Label {
                            Text(entry.displayTitle)
                                .lineLimit(1)
                        } icon: {
                            Image(systemName: entry.systemImage)
                                .font(.caption)
                                .frame(width: 44, height: 44)
                                .background(.gray.opacity(0.25), in: Circle())
                        }
                    }
                    .buttonStyle(SidebarColumnButtonStyle(isSelected: selection == entry))
                    .focused($focusedEntry, equals: entry)
                }
            }
            .padding(.top, 40)
            .padding(.bottom, 60)
        }
        .scrollClipDisabled()
        .scrollIndicators(.hidden)
        .defaultFocus($focusedEntry, selection, priority: .userInitiated)
    }

    @ContentBuilder
    private var pane: some View {
        switch selection {
        case .trending:
            SeerrBrowseGrid(viewModel: viewModel, list: viewModel.list(.trending))
        case .movies:
            SeerrBrowseGrid(viewModel: viewModel, list: viewModel.list(.movies))
        case .shows:
            SeerrBrowseGrid(viewModel: viewModel, list: viewModel.list(.shows))
        case .search:
            SeerrSearchView(viewModel: viewModel)
        case .myRequests:
            MyRequestsView(viewModel: viewModel)
        case .server:
            server
        }
    }

    private var server: some View {
        VStack(spacing: 30) {
            Text(viewModel.address)
                .foregroundStyle(.secondary)

            Button(L10n.seerrForgetServer, role: .destructive) {
                selection = .trending
                viewModel.disconnect()
            }
        }
        .frame(width: 1400)
        .frame(maxHeight: .infinity)
    }

    private var columns: some View {
        HStack(spacing: 75) {
            column
                .frame(width: 320)
                .focusSection()

            pane
                .frame(width: 1400)
                .focusSection()
        }
        .padding(.leading, 45)
        .padding(.trailing, 80)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .ignoresSafeArea(edges: [.horizontal, .bottom])
        // Arriving from elsewhere returns to the row being shown
        .onChange(of: focusedEntry) { previous, current in
            if previous == nil, current != nil, current != selection {
                focusedEntry = selection
            }
        }
        .task(id: focusedEntry) {
            guard let focusedEntry, focusedEntry != selection else { return }

            try? await Task.sleep(for: .milliseconds(150))

            guard !Task.isCancelled else { return }

            selection = focusedEntry
        }
    }

    var body: some View {
        Group {
            if viewModel.client == nil {
                SeerrConnectView(viewModel: viewModel)
            } else {
                columns
            }
        }
        .onAppear {
            viewModel.sync()
        }
    }
}

extension TabItem {

    static var requests: TabItem {
        TabItem(
            id: "tv-requests",
            title: L10n.requests,
            systemImage: "plus.rectangle.on.rectangle"
        ) {
            RequestsScreen()
                .toolbar(.hidden, for: .navigationBar)
        }
    }
}
