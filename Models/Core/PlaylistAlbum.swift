import Foundation

/// An album as far as a playlist holds it: only the tracks that are in the playlist.
struct PlaylistAlbum: Identifiable {
    let key: PlaylistAlbumKey
    let tracks: [Track]
    /// The card the album grid shows, counting only `tracks`.
    let entity: AlbumEntity

    var id: PlaylistAlbumKey { key }

    /// Albums in the order `sortField` gives them; see `TrackSortField.playlistAlbumOrder`.
    /// - Parameter tracks: already sorted by `sortField`, in its direction.
    static func albums(in tracks: [Track], sortedBy sortField: TrackSortField) -> [PlaylistAlbum] {
        PlaylistAlbums.group(
            tracks,
            albumOrder: sortField.playlistAlbumOrder,
            trackOrder: sortField.playlistAlbumTrackOrder
        ) { track in
            PlaylistAlbums.Position(
                album: PlaylistAlbumKey(track),
                albumName: track.displayAlbum,
                disc: track.normalizedDiscNumber,
                track: track.sortableTrackNumber
            )
        }
        .map { PlaylistAlbum(key: $0.key, tracks: $0.items) }
    }

    private init(key: PlaylistAlbumKey, tracks: [Track]) {
        self.key = key
        self.tracks = tracks
        self.entity = AlbumEntity(of: tracks)
    }
}

extension TrackSortField {
    /// The fields that order albums, as the sort menu of an album grid lists them.
    static let albumSortFields: [TrackSortField] = [.album, .artist, .genre, .year, .dateAdded]

    /// Sorting by something an album has (or by the playlist's own order) orders the albums;
    /// sorting by something only a track has leaves the albums A to Z.
    var playlistAlbumOrder: PlaylistAlbums.AlbumOrder {
        self == .custom || Self.albumSortFields.contains(self) ? .firstListed : .name
    }

    /// The order of the tracks within an album.
    var playlistAlbumTrackOrder: PlaylistAlbums.TrackOrder {
        switch self {
        case .album, .artist, .genre, .year, .dateAdded:
            return .discAndTrack
        case .trackNumber:
            return .disc
        case .custom, .discNumber, .favorite, .title, .composer, .filename, .duration, .playCount, .lastPlayedDate:
            return .asListed
        }
    }
}
