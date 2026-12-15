import Foundation

// Logic tests for `Core/PlaylistAlbums.swift`, built by `Tests/run.sh`.

private struct Song {
    let title: String
    let album: Int
    let albumName: String
    var disc = 1
    var track = 1
}

private func grouped(
    _ songs: [Song],
    _ albumOrder: PlaylistAlbums.AlbumOrder,
    _ trackOrder: PlaylistAlbums.TrackOrder
) -> [String] {
    PlaylistAlbums.group(songs, albumOrder: albumOrder, trackOrder: trackOrder) {
        PlaylistAlbums.Position(album: $0.album, albumName: $0.albumName, disc: $0.disc, track: $0.track)
    }
    .map { "\($0.name): \($0.items.map(\.title).joined(separator: " "))" }
}

private let mixed = [
    Song(title: "t3", album: 1, albumName: "Tari Tari", disc: 1, track: 3),
    Song(title: "h1", album: 2, albumName: "Hanasaku", disc: 2, track: 1),
    Song(title: "t1", album: 1, albumName: "Tari Tari", disc: 1, track: 1),
    Song(title: "h9", album: 2, albumName: "Hanasaku", disc: 1, track: 9),
    Song(title: "h2", album: 2, albumName: "Hanasaku", disc: 1, track: 2),
]

expect("an empty playlist has no albums", grouped([], .firstListed, .asListed), [])
expect(
    "playlist order: albums where they first appear, tracks as listed",
    grouped(mixed, .firstListed, .asListed),
    ["Tari Tari: t3 t1", "Hanasaku: h1 h9 h2"]
)
expect(
    "album fields: albums as listed, tracks by disc and number",
    grouped(mixed, .firstListed, .discAndTrack),
    ["Tari Tari: t1 t3", "Hanasaku: h2 h9 h1"]
)
expect(
    "track fields: albums by name, tracks as listed",
    grouped(mixed, .name, .asListed),
    ["Hanasaku: h1 h9 h2", "Tari Tari: t3 t1"]
)
expect(
    "track number: discs stay together, listed order within a disc",
    grouped(mixed, .name, .disc),
    ["Hanasaku: h9 h2 h1", "Tari Tari: t3 t1"]
)
expect(
    "albums sharing a name stay apart",
    grouped(
        [
            Song(title: "a", album: 1, albumName: "Best"),
            Song(title: "b", album: 2, albumName: "Best"),
            Song(title: "c", album: 1, albumName: "Best"),
        ],
        .name,
        .asListed
    ),
    ["Best: a c", "Best: b"]
)
expect(
    "album names sort the way Finder sorts them",
    grouped(
        [
            Song(title: "x", album: 1, albumName: "Vol 10"),
            Song(title: "y", album: 2, albumName: "vol 2"),
        ],
        .name,
        .asListed
    ),
    ["vol 2: y", "Vol 10: x"]
)
expect(
    "tracks without a number keep their order at the end",
    grouped(
        [
            Song(title: "u", album: 1, albumName: "A", track: .max),
            Song(title: "v", album: 1, albumName: "A", track: .max),
            Song(title: "w", album: 1, albumName: "A", track: 4),
        ],
        .firstListed,
        .discAndTrack
    ),
    ["A: w u v"]
)

finish()
