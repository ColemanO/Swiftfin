//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import Foundation

struct SeerrRequestRow: Identifiable, Hashable {
    let record: SeerrRequestRecord
    /// Nil if its details couldn't be fetched.
    let title: SeerrTitle?

    var id: Int {
        record.id
    }
}

/// The user's requests with each one's name and poster, which the request list doesn't carry.
actor SeerrRequestList {

    typealias Page = @Sendable (_ skip: Int, _ take: Int) async throws -> SeerrRequestPage
    typealias Details = @Sendable (_ type: SeerrMediaType, _ id: Int) async throws -> SeerrTitle

    private static let lookupsAtOnce = 4

    private let page: Page
    private let details: Details

    /// Names and posters don't change. The state always comes from the request itself.
    private var titles: [String: SeerrTitle] = [:]

    init(page: @escaping Page, details: @escaping Details) {
        self.page = page
        self.details = details
    }

    func load(skip: Int, take: Int) async throws -> (rows: [SeerrRequestRow], total: Int) {
        let reply = try await page(skip, take)

        var missing: [String: SeerrRequestRecord.Media] = [:]

        for record in reply.results where titles[Self.key(record.media)] == nil {
            missing[Self.key(record.media)] = record.media
        }

        await lookUp(Array(missing.values))

        let rows = reply.results.map { SeerrRequestRow(record: $0, title: titles[Self.key($0.media)]) }

        return (rows, reply.total)
    }

    private func lookUp(_ media: [SeerrRequestRecord.Media]) async {
        let details = details

        await withTaskGroup(of: SeerrTitle?.self) { group in
            var waiting = media.makeIterator()

            func startNext() {
                guard let next = waiting.next() else { return }

                group.addTask {
                    try? await details(next.mediaType, next.tmdbId)
                }
            }

            for _ in 0 ..< Self.lookupsAtOnce {
                startNext()
            }

            while let title = await group.next() {
                if let title {
                    titles[title.id] = title
                }

                startNext()
            }
        }
    }

    private static func key(_ media: SeerrRequestRecord.Media) -> String {
        "\(media.mediaType.rawValue)-\(media.tmdbId)"
    }
}
