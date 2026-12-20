//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import Foundation

/// What the merge needs to know about one item, kept apart from the item type so
/// the rules can be tested on their own.
struct ContinueWatchingCandidate<Element> {

    let element: Element
    let id: String
    /// The show an episode belongs to. `nil` for movies and anything without a show.
    let seriesID: String?
    let lastPlayed: Date?
    let season: Int
    let episode: Int

    /// True when this candidate is the one to keep over `other` for the same show.
    func isNewer(than other: ContinueWatchingCandidate<Element>) -> Bool {
        switch (lastPlayed, other.lastPlayed) {
        case let (mine?, theirs?) where mine != theirs:
            return mine > theirs
        case (_?, nil):
            return true
        case (nil, _?):
            return false
        default:
            return (season, episode) > (other.season, other.episode)
        }
    }
}

enum ContinueWatchingMerge {

    /// Builds one "Continue Watching" list from in-progress items and next episodes.
    ///
    /// - Only the newest in-progress episode of each show is kept, so old episodes that
    ///   were never marked watched do not crowd the row. Movies are never merged.
    /// - A show that already has an in-progress episode contributes no next episode.
    /// - Order is in-progress items first, then next episodes, each in the order given.
    static func merge<Element>(
        resume: [ContinueWatchingCandidate<Element>],
        nextUp: [ContinueWatchingCandidate<Element>],
        limit: Int
    ) -> [Element] {
        var newestBySeries: [String: ContinueWatchingCandidate<Element>] = [:]

        for candidate in resume {
            guard let seriesID = candidate.seriesID else { continue }

            if let current = newestBySeries[seriesID], !candidate.isNewer(than: current) {
                continue
            }

            newestBySeries[seriesID] = candidate
        }

        var seenIDs = Set<String>()
        var result: [Element] = []

        for candidate in resume {
            if let seriesID = candidate.seriesID, newestBySeries[seriesID]?.id != candidate.id {
                continue
            }

            if seenIDs.insert(candidate.id).inserted {
                result.append(candidate.element)
            }
        }

        for candidate in nextUp {
            if let seriesID = candidate.seriesID, newestBySeries[seriesID] != nil {
                continue
            }

            if seenIDs.insert(candidate.id).inserted {
                result.append(candidate.element)
            }
        }

        return Array(result.prefix(limit))
    }
}
