//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import Foundation

// Kept to Foundation so `Tools/SeerrTests` can compile it on its own.

enum SeerrMediaType: String, Codable, Hashable {
    case movie
    case tv
}

struct SeerrSeasonStatus: Decodable, Hashable {
    let seasonNumber: Int
    let status: Int?
}

struct SeerrRequestSummary: Decodable, Hashable {
    let id: Int
    let status: Int
    let createdAt: String?
    let is4k: Bool?
    let seasons: [SeerrSeasonStatus]?
}

/// What Seerr knows about a title that has been requested or is in the library.
struct SeerrMediaInfo: Decodable, Hashable {
    let status: Int?
    let jellyfinMediaId: String?
    let requests: [SeerrRequestSummary]?
    let seasons: [SeerrSeasonStatus]?
}

struct SeerrSeason: Decodable, Hashable {
    let seasonNumber: Int
    let name: String?
    let episodeCount: Int?
}

/// A movie or show as the app uses it.
struct SeerrTitle: Identifiable, Hashable {
    let mediaType: SeerrMediaType
    let tmdbID: Int
    let name: String
    let year: String?
    let overview: String?
    let posterPath: String?
    var mediaInfo: SeerrMediaInfo?
    /// Only filled in by the details request.
    var seasons: [SeerrSeason]

    var id: String {
        "\(mediaType.rawValue)-\(tmdbID)"
    }

    var posterURL: URL? {
        guard let posterPath, posterPath.isEmpty == false else { return nil }
        return URL(string: "https://image.tmdb.org/t/p/w300_and_h450_face\(posterPath)")
    }

    var state: SeerrState {
        SeerrState(media: mediaInfo)
    }

    /// Only meaningful for a title from the details request, which has the seasons.
    var canRequest: Bool {
        state.canRequest(mediaType) && (mediaType == .movie || SeerrSeasonRules.requestable(self).isEmpty == false)
    }
}

/// The shape of a search, trending or details reply.
struct SeerrResult: Decodable {
    let id: Int
    let mediaType: String?
    let title: String?
    let name: String?
    let releaseDate: String?
    let firstAirDate: String?
    let overview: String?
    let posterPath: String?
    let mediaInfo: SeerrMediaInfo?
    let seasons: [SeerrSeason]?

    /// Nil for people and collections. Details replies carry no media type, so pass it.
    func title(as known: SeerrMediaType? = nil) -> SeerrTitle? {
        guard let type = known ?? mediaType.flatMap(SeerrMediaType.init(rawValue:)),
              let displayName = title ?? name
        else { return nil }

        let date = (type == .movie ? releaseDate : firstAirDate) ?? ""

        return SeerrTitle(
            mediaType: type,
            tmdbID: id,
            name: displayName,
            year: date.count >= 4 ? String(date.prefix(4)) : nil,
            overview: overview,
            posterPath: posterPath,
            mediaInfo: mediaInfo,
            seasons: seasons ?? []
        )
    }
}

struct SeerrUser: Decodable, Hashable {
    let id: Int
}

/// One entry in the request list. It carries no name or poster.
struct SeerrRequestRecord: Decodable, Identifiable, Hashable {
    struct Media: Decodable, Hashable {
        let tmdbId: Int
        let mediaType: SeerrMediaType
        let status: Int?
        let jellyfinMediaId: String?
    }

    let id: Int
    let status: Int
    let createdAt: String?
    let is4k: Bool?
    let media: Media
    let seasons: [SeerrSeasonStatus]?

    var state: SeerrState {
        SeerrState(
            media: SeerrMediaInfo(
                status: media.status,
                jellyfinMediaId: media.jellyfinMediaId,
                requests: [
                    SeerrRequestSummary(id: id, status: status, createdAt: createdAt, is4k: false, seasons: seasons),
                ],
                seasons: nil
            )
        )
    }
}

struct SeerrRequestPage: Decodable {
    private struct PageInfo: Decodable {
        let results: Int
    }

    private let pageInfo: PageInfo
    let results: [SeerrRequestRecord]

    /// How many requests there are in all.
    var total: Int {
        pageInfo.results
    }
}

struct SeerrResultPage: Decodable {
    let page: Int
    let totalPages: Int
    let results: [SeerrResult]

    var titles: [SeerrTitle] {
        results.compactMap { $0.title() }
    }
}
