//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

// Run from the repository root:
// swiftc "Swiftfin tvOS/Views/LibraryScreen/LibraryRowRules.swift" "Swiftfin tvOS/Views/LibraryScreen/RecentCache.swift" \
//     Tools/LibraryScreenTests/main.swift -o <output> && <output>

func expect(_ kinds: [LibraryViewKind], _ indices: [Int]) {
    let actual = LibraryRowRules.visibleIndices(of: kinds)
    precondition(actual == indices, "\(kinds): got \(actual), expected \(indices)")
}

expect([], [])
expect([.movies, .tvShows], [])
expect([.movies, .tvShows, .other], [2])
expect([.movies, .movies, .tvShows], [0, 1])
expect([.movies, .tvShows, .tvShows, .liveTV], [1, 2, 3])

var made: [String] = []
var cache = RecentCache<String, String>(limit: 2)

func get(_ key: String) {
    _ = cache.value(for: key) {
        made.append(key)
        return key
    }
}

get("a")
get("b")
get("a") // still held, and now the most recent
get("c") // drops b
get("a")
get("b") // made again
precondition(made == ["a", "b", "c", "b"], "made \(made)")

print("ok")
