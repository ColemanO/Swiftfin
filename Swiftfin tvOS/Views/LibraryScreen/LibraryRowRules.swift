//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

/// The kind of a Jellyfin library, as far as the Library screen's column cares.
enum LibraryViewKind {

    case movies
    case tvShows
    case liveTV
    case other
}

enum LibraryRowRules {

    /// The libraries that need their own row. A lone movie or show library is already covered by the Movies or TV Shows row.
    static func visibleIndices(of kinds: [LibraryViewKind]) -> [Int] {
        let movieCount = kinds.filter { $0 == .movies }.count
        let showCount = kinds.filter { $0 == .tvShows }.count

        return kinds.indices.filter { index in
            switch kinds[index] {
            case .movies:
                movieCount > 1
            case .tvShows:
                showCount > 1
            case .liveTV, .other:
                true
            }
        }
    }
}
