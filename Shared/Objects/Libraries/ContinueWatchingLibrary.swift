//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import Defaults
import Foundation
import JellyfinAPI

/// In-progress items followed by each show's next episode, as one list.
///
/// The server supplies both lists. See `ContinueWatchingMerge` for how they are combined.
struct ContinueWatchingLibrary: BaseItemKindLibrary {

    struct Environment: WithDefaultValue {

        var enableRewatching: Bool
        var maxNextUp: TimeInterval

        static let `default`: Self = .init(
            enableRewatching: Defaults[.Customization.Home.resumeNextUp],
            maxNextUp: Defaults[.Customization.Home.maxNextUp]
        )
    }

    /// More than a page is requested from the server because merging drops items.
    private static let resumeFetchLimit = 50

    /// When false the row is only what is in progress, as before, and Next Up is a row of its own.
    var mergesNextUp: Bool = true

    let hasNextPage = false
    let libraryItemTypes: [BaseItemKind] = [.episode, .movie, .video]
    let parent: TitledLibraryParent = .init(displayTitle: L10n.continue, id: "continue-watching")

    func shouldRefreshForUserDataChange(environment: Environment) -> Bool {
        true
    }

    func retrievePage(
        environment: Environment,
        pageState: LibraryPageState
    ) async throws -> [ItemPatch] {
        var resumeParameters = Paths.GetResumeItemsParameters()
        resumeParameters.enableUserData = true
        resumeParameters.fields = PosterSubtitleField.itemFields
        resumeParameters.limit = Self.resumeFetchLimit
        resumeParameters.mediaTypes = [.video]
        resumeParameters.userID = pageState.userSession.user.id

        var nextUpParameters = Paths.GetNextUpParameters()
        nextUpParameters.enableRewatching = environment.enableRewatching
        nextUpParameters.enableUserData = true
        nextUpParameters.fields = PosterSubtitleField.itemFields
        nextUpParameters.limit = pageState.pageSize
        if environment.maxNextUp > 0 {
            nextUpParameters.nextUpDateCutoff = Date.now.addingTimeInterval(-environment.maxNextUp)
        }

        let client = pageState.userSession.client

        guard mergesNextUp else {
            resumeParameters.limit = pageState.pageSize
            resumeParameters.startIndex = pageState.pageOffset

            return try pageState.items(from: await client.send(Paths.getResumeItems(parameters: resumeParameters)))
        }

        let resumeRequest = Paths.getResumeItems(parameters: resumeParameters)
        let nextUpRequest = Paths.getNextUp(parameters: nextUpParameters)

        async let resumeResponse = client.send(resumeRequest)
        async let nextUpResponse = client.send(nextUpRequest)

        let resume = try pageState.items(from: await resumeResponse)
        let nextUp = try pageState.items(from: await nextUpResponse)

        return ContinueWatchingMerge.merge(
            resume: resume.map(\.continueWatchingCandidate),
            nextUp: nextUp.map(\.continueWatchingCandidate),
            limit: pageState.pageSize
        )
    }

    func includes(_ element: ItemEntry, environment: Environment) -> Bool {
        // Keep anything with a saved position, even if it is marked watched (rewatching),
        // and keep unwatched next episodes. Only finished items with no position are left out.
        let userData = element.item.confirmedUserData

        return userData?.matches([.isResumable]) != false || userData?.matches([.isUnplayed]) != false
    }
}

private extension ItemPatch {

    var continueWatchingCandidate: ContinueWatchingCandidate<ItemPatch> {
        ContinueWatchingCandidate(
            element: self,
            id: value.id ?? UUID().uuidString,
            seriesID: value.type == .episode ? value.seriesID : nil,
            lastPlayed: value.userData?.lastPlayedDate,
            season: value.parentIndexNumber ?? 0,
            episode: value.indexNumber ?? 0
        )
    }
}
