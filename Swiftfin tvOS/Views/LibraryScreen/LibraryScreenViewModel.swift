//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import FactoryKit
import Foundation
import JellyfinAPI
import Observation

/// Loads the parts of the Library screen's column that come from the server.
@MainActor
@Observable
final class LibraryScreenViewModel {

    private(set) var libraries: [BaseItemDto] = []
    private(set) var genres: [String] = []

    @ObservationIgnored
    @Injected(\.currentUserSession)
    private var userSession: UserSession?

    // Not observed: rows are filled in while the view is being built
    @ObservationIgnored
    private var rows = RecentCache<String, PagingLibraryViewModel<ItemLibrary>>(limit: 12)

    /// The posters for a row, kept so that returning to it doesn't load it again.
    func posters(for entry: LibrarySidebarEntry) -> PagingLibraryViewModel<ItemLibrary> {
        rows.value(for: entry.id) {
            PagingLibraryViewModel(library: entry.makeLibrary())
        }
    }

    func load() async {
        await loadLibraries()
        await loadGenres()
    }

    private func loadLibraries() async {
        let viewModel = PagingLibraryViewModel(library: UserViewLibrary())
        await viewModel.refresh()

        let views: [BaseItemDto] = viewModel.elements.compactMap { element in
            guard case let .userView(entry) = element else { return nil }
            return entry.snapshot
        }

        // Keep what was already listed if this request failed
        guard views.isNotEmpty else { return }

        let kinds: [LibraryViewKind] = views.map { view in
            switch view.collectionType {
            case .movies:
                .movies
            case .tvshows:
                .tvShows
            case .livetv:
                .liveTV
            default:
                .other
            }
        }

        libraries = LibraryRowRules.visibleIndices(of: kinds).map { views[$0] }
    }

    private func loadGenres() async {
        guard let userSession else { return }

        var parameters = Paths.GetGenresParameters()
        parameters.includeItemTypes = [.movie, .series]
        parameters.userID = userSession.user.id

        let request = Paths.getGenres(parameters: parameters)

        guard let response = try? await userSession.client.send(request) else { return }

        genres = (response.value.items ?? []).compactMap(\.name)
    }
}
