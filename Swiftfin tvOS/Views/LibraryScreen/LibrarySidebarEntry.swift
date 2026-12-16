//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import JellyfinAPI

/// A row in the Library screen's left column.
enum LibrarySidebarEntry: Hashable, Identifiable {

    case recentlyAdded
    case movies
    case tvShows
    case favorites
    case library(BaseItemDto)
    case genre(String)

    static let fixed: [LibrarySidebarEntry] = [.recentlyAdded, .movies, .tvShows, .favorites]

    var id: String {
        switch self {
        case .recentlyAdded:
            "recentlyAdded"
        case .movies:
            "movies"
        case .tvShows:
            "tvShows"
        case .favorites:
            "favorites"
        case let .library(view):
            "library-\(view.id ?? "")"
        case let .genre(name):
            "genre-\(name)"
        }
    }

    // Rows are the same row even after the server sends fresher details for a library
    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.id == rhs.id
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }

    var displayTitle: String {
        switch self {
        case .recentlyAdded:
            L10n.recentlyAdded
        case .movies:
            L10n.movies
        case .tvShows:
            L10n.tvShowsCapitalized
        case .favorites:
            L10n.favorites
        case let .library(view):
            view.displayTitle
        case let .genre(name):
            name
        }
    }

    var systemImage: String {
        switch self {
        case .recentlyAdded:
            "clock"
        case .movies:
            "film"
        case .tvShows:
            "tv"
        case .favorites:
            "heart"
        case let .library(view):
            view.collectionType == .livetv ? "play.tv" : "folder"
        case let .genre(name):
            Self.genreImage(for: name)
        }
    }

    private static func genreImage(for name: String) -> String {
        let images: [(keyword: String, image: String)] = [
            ("action", "burst"),
            ("adventure", "map"),
            ("animation", "paintbrush"),
            ("anime", "paintbrush"),
            ("comedy", "face.smiling"),
            ("crime", "magnifyingglass"),
            ("documentary", "video"),
            ("drama", "theatermasks"),
            ("family", "figure.2.and.child.holdinghands"),
            ("fantasy", "wand.and.stars"),
            ("horror", "moon.stars"),
            ("music", "music.note"),
            ("mystery", "questionmark"),
            ("romance", "heart"),
            ("science fiction", "sparkles"),
            ("sci-fi", "sparkles"),
            ("thriller", "bolt"),
            ("war", "shield"),
            ("western", "sun.dust"),
        ]

        let lowercased = name.lowercased()

        return images.first { lowercased.contains($0.keyword) }?.image ?? "film.stack"
    }

    @MainActor
    func makeLibrary() -> ItemLibrary {
        let staticFilters: ItemFilterCollection

        switch self {
        case .recentlyAdded:
            // A static sort, so this row is always newest first.
            staticFilters = .init(itemTypes: [.movie, .series], sortBy: [.dateCreated], sortOrder: [.descending])
        case .movies:
            staticFilters = .init(itemTypes: [.movie])
        case .tvShows:
            staticFilters = .init(itemTypes: [.series])
        case .favorites:
            staticFilters = .init(itemTypes: [.movie, .series], traits: [.isFavorite])
        case let .genre(name):
            staticFilters = .init(genres: [ItemGenre(stringLiteral: name)], itemTypes: [.movie, .series])
        case let .library(view):
            return ItemLibrary(parent: view, filters: .default)
        }

        return ItemLibrary(parent: BaseItemDto(name: displayTitle), staticFilters: staticFilters)
    }
}
