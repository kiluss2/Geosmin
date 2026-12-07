import Foundation

// Logic tests for `Core/EntitySearch.swift`. The app has no test target, so
// `Tests/run.sh` compiles that one file together with this one and runs the result.

private var failures = 0
private var checks = 0

private func expect<T: Equatable>(_ name: String, _ actual: T, _ expected: T) {
    checks += 1
    guard actual != expected else { return }
    failures += 1
    print("FAIL  \(name)\n      expected: \(expected)\n      actual:   \(actual)")
}

private typealias Card = EntitySearch.Card<String>
private typealias Match = EntitySearch.Match<String>

/// One matched track, as its searchable texts with the title first.
private func track(_ title: String, artist: String = "", composer: String = "", album: String = "") -> [String] {
    [title, artist, composer, album]
}

// MARK: - When a query counts as a search

expect("an empty query is not a search", EntitySearch.isActive(""), false)
expect("one character is not a search", EntitySearch.isActive("g"), false)
expect("one character with spaces around is not a search", EntitySearch.isActive("  g  "), false)
expect("two characters are a search", EntitySearch.isActive("ge"), true)

// MARK: - Which cards stay

private let fountain = Card(key: "fountain", visibleTexts: ["Genshin Impact - Fountain of Belleau", "HOYO-MiX", "2023"])
private let ngayVaDem = Card(key: "ngay", visibleTexts: ["Ngày Và Đêm", "Dan Truong", "2013"])
private let tet = Card(key: "tet", visibleTexts: ["Tet Trong Tam Hon", "Luong Bang Quang", "2016"])

expect(
    "a query that is not a search keeps every card in order without captions",
    EntitySearch.arrange([fountain, ngayVaDem, tet], hits: [:], query: "g"),
    [Match(key: "fountain", caption: nil), Match(key: "ngay", caption: nil), Match(key: "tet", caption: nil)]
)

expect(
    "a card with no matching text and no matched track is dropped",
    EntitySearch.arrange([fountain, tet], hits: ["fountain": [track("Clair de lune")]], query: "clair").map(\.key),
    ["fountain"]
)

expect(
    "a card whose own text matches stays even with no matched track",
    EntitySearch.arrange([fountain, tet], hits: [:], query: "fountain").map(\.key),
    ["fountain"]
)

// MARK: - Order

expect(
    "cards matching by their own text come before cards matching only by a track",
    EntitySearch.arrange(
        [tet, fountain],
        hits: ["tet": [track("Genshin Medley")], "fountain": [track("Clair de lune", album: "Genshin Impact")]],
        query: "genshin"
    ).map(\.key),
    ["fountain", "tet"]
)

expect(
    "inside each group the cards keep the order they came in",
    EntitySearch.arrange(
        [tet, ngayVaDem, fountain, Card(key: "second", visibleTexts: ["Genshin Impact - The Stellar Moments"])],
        hits: ["tet": [track("Genshin Medley")], "ngay": [track("Genshin Night")]],
        query: "genshin"
    ).map(\.key),
    ["fountain", "second", "tet", "ngay"]
)

// MARK: - Caption

expect(
    "a card matching by its own text has no caption",
    EntitySearch.arrange([fountain], hits: ["fountain": [track("Genshin Theme")]], query: "genshin"),
    [Match(key: "fountain", caption: nil)]
)

expect(
    "a card matching only by a track is captioned with that track's title",
    EntitySearch.arrange(
        [fountain],
        hits: ["fountain": [track("Clair de lune", artist: "HOYO-MiX")]],
        query: "clair de lune"
    ),
    [Match(key: "fountain", caption: "Clair de lune")]
)

expect(
    "further matching titles are counted after the first",
    EntitySearch.arrange(
        [tet],
        hits: ["tet": [track("Love Story"), track("Endless Love"), track("Love Me")]],
        query: "love"
    ),
    [Match(key: "tet", caption: "Love Story +2")]
)

expect(
    "when the title does not match, the caption is the field that does, once",
    EntitySearch.arrange(
        [fountain],
        hits: ["fountain": [
            track("Clair de lune", composer: "Yu-Peng Chen"),
            track("Spring Song", composer: "Yu-Peng Chen")
        ]],
        query: "yu-peng"
    ),
    [Match(key: "fountain", caption: "Yu-Peng Chen")]
)

expect(
    "a track matched across several fields is captioned with its title",
    EntitySearch.arrange(
        [tet],
        hits: ["tet": [track("Clair de lune", artist: "Quang Le")]],
        query: "clair quang"
    ),
    [Match(key: "tet", caption: "Clair de lune")]
)

// MARK: - Matching words

expect("matching ignores case", EntitySearch.matches("GENSHIN", in: ["Genshin Impact"]), true)
expect("matching ignores accents", EntitySearch.matches("ngay va", in: ["Ngày Và Đêm"]), true)
expect("each query word matches the start of a word", EntitySearch.matches("gen imp", in: ["Genshin Impact"]), true)
expect("the middle of a word does not match", EntitySearch.matches("shin", in: ["Genshin Impact"]), false)
expect("punctuation separates words", EntitySearch.matches("hoyo-mix", in: ["HOYO-MiX"]), true)
expect("query words may match in different texts", EntitySearch.matches("genshin hoyo", in: ["Genshin Impact", "HOYO-MiX"]), true)
expect("every query word has to match", EntitySearch.matches("genshin quang", in: ["Genshin Impact", "HOYO-MiX"]), false)
expect("text without letters or digits never matches", EntitySearch.matches("--", in: ["Genshin Impact"]), false)

// MARK: - Grouping matched tracks under their cards

private struct FakeTrack {
    let title: String
    let artists: [String]
}

private let grouped = EntitySearch.group(
    [
        FakeTrack(title: "Duet", artists: ["a", "b"]),
        FakeTrack(title: "Solo", artists: ["a"]),
        FakeTrack(title: "Orphan", artists: [])
    ],
    keys: { $0.artists },
    texts: { [$0.title] }
)

expect("a track is listed under each card it belongs to", grouped["b"], [["Duet"]])
expect("tracks under one card keep their order", grouped["a"], [["Duet"], ["Solo"]])
expect("a track belonging to no card is left out", grouped.count, 2)

// MARK: - Result

print(failures == 0 ? "PASS  \(checks) checks" : "\(failures) of \(checks) checks failed")
exit(failures == 0 ? 0 : 1)
