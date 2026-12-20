import Foundation

// Run with:
//   swiftc Shared/Objects/Libraries/ContinueWatchingMerge.swift Tools/ContinueWatchingTests/main.swift -o <out> && <out>

var failures = 0

func check(_ name: String, _ actual: [String], _ expected: [String]) {
    if actual == expected {
        print("ok   \(name)")
    } else {
        failures += 1
        print("FAIL \(name): got \(actual), expected \(expected)")
    }
}

typealias C = ContinueWatchingCandidate<String>

func ep(_ id: String, series: String, played: TimeInterval? = nil, s: Int = 1, e: Int = 1) -> C {
    C(element: id, id: id, seriesID: series, lastPlayed: played.map { Date(timeIntervalSince1970: $0) }, season: s, episode: e)
}

func movie(_ id: String) -> C {
    C(element: id, id: id, seriesID: nil, lastPlayed: nil, season: 0, episode: 0)
}

// Several unmarked episodes of one show: only the most recently played stays.
check(
    "keeps newest played episode per show",
    ContinueWatchingMerge.merge(
        resume: [ep("a1", series: "A", played: 300, e: 1), ep("a3", series: "A", played: 100, e: 3), ep("a2", series: "A", played: 200, e: 2)],
        nextUp: [],
        limit: 20
    ),
    ["a1"]
)

// The kept episode holds its place in the server's order.
check(
    "keeps server order for what stays",
    ContinueWatchingMerge.merge(
        resume: [movie("m1"), ep("a1", series: "A", played: 300), ep("b1", series: "B", played: 200), ep("a0", series: "A", played: 100)],
        nextUp: [],
        limit: 20
    ),
    ["m1", "a1", "b1"]
)

// Same play time: the later episode wins.
check(
    "tie on play time prefers later episode",
    ContinueWatchingMerge.merge(
        resume: [ep("a1", series: "A", played: 100, e: 1), ep("a4", series: "A", played: 100, e: 4)],
        nextUp: [],
        limit: 20
    ),
    ["a4"]
)

// No play times at all: season and episode decide.
check(
    "no dates prefers highest season and episode",
    ContinueWatchingMerge.merge(
        resume: [ep("a1", series: "A", s: 1, e: 9), ep("a2", series: "A", s: 2, e: 1)],
        nextUp: [],
        limit: 20
    ),
    ["a2"]
)

// A date beats a missing date.
check(
    "episode with a play time beats one without",
    ContinueWatchingMerge.merge(
        resume: [ep("a1", series: "A", s: 3, e: 3), ep("a2", series: "A", played: 5, s: 1, e: 1)],
        nextUp: [],
        limit: 20
    ),
    ["a2"]
)

// A show with something in progress gives no next episode; other shows follow in order.
check(
    "next up skips shows already in progress",
    ContinueWatchingMerge.merge(
        resume: [ep("a1", series: "A", played: 100)],
        nextUp: [ep("a1", series: "A"), ep("b1", series: "B"), ep("c1", series: "C")],
        limit: 20
    ),
    ["a1", "b1", "c1"]
)

// Movies are never merged with each other.
check(
    "movies are kept",
    ContinueWatchingMerge.merge(resume: [movie("m1"), movie("m2")], nextUp: [], limit: 20),
    ["m1", "m2"]
)

// An episode with no show id is kept as is.
check(
    "episode without a show is kept",
    ContinueWatchingMerge.merge(
        resume: [C(element: "x", id: "x", seriesID: nil, lastPlayed: nil, season: 1, episode: 1)],
        nextUp: [],
        limit: 20
    ),
    ["x"]
)

// The same id coming from both lists appears once.
check(
    "same id is not shown twice",
    ContinueWatchingMerge.merge(resume: [movie("m1")], nextUp: [movie("m1"), ep("b1", series: "B")], limit: 20),
    ["m1", "b1"]
)

// Limit is applied after merging, so in-progress items come first.
check(
    "limit keeps in-progress items first",
    ContinueWatchingMerge.merge(
        resume: [movie("m1"), movie("m2")],
        nextUp: [ep("b1", series: "B"), ep("c1", series: "C")],
        limit: 3
    ),
    ["m1", "m2", "b1"]
)

check("empty input", ContinueWatchingMerge.merge(resume: [C](), nextUp: [C](), limit: 20), [])

if failures > 0 {
    print("\(failures) failed")
    exit(1)
}
print("all ok")
