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

extension Container {

    var seerrService: Factory<SeerrService> {
        self { SeerrService() }
            .singleton
    }
}

extension StoredValues.Keys.User {

    /// The Seerr server this user agreed to connect to. Empty when not connected.
    static func seerrAddress(userID: String) -> StoredValues.Key<String> {
        StoredValues.Keys.UserKey(
            ownerID: userID,
            field: "seerrAddress",
            default: ""
        )
    }
}

/// Hands out the Seerr client for the signed-in user.
///
/// An address is only ever stored after the user has agreed to it, because
/// signing in gives that server a Jellyfin session as them.
@MainActor
final class SeerrService {

    private var clients: [String: SeerrClient] = [:]

    nonisolated init() {}

    private var userID: String? {
        Container.shared.currentUserSession()?.user.id
    }

    /// The connected server's address, or empty.
    var address: String {
        guard let userID else { return "" }

        return StoredValues[.User.seerrAddress(userID: userID)]
    }

    /// Nil until the signed-in user has connected.
    var client: SeerrClient? {
        guard let userID, let url = SeerrClient.baseURL(from: address) else { return nil }

        if let client = clients[userID], client.baseURL == url {
            return client
        }

        let client = makeClient(url, userID: userID)
        clients[userID] = client

        return client
    }

    /// Call only after the user has agreed that this server may sign in as them.
    /// Nothing is saved unless signing in works.
    func connect(to url: URL) async throws {
        guard let userID else { throw UserSessionError.missingCurrentSession }

        let client = makeClient(url, userID: userID)
        try await client.signIn()

        clients[userID] = client
        StoredValues[.User.seerrAddress(userID: userID)] = url.absoluteString
    }

    func disconnect() {
        guard let userID else { return }

        clients[userID] = nil
        StoredValues[.User.seerrAddress(userID: userID)] = ""
    }

    private func makeClient(_ url: URL, userID: String) -> SeerrClient {
        // Ephemeral keeps the session cookie in memory and apart from other users
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 20

        let session = URLSession(configuration: configuration)

        return SeerrClient(
            baseURL: url,
            transport: { request in
                let (data, response) = try await session.data(for: request)

                guard let response = response as? HTTPURLResponse else {
                    throw SeerrError.unexpectedReply
                }

                return (data, response)
            },
            approve: { code in
                try await Self.approve(code, userID: userID)
            }
        )
    }

    private static func approve(_ code: String, userID: String) async throws {
        // Never approve with a different user's session than the one that connected
        guard let session = Container.shared.currentUserSession(), session.user.id == userID else {
            throw SeerrError.approvalFailed
        }

        let request = Paths.authorizeQuickConnect(code: code, userID: userID)

        guard let response = try? await session.client.send(request),
              (try? JSONDecoder().decode(Bool.self, from: response.value)) == true
        else {
            throw SeerrError.approvalFailed
        }
    }
}

extension SeerrError: LocalizedError {

    var errorDescription: String? {
        switch self {
        case .approvalFailed:
            L10n.seerrApprovalFailed
        case let .server(status, message):
            message.isEmpty ? L10n.seerrServerError(status) : message
        case .unexpectedReply:
            L10n.seerrUnexpectedReply
        }
    }

    var recoverySuggestion: String? {
        self == .approvalFailed ? L10n.seerrApprovalFailedSuggestion : nil
    }
}
