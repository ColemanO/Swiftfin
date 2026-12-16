//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import Foundation

enum SeerrSeasonRules {

    /// The seasons Seerr would still accept, matching the server's own rule. Specials are left out.
    static func requestable(_ title: SeerrTitle) -> [Int] {
        // In the library already, fully or partly. 1 is unknown and 7 is deleted.
        let inLibrary = (title.mediaInfo?.seasons ?? [])
            .filter { ![nil, 1, 7].contains($0.status) }
            .map(\.seasonNumber)

        // In a request that is still open. 3 is declined and 5 is completed.
        let requested = (title.mediaInfo?.requests ?? [])
            .filter { $0.is4k != true && $0.status != 3 && $0.status != 5 }
            .flatMap { $0.seasons ?? [] }
            .map(\.seasonNumber)

        let taken = Set(inLibrary + requested)

        return title.seasons
            .filter { $0.seasonNumber > 0 && $0.episodeCount != 0 && !taken.contains($0.seasonNumber) }
            .map(\.seasonNumber)
    }
}
