import Foundation

/// Ties the cards of a Home grid to the tracks a search matched.
extension LibraryFilterType {
    /// Key shared by an entity card of this type and the tracks that belong to it.
    func searchKey(forEntityNamed name: String, albumId: Int64? = nil) -> String {
        if self == .albums {
            // Titles aren't unique, so an album is its id; only the unknown album has none.
            if let albumId { return "album-\(albumId)" }
            return "album-named-\(name)"
        }

        return usesMultiArtistParsing ? ArtistParser.normalizeArtistName(name) : name
    }

    /// Keys of every card of this type the track belongs to.
    func searchKeys(for track: Track) -> [String] {
        if self == .albums, let albumId = track.albumId {
            return [searchKey(forEntityNamed: track.album, albumId: albumId)]
        }

        if usesMultiArtistParsing {
            return ArtistParser
                .parse(getValue(from: track), unknownPlaceholder: unknownPlaceholder, role: artistRole)
                .map { searchKey(forEntityNamed: $0) }
        }

        let value = getValue(from: track)
        return [searchKey(forEntityNamed: value.isEmpty ? unknownPlaceholder : value)]
    }
}

extension Track {
    /// What the library search looks at, title first: a card brought in by this track is
    /// captioned with the first of these that matches the query.
    var searchTexts: [String] {
        [title, artist, album, albumArtist ?? "", composer, genre, year]
    }
}
