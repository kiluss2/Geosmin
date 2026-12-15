import Foundation

/// Gathers the tracks of a playlist into albums, for its grouped list and its album grid.
/// Works on any item type, so it needs only Foundation and `Tests/run.sh` can check it.
enum PlaylistAlbums {
    enum AlbumOrder {
        /// An album stands where its first track is listed.
        case firstListed
        /// A to Z.
        case name
    }

    enum TrackOrder {
        case asListed
        /// Disc by disc, in listed order within a disc.
        case disc
        case discAndTrack
    }

    struct Album<Key: Hashable, Item> {
        let key: Key
        let name: String
        let items: [Item]
    }

    /// What an item says about its place on its album.
    struct Position<Key: Hashable> {
        let album: Key
        let albumName: String
        let disc: Int
        let track: Int
    }

    /// - Parameter items: in the order the playlist lists them.
    static func group<Key: Hashable, Item>(
        _ items: [Item],
        albumOrder: AlbumOrder,
        trackOrder: TrackOrder,
        position: (Item) -> Position<Key>
    ) -> [Album<Key, Item>] {
        typealias Entry = (item: Item, position: Position<Key>)

        var keys: [Key] = []
        var entriesByKey: [Key: [Entry]] = [:]
        for item in items {
            let position = position(item)
            if entriesByKey[position.album] == nil { keys.append(position.album) }
            entriesByKey[position.album, default: []].append((item, position))
        }

        let albums = keys.compactMap { key -> Album<Key, Item>? in
            guard let entries = entriesByKey[key], let first = entries.first else { return nil }
            let ordered: [Entry]
            switch trackOrder {
            case .asListed:
                ordered = entries
            case .disc:
                ordered = stablySorted(entries) { $0.position.disc < $1.position.disc }
            case .discAndTrack:
                ordered = stablySorted(entries) {
                    ($0.position.disc, $0.position.track) < ($1.position.disc, $1.position.track)
                }
            }
            return Album(key: key, name: first.position.albumName, items: ordered.map(\.item))
        }

        switch albumOrder {
        case .firstListed:
            return albums
        case .name:
            return stablySorted(albums) { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        }
    }

    /// `sorted(by:)` does not promise to keep equal elements in order; this does.
    private static func stablySorted<T>(_ elements: [T], by precedes: (T, T) -> Bool) -> [T] {
        elements.enumerated()
            .sorted { left, right in
                if precedes(left.element, right.element) { return true }
                if precedes(right.element, left.element) { return false }
                return left.offset < right.offset
            }
            .map(\.element)
    }
}
