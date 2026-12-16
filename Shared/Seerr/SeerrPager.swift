//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import Foundation

/// The titles gathered so far from a paged Seerr list.
struct SeerrPager {

    /// Keeps a long scroll from filling up a small Apple TV.
    static let limit = 200

    private(set) var titles: [SeerrTitle] = []
    /// Nil once there is nothing more to ask for.
    private(set) var nextPage: Int? = 1

    private var ids: Set<String> = []

    mutating func append(_ reply: SeerrResultPage, for page: Int) {
        guard page == nextPage else { return }

        // Seerr's lists can shift between pages and repeat a title
        for title in reply.titles where titles.count < Self.limit && ids.insert(title.id).inserted {
            titles.append(title)
        }

        nextPage = page < reply.totalPages && titles.count < Self.limit ? page + 1 : nil
    }

    mutating func update(_ title: SeerrTitle) {
        guard let index = titles.firstIndex(where: { $0.id == title.id }) else { return }

        titles[index] = title
    }
}
