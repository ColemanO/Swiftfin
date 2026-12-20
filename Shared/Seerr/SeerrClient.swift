//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import Foundation

enum SeerrError: Error, Equatable {
    /// Jellyfin didn't accept the Quick Connect code that Seerr gave.
    case approvalFailed
    /// Seerr answered and said no. The message is Seerr's own.
    case server(status: Int, message: String)
    /// Something answered that doesn't talk like Seerr.
    case unexpectedReply
}

enum SeerrList: Hashable {
    case trending
    case movies
    case shows
    case upcomingMovies
    case upcomingShows

    var path: String {
        switch self {
        case .trending: "discover/trending"
        case .movies: "discover/movies"
        case .shows: "discover/tv"
        case .upcomingMovies: "discover/movies/upcoming"
        case .upcomingShows: "discover/tv/upcoming"
        }
    }
}

/// Talks to one Seerr server for one Jellyfin user. The session cookie lives in the
/// transport's memory only, so a new client always signs in again.
actor SeerrClient {

    typealias Transport = @Sendable (URLRequest) async throws -> (Data, HTTPURLResponse)
    /// Approves a Quick Connect code with the user's Jellyfin session.
    typealias Approve = @Sendable (String) async throws -> Void

    nonisolated let baseURL: URL

    private let transport: Transport
    private let approve: Approve

    private var user: SeerrUser?
    private var signInTask: Task<SeerrUser, Error>?
    private var signInCount = 0

    init(baseURL: URL, transport: @escaping Transport, approve: @escaping Approve) {
        self.baseURL = baseURL
        self.transport = transport
        self.approve = approve
    }

    /// Turns what was typed into the address of a Seerr server.
    static func baseURL(from input: String) -> URL? {
        var text = input.trimmingCharacters(in: .whitespacesAndNewlines)

        if text.contains("://") == false {
            text = "http://" + text
        }

        guard var components = URLComponents(string: text),
              ["http", "https"].contains(components.scheme?.lowercased() ?? ""),
              components.host?.isEmpty == false
        else { return nil }

        var path = components.path

        while path.hasSuffix("/") {
            path.removeLast()
        }

        if path.hasSuffix("/api/v1") {
            path.removeLast("/api/v1".count)
        }

        components.path = path
        components.query = nil
        components.fragment = nil

        return components.url
    }

    // MARK: - Sign in

    @discardableResult
    func signIn() async throws -> SeerrUser {
        // Everything that asks while a sign-in is running shares it
        if let signInTask {
            return try await signInTask.value
        }

        let task = Task { try await quickConnect() }
        signInTask = task

        defer { signInTask = nil }

        let signedIn = try await task.value
        user = signedIn
        signInCount += 1

        return signedIn
    }

    private func quickConnect() async throws -> SeerrUser {
        struct Code: Decodable {
            let code: String
            let secret: String
        }

        struct Secret: Encodable {
            let secret: String
        }

        let started: Code = try await decode(perform("POST", "auth/jellyfin/quickconnect/initiate"))

        try await approve(started.code)

        return try await decode(
            perform("POST", "auth/jellyfin/quickconnect/authenticate", body: Secret(secret: started.secret))
        )
    }

    private func currentUser() async throws -> SeerrUser {
        if let user {
            return user
        }

        return try await signIn()
    }

    // MARK: - Calls

    func page(_ list: SeerrList, _ page: Int) async throws -> SeerrResultPage {
        try await decode(send("GET", list.path, query: [("page", "\(page)")]))
    }

    func search(_ term: String, page: Int) async throws -> SeerrResultPage {
        try await decode(send("GET", "search", query: [("query", term), ("page", "\(page)")]))
    }

    func details(_ type: SeerrMediaType, id: Int) async throws -> SeerrTitle {
        let result: SeerrResult = try await decode(send("GET", "\(type.rawValue)/\(id)"))

        guard let title = result.title(as: type) else { throw SeerrError.unexpectedReply }

        return title
    }

    /// `seasons` is only sent for a show.
    func request(_ type: SeerrMediaType, id: Int, seasons: [Int]? = nil) async throws {
        struct Body: Encodable {
            let mediaType: SeerrMediaType
            let mediaId: Int
            let seasons: [Int]?
        }

        let body = Body(mediaType: type, mediaId: id, seasons: type == .tv ? seasons : nil)

        _ = try await send("POST", "request", body: body)
    }

    /// Newest first. Always limited to the signed-in user, or an admin would see everyone's.
    func myRequests(skip: Int, take: Int) async throws -> SeerrRequestPage {
        let userID = try await currentUser().id

        return try await decode(
            send("GET", "request", query: [
                ("requestedBy", "\(userID)"),
                ("take", "\(take)"),
                ("skip", "\(skip)"),
                ("sort", "added"),
            ])
        )
    }

    // MARK: - Transport

    private typealias Reply = (data: Data, status: Int)

    /// A signed-in call. An expired session signs in again and retries once.
    private func send(
        _ method: String,
        _ path: String,
        query: [(String, String)] = [],
        body: (any Encodable)? = nil
    ) async throws -> Reply {
        _ = try await currentUser()

        let attempt = signInCount

        do {
            return try await perform(method, path, query: query, body: body)
        } catch let error as SeerrError {
            guard case let .server(status, _) = error, status == 401 || status == 403 else { throw error }

            // Seerr also answers 403 to refuse something, such as a quota. Only
            // sign in again if the session itself no longer works.
            if attempt == signInCount {
                if await sessionIsValid() { throw error }

                if attempt == signInCount {
                    user = nil
                }
            }

            _ = try await currentUser()

            return try await perform(method, path, query: query, body: body)
        }
    }

    private func sessionIsValid() async -> Bool {
        await (try? perform("GET", "auth/me")) != nil
    }

    private func perform(
        _ method: String,
        _ path: String,
        query: [(String, String)] = [],
        body: (any Encodable)? = nil
    ) async throws -> Reply {
        var url = baseURL.appendingPathComponent("api/v1").appendingPathComponent(path)

        if query.isEmpty == false, var components = URLComponents(url: url, resolvingAgainstBaseURL: false) {
            // Seerr needs spaces as %20 and every reserved character encoded
            let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-._~"))

            components.percentEncodedQueryItems = query.map { name, value in
                URLQueryItem(name: name, value: value.addingPercentEncoding(withAllowedCharacters: allowed))
            }

            url = components.url ?? url
        }

        var request = URLRequest(url: url)
        request.httpMethod = method

        if let body {
            let encoder = JSONEncoder()
            encoder.outputFormatting = .sortedKeys

            request.httpBody = try encoder.encode(body)
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }

        let (data, response) = try await transport(request)
        let status = response.statusCode

        // 202 is how Seerr says it accepted the call but created nothing
        guard (200 ..< 300).contains(status), status != 202 else {
            throw SeerrError.server(status: status, message: Self.message(in: data))
        }

        return (data, status)
    }

    private func decode<Value: Decodable>(_ reply: Reply) throws -> Value {
        do {
            return try JSONDecoder().decode(Value.self, from: reply.data)
        } catch {
            throw SeerrError.unexpectedReply
        }
    }

    private static func message(in data: Data) -> String {
        struct Failure: Decodable {
            let message: String?
            let error: String?
        }

        let failure = try? JSONDecoder().decode(Failure.self, from: data)

        return failure?.message ?? failure?.error ?? ""
    }
}
