//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import Foundation

/// What a title shows, worked out from Seerr's media and request numbers.
enum SeerrState: Hashable {
    case available
    case partlyAvailable
    case blocked
    case declined
    case failed
    case processing
    case pending
    case approved
    case notRequested

    private enum Media {
        static let pending = 2
        static let processing = 3
        static let partlyAvailable = 4
        static let available = 5
        static let blocked = 6
    }

    private enum Request {
        static let pending = 1
        static let approved = 2
        static let declined = 3
        static let failed = 4
    }

    init(media: SeerrMediaInfo?) {
        // 4K requests are a separate track that this app doesn't show
        let newest = media?.requests?
            .filter { $0.is4k != true }
            .max { ($0.createdAt ?? "", $0.id) < ($1.createdAt ?? "", $1.id) }?
            .status
        let status = media?.status

        if status == Media.available {
            self = .available
        } else if status == Media.partlyAvailable {
            self = .partlyAvailable
        } else if status == Media.blocked {
            self = .blocked
        } else if newest == Request.declined {
            self = .declined
        } else if newest == Request.failed {
            self = .failed
        } else if status == Media.processing {
            self = .processing
        } else if newest == Request.pending || status == Media.pending {
            self = .pending
        } else if newest == Request.approved {
            self = .approved
        } else {
            self = .notRequested
        }
    }

    /// Whether Seerr would accept a request. A show also needs a season left to ask for.
    func canRequest(_ type: SeerrMediaType) -> Bool {
        switch self {
        case .declined, .notRequested:
            true
        case .failed, .partlyAvailable:
            type == .tv
        case .available, .blocked, .processing, .pending, .approved:
            false
        }
    }
}
