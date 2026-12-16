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

print("ok")
