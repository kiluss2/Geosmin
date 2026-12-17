import Foundation

extension AlbumEntity {
    /// The card of an album on a page that holds only `tracks` of it.
    init(of tracks: [Track], key: String? = nil) {
        self.init(
            name: tracks.first?.album ?? LibraryFilterType.albums.unknownPlaceholder,
            trackCount: tracks.count,
            artworkData: tracks.lazy.compactMap(\.albumArtworkData).first,
            albumId: tracks.first?.albumId,
            year: tracks.first { $0.year != LibraryFilterType.years.unknownPlaceholder && !$0.year.isEmpty }?.year,
            artistName: Self.artistName(of: tracks),
            key: key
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
