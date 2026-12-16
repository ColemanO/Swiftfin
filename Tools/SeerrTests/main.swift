//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

// Run from the repository root:
// swiftc Shared/Seerr/*.swift Tools/SeerrTests/main.swift -o <output> && <output>
//
// The JSON below is written from the Seerr server source, not captured from a live server.

import Foundation

func expect<T: Equatable>(_ actual: T, _ expected: T, _ message: String, line: UInt = #line) {
    precondition(actual == expected, "line \(line): \(message): got \(actual), expected \(expected)")
}

func decode<T: Decodable>(_ type: T.Type, _ json: String) -> T {
    do {
        return try JSONDecoder().decode(type, from: Data(json.utf8))
    } catch {
        fatalError("decoding \(type): \(error)")
    }
}

// MARK: state

func media(_ status: Int?, requests: [(Int, String)] = []) -> SeerrMediaInfo {
    let requestJSON = requests.enumerated().map { index, request in
        #"{"id":\#(index + 1),"status":\#(request.0),"createdAt":"\#(request.1)","is4k":false,"seasons":[]}"#
    }
    .joined(separator: ",")

    let statusJSON = status.map { #""status":\#($0),"# } ?? ""

    return decode(SeerrMediaInfo.self, #"{\#(statusJSON)"requests":[\#(requestJSON)]}"#)
}

let day1 = "2026-01-01T00:00:00.000Z"
let day2 = "2026-01-02T00:00:00.000Z"

let rows: [(SeerrMediaInfo?, SeerrState, movie: Bool, show: Bool)] = [
    (media(5), .available, false, false),
    (media(4), .partlyAvailable, false, true),
    (media(6), .blocked, false, false),
    (media(1, requests: [(3, day1)]), .declined, true, true),
    // Seerr refuses a second movie request while the failed one exists
    (media(3, requests: [(4, day1)]), .failed, false, true),
    (media(3), .processing, false, false),
    (media(1, requests: [(1, day1)]), .pending, false, false),
    (media(2), .pending, false, false),
    (media(1, requests: [(2, day1)]), .approved, false, false),
    (media(1), .notRequested, true, true),
    (media(7, requests: [(5, day1)]), .notRequested, true, true),
    (nil, .notRequested, true, true),
    // Unknown numbers from a newer server
    (media(9, requests: [(9, day1)]), .notRequested, true, true),
]

for (index, row) in rows.enumerated() {
    let state = SeerrState(media: row.0)
    expect(state, row.1, "row \(index) state")
    expect(state.canRequest(.movie), row.movie, "row \(index) movie")
    expect(state.canRequest(.tv), row.show, "row \(index) show")
}

expect(SeerrState(media: media(1, requests: [(1, day2), (3, day1)])), .pending, "newest request wins")

// MARK: results

let page = decode(SeerrResultPage.self, """
{"page":1,"totalPages":3,"totalResults":50,"results":[
  {"id":11,"mediaType":"movie","title":"A Movie","releaseDate":"1999-03-31","posterPath":"/a.jpg","overview":"About it",
   "mediaInfo":{"status":5,"jellyfinMediaId":"0123456789abcdef0123456789abcdef"}},
  {"id":11,"mediaType":"tv","name":"A Show","firstAirDate":""},
  {"id":12,"mediaType":"person","name":"Someone"},
  {"id":13,"mediaType":"collection","title":"A Collection"}
]}
""")

expect(page.titles.map(\.name), ["A Movie", "A Show"], "people and collections are dropped")
expect(page.titles.map(\.id), ["movie-11", "tv-11"], "a movie and a show can share a number")
expect(page.titles[0].year, "1999", "year")
expect(page.titles[0].mediaInfo?.jellyfinMediaId, "0123456789abcdef0123456789abcdef", "item id")
expect(page.titles[0].posterURL?.absoluteString, "https://image.tmdb.org/t/p/w300_and_h450_face/a.jpg", "poster")
expect(page.titles[1].year, nil, "empty date")
expect(page.titles[1].posterURL, nil, "no poster")
expect(page.titles[1].mediaInfo, nil, "no media info")

// MARK: seasons

let show = decode(SeerrResult.self, """
{"id":20,"name":"Long Show","seasons":[
  {"seasonNumber":0,"name":"Specials","episodeCount":3},
  {"seasonNumber":1,"name":"Season 1","episodeCount":8},
  {"seasonNumber":2,"name":"Season 2","episodeCount":8},
  {"seasonNumber":3,"name":"Season 3","episodeCount":8},
  {"seasonNumber":4,"name":"Season 4","episodeCount":8},
  {"seasonNumber":5,"name":"Season 5","episodeCount":8},
  {"seasonNumber":6,"name":"Season 6","episodeCount":0}
],
"mediaInfo":{"status":4,
  "seasons":[{"seasonNumber":1,"status":5},{"seasonNumber":5,"status":7}],
  "requests":[
    {"id":1,"status":2,"createdAt":"2026-01-01T00:00:00.000Z","seasons":[{"seasonNumber":2,"status":2}]},
    {"id":2,"status":3,"createdAt":"2026-01-01T00:00:00.000Z","seasons":[{"seasonNumber":3,"status":3}]},
    {"id":3,"status":1,"createdAt":"2026-01-01T00:00:00.000Z","is4k":true,"seasons":[{"seasonNumber":4,"status":1}]}
  ]}}
""").title(as: .tv)!

expect(SeerrSeasonRules.requestable(show), [3, 4, 5], "declined, 4K and deleted seasons can be asked for again")
expect(show.canRequest, true, "show with missing seasons")

var complete = show
complete.seasons = Array(show.seasons.prefix(3))
expect(SeerrSeasonRules.requestable(complete), [], "nothing left")
expect(complete.canRequest, false, "no seasons left")

// MARK: addresses

func address(_ input: String) -> String? {
    SeerrClient.baseURL(from: input)?.absoluteString
}

expect(address(" seerr.local:5055 "), "http://seerr.local:5055", "scheme is added")
expect(address("https://example.com/seerr/"), "https://example.com/seerr", "a path prefix is kept")
expect(address("http://10.0.0.2:5055/api/v1"), "http://10.0.0.2:5055", "the API path is dropped")
expect(address(""), nil, "empty")
expect(address("http://"), nil, "no host")
expect(address("ftp://host"), nil, "not a web address")

// MARK: client

/// A stand-in Seerr. Replies are queued per "METHOD /path"; the last one repeats.
final class FakeSeerr: @unchecked Sendable {
    var replies: [String: [(Int, String)]] = [:]
    var log: [String] = []
    var bodies: [String: String] = [:]
    var urls: [String] = []
    var approvals: [String] = []
    var rejectsApproval = false

    init() {
        replies["POST /api/v1/auth/jellyfin/quickconnect/initiate"] = [(200, #"{"code":"123456","secret":"abc"}"#)]
        replies["POST /api/v1/auth/jellyfin/quickconnect/authenticate"] = [(200, #"{"id":7,"displayName":"me"}"#)]
    }

    func client() -> SeerrClient {
        SeerrClient(
            baseURL: URL(string: "http://seerr.test")!,
            transport: { request in
                let url = request.url!
                let key = "\(request.httpMethod!) \(url.path)"
                self.log.append(key)
                self.urls.append(url.absoluteString)
                self.bodies[key] = request.httpBody.map { String(decoding: $0, as: UTF8.self) }

                var queue = self.replies[key] ?? [(404, #"{"message":"not found"}"#)]
                let reply = queue.count > 1 ? queue.removeFirst() : queue[0]
                self.replies[key] = queue

                let response = HTTPURLResponse(url: url, statusCode: reply.0, httpVersion: nil, headerFields: nil)!
                return (Data(reply.1.utf8), response)
            },
            approve: { code in
                self.log.append("approve \(code)")
                self.approvals.append(code)
                if self.rejectsApproval {
                    throw SeerrError.approvalFailed
                }
            }
        )
    }

    func count(_ prefix: String) -> Int {
        log.filter { $0.hasPrefix(prefix) }.count
    }
}

func failure(_ work: () async throws -> Void) async -> SeerrError? {
    do {
        try await work()
        return nil
    } catch {
        return error as? SeerrError
    }
}

let initiate = "POST /api/v1/auth/jellyfin/quickconnect/initiate"
let authenticate = "POST /api/v1/auth/jellyfin/quickconnect/authenticate"
let trending = "GET /api/v1/discover/trending"
let emptyPage = #"{"page":1,"totalPages":1,"results":[]}"#
let refused = (403, #"{"status":403,"error":"You do not have permission to access this endpoint"}"#)

do {
    let fake = FakeSeerr()
    fake.replies[trending] = [(200, emptyPage)]
    let client = fake.client()

    let user = try await client.signIn()
    expect(user.id, 7, "signed-in user")
    expect(fake.log, [initiate, "approve 123456", authenticate], "sign-in order")
    expect(fake.bodies[authenticate], #"{"secret":"abc"}"#, "secret is returned")

    _ = try await client.page(.trending, 1)
    _ = try await client.page(.trending, 2)
    expect(fake.count("approve"), 1, "one sign-in serves later requests")
}

do {
    let fake = FakeSeerr()
    fake.rejectsApproval = true
    let client = fake.client()

    let error = await failure { _ = try await client.signIn() }
    expect(error, .approvalFailed, "rejected approval")
    expect(fake.count(authenticate), 0, "no authenticate after a rejection")
}

do {
    // Several requests starting at once share one sign-in
    let fake = FakeSeerr()
    fake.replies[trending] = [(200, emptyPage)]
    let client = fake.client()

    async let first = client.page(.trending, 1)
    async let second = client.page(.trending, 2)
    _ = try await (first, second)
    expect(fake.count("approve"), 1, "one approval")
}

do {
    // An expired session signs in again and retries once
    let fake = FakeSeerr()
    fake.replies[trending] = [(200, emptyPage), refused, (200, emptyPage)]
    fake.replies["GET /api/v1/auth/me"] = [refused]
    let client = fake.client()

    _ = try await client.page(.trending, 1)
    _ = try await client.page(.trending, 1)
    expect(fake.count("approve"), 2, "signed in again")
    expect(fake.count(trending), 3, "retried once")
}

do {
    // Still refused after signing in again: give up
    let fake = FakeSeerr()
    fake.replies[trending] = [(401, #"{"message":"no"}"#)]
    fake.replies["GET /api/v1/auth/me"] = [refused]
    let client = fake.client()

    let error = await failure { _ = try await client.page(.trending, 1) }
    expect(error, .server(status: 401, message: "no"), "surfaced")
    expect(fake.count(trending), 2, "no loop")
    expect(fake.count("approve"), 2, "one extra sign-in")
}

do {
    // A refusal with a valid session, such as a quota, is not retried
    let fake = FakeSeerr()
    fake.replies["POST /api/v1/request"] = [(403, #"{"message":"Movie Quota exceeded."}"#)]
    fake.replies["GET /api/v1/auth/me"] = [(200, #"{"id":7}"#)]
    let client = fake.client()

    let error = await failure { try await client.request(.movie, id: 11) }
    expect(error, .server(status: 403, message: "Movie Quota exceeded."), "quota message")
    expect(fake.count("POST /api/v1/request"), 1, "sent once")
    expect(fake.count("approve"), 1, "no second sign-in")
}

do {
    // Seerr answers 202 when it created nothing
    let fake = FakeSeerr()
    fake.replies["POST /api/v1/request"] = [(202, #"{"message":"No seasons available to request"}"#)]
    let client = fake.client()

    let error = await failure { try await client.request(.tv, id: 20, seasons: [3]) }
    expect(error, .server(status: 202, message: "No seasons available to request"), "202 is a failure")
}

do {
    let fake = FakeSeerr()
    fake.replies["POST /api/v1/request"] = [(201, #"{"id":1}"#)]
    let client = fake.client()

    try await client.request(.movie, id: 11)
    expect(fake.bodies["POST /api/v1/request"], #"{"mediaId":11,"mediaType":"movie"}"#, "movie body")

    try await client.request(.tv, id: 20, seasons: [3, 4])
    expect(fake.bodies["POST /api/v1/request"], #"{"mediaId":20,"mediaType":"tv","seasons":[3,4]}"#, "show body")
}

do {
    let fake = FakeSeerr()
    fake.replies["GET /api/v1/search"] = [(200, emptyPage)]
    fake.replies["GET /api/v1/request"] = [(200, #"""
    {"pageInfo":{"pages":1,"results":1},"results":[
      {"id":3,"status":2,"createdAt":"2026-01-01T00:00:00.000Z","is4k":false,"seasons":[],
       "media":{"tmdbId":11,"mediaType":"movie","status":5,"jellyfinMediaId":"abc"}}
    ]}
    """#)]
    let client = fake.client()

    _ = try await client.search("mission: impossible & more", page: 1)
    expect(
        fake.urls.last,
        "http://seerr.test/api/v1/search?query=mission%3A%20impossible%20%26%20more&page=1",
        "query encoding"
    )

    let list = try await client.myRequests(skip: 20, take: 20)
    expect(
        fake.urls.last,
        "http://seerr.test/api/v1/request?requestedBy=7&take=20&skip=20&sort=added",
        "always the signed-in user"
    )
    expect(list.results.map(\.state), [.available], "request state")
    expect(list.total, 1, "total")
}

do {
    // Some other web page at that address
    let fake = FakeSeerr()
    fake.replies[initiate] = [(200, "<html></html>")]
    let client = fake.client()

    let error = await failure { _ = try await client.signIn() }
    expect(error, .unexpectedReply, "not Seerr")
}

// MARK: paging

func results(_ page: Int, of total: Int, ids: [Int]) -> SeerrResultPage {
    let list = ids.map { #"{"id":\#($0),"mediaType":"movie","title":"T\#($0)"}"# }.joined(separator: ",")

    return decode(SeerrResultPage.self, #"{"page":\#(page),"totalPages":\#(total),"results":[\#(list)]}"#)
}

var pager = SeerrPager()
pager.append(results(1, of: 2, ids: [1, 2]), for: 1)
expect(pager.nextPage, 2, "more to come")
pager.append(results(1, of: 2, ids: [9]), for: 1)
expect(pager.titles.map(\.tmdbID), [1, 2], "a late copy of a page is ignored")
pager.append(results(2, of: 2, ids: [2, 3]), for: 2)
expect(pager.titles.map(\.tmdbID), [1, 2, 3], "repeats are dropped")
expect(pager.nextPage, nil, "stops after the last page")

var long = SeerrPager()
var number = 1

while let next = long.nextPage {
    long.append(results(next, of: 100, ids: Array(number ..< number + 30)), for: next)
    number += 30
}

expect(long.titles.count, SeerrPager.limit, "capped")

var updated = pager.titles[0]
updated.mediaInfo = media(2)
pager.update(updated)
expect(pager.titles[0].state, .pending, "a requested title is updated in place")

// MARK: my requests

func record(_ id: Int, tmdb: Int, type: String = "tv") -> String {
    #"{"id":\#(id),"status":1,"is4k":false,"seasons":[],"media":{"tmdbId":\#(tmdb),"mediaType":"\#(type)","status":2}}"#
}

actor Lookups {
    private(set) var asked: [Int] = []
    private(set) var most = 0
    private var running = 0

    func start(_ id: Int) {
        asked.append(id)
        running += 1
        most = max(most, running)
    }

    func finish() {
        running -= 1
    }
}

do {
    let lookups = Lookups()
    let records = ([record(1, tmdb: 50), record(2, tmdb: 50)] + (3 ... 14).map { record($0, tmdb: $0) })
        .joined(separator: ",")
    let reply = decode(SeerrRequestPage.self, #"{"pageInfo":{"results":14},"results":[\#(records)]}"#)

    let list = SeerrRequestList(
        page: { _, _ in reply },
        details: { type, id in
            await lookups.start(id)
            try await Task.sleep(for: .milliseconds(10))
            await lookups.finish()

            if id == 5 {
                throw SeerrError.unexpectedReply
            }

            return SeerrTitle(
                mediaType: type,
                tmdbID: id,
                name: "T\(id)",
                year: nil,
                overview: nil,
                posterPath: nil,
                mediaInfo: nil,
                seasons: []
            )
        }
    )

    let loaded = try await list.load(skip: 0, take: 20)

    expect(loaded.total, 14, "total")
    expect(loaded.rows.map(\.id), Array(1 ... 14), "order is kept")
    expect(loaded.rows[1].title?.name, "T50", "both requests are named")
    expect(loaded.rows.first { $0.record.media.tmdbId == 5 }?.title, nil, "a failed lookup stays unnamed")
    expect(loaded.rows.last?.title?.name, "T14", "the others are kept")
    await expect(lookups.asked.filter { $0 == 50 }.count, 1, "one lookup per title")
    await expect(lookups.most, 4, "four at a time")
}

print("ok")
