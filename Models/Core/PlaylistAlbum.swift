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
        let year = tracks.first { $0.year != LibraryFilterType.years.unknownPlaceholder && !$0.year.isEmpty }?.year
        self.entity = AlbumEntity(
            name: tracks.first?.album ?? LibraryFilterType.albums.unknownPlaceholder,
            trackCount: tracks.count,
            artworkData: tracks.lazy.compactMap(\.albumArtworkData).first,
            albumId: tracks.first?.albumId,
            year: year,
            artistName: Self.artistName(of: tracks)
        )
    }

    /// The album artist, or the artist when every track has the same one.
    private static func artistName(of tracks: [Track]) -> String? {
        if let albumArtist = tracks.lazy.compactMap(\.albumArtist).first(where: { !$0.isEmpty }) {
            return LibraryFilterType.albumArtists.localizedDisplay(albumArtist)
        }
        guard let first = tracks.first, tracks.allSatisfy({ $0.artist == first.artist }) else { return nil }
        return first.displayArtist
    }
}

extension TrackSortField {
    /// Sorting by something an album has (or by the playlist's own order) orders the albums;
    /// sorting by something only a track has leaves the albums A to Z.
    var playlistAlbumOrder: PlaylistAlbums.AlbumOrder {
        switch self {
        case .custom, .album, .artist, .genre, .year, .dateAdded:
            return .firstListed
        case .trackNumber, .discNumber, .favorite, .title, .composer, .filename, .duration, .playCount, .lastPlayedDate:
            return .name
        }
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
